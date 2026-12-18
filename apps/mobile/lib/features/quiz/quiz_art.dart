import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../../core/theme.dart';

/// One quiz option with its visual metadata (mirrors web `QuizOption`).
class QuizOption {
  const QuizOption({
    required this.id,
    required this.label,
    required this.hint,
    required this.glow,
    required this.bgPalette,
    this.colors,
    this.icon,
  });

  final String id;
  final String label;
  final String hint;
  final Color glow;
  final int bgPalette;
  final List<String>? colors;
  final String? icon; // coffee | heart | crown | sun
}

// ---------------------------------------------------------------------------
// Type: hand and foot line-art
// ---------------------------------------------------------------------------
class _HandsFeetPainter extends CustomPainter {
  const _HandsFeetPainter(this.mode); // hands | feet | both
  final String mode;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final showHands = mode != 'feet';
    final showFeet = mode != 'hands';

    if (showHands) {
      final cx = showFeet ? w * 0.30 : w * 0.5;
      final cy = showFeet ? h * 0.60 : h * 0.58;
      _drawHand(canvas, Offset(cx, cy), showFeet ? w * 0.42 : w * 0.62, h * 0.9);
    }
    if (showFeet) {
      final cx = showHands ? w * 0.68 : w * 0.5;
      final cy = h * 0.62;
      _drawFoot(canvas, Offset(cx, cy), showHands ? w * 0.46 : w * 0.8, h * 0.86);
    }
    if (mode == 'both') {
      final tp = TextPainter(
        text: TextSpan(
          text: '+',
          style: TextStyle(
            fontFamily: 'Manrope',
            fontSize: h * 0.26,
            fontWeight: FontWeight.w300,
            color: Colors.white.withValues(alpha: 0.85),
            height: 1,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      tp.paint(canvas, Offset(w * 0.5 - tp.width / 2, h * 0.42));
    }
  }

  void _drawHand(Canvas canvas, Offset center, double w, double h) {
    // Palm
    final palmRect = Rect.fromCenter(center: center.translate(0, h * 0.10), width: w * 0.62, height: h * 0.38);
    final palmPaint = Paint()
      ..shader = ui.Gradient.linear(
        palmRect.topCenter,
        palmRect.bottomCenter,
        [Colors.white.withValues(alpha: 0.30), const Color(0xFFB993FF).withValues(alpha: 0.18)],
      );
    canvas.drawOval(palmRect, palmPaint);

    // Three nails fanned out
    final angles = [-0.42, 0.0, 0.42];
    final lengths = [h * 0.44, h * 0.50, h * 0.44];
    for (var i = 0; i < 3; i++) {
      canvas.save();
      final base = center.translate((i - 1) * w * 0.19, -h * 0.02);
      canvas.translate(base.dx, base.dy);
      canvas.rotate(angles[i]);
      final rect = Rect.fromCenter(center: Offset(0, -lengths[i] * 0.42), width: w * 0.15, height: lengths[i]);
      final rrect = RRect.fromRectAndCorners(
        rect,
        topLeft: Radius.circular(w * 0.075),
        topRight: Radius.circular(w * 0.075),
        bottomLeft: Radius.circular(w * 0.035),
        bottomRight: Radius.circular(w * 0.035),
      );
      final paint = Paint()
        ..shader = ui.Gradient.linear(
          rect.topCenter,
          rect.bottomCenter,
          const [Color(0xFFFFF0F7), Color(0xFFFF9CC7), Color(0xFFB993FF)],
          const [0.0, 0.45, 1.0],
        );
      canvas.drawRRect(rrect, paint);
      canvas.drawRRect(
        rrect,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.2
          ..color = Colors.white.withValues(alpha: 0.65),
      );
      // Highlight
      final hl = RRect.fromRectAndRadius(
        Rect.fromLTWH(rect.left + rect.width * 0.24, rect.top + rect.height * 0.16, rect.width * 0.2, rect.height * 0.55),
        Radius.circular(rect.width),
      );
      canvas.drawRRect(hl, Paint()..color = Colors.white.withValues(alpha: 0.55));
      canvas.restore();
    }
  }

  void _drawFoot(Canvas canvas, Offset center, double w, double h) {
    // Five toes arranged on a soft arc, big toe first.
    final sizes = [0.34, 0.27, 0.24, 0.21, 0.18];
    final xs = [-0.34, -0.10, 0.10, 0.27, 0.41];
    final ys = [0.08, -0.06, -0.02, 0.06, 0.18];
    for (var i = 0; i < 5; i++) {
      final c = center.translate(xs[i] * w, ys[i] * h * 0.7);
      final rw = sizes[i] * w;
      final rh = sizes[i] * h * 1.18;
      final rect = Rect.fromCenter(center: c, width: rw, height: rh);
      final paint = Paint()
        ..shader = ui.Gradient.linear(
          rect.topCenter,
          rect.bottomCenter,
          const [Color(0xFFFFF0F7), Color(0xFFFFA9CE), Color(0xFFB993FF)],
          const [0.0, 0.5, 1.0],
        );
      canvas.drawOval(rect, paint);
      canvas.drawOval(
        rect,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.2
          ..color = Colors.white.withValues(alpha: 0.6),
      );
      final hl = Rect.fromCenter(
        center: c.translate(-rw * 0.18, -rh * 0.16),
        width: rw * 0.22,
        height: rh * 0.42,
      );
      canvas.drawOval(hl, Paint()..color = Colors.white.withValues(alpha: 0.5));
    }
    // Foot arch shadow
    final arch = Rect.fromCenter(center: center.translate(0, h * 0.26), width: w * 0.72, height: h * 0.2);
    canvas.drawOval(
      arch,
      Paint()..color = const Color(0xFFB993FF).withValues(alpha: 0.16),
    );
  }

  @override
  bool shouldRepaint(covariant _HandsFeetPainter oldDelegate) => oldDelegate.mode != mode;
}

// ---------------------------------------------------------------------------
// Shape: nail silhouettes (same paths as the web SVG, viewBox 80×112)
// ---------------------------------------------------------------------------
Path nailShapePath(String shape, double w, double h) {
  final sx = w / 80;
  final sy = h / 112;
  double x(num v) => v * sx;
  double y(num v) => v * sy;
  final p = Path();
  switch (shape) {
    case 'almond':
      p.moveTo(x(40), y(6));
      p.cubicTo(x(55), y(24), x(66), y(52), x(63), y(76));
      p.cubicTo(x(61), y(94), x(51), y(104), x(40), y(104));
      p.cubicTo(x(29), y(104), x(19), y(94), x(17), y(76));
      p.cubicTo(x(14), y(52), x(25), y(24), x(40), y(6));
      p.close();
    case 'coffin':
      p.moveTo(x(26), y(6));
      p.lineTo(x(54), y(6));
      p.cubicTo(x(59), y(34), x(65), y(64), x(62), y(84));
      p.cubicTo(x(60), y(98), x(52), y(104), x(40), y(104));
      p.cubicTo(x(28), y(104), x(20), y(98), x(18), y(84));
      p.cubicTo(x(15), y(64), x(21), y(34), x(26), y(6));
      p.close();
    case 'square':
      p.moveTo(x(24), y(8));
      p.lineTo(x(56), y(8));
      p.quadraticBezierTo(x(62), y(8), x(62), y(16));
      p.cubicTo(x(64), y(44), x(64), y(78), x(60), y(96));
      p.lineTo(x(56), y(104));
      p.lineTo(x(24), y(104));
      p.lineTo(x(20), y(96));
      p.cubicTo(x(16), y(78), x(16), y(44), x(18), y(16));
      p.quadraticBezierTo(x(18), y(8), x(24), y(8));
      p.close();
    case 'oval':
    default:
      p.moveTo(x(40), y(6));
      p.cubicTo(x(58), y(6), x(66), y(34), x(66), y(64));
      p.cubicTo(x(66), y(90), x(56), y(104), x(40), y(104));
      p.cubicTo(x(24), y(104), x(14), y(90), x(14), y(64));
      p.cubicTo(x(14), y(34), x(22), y(6), x(40), y(6));
      p.close();
  }
  return p;
}

void _paintNailShape(Canvas canvas, String shape, Rect rect) {
  final p = nailShapePath(shape, rect.width, rect.height);
  canvas.save();
  canvas.translate(rect.left, rect.top);
  final fill = Paint()
    ..shader = ui.Gradient.linear(
      Offset(0, 0),
      Offset(rect.width, rect.height),
      const [Color(0xFFFFF0F7), Color(0xFFFF9CC7), Color(0xFFB993FF), Color(0xFFFFE6B8)],
      const [0.0, 0.42, 0.78, 1.0],
    );
  canvas.drawPath(p, fill);
  canvas.drawPath(
    p,
    Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2
      ..color = Colors.white.withValues(alpha: 0.75),
  );
  // Gloss highlight
  final hl = Path()
    ..moveTo(rect.width * (30 / 80), rect.height * (30 / 112))
    ..cubicTo(
      rect.width * (26 / 80),
      rect.height * (48 / 112),
      rect.width * (25 / 80),
      rect.height * (68 / 112),
      rect.width * (30 / 80),
      rect.height * (86 / 112),
    );
  canvas.drawPath(
    hl,
    Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = rect.width * (5 / 80)
      ..strokeCap = StrokeCap.round
      ..color = Colors.white.withValues(alpha: 0.7),
  );
  canvas.restore();
}

class _ShapePainter extends CustomPainter {
  const _ShapePainter(this.shape);
  final String shape;

  @override
  void paint(Canvas canvas, Size size) {
    const aspect = 80 / 112;
    var h = size.height;
    var w = h * aspect;
    if (w > size.width) {
      w = size.width;
      h = w / aspect;
    }
    final rect = Rect.fromCenter(center: Offset(size.width / 2, size.height / 2), width: w, height: h);
    _paintNailShape(canvas, shape, rect);
  }

  @override
  bool shouldRepaint(covariant _ShapePainter oldDelegate) => oldDelegate.shape != shape;
}

// ---------------------------------------------------------------------------
// Length: one nail growing from a base line
// ---------------------------------------------------------------------------
class _LengthPainter extends CustomPainter {
  const _LengthPainter(this.id);
  final String id;

  @override
  void paint(Canvas canvas, Size size) {
    final factor = id == 'short' ? 0.42 : (id == 'medium' ? 0.68 : 0.94);
    final maxH = size.height * 0.86;
    final nailH = maxH * factor;
    final nailW = math.max(18.0, size.width * 0.28);
    final cx = size.width / 2;
    final bottom = size.height * 0.92;
    final rect = Rect.fromLTWH(cx - nailW / 2, bottom - nailH, nailW, nailH);
    final rrect = RRect.fromRectAndCorners(
      rect,
      topLeft: Radius.circular(nailW * 0.5),
      topRight: Radius.circular(nailW * 0.5),
      bottomLeft: Radius.circular(nailW * 0.18),
      bottomRight: Radius.circular(nailW * 0.18),
    );
    final paint = Paint()
      ..shader = ui.Gradient.linear(
        rect.topCenter,
        rect.bottomCenter,
        const [Color(0xFFFFF0F7), Color(0xFFFF9CC7), Color(0xFFB993FF)],
        const [0.0, 0.45, 1.0],
      );
    canvas.drawRRect(rrect, paint);
    canvas.drawRRect(
      rrect,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.4
        ..color = Colors.white.withValues(alpha: 0.7),
    );
    final hl = RRect.fromRectAndRadius(
      Rect.fromLTWH(rect.left + nailW * 0.26, rect.top + nailH * 0.12, nailW * 0.18, nailH * 0.5),
      Radius.circular(nailW),
    );
    canvas.drawRRect(hl, Paint()..color = Colors.white.withValues(alpha: 0.55));

    // Base line
    final basePaint = Paint()
      ..color = Colors.white.withValues(alpha: 0.38)
      ..strokeWidth = 2.2
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(Offset(cx - size.width * 0.26, bottom + 3), Offset(cx + size.width * 0.26, bottom + 3), basePaint);
  }

  @override
  bool shouldRepaint(covariant _LengthPainter oldDelegate) => oldDelegate.id != id;
}

// ---------------------------------------------------------------------------
// Finish swatches
// ---------------------------------------------------------------------------
class _FinishPainter extends CustomPainter {
  const _FinishPainter(this.id);
  final String id;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = math.min(size.width, size.height) * 0.44;
    final rect = Rect.fromCircle(center: center, radius: radius);

    late List<Color> colors;
    late List<double> stops;
    switch (id) {
      case 'chrome':
        colors = const [Color(0xFFF6F1FF), Color(0xFFC2AEFF), Color(0xFF7B6CF6), Color(0xFFFFD3EE), Color(0xFFFFFFFF)];
        stops = const [0.0, 0.28, 0.52, 0.78, 1.0];
      case 'glitter':
        colors = const [Color(0xFFFFF3C9), Color(0xFFFFC36B), Color(0xFFFF8E6E), Color(0xFFE4577F)];
        stops = const [0.0, 0.4, 0.75, 1.0];
      case 'french':
        colors = const [Color(0xFFFFEDE4), Color(0xFFF8D2C2), Color(0xFFF0BEA9)];
        stops = const [0.0, 0.6, 1.0];
      case 'gloss':
      default:
        colors = const [Color(0xFFFFF2F7), Color(0xFFFFA8CF), Color(0xFFFF6FAE), Color(0xFFC2438A)];
        stops = const [0.0, 0.38, 0.72, 1.0];
    }

    canvas.drawCircle(
      center,
      radius,
      Paint()..shader = ui.Gradient.linear(Offset(rect.left, rect.top), Offset(rect.right, rect.bottom), colors, stops),
    );
    canvas.drawCircle(
      center,
      radius,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.4
        ..color = Colors.white.withValues(alpha: 0.55),
    );

    if (id == 'gloss') {
      canvas.save();
      canvas.clipPath(Path()..addOval(rect));
      final highlight = Rect.fromCenter(center: center.translate(-radius * 0.28, -radius * 0.36), width: radius * 0.9, height: radius * 0.42);
      canvas.save();
      canvas.translate(highlight.center.dx, highlight.center.dy);
      canvas.rotate(-0.5);
      canvas.drawOval(Rect.fromCenter(center: Offset.zero, width: highlight.width, height: highlight.height), Paint()..color = Colors.white.withValues(alpha: 0.72));
      canvas.restore();
      canvas.restore();
    } else if (id == 'chrome') {
      canvas.save();
      canvas.clipPath(Path()..addOval(rect));
      final band = Path()
        ..moveTo(center.dx - radius * 0.9, center.dy + radius * 0.2)
        ..quadraticBezierTo(center.dx, center.dy + radius * 0.55, center.dx + radius * 0.95, center.dy - radius * 0.35);
      canvas.drawPath(
        band,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = radius * 0.2
          ..strokeCap = StrokeCap.round
          ..color = Colors.white.withValues(alpha: 0.6),
      );
      canvas.restore();
    } else if (id == 'glitter') {
      final rnd = math.Random(7);
      for (var i = 0; i < 26; i++) {
        final a = rnd.nextDouble() * math.pi * 2;
        final d = rnd.nextDouble() * radius * 0.82;
        final c = center + Offset(math.cos(a) * d, math.sin(a) * d);
        final dotR = 0.7 + rnd.nextDouble() * 1.7;
        final palette = const [Colors.white, Color(0xFFFFF3B0), Color(0xFFFFD1E8), Color(0xFFFFE9A8)];
        canvas.drawCircle(c, dotR, Paint()..color = palette[i % palette.length].withValues(alpha: 0.9));
      }
      _sparkle(canvas, center.translate(-radius * 0.3, -radius * 0.28), radius * 0.26, Colors.white);
      _sparkle(canvas, center.translate(radius * 0.34, radius * 0.1), radius * 0.18, const Color(0xFFFFF6C7));
    } else if (id == 'french') {
      canvas.save();
      canvas.clipPath(Path()..addOval(rect));
      final tip = Path()
        ..moveTo(rect.left - 4, rect.top + radius * 1.02)
        ..quadraticBezierTo(center.dx, rect.top + radius * 0.72, rect.right + 4, rect.top + radius * 1.02)
        ..lineTo(rect.right + 4, rect.bottom + 4)
        ..lineTo(rect.left - 4, rect.bottom + 4)
        ..close();
      canvas.drawPath(tip, Paint()..color = const Color(0xFFFFFFFF).withValues(alpha: 0.96));
      canvas.drawLine(
        Offset(rect.left + radius * 0.14, rect.top + radius * 0.98),
        Offset(rect.right - radius * 0.14, rect.top + radius * 0.98),
        Paint()
          ..strokeWidth = 1.4
          ..color = AppColors.gold.withValues(alpha: 0.8),
      );
      canvas.restore();
    }
  }

  void _sparkle(Canvas canvas, Offset c, double s, Color color) {
    final path = Path();
    for (var i = 0; i < 8; i++) {
      final a = i * math.pi / 4;
      final r = i.isEven ? s : s * 0.28;
      final p = c + Offset(math.cos(a) * r, math.sin(a) * r);
      if (i == 0) {
        path.moveTo(p.dx, p.dy);
      } else {
        path.lineTo(p.dx, p.dy);
      }
    }
    path.close();
    canvas.drawPath(path, Paint()..color = color.withValues(alpha: 0.95));
  }

  @override
  bool shouldRepaint(covariant _FinishPainter oldDelegate) => oldDelegate.id != id;
}

// ---------------------------------------------------------------------------
// Occasion icons
// ---------------------------------------------------------------------------
IconData _occasionIcon(String? key) {
  switch (key) {
    case 'coffee':
      return Icons.local_cafe_outlined;
    case 'heart':
      return Icons.favorite_border_rounded;
    case 'crown':
      return Icons.workspace_premium_outlined;
    case 'sun':
    default:
      return Icons.wb_sunny_outlined;
  }
}

List<Color> _occasionGradient(String id) {
  switch (id) {
    case 'daily':
      return const [Color(0xFFFF8FB0), Color(0xFFFFC48A), Color(0xFFFFE3A0)];
    case 'date':
      return const [Color(0xFFFF3EA5), Color(0xFFFF6F91), Color(0xFF9A6BFF)];
    case 'bride':
      return const [Color(0xFFB78CFF), Color(0xFFD9B8FF), Color(0xFFFFFFFF)];
    case 'vacation':
    default:
      return const [Color(0xFF37E0FF), Color(0xFF39D9B2), Color(0xFFFFD36E)];
  }
}

// ---------------------------------------------------------------------------
// Detail stars
// ---------------------------------------------------------------------------
const Map<String, List<List<double>>> _starsByLevel = {
  // [xPercent, yPercent, size, colorValue]
  'minimal': [
    [50, 20, 17, 0xFFFFE08A],
  ],
  'delicate': [
    [28, 26, 14, 0xFFFFE08A],
    [52, 46, 16, 0xFFFFB0D4],
    [34, 68, 13, 0xFFB9A2FF],
  ],
  'maximal': [
    [22, 18, 15, 0xFFFFE08A],
    [64, 22, 16, 0xFFFF8FC4],
    [46, 46, 18, 0xFF8FE9FF],
    [24, 70, 15, 0xFFFFB0D4],
    [62, 72, 14, 0xFFFFE08A],
  ],
};

// ---------------------------------------------------------------------------
// Public option artwork widget
// ---------------------------------------------------------------------------
class OptionArt extends StatelessWidget {
  const OptionArt({super.key, required this.step, required this.option, this.height = 82});

  final String step;
  final QuizOption option;
  final double height;

  @override
  Widget build(BuildContext context) {
    switch (step) {
      case 'type':
        return SizedBox(
          height: height,
          width: height * 1.25,
          child: CustomPaint(painter: _HandsFeetPainter(option.id)),
        );
      case 'occasion':
        return SizedBox(
          height: height,
          child: Center(
            child: Container(
              width: height * 0.84,
              height: height * 0.84,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: _occasionGradient(option.id),
                ),
                boxShadow: [
                  BoxShadow(color: option.glow.withValues(alpha: 0.5), blurRadius: 22, spreadRadius: -4),
                ],
                border: Border.all(color: Colors.white.withValues(alpha: 0.35)),
              ),
              alignment: Alignment.center,
              child: Icon(_occasionIcon(option.icon), size: height * 0.38, color: Colors.white.withValues(alpha: 0.96)),
            ),
          ),
        );
      case 'length':
        return SizedBox(
          height: height,
          width: height * 1.2,
          child: CustomPaint(painter: _LengthPainter(option.id)),
        );
      case 'shape':
        return SizedBox(
          height: height,
          width: height * 0.9,
          child: CustomPaint(painter: _ShapePainter(option.id)),
        );
      case 'palette':
        final colors = (option.colors ?? const ['#C9B8FF', '#FF9CCB', '#FFF3FA', '#8B5CF6']).map(hexColor).toList();
        return SizedBox(
          height: height,
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: SizedBox(
                  height: 16,
                  width: 76,
                  child: Row(
                    children: [for (final c in colors) Expanded(child: Container(color: c))],
                  ),
                ),
              ),
              const SizedBox(height: 9),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  for (final c in colors)
                    Container(
                      width: 13,
                      height: 13,
                      margin: const EdgeInsets.symmetric(horizontal: 3.5),
                      decoration: BoxDecoration(
                        color: c,
                        shape: BoxShape.circle,
                        border: Border.all(color: Colors.white.withValues(alpha: 0.55), width: 1),
                      ),
                    ),
                ],
              ),
            ],
          ),
        );
      case 'finish':
        return SizedBox(
          height: height,
          width: height,
          child: CustomPaint(painter: _FinishPainter(option.id)),
        );
      case 'detail':
      default:
        final stars = _starsByLevel[option.id] ?? _starsByLevel['minimal']!;
        return SizedBox(
          height: height,
          width: height * 0.9,
          child: LayoutBuilder(
            builder: (context, constraints) {
              final w = constraints.maxWidth;
              final h = constraints.maxHeight;
              final nailW = w * 0.5;
              final nailH = h * 0.78;
              return Stack(
                children: [
                  Positioned(
                    left: (w - nailW) / 2,
                    bottom: h * 0.06,
                    child: Container(
                      width: nailW,
                      height: nailH,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.only(
                          topLeft: Radius.circular(nailW * 0.5),
                          topRight: Radius.circular(nailW * 0.5),
                          bottomLeft: Radius.circular(nailW * 0.2),
                          bottomRight: Radius.circular(nailW * 0.2),
                        ),
                        gradient: const LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [Color(0xFFFFF0F7), Color(0xFFFF9CC7), Color(0xFFB993FF)],
                        ),
                        border: Border.all(color: Colors.white.withValues(alpha: 0.65), width: 1.4),
                      ),
                    ),
                  ),
                  for (final star in stars)
                    Positioned(
                      left: w * star[0] / 100 - star[2] / 2,
                      top: h * star[1] / 100 - star[2] / 2,
                      child: Icon(Icons.auto_awesome, size: star[2], color: Color(star[3].toInt())),
                    ),
                ],
              );
            },
          ),
        );
    }
  }
}
