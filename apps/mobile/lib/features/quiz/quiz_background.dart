import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

/// Palette sets (magenta/violet/cyan, warm rose, berry/ice, lagoon, aurora, ember).
const List<List<int>> kQuizPalettes = [
  [0xFFFF3EA5, 0xFF9A6BFF, 0xFF3FE0FF, 0xFFFFB86B],
  [0xFFFF5FA2, 0xFFFF9E7A, 0xFFFFD36E, 0xFFB07BFF],
  [0xFFFF3EA5, 0xFFD12A8F, 0xFF5AA7FF, 0xFF9A6BFF],
  [0xFF37E0FF, 0xFF39D9B2, 0xFFFFD36E, 0xFFFF8F6B],
  [0xFFB78CFF, 0xFFFF7FBF, 0xFF6EE7FF, 0xFFFFE08A],
  [0xFFFFD36E, 0xFFFF7A59, 0xFFFF3EA5, 0xFF9A6BFF],
];

List<double> _rgb(int argb) => [
      ((argb >> 16) & 0xFF).toDouble(),
      ((argb >> 8) & 0xFF).toDouble(),
      (argb & 0xFF).toDouble(),
    ];

class _Ripple {
  _Ripple({required this.position, required this.start, required this.rgb});
  final Offset position;
  final double start; // seconds on the background clock
  final List<double> rgb;
}

class _Blob {
  const _Blob(this.x, this.y, this.r, this.w, this.colorIndex);
  final double x;
  final double y;
  final double r;
  final double w;
  final int colorIndex;
}

/// Mutable animation model shared with the painter. Repaints are driven by a
/// single [Ticker] (no per-frame widget rebuilds).
class _QuizBgModel extends ChangeNotifier {
  double time = 0;
  bool reduceMotion = false;
  int targetPalette = 0;

  // Current (cross-faded) palette: 4 colors × 3 channels.
  final List<List<double>> current = List.generate(4, (_) => List<double>.filled(3, 0));

  bool pointerActive = false;
  double pointerStrength = 0;
  Offset pointer = Offset.zero;

  final List<_Ripple> ripples = [];

  _QuizBgModel() {
    _snapPalette(0);
  }

  void _snapPalette(int index) {
    final rgb = kQuizPalettes[index % kQuizPalettes.length].map(_rgb).toList();
    for (var i = 0; i < 4; i++) {
      for (var c = 0; c < 3; c++) {
        current[i][c] = rgb[i][c];
      }
    }
  }

  void setPalette(int index) {
    targetPalette = index % kQuizPalettes.length;
    if (reduceMotion) {
      _snapPalette(targetPalette);
      notifyListeners();
    }
  }

  void setReduceMotion(bool value) {
    if (reduceMotion == value) return;
    reduceMotion = value;
    if (reduceMotion) {
      _snapPalette(targetPalette);
      ripples.clear();
      pointerStrength = 0;
    } else {
      time = 0;
    }
    notifyListeners();
  }

  void setPointer(Offset local, bool active) {
    pointer = local;
    pointerActive = active;
    pointerStrength = math.max(pointerStrength, 1);
  }

  void addRipple(Offset local, Color color, {int nonce = 0}) {
    if (reduceMotion) return;
    ripples.add(_Ripple(
      position: local,
      start: time,
      rgb: [(color.r * 255).roundToDouble(), (color.g * 255).roundToDouble(), (color.b * 255).roundToDouble()],
    ));
    if (ripples.length > 5) ripples.removeAt(0);
  }

  void _crossFade() {
    final target = kQuizPalettes[targetPalette].map(_rgb).toList();
    for (var i = 0; i < 4; i++) {
      for (var c = 0; c < 3; c++) {
        final diff = target[i][c] - current[i][c];
        if (diff.abs() > 0.4) {
          current[i][c] += diff * 0.055;
        } else {
          current[i][c] = target[i][c];
        }
      }
    }
  }

  /// Called once per frame by the ticker with seconds since start.
  void tick(double seconds) {
    time = seconds;
    _crossFade();
    pointerStrength += ((pointerActive ? 1 : 0) - pointerStrength) * 0.06;
    if (ripples.isNotEmpty) {
      ripples.removeWhere((r) => seconds - r.start > 2.8);
    }
    notifyListeners();
  }

  /// Draws one static frame when animations are disabled.
  void repaintStatic() {
    _snapPalette(targetPalette);
    notifyListeners();
  }
}

class _QuizBackgroundPainter extends CustomPainter {
  _QuizBackgroundPainter(this.model) : super(repaint: model);

  final _QuizBgModel model;

  final Paint _paint = Paint()..isAntiAlias = true;
  Size _cachedSize = Size.zero;
  double _spacing = 13;
  List<Offset> _grid = const [];

  static const List<_Blob> _blobDefs = [
    _Blob(0.17, 0.26, 0.33, 1.22, 0),
    _Blob(0.76, 0.30, 0.31, 1.15, 1),
    _Blob(0.55, 0.78, 0.36, 0.95, 2),
    _Blob(0.90, 0.86, 0.24, 0.62, 3),
    _Blob(0.08, 0.86, 0.26, 0.58, 1),
  ];

  void _buildGrid(Size size) {
    if (size == _cachedSize && _grid.isNotEmpty) return;
    _cachedSize = size;
    _spacing = size.width < 560 ? 13 : (size.width < 900 ? 14 : 15);
    final offsetX = (size.width % _spacing) / 2;
    final offsetY = (size.height % _spacing) / 2;
    final points = <Offset>[];
    for (var y = offsetY + _spacing / 2; y < size.height; y += _spacing) {
      for (var x = offsetX + _spacing / 2; x < size.width; x += _spacing) {
        points.add(Offset(x, y));
      }
    }
    _grid = points;
  }

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    _buildGrid(size);
    final w = size.width;
    final h = size.height;
    final spacing = _spacing;

    canvas.drawRect(Offset.zero & size, Paint()..color = const Color(0xFF07040C));

    final t = model.reduceMotion ? 0.0 : model.time * 0.00017;
    final cur = model.current;

    // Drifting light blobs (normalized positions).
    final bx = List<double>.filled(5, 0);
    final by = List<double>.filled(5, 0);
    final br = List<double>.filled(5, 0);
    final bw = List<double>.filled(5, 0);
    final bc = List<int>.filled(5, 0);
    final bx0 = [
      0.17 + 0.11 * math.sin(t * 1.25),
      0.76 + 0.10 * math.cos(t * 0.83 + 0.4),
      0.55 + 0.16 * math.sin(t * 0.63 + 1.4),
      0.90 + 0.06 * math.sin(t * 0.9 + 0.8),
      0.08 + 0.05 * math.cos(t * 1.1),
    ];
    final by0 = [
      0.26 + 0.10 * math.cos(t * 0.92),
      0.30 + 0.12 * math.sin(t * 1.18 + 0.2),
      0.78 + 0.08 * math.cos(t * 0.74 + 0.7),
      0.86 + 0.05 * math.cos(t * 1.05),
      0.86 + 0.07 * math.sin(t * 0.8 + 0.3),
    ];
    for (var i = 0; i < 5; i++) {
      bx[i] = bx0[i];
      by[i] = by0[i];
      br[i] = _blobDefs[i].r;
      bw[i] = _blobDefs[i].w;
      bc[i] = _blobDefs[i].colorIndex;
    }

    // Screen-space ripple params.
    final ripCount = model.ripples.length;
    final ripX = List<double>.filled(ripCount, 0);
    final ripY = List<double>.filled(ripCount, 0);
    final ripRadius = List<double>.filled(ripCount, 0);
    final ripSigma = List<double>.filled(ripCount, 0);
    final ripDecay = List<double>.filled(ripCount, 0);
    final ripR = List<double>.filled(ripCount, 0);
    final ripG = List<double>.filled(ripCount, 0);
    final ripB = List<double>.filled(ripCount, 0);
    var activeRipples = 0;
    for (var i = 0; i < ripCount; i++) {
      final r = model.ripples[i];
      final age = model.time - r.start;
      if (age < 0 || age > 2.8) continue;
      ripX[activeRipples] = r.position.dx;
      ripY[activeRipples] = r.position.dy;
      ripRadius[activeRipples] = 34 + age * 380;
      ripSigma[activeRipples] = 46 + age * 26;
      ripDecay[activeRipples] = math.exp(-age * 1.15);
      ripR[activeRipples] = r.rgb[0];
      ripG[activeRipples] = r.rgb[1];
      ripB[activeRipples] = r.rgb[2];
      activeRipples++;
    }

    final px = model.pointer.dx;
    final py = model.pointer.dy;
    final pStrength = model.reduceMotion ? 0.0 : model.pointerStrength * 0.82;
    final minDim = math.min(w, h);
    final pointerRadius = math.max(120.0, minDim * 0.2);
    final invWR = 1 / w;
    final invHR = 1 / h;
    final invPointerR2 = 1 / (pointerRadius * pointerRadius);

    for (var i = 0; i < _grid.length; i++) {
      final p = _grid[i];
      var field = 0.0;
      var sumR = 0.0;
      var sumG = 0.0;
      var sumB = 0.0;

      final nx = p.dx * invWR;
      final ny = p.dy * invHR;
      for (var b = 0; b < 5; b++) {
        final dx = nx - bx[b];
        final dy = ny - by[b];
        final rr = br[b];
        final d2 = (dx * dx + dy * dy) / (rr * rr);
        if (d2 > 3.2) continue;
        final weight = math.exp(-d2 * 1.9) * bw[b];
        field += weight;
        final ci = bc[b];
        sumR += cur[ci][0] * weight;
        sumG += cur[ci][1] * weight;
        sumB += cur[ci][2] * weight;
      }

      if (pStrength > 0.02) {
        final pdx = p.dx - px;
        final pdy = p.dy - py;
        final pd2 = (pdx * pdx + pdy * pdy) * invPointerR2;
        if (pd2 < 4.5) {
          final weight = math.exp(-pd2 * 2.1) * pStrength;
          field += weight;
          sumR += 255 * weight;
          sumG += 225 * weight;
          sumB += 248 * weight;
        }
      }

      for (var r = 0; r < activeRipples; r++) {
        final dx = p.dx - ripX[r];
        final dy = p.dy - ripY[r];
        final dist = math.sqrt(dx * dx + dy * dy);
        final band = dist - ripRadius[r];
        final sigma = ripSigma[r];
        if (band > sigma * 2.6 || band < -sigma * 2.6) continue;
        final weight = math.exp(-(band * band) / (2 * sigma * sigma)) * ripDecay[r];
        if (weight < 0.008) continue;
        field += weight;
        sumR += ripR[r] * weight;
        sumG += ripG[r] * weight;
        sumB += ripB[r] * weight;
      }

      final level = math.min(1.12, field);
      if (level < 0.03) {
        _paint.color = const Color.fromARGB(18, 165, 135, 180); // 0.07 alpha
        canvas.drawCircle(p, spacing * 0.05, _paint);
        continue;
      }

      final boost = math.max(0.0, level - 0.9) * 0.45;
      var cr = sumR + 255 * boost * 0.55;
      var cg = sumG + 235 * boost * 0.5;
      var cb = sumB + 250 * boost * 0.55;
      if (cr > 255) cr = 255;
      if (cg > 255) cg = 255;
      if (cb > 255) cb = 255;

      final radius = math.min(spacing * 0.43, spacing * (0.08 + 0.355 * math.pow(level, 0.84)));
      final alpha = math.min(0.95, 0.17 + level * 0.78);
      _paint.color = Color.fromARGB((alpha * 255).round(), cr.round(), cg.round(), cb.round());
      canvas.drawCircle(p, radius, _paint);
    }
  }

  @override
  bool shouldRepaint(covariant _QuizBackgroundPainter oldDelegate) => oldDelegate.model != model;
}

/// Reactive RGB halftone field: dots grow and glow around drifting light blobs,
/// follow the pointer and ripple outward from each selected answer.
class QuizBackground extends StatefulWidget {
  const QuizBackground({super.key, required this.paletteIndex, this.nonce = 0, this.active = true});

  final int paletteIndex;

  /// When false (tab not visible) the ticker pauses to save work.
  final bool active;

  /// Incremented by the parent when it wants to force a static repaint.
  final int nonce;

  @override
  State<QuizBackground> createState() => QuizBackgroundState();
}

class QuizBackgroundState extends State<QuizBackground> with SingleTickerProviderStateMixin {
  late final _QuizBgModel _model;
  late final Ticker _ticker;
  bool _ticking = false;


  @override
  void initState() {
    super.initState();
    _model = _QuizBgModel()..setPalette(widget.paletteIndex);

    _ticker = createTicker((elapsed) {
      _model.tick(elapsed.inMicroseconds / 1e6);
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final reduce = MediaQuery.disableAnimationsOf(context);
    _model.setReduceMotion(reduce);
    _syncTicker();
  }

  void _syncTicker() {
    final shouldRun = !_model.reduceMotion && widget.active;
    if (shouldRun && !_ticking) {
      _ticker.start();
      _ticking = true;
    } else if (!shouldRun && _ticking) {
      _ticker.stop();
      _ticking = false;
      _model.repaintStatic();
    }
  }

  @override
  void didUpdateWidget(covariant QuizBackground oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.paletteIndex != widget.paletteIndex) {
      _model.setPalette(widget.paletteIndex);
    }
    if (oldWidget.active != widget.active) {
      _syncTicker();
    }
    if (oldWidget.nonce != widget.nonce) {
  
      if (_model.reduceMotion) _model.repaintStatic();
    }
  }

  @override
  void dispose() {
    _ticker.dispose();
    _model.dispose();
    super.dispose();
  }

  Offset _toLocal(Offset global) {
    final box = context.findRenderObject() as RenderBox?;
    if (box == null) return global;
    return box.globalToLocal(global);
  }

  void pointerHover(Offset global) => _model.setPointer(_toLocal(global), true);
  void pointerDown(Offset global) => _model.setPointer(_toLocal(global), true);
  void pointerMove(Offset global) => _model.setPointer(_toLocal(global), true);
  void pointerEnd({required bool keepActive}) => _model.pointerActive = keepActive;

  /// Adds an expanding ripple centered at a global tap position.
  void pulseAt(Offset global, Color color) {
    if (_model.reduceMotion || !widget.active) return;
    _model.addRipple(_toLocal(global), color);
  }

  @override
  Widget build(BuildContext context) {
    return RepaintBoundary(
      child: CustomPaint(
        painter: _QuizBackgroundPainter(_model),
        size: Size.infinite,
        isComplex: true,
        willChange: true,
      ),
    );
  }
}

/// Dark scrim placed above the background so foreground copy stays readable.
class QuizScrim extends StatelessWidget {
  const QuizScrim({super.key, this.intensity = 1});
  final double intensity;

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: DecoratedBox(
        decoration: BoxDecoration(
          gradient: RadialGradient(
            center: Alignment.center,
            radius: 1.15,
            colors: [
              const Color(0xFF07040C).withValues(alpha: 0.62 * intensity),
              const Color(0xFF07040C).withValues(alpha: 0.36 * intensity),
              const Color(0xFF07040C).withValues(alpha: 0.58 * intensity),
            ],
            stops: const [0.0, 0.55, 1.0],
          ),
        ),
        child: const SizedBox.expand(),
      ),
    );
  }
}

/// Listener wrapper that forwards pointer activity to the background.
class QuizPointerRegion extends StatelessWidget {
  const QuizPointerRegion({super.key, required this.backgroundKey, required this.child});

  final GlobalKey<QuizBackgroundState> backgroundKey;
  final Widget child;

  bool _isMouse(PointerEvent event) => event.kind == PointerDeviceKind.mouse || event.kind == PointerDeviceKind.trackpad;

  @override
  Widget build(BuildContext context) {
    return Listener(
      behavior: HitTestBehavior.translucent,
      onPointerHover: (e) => backgroundKey.currentState?.pointerHover(e.position),
      onPointerDown: (e) => backgroundKey.currentState?.pointerDown(e.position),
      onPointerMove: (e) => backgroundKey.currentState?.pointerMove(e.position),
      onPointerUp: (e) => backgroundKey.currentState?.pointerEnd(keepActive: _isMouse(e)),
      onPointerCancel: (e) => backgroundKey.currentState?.pointerEnd(keepActive: false),
      child: child,
    );
  }
}
