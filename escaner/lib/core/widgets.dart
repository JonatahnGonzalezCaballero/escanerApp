import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'theme.dart';

/// Logo de TuEscaner (assets/images/logo.png).
class AppLogo extends StatelessWidget {
  const AppLogo({super.key, required this.size});

  final double size;

  @override
  Widget build(BuildContext context) {
    return Image.asset(
      'assets/images/logo.png',
      width: size,
      height: size,
      fit: BoxFit.contain,
      filterQuality: FilterQuality.medium,
    );
  }
}

/// Puntos de confeti en los cuatro pasteles, repartidos de forma asimétrica
/// sobre el espacio que ocupe. Ponlo dentro de un Stack, debajo del contenido.
class ConfettiDots extends StatelessWidget {
  const ConfettiDots({super.key});

  @override
  Widget build(BuildContext context) {
    return const IgnorePointer(
      child: CustomPaint(painter: _ConfettiPainter(), size: Size.infinite),
    );
  }
}

class _ConfettiPainter extends CustomPainter {
  const _ConfettiPainter();

  // (x, y) como fracción del espacio, diámetro en px y color.
  static const _dots = <(double, double, double, Color)>[
    (0.10, 0.10, 10, AppColors.bubblegum),
    (0.26, 0.04, 7, AppColors.sky),
    (0.88, 0.08, 12, AppColors.peach),
    (0.78, 0.26, 7, AppColors.mint),
    (0.06, 0.52, 8, AppColors.sky),
    (0.94, 0.62, 10, AppColors.bubblegum),
    (0.14, 0.86, 7, AppColors.peach),
    (0.84, 0.90, 8, AppColors.sky),
  ];

  @override
  void paint(Canvas canvas, Size size) {
    for (final (fx, fy, d, color) in _dots) {
      canvas.drawCircle(
        Offset(size.width * fx, size.height * fy),
        d / 2,
        Paint()..color = color,
      );
    }
  }

  @override
  bool shouldRepaint(_ConfettiPainter oldDelegate) => false;
}

/// Texto con el resaltado menta irregular detrás, como el de los titulares del
/// diseño. Se usa en una o dos palabras por titular, no más.
class SwashText extends StatelessWidget {
  const SwashText(this.text, {super.key, required this.style});

  final String text;
  final TextStyle style;

  @override
  Widget build(BuildContext context) {
    final size = style.fontSize ?? 24;
    return Stack(
      clipBehavior: Clip.none,
      children: [
        Positioned(
          left: -8,
          right: -8,
          top: size * 0.40,
          bottom: size * 0.04,
          child: const CustomPaint(painter: _SwashPainter()),
        ),
        Text(text, style: style),
      ],
    );
  }
}

class _SwashPainter extends CustomPainter {
  const _SwashPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;

    // Óvalo irregular, a propósito no del todo simétrico.
    final path = Path()
      ..moveTo(w * 0.03, h * 0.56)
      ..cubicTo(w * 0.02, h * 0.10, w * 0.30, h * 0.00, w * 0.55, h * 0.07)
      ..cubicTo(w * 0.80, h * 0.00, w * 0.99, h * 0.18, w * 0.97, h * 0.52)
      ..cubicTo(w * 1.00, h * 0.90, w * 0.75, h * 1.00, w * 0.48, h * 0.94)
      ..cubicTo(w * 0.22, h * 1.00, w * 0.01, h * 0.88, w * 0.03, h * 0.56)
      ..close();

    canvas.save();
    canvas.translate(w / 2, h / 2);
    canvas.rotate(-2 * math.pi / 180);
    canvas.translate(-w / 2, -h / 2);
    canvas.drawPath(path, Paint()..color = AppColors.mint);
    canvas.restore();
  }

  @override
  bool shouldRepaint(_SwashPainter oldDelegate) => false;
}