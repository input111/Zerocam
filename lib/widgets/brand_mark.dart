import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

class BrandMark extends StatelessWidget {
  const BrandMark({super.key, this.size = 26});

  final double size;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(painter: _BrandMarkPainter()),
    );
  }
}

class _BrandMarkPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final side = size.shortestSide;
    final radius = side * 0.30;
    final stroke = Paint()
      ..color = AppColors.text
      ..style = PaintingStyle.stroke
      ..strokeWidth = side * 0.035
      ..strokeCap = StrokeCap.round;

    canvas.drawCircle(center, radius, stroke);

    final tickStart = side * 0.275;
    final tickEnd = side * 0.425;
    final directions = <Offset>[
      const Offset(0, -1),
      const Offset(0, 1),
      const Offset(-1, 0),
      const Offset(1, 0),
    ];
    for (final direction in directions) {
      canvas.drawLine(
        center + direction * tickStart,
        center + direction * tickEnd,
        stroke,
      );
    }

    canvas.drawCircle(
      center,
      side * 0.075,
      Paint()..color = AppColors.accent,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
