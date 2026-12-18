import 'package:flutter/material.dart';

/// Full-screen background in the look of the AM app icon: a deep wine base with
/// two hot-pink satin swooshes (one across the top, one rising at the bottom).
/// Used by the splash and the welcome screen.
class BrandBackdrop extends StatelessWidget {
  final Widget? child;
  const BrandBackdrop({super.key, this.child});

  // Colours sampled from the icon.
  static const wineLight = Color(0xFF8A0A2E);
  static const wine = Color(0xFF6A0619);
  static const wineDark = Color(0xFF4A010F);
  static const pink = Color(0xFFF01080);
  static const magenta = Color(0xFFDF0450);

  @override
  Widget build(BuildContext context) => CustomPaint(painter: _SwooshPainter(), child: child ?? const SizedBox.expand());
}

class _SwooshPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size s) {
    final w = s.width, h = s.height;
    final full = Offset.zero & s;

    // Base: wine, darker toward the bottom right.
    canvas.drawRect(
      full,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [BrandBackdrop.wineLight, BrandBackdrop.wine, BrandBackdrop.wineDark],
          stops: [0, 0.45, 1],
        ).createShader(full),
    );

    // Top swoosh: pink satin from the top-left corner, curving down across the screen.
    final top = Path()
      ..moveTo(0, 0)
      ..lineTo(w, 0)
      ..lineTo(w, h * 0.10)
      ..cubicTo(w * 0.70, h * 0.05, w * 0.45, h * 0.24, 0, h * 0.30)
      ..close();
    canvas.drawPath(
      top,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment(0.6, 0.1),
          colors: [BrandBackdrop.pink, BrandBackdrop.magenta, Color(0x00A0002A)],
          stops: [0, 0.45, 1],
        ).createShader(Rect.fromLTWH(0, 0, w, h * 0.32)),
    );
    // Soft shadow under the top swoosh, so it reads as a fold.
    final topEdge = Path()
      ..moveTo(w, h * 0.10)
      ..cubicTo(w * 0.70, h * 0.05, w * 0.45, h * 0.24, 0, h * 0.30);
    canvas.drawPath(
      topEdge,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 26
        ..color = const Color(0x40300008)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 18),
    );
    canvas.drawPath(
      topEdge,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.4
        ..color = const Color(0x40FFC2DD),
    );

    // Bottom swoosh: pink band rising from the bottom left toward the right edge.
    final bottom = Path()
      ..moveTo(0, h)
      ..lineTo(0, h * 0.90)
      ..cubicTo(w * 0.35, h * 0.92, w * 0.70, h * 0.80, w, h * 0.66)
      ..lineTo(w, h)
      ..close();
    canvas.drawPath(
      bottom,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment(-1, 1),
          end: Alignment(1, -0.2),
          colors: [Color(0x00B00030), BrandBackdrop.magenta, BrandBackdrop.pink],
          stops: [0, 0.55, 1],
        ).createShader(Rect.fromLTWH(0, h * 0.62, w, h * 0.38)),
    );
    final bottomEdge = Path()
      ..moveTo(0, h * 0.90)
      ..cubicTo(w * 0.35, h * 0.92, w * 0.70, h * 0.80, w, h * 0.66);
    canvas.drawPath(
      bottomEdge,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.4
        ..color = const Color(0x55FFC2DD),
    );

    // Light vignette.
    canvas.drawRect(
      full,
      Paint()
        ..shader = const RadialGradient(
          radius: 0.9,
          colors: [Color(0x00000000), Color(0x2E000000)],
        ).createShader(full),
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
