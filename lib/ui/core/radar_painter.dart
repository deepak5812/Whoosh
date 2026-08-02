import 'dart:math';
import 'package:flutter/material.dart';
import 'theme.dart';

class RadarPainter extends CustomPainter {
  final double animationValue; // 0.0 to 1.0
  final Color primaryColor;

  RadarPainter({
    required this.animationValue,
    this.primaryColor = AppColors.primary,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final maxRadius = min(size.width, size.height) / 2;

    // Background concentric circles
    final ringPaint = Paint()
      ..color = primaryColor.withValues(alpha: 0.12)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2;

    for (int i = 1; i <= 4; i++) {
      canvas.drawCircle(center, maxRadius * (i / 4), ringPaint);
    }

    // Crosshairs
    final linePaint = Paint()
      ..color = primaryColor.withValues(alpha: 0.08)
      ..strokeWidth = 1.0;

    canvas.drawLine(Offset(center.dx, center.dy - maxRadius), Offset(center.dx, center.dy + maxRadius), linePaint);
    canvas.drawLine(Offset(center.dy - maxRadius, center.dy), Offset(center.dy + maxRadius, center.dy), linePaint);

    // Expanding Pulse Ripples
    for (int i = 0; i < 3; i++) {
      final pulseProgress = (animationValue + (i * 0.33)) % 1.0;
      final radius = maxRadius * pulseProgress;
      final opacity = (1.0 - pulseProgress).clamp(0.0, 1.0) * 0.45;

      final pulsePaint = Paint()
        ..color = primaryColor.withValues(alpha: opacity)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.5;

      canvas.drawCircle(center, radius, pulsePaint);
    }

    // Rotating Radar Sweep
    final sweepAngle = animationValue * 2 * pi;
    final sweepRect = Rect.fromCircle(center: center, radius: maxRadius);

    final sweepGradient = SweepGradient(
      center: Alignment.center,
      startAngle: sweepAngle - (pi / 3),
      endAngle: sweepAngle,
      colors: [
        primaryColor.withValues(alpha: 0.0),
        primaryColor.withValues(alpha: 0.25),
      ],
      tileMode: TileMode.clamp,
    );

    final sweepPaint = Paint()
      ..shader = sweepGradient.createShader(sweepRect)
      ..style = PaintingStyle.fill;

    canvas.drawArc(sweepRect, sweepAngle - (pi / 3), pi / 3, true, sweepPaint);
  }

  @override
  bool shouldRepaint(covariant RadarPainter oldDelegate) {
    return oldDelegate.animationValue != animationValue ||
        oldDelegate.primaryColor != primaryColor;
  }
}
