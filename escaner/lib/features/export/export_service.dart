import 'dart:io';
import 'dart:isolate';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../edit/image_processor.dart';

enum ExportFormat { pdf, images }

enum ExportQuality {
  high('Alta', 0),
  medium('Media', 2000),
  low('Baja', 1400);

  const ExportQuality(this.label, this.maxSide);

  final String label;

  /// Lado mayor máximo en píxeles. 0 significa sin reducir.
  /// En una hoja A4, 2000 px son unos 170 ppp y 1400 px unos 120 ppp.
  final int maxSide;
}

class ExportService {
  const ExportService._();

  /// Genera los archivos a exportar en una carpeta temporal propia y devuelve
  /// sus rutas: un solo PDF, o un JPG por página.
  static Future<List<String>> prepare({
    required List<String> pages,
    required ExportFormat format,
    required ExportQuality quality,
    required String name,
  }) async {
    if (pages.isEmpty) throw Exception('No hay páginas para exportar.');

    final safe = _safeName(name);
    final dir = Directory(
      '${Directory.systemTemp.path}/export_${DateTime.now().millisecondsSinceEpoch}',
    );
    await dir.create(recursive: true);

    // Páginas a la calidad elegida. Con calidad alta se usan tal cual.
    final resized = quality.maxSide > 0;
    final sources = <String>[];
    for (final page in pages) {
      sources.add(
        resized
            ? await ImageProcessor.process(
                page,
                ScanFilter.original,
                maxSide: quality.maxSide,
              )
            : page,
      );
    }

    if (format == ExportFormat.pdf) {
      final out = '${dir.path}/$safe.pdf';
      try {
        await Isolate.run(() => _buildPdf(sources, out));
      } finally {
        if (resized) {
          for (final s in sources) {
            await _tryDelete(s);
          }
        }
      }
      return [out];
    }

    final result = <String>[];
    for (var i = 0; i < sources.length; i++) {
      final fileName = sources.length == 1 ? safe : '${safe}_${i + 1}';
      final dst = '${dir.path}/$fileName.jpg';
      if (resized) {
        await File(sources[i]).rename(dst);
      } else {
        await File(sources[i]).copy(dst);
      }
      result.add(dst);
    }
    return result;
  }
}

/// Quita los caracteres que Android no admite en nombres de archivo.
String _safeName(String name) {
  final cleaned = name.replaceAll(RegExp(r'[\\/:*?"<>|]'), '_').trim();
  return cleaned.isEmpty ? 'Escaneo' : cleaned;
}

Future<void> _tryDelete(String path) async {
  try {
    await File(path).delete();
  } catch (_) {
    // Si ya no existe no hay nada que hacer.
  }
}

/// Lado largo de un A4 en puntos del PDF (1 punto = 1/72 de pulgada).
const _a4LongSide = 841.89;

/// Cada página del PDF tiene la proporción de su imagen, con el lado largo de
/// un A4. Una hoja A4 queda exactamente en A4 y un recibo angosto no queda con
/// bordes en blanco. Corre en un isolate.
Future<void> _buildPdf(List<String> paths, String outPath) async {
  final doc = pw.Document();

  for (final path in paths) {
    final bytes = File(path).readAsBytesSync();
    final size = _jpegSize(bytes);

    final PdfPageFormat format;
    if (size == null) {
      format = PdfPageFormat.a4;
    } else {
      final k = _a4LongSide / math.max(size.$1, size.$2);
      format = PdfPageFormat(size.$1 * k, size.$2 * k);
    }

    doc.addPage(
      pw.Page(
        pageFormat: format,
        margin: pw.EdgeInsets.zero,
        build: (_) => pw.Image(
          pw.MemoryImage(bytes),
          width: format.width,
          height: format.height,
          fit: pw.BoxFit.fill,
        ),
      ),
    );
  }

  await File(outPath).writeAsBytes(await doc.save());
}

/// Lee el ancho y el alto de un JPG sin decodificarlo: busca el primer
/// marcador SOF (inicio de cuadro), que los guarda. Devuelve null si el
/// archivo no parece un JPG.
(int, int)? _jpegSize(Uint8List b) {
  if (b.length < 4 || b[0] != 0xFF || b[1] != 0xD8) return null;
  var i = 2;
  while (i + 9 < b.length) {
    if (b[i] != 0xFF) {
      i++;
      continue;
    }
    final marker = b[i + 1];
    if (marker == 0xFF) {
      i++; // byte de relleno
      continue;
    }
    // Marcadores sin longitud: SOI, TEM y RST0-RST7.
    if (marker == 0xD8 || marker == 0x01 || (marker >= 0xD0 && marker <= 0xD7)) {
      i += 2;
      continue;
    }
    final length = (b[i + 2] << 8) | b[i + 3];
    final isSof = marker >= 0xC0 &&
        marker <= 0xCF &&
        marker != 0xC4 &&
        marker != 0xC8 &&
        marker != 0xCC;
    if (isSof) {
      final height = (b[i + 5] << 8) | b[i + 6];
      final width = (b[i + 7] << 8) | b[i + 8];
      return (width, height);
    }
    i += 2 + length;
  }
  return null;
}