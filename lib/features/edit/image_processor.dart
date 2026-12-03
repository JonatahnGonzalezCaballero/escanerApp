import 'dart:io';
import 'dart:isolate';
import 'dart:math' as math;

import 'package:opencv_dart/opencv_dart.dart' as cv;

enum ScanFilter {
  original('Original'),
  enhanced('Mejorado'),
  noShadows('Sin sombras'),
  sharp('Nítido'),
  gray('Grises'),
  blackWhite('Blanco y negro');

  const ScanFilter(this.label);

  final String label;
}

class ImageProcessor {
  const ImageProcessor._();

  /// Aplica [filter] y después gira [quarterTurns] cuartos de vuelta en sentido
  /// horario. Si [maxSide] es mayor que 0, la imagen se reduce antes para que su
  /// lado mayor no pase de ese valor (útil para vistas previas).
  /// Corre en un isolate y devuelve la ruta del JPG generado.
  static Future<String> process(
    String imagePath,
    ScanFilter filter, {
    int quarterTurns = 0,
    int maxSide = 0,
  }) async {
    final out =
        '${Directory.systemTemp.path}/scan_${filter.name}_${DateTime.now().microsecondsSinceEpoch}.jpg';
    final turns = ((quarterTurns % 4) + 4) % 4;
    final index = filter.index;
    await Isolate.run(
      () => _processSync(imagePath, index, turns, maxSide, out),
    );
    return out;
  }
}

void _processSync(
  String path,
  int filterIndex,
  int turns,
  int maxSide,
  String outPath,
) {
  final filter = ScanFilter.values[filterIndex];

  var base = cv.imread(path, flags: cv.IMREAD_COLOR);
  if (base.isEmpty) {
    throw Exception('No se pudo leer la imagen.');
  }

  if (maxSide > 0) {
    final longest = math.max(base.cols, base.rows);
    if (longest > maxSide) {
      final s = maxSide / longest;
      final small = cv.resize(
        base,
        ((base.cols * s).round(), (base.rows * s).round()),
        interpolation: cv.INTER_AREA,
      );
      base.dispose();
      base = small;
    }
  }

  final filtered = switch (filter) {
    ScanFilter.original => base,
    ScanFilter.enhanced => _enhance(base),
    ScanFilter.noShadows => _removeShadows(base),
    ScanFilter.sharp => _sharpen(base),
    ScanFilter.gray => cv.cvtColor(base, cv.COLOR_BGR2GRAY),
    ScanFilter.blackWhite => _blackWhite(base),
  };

  final rotated = turns == 0 ? filtered : cv.rotate(filtered, _rotateCode(turns));

  cv.imwrite(outPath, rotated);

  if (!identical(rotated, filtered)) rotated.dispose();
  if (!identical(filtered, base)) filtered.dispose();
  base.dispose();
}

int _rotateCode(int turns) => switch (turns) {
      1 => cv.ROTATE_90_CLOCKWISE,
      2 => cv.ROTATE_180,
      _ => cv.ROTATE_90_COUNTERCLOCKWISE,
    };

/// Estima cómo se vería el canal si la hoja estuviera en blanco: el papel con
/// su iluminación despareja y sus sombras, sin el texto. Se calcula en una copia
/// pequeña (más rápido y más suave que a resolución completa) y se devuelve al
/// tamaño original. Quien llama debe liberar el resultado.
cv.Mat _paperBackground(cv.Mat channel) {
  final w = channel.cols;
  final h = channel.rows;
  final scale = math.min(1.0, 400 / math.max(w, h));
  final small = cv.resize(
    channel,
    (math.max(1, (w * scale).round()), math.max(1, (h * scale).round())),
    interpolation: cv.INTER_AREA,
  );
  final kernel = cv.getStructuringElement(cv.MORPH_RECT, (9, 9));
  // Al dilatar (máximo local) desaparecen los trazos oscuros y queda el papel.
  final paper = cv.dilate(small, kernel);
  final smooth = cv.gaussianBlur(paper, (21, 21), 0);
  final background = cv.resize(smooth, (w, h), interpolation: cv.INTER_LINEAR);

  small.dispose();
  kernel.dispose();
  paper.dispose();
  smooth.dispose();
  return background;
}

/// Mejora general conservando el aspecto natural del papel. Primero se parejiza
/// la iluminación (así las sombras no se acentúan) y después se sube el
/// contraste del texto con CLAHE suave. Todo se hace solo sobre la luminosidad
/// (canal L de Lab): los colores y el tono del papel no se tocan.
///
/// Aplicar CLAHE directamente, sin parejizar antes, hacía justo lo contrario:
/// ampliaba las diferencias de luz y las sombras se notaban más.
cv.Mat _enhance(cv.Mat bgr) {
  final lab = cv.cvtColor(bgr, cv.COLOR_BGR2Lab);
  final channels = cv.split(lab);
  final lightness = channels[0];

  final background = _paperBackground(lightness);
  // Escala 250 (y no 255): el papel queda muy claro pero no quemado.
  final flat = cv.divide(lightness, background, scale: 250);
  final clahe = cv.CLAHE(1.5, (8, 8));
  final contrasted = clahe.apply(flat);
  channels[0] = contrasted;

  final merged = cv.merge(channels);
  final out = cv.cvtColor(merged, cv.COLOR_Lab2BGR);

  merged.dispose();
  contrasted.dispose();
  clahe.dispose();
  flat.dispose();
  background.dispose();
  channels.dispose();
  lab.dispose();
  return out;
}

/// Quita sombras y el tono amarillento del papel sin pasar a blanco y negro.
/// En cada canal de color se estima el fondo (papel con sus sombras) y la
/// imagen se divide por él: el papel queda blanco aunque esté en penumbra y el
/// texto y los colores se conservan. Pensado para hojas con texto; en fotos
/// con grandes zonas oscuras tiende a aclararlas.
cv.Mat _removeShadows(cv.Mat bgr) {
  final channels = cv.split(bgr);
  final normalized = <cv.Mat>[];
  for (var i = 0; i < 3; i++) {
    final channel = channels[i];
    final background = _paperBackground(channel);
    // Escala algo mayor que 255 para que el papel llegue a blanco puro.
    final flat = cv.divide(channel, background, scale: 265);
    channels[i] = flat;
    normalized.add(flat);
    background.dispose();
  }

  final out = cv.merge(channels);

  for (final m in normalized) {
    m.dispose();
  }
  channels.dispose();
  return out;
}

/// Realce de nitidez (máscara de enfoque): suma la diferencia entre la imagen
/// y una copia desenfocada, lo que acentúa los bordes del texto sin cambiar
/// los colores.
cv.Mat _sharpen(cv.Mat bgr) {
  // El radio crece con la imagen para que la vista previa y el resultado
  // final se parezcan.
  final sigma = math.max(1.0, math.max(bgr.cols, bgr.rows) / 1000 * 1.2);
  final blurred = cv.gaussianBlur(bgr, (0, 0), sigma);
  final out = cv.addWeighted(bgr, 1.7, blurred, -0.7, 0);
  blurred.dispose();
  return out;
}

/// Blanco y negro con umbral adaptativo: el umbral se calcula por zonas, así
/// que las sombras y la iluminación despareja no tiñen la hoja de gris.
cv.Mat _blackWhite(cv.Mat bgr) {
  final gray = cv.cvtColor(bgr, cv.COLOR_BGR2GRAY);

  // El tamaño de la zona crece con la imagen para que la vista previa y el
  // resultado final se parezcan. Debe ser impar.
  var block = (math.max(gray.cols, gray.rows) * 0.03).round();
  if (block < 11) block = 11;
  if (block.isEven) block += 1;

  // Con la media (y no la gaussiana) el costo no depende del tamaño de la zona.
  final out = cv.adaptiveThreshold(
    gray,
    255,
    cv.ADAPTIVE_THRESH_MEAN_C,
    cv.THRESH_BINARY,
    block,
    10,
  );
  gray.dispose();
  return out;
}