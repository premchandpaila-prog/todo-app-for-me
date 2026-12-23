import 'dart:math' as math;
import 'package:material_ui/material_ui.dart';
import '../theme/vesper_theme.dart';

/// Compact circular progress indicator used in Today's header.
class DailyProgressRing extends StatelessWidget {
  const DailyProgressRing({
    super.key,
    required this.progress,
    required this.label,
    this.size = 46,
    this.strokeWidth = 2.6,
  });

  final double progress;
  final String label;
  final double size;
  final double strokeWidth;

  @override
  Widget build(BuildContext context) {
    final clamped = progress.clamp(0.0, 1.0);
    return SizedBox(
      width: size,
      height: size,
      child: TweenAnimationBuilder<double>(
        tween: Tween(begin: 0, end: clamped),
        duration: const Duration(milliseconds: 550),
        curve: Curves.easeOutCubic,
        builder: (context, value, _) {
          return CustomPaint(
            painter: _ThinRingPainter(
              progress: value,
              strokeWidth: strokeWidth,
              trackColor: VesperColors.hairlineStrong,
              activeColor: VesperColors.amber,
            ),
            child: Center(
              child: Text(
                label,
                style: VesperText.mono(
                  size: 11,
                  weight: FontWeight.w500,
                  color: value >= 1.0
                      ? VesperColors.amberLight
                      : VesperColors.textPrimary,
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

class _ThinRingPainter extends CustomPainter {
  _ThinRingPainter({
    required this.progress,
    required this.strokeWidth,
    required this.trackColor,
    required this.activeColor,
  });

  final double progress;
  final double strokeWidth;
  final Color trackColor;
  final Color activeColor;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = (math.min(size.width, size.height) - strokeWidth) / 2;

    final trackPaint = Paint()
      ..color = trackColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth;
    canvas.drawCircle(center, radius, trackPaint);

    if (progress > 0.001) {
      final activePaint = Paint()
        ..color = activeColor
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeWidth = strokeWidth;
      canvas.drawArc(
        Rect.fromCircle(center: center, radius: radius),
        -math.pi / 2,
        2 * math.pi * progress,
        false,
        activePaint,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _ThinRingPainter oldDelegate) =>
      oldDelegate.progress != progress ||
      oldDelegate.activeColor != activeColor ||
      oldDelegate.trackColor != trackColor;
}

/// Precision luxury watch-face dial painter for Focus timer.
class ChronographDial extends StatelessWidget {
  const ChronographDial({
    super.key,
    required this.progress,
    required this.timeText,
    required this.modeLabel,
    required this.isRunning,
    this.accentColor = VesperColors.amber,
    this.size = 274,
  });

  final double progress;
  final String timeText;
  final String modeLabel;
  final bool isRunning;
  final Color accentColor;
  final double size;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(
        painter: _ChronographPainter(
          progress: progress.clamp(0.0, 1.0),
          accentColor: accentColor,
          isRunning: isRunning,
        ),
        child: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                modeLabel.toUpperCase(),
                style: VesperText.label(
                  size: 10.5,
                  letterSpacing: 2.0,
                  color: isRunning ? accentColor : VesperColors.textTertiary,
                ),
              ),
              const SizedBox(height: 10),
              Text(
                timeText,
                style: VesperText.mono(
                  size: 54,
                  weight: FontWeight.w400,
                  letterSpacing: -2.0,
                  color: VesperColors.textPrimary,
                ),
              ),
              const SizedBox(height: 10),
              AnimatedContainer(
                duration: const Duration(milliseconds: 250),
                width: 6,
                height: 6,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: isRunning ? accentColor : VesperColors.hairlineStrong,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ChronographPainter extends CustomPainter {
  _ChronographPainter({
    required this.progress,
    required this.accentColor,
    required this.isRunning,
  });

  final double progress;
  final Color accentColor;
  final bool isRunning;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final outerRadius = math.min(size.width, size.height) / 2;

    // Subtle radial matte face
    final facePaint = Paint()
      ..shader = RadialGradient(
        colors: [
          VesperColors.surfaceElevated.withValues(alpha: 0.9),
          VesperColors.oled,
        ],
      ).createShader(Rect.fromCircle(center: center, radius: outerRadius));
    canvas.drawCircle(center, outerRadius - 12, facePaint);

    // 60 fine chronograph tick marks
    const tickCount = 60;
    final tickOuter = outerRadius - 2;
    for (var i = 0; i < tickCount; i++) {
      final isMajor = i % 5 == 0;
      final angle = -math.pi / 2 + (2 * math.pi * i / tickCount);
      final tickInner = tickOuter - (isMajor ? 9 : 4.5);
      final tickProgress = i / tickCount;
      final passed = tickProgress <= progress && progress > 0.001;

      final paint = Paint()
        ..color = passed
            ? accentColor.withValues(alpha: isMajor ? 0.95 : 0.55)
            : VesperColors.hairlineStrong.withValues(alpha: isMajor ? 0.9 : 0.45)
        ..strokeWidth = isMajor ? 1.6 : 1.0
        ..strokeCap = StrokeCap.round;

      final p1 = Offset(
        center.dx + tickInner * math.cos(angle),
        center.dy + tickInner * math.sin(angle),
      );
      final p2 = Offset(
        center.dx + tickOuter * math.cos(angle),
        center.dy + tickOuter * math.sin(angle),
      );
      canvas.drawLine(p1, p2, paint);
    }

    // Inner track arc
    final arcRadius = outerRadius - 22;
    final trackPaint = Paint()
      ..color = VesperColors.hairline
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3.2;
    canvas.drawCircle(center, arcRadius, trackPaint);

    // Active progress arc
    if (progress > 0.001) {
      final sweep = 2 * math.pi * progress;
      final activePaint = Paint()
        ..color = accentColor
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeWidth = 3.4;
      canvas.drawArc(
        Rect.fromCircle(center: center, radius: arcRadius),
        -math.pi / 2,
        sweep,
        false,
        activePaint,
      );

      // Subtle indicator bead at the arc tip
      final tipAngle = -math.pi / 2 + sweep;
      final tip = Offset(
        center.dx + arcRadius * math.cos(tipAngle),
        center.dy + arcRadius * math.sin(tipAngle),
      );
      canvas.drawCircle(
        tip,
        5.0,
        Paint()..color = isRunning ? VesperColors.amberLight : accentColor,
      );
      canvas.drawCircle(
        tip,
        2.0,
        Paint()..color = VesperColors.oled,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _ChronographPainter oldDelegate) =>
      oldDelegate.progress != progress ||
      oldDelegate.accentColor != accentColor ||
      oldDelegate.isRunning != isRunning;
}
