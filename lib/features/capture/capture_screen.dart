import 'dart:async';
import 'dart:io';

import 'package:camera/camera.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../../core/permissions.dart';
import '../../core/theme.dart';
import '../../data/models.dart';
import '../crop/crop_screen.dart';
import '../edit/image_processor.dart';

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

  /// Estado del permiso de la cámara. Null mientras todavía no se comprobó.
  CameraAccess? _access;

  // Control de la apertura de la cámara. Abrirla tarda un momento y, mientras
  // tanto, la app puede pasar a segundo plano (por ejemplo, por un diálogo de
  // permisos). Estas variables evitan abrirla dos veces a la vez y descartar
  // un intento que quedó viejo.
  bool _starting = false;
  bool _restartRequested = false;
  int _epoch = 0;

  /// true mientras se prepara la copia de trabajo de la foto.
  bool _preparing = false;

  FlashMode _flash = FlashMode.off;

  /// Último toque para enfocar (en coordenadas de la vista previa) y un
  /// contador para reiniciar la animación del aro en cada toque.
  Offset? _focusTap;
  int _focusTapId = 0;
  Timer? _focusTimer;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _startCamera();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _focusTimer?.cancel();
    _controller?.dispose();
    super.dispose();
  }

  // La cámara se libera al salir de la app (o al abrir la galería o un
  // diálogo del sistema) y se vuelve a abrir al regresar.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.inactive) {
      _epoch++; // el intento de apertura en curso, si hay, queda descartado
      final controller = _controller;
      _controller = null;
      controller?.dispose();
      if (mounted) setState(() {});
    } else if (state == AppLifecycleState.resumed) {
      _requestStart();
    }
  }

  /// Abre la cámara al volver a la app. Si ya hay un intento en curso (por
  /// ejemplo, uno que quedó viejo porque la app pasó a segundo plano), pide
  /// repetirlo cuando termine en lugar de abrir dos a la vez.
  void _requestStart() {
    if (_controller != null) return;
    if (_starting) {
      _restartRequested = true;
    } else {
      _startCamera();
    }
  }

  Future<void> _startCamera() async {
    if (_starting) return;
    _starting = true;
    try {
      await _openCamera(_epoch);
    } finally {
      _starting = false;
    }
    final again = _restartRequested;
    _restartRequested = false;
    if (again && mounted && _controller == null) _startCamera();
  }

  Future<void> _openCamera(int epoch) async {
    // Se comprueba el permiso antes de tocar la cámara: así nunca aparece un
    // diálogo del sistema en medio de la apertura.
    final access = await CameraPermission.status();
    if (!mounted || epoch != _epoch) return;
    if (access != CameraAccess.granted) {
      setState(() {
        _access = access;
        _error = null;
      });
      return;
    }

    try {
      final cameras = await availableCameras();
      if (!mounted || epoch != _epoch) return;
      if (cameras.isEmpty) {
        setState(() {
          _access = CameraAccess.granted;
          _error = 'No se encontró ninguna cámara.';
        });
        return;
      }
      final back = cameras.firstWhere(
        (c) => c.lensDirection == CameraLensDirection.back,
        orElse: () => cameras.first,
      );

      final controller = await _initializeWithRetry(back, epoch);
      if (controller == null) return; // se canceló: la app pasó a segundo plano

      try {
        await controller.setFlashMode(_flash);
      } on CameraException {
        _flash = FlashMode.off; // este dispositivo no tiene flash
      }
      if (!mounted || epoch != _epoch) {
        await controller.dispose();
        return;
      }
      setState(() {
        _controller = controller;
        _access = CameraAccess.granted;
        _error = null;
      });
    } on CameraException catch (e) {
      if (!mounted || epoch != _epoch) return;
      if (_isPermissionError(e)) {
        // El permiso se retiró justo ahora: se muestra la explicación.
        final now = await CameraPermission.status();
        if (!mounted) return;
        setState(() {
          _access = now == CameraAccess.granted ? CameraAccess.denied : now;
          _error = null;
        });
      } else {
        setState(() => _error = e.description ?? e.code);
      }
    }
  }

  /// Inicializa la cámara y, si falla por algo pasajero (por ejemplo, que la
  /// instancia anterior todavía se esté cerrando), lo intenta de nuevo.
  /// Devuelve null si el intento quedó descartado.
  Future<CameraController?> _initializeWithRetry(
    CameraDescription camera,
    int epoch,
  ) async {
    for (var attempt = 0; attempt < 3; attempt++) {
      final controller = CameraController(
        camera,
        ResolutionPreset.max,
        enableAudio: false,
      );
      try {
        await controller.initialize();
        return controller;
      } on CameraException catch (e) {
        await controller.dispose();
        if (_isPermissionError(e) || attempt == 2) rethrow;
      }
      await Future<void>.delayed(const Duration(milliseconds: 500));
      if (!mounted || epoch != _epoch) return null;
    }
    return null;
  }

  static bool _isPermissionError(CameraException e) =>
      e.code.startsWith('CameraAccess');

  Future<void> _askPermission() async {
    final result = await CameraPermission.request();
    if (!mounted) return;
    if (result == CameraAccess.granted) {
      setState(() => _access = null); // vuelve a mostrar "abriendo cámara"
      _requestStart();
    } else {
      setState(() => _access = result);
    }
  }

  void _retry() {
    setState(() => _error = null);
    _requestStart();
  }

  void _toast(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _setFlash(FlashMode mode) async {
    final controller = _controller;
    if (controller == null) return;
    try {
      await controller.setFlashMode(mode);
      if (mounted) setState(() => _flash = mode);
    } on CameraException {
      _toast('Este dispositivo no permite usar el flash.');
    }
  }

  /// Recorre los modos: apagado, automático, encendido (dispara al tomar la
  /// foto) y linterna (luz continua).
  void _cycleFlash() {
    const order = [
      FlashMode.off,
      FlashMode.auto,
      FlashMode.always,
      FlashMode.torch,
    ];
    _setFlash(order[(order.indexOf(_flash) + 1) % order.length]);
  }

  IconData get _flashIcon => switch (_flash) {
        FlashMode.off => Icons.flash_off,
        FlashMode.auto => Icons.flash_auto,
        FlashMode.always => Icons.flash_on,
        FlashMode.torch => Icons.flashlight_on,
      };

  String get _flashLabel => switch (_flash) {
        FlashMode.off => 'Apagado',
        FlashMode.auto => 'Automático',
        FlashMode.always => 'Encendido',
        FlashMode.torch => 'Linterna',
      };

  /// Tocar la vista previa enfoca y mide la exposición en ese punto.
  Future<void> _onViewfinderTap(
    TapDownDetails details,
    BoxConstraints constraints,
  ) async {
    final controller = _controller;
    if (controller == null || !controller.value.isInitialized) return;

    final point = Offset(
      (details.localPosition.dx / constraints.maxWidth).clamp(0.0, 1.0).toDouble(),
      (details.localPosition.dy / constraints.maxHeight).clamp(0.0, 1.0).toDouble(),
    );

    setState(() {
      _focusTap = details.localPosition;
      _focusTapId++;
    });
    _focusTimer?.cancel();
    _focusTimer = Timer(const Duration(milliseconds: 1400), () {
      if (mounted) setState(() => _focusTap = null);
    });

    try {
      await controller.setFocusPoint(point);
      await controller.setExposurePoint(point);
    } on CameraException {
      // Algunas cámaras no admiten enfoque por punto: sigue el automático.
    }
  }

  /// Aro que aparece donde se tocó para enfocar.
  Widget _focusRingLayer() {
    final tap = _focusTap;
    return Stack(
      children: [
        if (tap != null)
          Positioned(
            key: ValueKey(_focusTapId),
            left: tap.dx - 36,
            top: tap.dy - 36,
            child: TweenAnimationBuilder<double>(
              tween: Tween(begin: 1.4, end: 1.0),
              duration: const Duration(milliseconds: 220),
              curve: Curves.easeOut,
              builder: (context, scale, child) =>
                  Transform.scale(scale: scale, child: child),
              child: Stack(
                children: [
                  Container(
                    width: 72,
                    height: 72,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      border: Border.all(color: AppColors.ink, width: 5),
                    ),
                  ),
                  Container(
                    width: 72,
                    height: 72,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      border: Border.all(color: AppColors.mint, width: 2.5),
                    ),
                  ),
                ],
              ),
            ),
          ),
      ],
    );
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

  /// Prepara la foto de trabajo, abre el recorte y, si el usuario termina todo
  /// el flujo (recorte y edición), devuelve la página terminada.
  Future<void> _useCurrentPhoto() async {
    final path = _photoPath;
    if (path == null || _preparing) return;

    setState(() => _preparing = true);
    final String work;
    try {
      // Las cámaras de 48 a 64 MP entregan fotos enormes. Se trabaja con una
      // copia de hasta 3600 px de lado (unos 300 ppp en una hoja A4): el
      // recorte y los filtros van mucho más ligeros y es la que se guarda para
      // poder volver a editar la página.
      work = await ImageProcessor.process(
        path,
        ScanFilter.original,
        maxSide: 3600,
      );
    } catch (e) {
      if (mounted) {
        setState(() => _preparing = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('No se pudo preparar la foto: $e')),
        );
      }
      return;
    }
    if (!mounted) return;
    setState(() => _preparing = false);

    final result = await Navigator.of(context).push<ScannedPage>(
      MaterialPageRoute(builder: (_) => CropScreen(imagePath: work)),
    );
    if (result != null && mounted) Navigator.of(context).pop(result);
  }

  @override
  Widget build(BuildContext context) {
    if (_photoPath != null) return _buildReview();
    if (_access != null && _access != CameraAccess.granted) {
      return _buildPermission();
    }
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
          child: Row(
            children: [
              IconButton.filled(
                tooltip: 'Volver',
                onPressed: () => Navigator.of(context).maybePop(),
                style: IconButton.styleFrom(
                  backgroundColor: AppColors.white,
                  foregroundColor: AppColors.ink,
                  side: const BorderSide(color: AppColors.ink),
                ),
                icon: const Icon(Icons.arrow_back),
              ),
              const Spacer(),
              OutlinedButton.icon(
                onPressed: ready ? _cycleFlash : null,
                style: OutlinedButton.styleFrom(
                  backgroundColor: AppColors.white,
                  foregroundColor: AppColors.ink,
                  disabledBackgroundColor: AppColors.white.withValues(alpha: 0.5),
                  minimumSize: const Size(0, 44),
                  padding: const EdgeInsets.symmetric(horizontal: 14),
                ),
                icon: Icon(_flashIcon, size: 20),
                label: Text(_flashLabel),
              ),
            ],
          ),
        ),
        Expanded(
          child: Center(
            child: ready
                ? CameraPreview(
                    controller,
                    child: LayoutBuilder(
                      builder: (context, constraints) => GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTapDown: (d) => _onViewfinderTap(d, constraints),
                        child: _focusRingLayer(),
                      ),
                    ),
                  )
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

  Widget _buildPermission() {
    final blocked = _access == CameraAccess.permanentlyDenied;
    return Scaffold(
      appBar: AppBar(title: const Text('Cámara')),
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Card(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    blocked ? 'El permiso está desactivado' : 'Necesitamos tu permiso',
                    style: AppText.serif(24, height: 1.3),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    blocked
                        ? 'Para escanear con la cámara hay que activar el permiso '
                            'de cámara de TuEscaner en los ajustes del teléfono.'
                        : 'TuEscaner usa la cámara para escanear tus documentos. '
                            'Las fotos se procesan y se guardan solo en tu teléfono.',
                    style: AppText.body,
                  ),
                  if (blocked) ...[
                    const SizedBox(height: 8),
                    Text(
                      'En los ajustes: Permisos → Cámara → Permitir. Al volver '
                      'a la app, la cámara se abre sola.',
                      style: AppText.caption,
                    ),
                  ],
                  const SizedBox(height: 20),
                  Wrap(
                    spacing: 12,
                    runSpacing: 12,
                    children: [
                      FilledButton(
                        onPressed: blocked
                            ? CameraPermission.openSettings
                            : _askPermission,
                        child: Text(blocked ? 'Abrir ajustes' : 'Dar permiso'),
                      ),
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
                    'Cierra las otras apps que estén usando la cámara y toca '
                    'Reintentar.',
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
                      onPressed: _preparing ? null : _useCurrentPhoto,
                      child: _preparing
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Text('Usar'),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: OutlinedButton(
                      onPressed: _preparing
                          ? null
                          : () => setState(() => _photoPath = null),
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