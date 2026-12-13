import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_file_dialog/flutter_file_dialog.dart';
import 'package:share_plus/share_plus.dart';

import '../../core/theme.dart';
import 'export_service.dart';

class ExportScreen extends StatefulWidget {
  const ExportScreen({super.key, required this.pages, this.initialName});

  /// Rutas de las páginas del documento, en orden.
  final List<String> pages;

  /// Nombre con el que se propone el archivo (el del documento).
  final String? initialName;

  @override
  State<ExportScreen> createState() => _ExportScreenState();
}

class _ExportScreenState extends State<ExportScreen> {
  ExportFormat _format = ExportFormat.pdf;
  ExportQuality _quality = ExportQuality.medium;
  late final TextEditingController _nameController;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    String two(int n) => n.toString().padLeft(2, '0');
    _nameController = TextEditingController(
      text: widget.initialName ??
          'Escaneo_${now.year}${two(now.month)}${two(now.day)}_'
              '${two(now.hour)}${two(now.minute)}',
    );
  }

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  Future<List<String>> _prepare() {
    return ExportService.prepare(
      pages: widget.pages,
      format: _format,
      quality: _quality,
      name: _nameController.text,
    );
  }

  String _fileName(String path) => File(path).uri.pathSegments.last;

  Future<void> _save() async {
    setState(() => _busy = true);
    try {
      final files = await _prepare();
      if (_format == ExportFormat.pdf) {
        // El sistema abre su diálogo "Guardar como" y el usuario elige la carpeta.
        final saved = await FlutterFileDialog.saveFile(
          params: SaveFileDialogParams(
            sourceFilePath: files.first,
            fileName: _fileName(files.first),
          ),
        );
        if (saved != null) _toast('PDF guardado');
      } else {
        // Una sola elección de carpeta para todas las imágenes.
        final dir = await FlutterFileDialog.pickDirectory();
        if (dir != null) {
          for (final f in files) {
            await FlutterFileDialog.saveFileToDirectory(
              directory: dir,
              data: await File(f).readAsBytes(),
              mimeType: 'image/jpeg',
              fileName: _fileName(f),
              replace: false,
            );
          }
          _toast(
            files.length == 1
                ? 'Imagen guardada'
                : '${files.length} imágenes guardadas',
          );
        }
      }
    } catch (e) {
      _toast('No se pudo guardar: $e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _share() async {
    setState(() => _busy = true);
    try {
      final files = await _prepare();
      final mime = _format == ExportFormat.pdf ? 'application/pdf' : 'image/jpeg';
      // Abre la hoja de compartir de Android; ahí se elige WhatsApp.
      await SharePlus.instance.share(
        ShareParams(files: [for (final f in files) XFile(f, mimeType: mime)]),
      );
    } catch (e) {
      _toast('No se pudo compartir: $e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _toast(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
  }

  String get _qualityHint => switch (_quality) {
        ExportQuality.high => 'Tamaño original, sin reducir.',
        ExportQuality.medium => 'Hasta 2000 px de lado (unos 170 ppp en A4).',
        ExportQuality.low =>
          'Hasta 1400 px de lado (unos 120 ppp en A4). Archivo más liviano.',
      };

  @override
  Widget build(BuildContext context) {
    final count = widget.pages.length;

    return Scaffold(
      appBar: AppBar(title: const Text('Exportar')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
        children: [
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Text(
              count == 1 ? '1 página' : '$count páginas',
              style: AppText.caption,
            ),
          ),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Formato', style: AppText.labelSmall),
                  const SizedBox(height: 8),
                  SegmentedButton<ExportFormat>(
                    showSelectedIcon: false,
                    segments: const [
                      ButtonSegment(
                        value: ExportFormat.pdf,
                        label: Text('PDF'),
                        icon: Icon(Icons.picture_as_pdf_outlined),
                      ),
                      ButtonSegment(
                        value: ExportFormat.images,
                        label: Text('Imágenes'),
                        icon: Icon(Icons.image_outlined),
                      ),
                    ],
                    selected: {_format},
                    onSelectionChanged: _busy
                        ? null
                        : (s) => setState(() => _format = s.first),
                  ),
                  const SizedBox(height: 24),
                  Text('Calidad', style: AppText.labelSmall),
                  const SizedBox(height: 8),
                  SegmentedButton<ExportQuality>(
                    showSelectedIcon: false,
                    segments: [
                      for (final q in ExportQuality.values)
                        ButtonSegment(value: q, label: Text(q.label)),
                    ],
                    selected: {_quality},
                    onSelectionChanged: _busy
                        ? null
                        : (s) => setState(() => _quality = s.first),
                  ),
                  const SizedBox(height: 8),
                  Text(_qualityHint, style: AppText.caption),
                  const SizedBox(height: 24),
                  TextField(
                    controller: _nameController,
                    enabled: !_busy,
                    decoration: InputDecoration(
                      labelText: 'Nombre del archivo',
                      helperText: _format == ExportFormat.images && count > 1
                          ? 'Una imagen por página: nombre_1, nombre_2…'
                          : null,
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 24),
          if (_busy) ...[
            const LinearProgressIndicator(),
            const SizedBox(height: 16),
          ],
          // Menta a la izquierda y contorno a la derecha, como en el diseño.
          Row(
            children: [
              Expanded(
                child: FilledButton.icon(
                  onPressed: _busy ? null : _share,
                  icon: const Icon(Icons.share),
                  label: const Text('Compartir'),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: _busy ? null : _save,
                  icon: const Icon(Icons.save_alt),
                  label: const Text('Guardar'),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}