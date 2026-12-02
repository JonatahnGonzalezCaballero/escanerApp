import 'dart:io';

import 'package:camera/camera.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../../core/theme.dart';
import '../crop/crop_screen.dart';

class CaptureScreen extends StatefulWidget {
  const CaptureScreen({super.key});

  @override
  State<CaptureScreen> createState() => _CaptureScreenState();
}

class _CaptureScreenState extends State<CaptureScreen>
    with WidgetsBindingObserver {
  CameraController? _controller;
  String? _error;
  String? _photoPath;
  bool _taking = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _startCamera();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _controller?.dispose();
    super.dispose();
  }

  // La cámara se libera al salir de la app (o al abrir la galería) y se
  // vuelve a abrir al regresar.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.inactive) {
      final controller = _controller;
      _controller = null;
      controller?.dispose();
      if (mounted) setState(() {});
    } else if (state == AppLifecycleState.resumed && _controller == null) {
      _startCamera();
    }
  }

  Future<void> _startCamera() async {
    try {
      final cameras = await availableCameras();
      if (cameras.isEmpty) {
        if (mounted) setState(() => _error = 'No se encontró ninguna cámara.');
        return;
      }
      final back = cameras.firstWhere(
        (c) => c.lensDirection == CameraLensDirection.back,
        orElse: () => cameras.first,
      );
      final controller = CameraController(
        back,
        ResolutionPreset.max,
        enableAudio: false,
      );
      await controller.initialize();
      if (!mounted) {
        await controller.dispose();
        return;
      }
      setState(() {
        _controller = controller;
        _error = null;
      });
    } on CameraException catch (e) {
      if (mounted) setState(() => _error = e.description ?? e.code);
    }
  }

  void _retry() {
    setState(() => _error = null);
    _startCamera();
  }

  Future<void> _takePicture() async {
    final controller = _controller;
    if (controller == null || _taking) return;
    setState(() => _taking = true);
    try {
      final file = await controller.takePicture();
      if (mounted) setState(() => _photoPath = file.path);
    } on CameraException catch (e) {
      if (mounted) setState(() => _error = e.description ?? e.code);
    } finally {
      if (mounted) setState(() => _taking = false);
    }
  }

  Future<void> _pickFromGallery() async {
    final file = await ImagePicker().pickImage(source: ImageSource.gallery);
    if (file != null && mounted) setState(() => _photoPath = file.path);
  }

  /// Abre el recorte y, si el usuario termina todo el flujo (recorte, filtros),
  /// devuelve la ruta de la página terminada a la pantalla del documento.
  Future<void> _useCurrentPhoto() async {
    final path = _photoPath;
    if (path == null) return;
    final result = await Navigator.of(context).push<String>(
      MaterialPageRoute(builder: (_) => CropScreen(imagePath: path)),
    );
    if (result != null && mounted) Navigator.of(context).pop(result);
  }

  @override
  Widget build(BuildContext context) {
    if (_photoPath != null) return _buildReview();
    if (_error != null) return _buildError();
    return Scaffold(
      backgroundColor: Colors.black,
      body: SafeArea(child: _buildCamera()),
    );
  }

  Widget _buildCamera() {
    final controller = _controller;
    final ready = controller != null && controller.value.isInitialized;

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 8, 12, 0),
          child: Align(
            alignment: Alignment.centerLeft,
            child: IconButton.filled(
              tooltip: 'Volver',
              onPressed: () => Navigator.of(context).maybePop(),
              style: IconButton.styleFrom(
                backgroundColor: AppColors.white,
                foregroundColor: AppColors.ink,
                side: const BorderSide(color: AppColors.ink),
              ),
              icon: const Icon(Icons.arrow_back),
            ),
          ),
        ),
        Expanded(
          child: Center(
            child: ready
                ? CameraPreview(controller)
                : const CircularProgressIndicator(color: AppColors.mint),
          ),
        ),
        Container(
          margin: const EdgeInsets.all(12),
          padding: const EdgeInsets.symmetric(vertical: 16),
          decoration: BoxDecoration(
            color: AppColors.cream,
            borderRadius: BorderRadius.circular(24),
            border: Border.all(color: AppColors.ink),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            children: [
              _RoundButton(
                size: 56,
                color: AppColors.white,
                tooltip: 'Elegir de la galería',
                onTap: _pickFromGallery,
                child: const Icon(Icons.photo_library_outlined),
              ),
              _RoundButton(
                size: 76,
                color: AppColors.mint,
                borderWidth: 2,
                tooltip: 'Tomar foto',
                onTap: (!ready || _taking) ? null : _takePicture,
                child: _taking
                    ? const SizedBox(
                        width: 24,
                        height: 24,
                        child: CircularProgressIndicator(strokeWidth: 2.5),
                      )
                    : const Icon(Icons.camera_alt_outlined, size: 32),
              ),
              const SizedBox(width: 56),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildError() {
    return Scaffold(
      appBar: AppBar(title: const Text('Cámara')),
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Card(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'No se pudo abrir la cámara',
                    style: AppText.serif(24, height: 1.3),
                  ),
                  const SizedBox(height: 12),
                  Text(_error!, style: AppText.body),
                  const SizedBox(height: 8),
                  Text(
                    'Revisa que TuEscaner tenga permiso de cámara en los '
                    'ajustes del teléfono.',
                    style: AppText.caption,
                  ),
                  const SizedBox(height: 20),
                  Row(
                    children: [
                      FilledButton(
                        onPressed: _retry,
                        child: const Text('Reintentar'),
                      ),
                      const SizedBox(width: 12),
                      OutlinedButton(
                        onPressed: _pickFromGallery,
                        child: const Text('Usar galería'),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildReview() {
    return Scaffold(
      appBar: AppBar(title: const Text('Vista previa')),
      body: Column(
        children: [
          Expanded(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
              child: SizedBox.expand(
                child: Card(
                  clipBehavior: Clip.antiAlias,
                  child: Padding(
                    padding: const EdgeInsets.all(8),
                    child: Image.file(
                      File(_photoPath!),
                      fit: BoxFit.contain,
                      cacheWidth: 1600,
                    ),
                  ),
                ),
              ),
            ),
          ),
          SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
              child: Row(
                children: [
                  Expanded(
                    child: FilledButton(
                      onPressed: _useCurrentPhoto,
                      child: const Text('Usar'),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () => setState(() => _photoPath = null),
                      child: const Text('Repetir'),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Botón circular con borde negro, como los controles de la cámara.
class _RoundButton extends StatelessWidget {
  const _RoundButton({
    required this.size,
    required this.color,
    required this.onTap,
    required this.child,
    required this.tooltip,
    this.borderWidth = 1,
  });

  final double size;
  final Color color;
  final VoidCallback? onTap;
  final Widget child;
  final String tooltip;
  final double borderWidth;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: Opacity(
        opacity: onTap == null ? 0.5 : 1,
        child: Material(
          color: color,
          clipBehavior: Clip.antiAlias,
          shape: CircleBorder(
            side: BorderSide(color: AppColors.ink, width: borderWidth),
          ),
          child: InkWell(
            onTap: onTap,
            child: SizedBox(width: size, height: size, child: Center(child: child)),
          ),
        ),
      ),
    );
  }
}