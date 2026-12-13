import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../data/models.dart';
import '../../data/scan_filter.dart';
import '../edit/edit_screen.dart';
import 'document_scanner.dart';

const _handleSize = 44.0;

/// Recorte de una página. Devuelve un [ScannedPage] cuando se completa el
/// flujo (recorte y edición), o null si el usuario retrocede.
class CropScreen extends StatefulWidget {
  const CropScreen({
    super.key,
    required this.imagePath,
    this.initialCorners,
    this.initialFilter = ScanFilter.original,
    this.initialTurns = 0,
  });

  /// Foto de trabajo (sin recortar).
  final String imagePath;

  /// Al volver a editar una página guardada: sus esquinas y los ajustes con
  /// los que se abrirá la edición. Sin esquinas, se detectan automáticamente.
  final List<Offset>? initialCorners;
  final ScanFilter initialFilter;
  final int initialTurns;

  @override
  State<CropScreen> createState() => _CropScreenState();
}

class _CropScreenState extends State<CropScreen> {
  DetectionResult? _detection;
  List<Offset> _corners = [];
  String? _error;
  bool _cropping = false;

  /// Esquina que el usuario tiene pulsada (es la que muestra la lupa), o null.
  int? _activeCorner;

  // Una sola decodificación compartida por la vista y la lupa, con resolución
  // suficiente para que la ampliación se vea nítida.
  late final ImageProvider _image =
      ResizeImage(FileImage(File(widget.imagePath)), width: 2400);

  @override
  void initState() {
    super.initState();
    _analyze();
  }

  @override
  void dispose() {
    _image.evict(); // libera la imagen decodificada (unos 30 MB)
    super.dispose();
  }

  Future<void> _analyze() async {
    try {
      final d = await DocumentScanner.detect(widget.imagePath);
      if (!mounted) return;
      final saved = widget.initialCorners;
      setState(() {
        // "Automático" siempre vuelve a las esquinas detectadas; al volver a
        // editar, se arranca con las que el usuario dejó guardadas.
        _detection = DetectionResult(
          width: d.width,
          height: d.height,
          corners: d.corners,
          detected: d.detected || saved != null,
        );
        _corners = List.of(saved ?? d.corners);
      });
    } catch (e) {
      if (mounted) setState(() => _error = '$e');
    }
  }

  void _useAutoCorners() {
    setState(() => _corners = List.of(_detection!.corners));
  }

  void _useFullImage() {
    setState(() {
      _corners = List.of(const [
        Offset(0, 0),
        Offset(1, 0),
        Offset(1, 1),
        Offset(0, 1),
      ]);
    });
  }

  Future<void> _crop() async {
    if (!DocumentScanner.isValidQuad(_corners)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Las esquinas se cruzan. Ajústalas para formar un cuadrilátero.'),
        ),
      );
      return;
    }
    setState(() => _cropping = true);
    try {
      final path = await DocumentScanner.crop(widget.imagePath, _corners);
      if (!mounted) return;
      final edit = await Navigator.of(context).push<EditResult>(
        MaterialPageRoute(
          builder: (_) => EditScreen(
            imagePath: path,
            initialFilter: widget.initialFilter,
            initialTurns: widget.initialTurns,
          ),
        ),
      );
      if (edit != null && mounted) {
        Navigator.of(context).pop(
          ScannedPage(
            sourcePath: widget.imagePath,
            corners: cornersToFlat(_corners),
            filter: edit.filter,
            turns: edit.turns,
            finalPath: edit.path,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('No se pudo recortar: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _cropping = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Recortar')),
      body: _buildBody(),
    );
  }

  Widget _buildBody() {
    if (_error != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text(_error!, textAlign: TextAlign.center),
        ),
      );
    }
    final d = _detection;
    if (d == null) {
      return const Center(child: CircularProgressIndicator());
    }
    return Column(
      children: [
        Expanded(child: _buildEditor(d)),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
          child: Text(
            d.detected
                ? 'Mantén pulsada una esquina para ampliarla.'
                : 'No se detectó el documento. Ajusta las esquinas a mano; '
                    'mantén pulsada una para ampliarla.',
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 14, height: 1.5),
          ),
        ),
        SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Row(
              children: [
                FilledButton(
                  onPressed: _cropping ? null : _crop,
                  child: _cropping
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Text('Recortar'),
                ),
                const Spacer(),
                TextButton(
                  onPressed: _useAutoCorners,
                  child: const Text('Automático'),
                ),
                TextButton(
                  onPressed: _useFullImage,
                  child: const Text('Completa'),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildEditor(DetectionResult d) {
    return LayoutBuilder(
      builder: (context, box) {
        // Zona de la pantalla que ocupa la imagen (equivale a BoxFit.contain).
        final scale = math.min(box.maxWidth / d.width, box.maxHeight / d.height);
        final w = d.width * scale;
        final h = d.height * scale;
        final rect = Rect.fromLTWH(
          (box.maxWidth - w) / 2,
          (box.maxHeight - h) / 2,
          w,
          h,
        );

        Offset toScreen(Offset n) =>
            Offset(rect.left + n.dx * rect.width, rect.top + n.dy * rect.height);
        Offset toNormalized(Offset p) => Offset(
              ((p.dx - rect.left) / rect.width).clamp(0.0, 1.0).toDouble(),
              ((p.dy - rect.top) / rect.height).clamp(0.0, 1.0).toDouble(),
            );

        final points = [for (final c in _corners) toScreen(c)];
        final color = Theme.of(context).colorScheme.primary;

        return Stack(
          children: [
            Positioned.fromRect(
              rect: rect,
              child: Image(image: _image, fit: BoxFit.fill),
            ),
            Positioned.fill(
              child: IgnorePointer(
                child: CustomPaint(painter: _QuadPainter(points, color)),
              ),
            ),
            for (var i = 0; i < 4; i++)
              Positioned(
                left: points[i].dx - _handleSize / 2,
                top: points[i].dy - _handleSize / 2,
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onPanDown: (_) => setState(() => _activeCorner = i),
                  onPanEnd: (_) => setState(() => _activeCorner = null),
                  onPanCancel: () => setState(() => _activeCorner = null),
                  onPanUpdate: (u) {
                    final moved = toNormalized(toScreen(_corners[i]) + u.delta);
                    setState(() => _corners = List.of(_corners)..[i] = moved);
                  },
                  child: _Handle(color: color),
                ),
              ),
            if (_activeCorner != null)
              _buildLoupe(points, rect, box.biggest, color),
          ],
        );
      },
    );
  }

  static const _loupeSize = 124.0;
  static const _loupeZoom = 3.0;

  /// Lupa circular con la imagen original ampliada alrededor de la esquina
  /// que se está moviendo. Se coloca por encima del dedo; si no cabe arriba,
  /// pasa a quedar debajo.
  Widget _buildLoupe(List<Offset> points, Rect imageRect, Size area, Color color) {
    const d = _loupeSize;
    const gap = 64.0; // distancia al punto: el dedo no debe taparla
    final focus = points[_activeCorner!];

    var cy = focus.dy - gap - d / 2;
    if (cy - d / 2 < 4) cy = focus.dy + gap + d / 2;
    cy = cy.clamp(d / 2 + 4, math.max(d / 2 + 4, area.height - d / 2 - 4)).toDouble();
    final cx = focus.dx
        .clamp(d / 2 + 4, math.max(d / 2 + 4, area.width - d / 2 - 4))
        .toDouble();

    return Positioned(
      left: cx - d / 2,
      top: cy - d / 2,
      width: d,
      height: d,
      child: IgnorePointer(
        child: _Loupe(
          image: _image,
          imageRect: imageRect,
          focus: focus,
          points: points,
          zoom: _loupeZoom,
          color: color,
        ),
      ),
    );
  }
}

class _Handle extends StatelessWidget {
  const _Handle({required this.color});

  final Color color;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: _handleSize,
      height: _handleSize,
      child: Center(
        child: Container(
          width: 22,
          height: 22,
          decoration: BoxDecoration(
            color: color,
            shape: BoxShape.circle,
            border: Border.all(color: Colors.black, width: 2),
          ),
        ),
      ),
    );
  }
}

class _QuadPainter extends CustomPainter {
  _QuadPainter(this.points, this.color);

  final List<Offset> points;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final path = Path()..addPolygon(points, true);
    canvas.drawPath(path, Paint()..color = color.withValues(alpha: 0.22));
    canvas.drawPath(
      path,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 5
        ..color = Colors.black,
    );
    canvas.drawPath(
      path,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.5
        ..color = color,
    );
  }

  @override
  bool shouldRepaint(_QuadPainter oldDelegate) => true;
}

/// Ventana circular que muestra la imagen ampliada. La imagen se dibuja a
/// [zoom] veces su tamaño en pantalla, desplazada para que el punto [focus]
/// quede justo en el centro.
class _Loupe extends StatelessWidget {
  const _Loupe({
    required this.image,
    required this.imageRect,
    required this.focus,
    required this.points,
    required this.zoom,
    required this.color,
  });

  final ImageProvider image;

  /// Zona de la pantalla que ocupa la imagen sin ampliar.
  final Rect imageRect;

  /// Punto de la pantalla (esquina que se mueve) que se amplía.
  final Offset focus;

  /// Las cuatro esquinas en coordenadas de pantalla, para dibujar los bordes.
  final List<Offset> points;
  final double zoom;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: Colors.white,
        border: Border.all(color: Colors.black, width: 2),
      ),
      child: LayoutBuilder(
        builder: (context, box) {
          final d = box.maxWidth;
          return Stack(
            clipBehavior: Clip.hardEdge,
            children: [
              Positioned(
                left: d / 2 - (focus.dx - imageRect.left) * zoom,
                top: d / 2 - (focus.dy - imageRect.top) * zoom,
                width: imageRect.width * zoom,
                height: imageRect.height * zoom,
                child: Image(
                  image: image,
                  fit: BoxFit.fill,
                  filterQuality: FilterQuality.medium,
                ),
              ),
              Positioned.fill(
                child: CustomPaint(
                  painter: _LoupePainter(
                    points: points,
                    focus: focus,
                    zoom: zoom,
                    color: color,
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _LoupePainter extends CustomPainter {
  _LoupePainter({
    required this.points,
    required this.focus,
    required this.zoom,
    required this.color,
  });

  final List<Offset> points;
  final Offset focus;
  final double zoom;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    Offset toLoupe(Offset p) => c + (p - focus) * zoom;

    // Bordes del recorte, a la misma ampliación que la imagen.
    final path = Path()..addPolygon([for (final p in points) toLoupe(p)], true);
    canvas.drawPath(
      path,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3
        ..color = Colors.black,
    );
    canvas.drawPath(
      path,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5
        ..color = color,
    );

    // Mira en el centro, con hueco al medio para ver el punto exacto.
    for (final (stroke, paintColor) in [(3.5, Colors.black), (1.5, Colors.white)]) {
      final paint = Paint()
        ..strokeWidth = stroke
        ..strokeCap = StrokeCap.round
        ..color = paintColor;
      canvas.drawLine(c.translate(-14, 0), c.translate(-5, 0), paint);
      canvas.drawLine(c.translate(5, 0), c.translate(14, 0), paint);
      canvas.drawLine(c.translate(0, -14), c.translate(0, -5), paint);
      canvas.drawLine(c.translate(0, 5), c.translate(0, 14), paint);
    }
  }

  @override
  bool shouldRepaint(_LoupePainter old) => true;
}