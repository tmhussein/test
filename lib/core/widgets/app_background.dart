// lib/core/widgets/app_background.dart
import 'package:flutter/material.dart';

import 'package:taam_warehouse/core/theme/app_palettes.dart';

class AppBackground extends StatelessWidget {
  const AppBackground({
    super.key,
    required this.palette,
    required this.child,
  });

  final AppPalette palette;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    // ✅ الثيم الافتراضي (الكلاسيك): بدون تدرج أو Glow
    if (!palette.fancyBackground) {
      return child;
    }

    return Stack(
      children: [
        Positioned.fill(
          child: IgnorePointer(
            child: Container(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: palette.background,
                ),
              ),
            ),
          ),
        ),
        Positioned.fill(
          child: IgnorePointer(
            child: CustomPaint(
              painter: _GlowPainter(palette),
            ),
          ),
        ),
        Positioned.fill(child: child),
      ],
    );
  }
}

class _GlowPainter extends CustomPainter {
  _GlowPainter(this.palette);
  final AppPalette palette;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..style = PaintingStyle.fill;

    paint.color = palette.glow2.withValues(alpha: 0.22);
    canvas.drawCircle(
      Offset(size.width * 0.15, size.height * 0.18),
      size.shortestSide * 0.28,
      paint,
    );

    paint.color = palette.glow1.withValues(alpha: 0.20);
    canvas.drawCircle(
      Offset(size.width * 0.82, size.height * 0.82),
      size.shortestSide * 0.34,
      paint,
    );

    paint.color = palette.seed.withValues(alpha: 0.10);
    canvas.drawCircle(
      Offset(size.width * 0.55, size.height * 0.35),
      size.shortestSide * 0.22,
      paint,
    );
  }

  @override
  bool shouldRepaint(covariant _GlowPainter oldDelegate) {
    return oldDelegate.palette.id != palette.id;
  }
}
