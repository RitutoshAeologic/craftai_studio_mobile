import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

/// How the border leaves once Prompt Polish stops.
enum PolishBorderExit {
  /// Success: the line retracts along the outline (path-drawing exit).
  draw,

  /// Failed or stopped: a quick fade.
  fade,
}

/// Wraps the prompt box with a thin glowing outline while [active]
/// (Prompt Polish running): white light along the top, violet down the
/// sides and a pink-violet glow at the bottom, slowly gliding round.
///
/// On start the line draws itself around the box; when [active] turns
/// false it leaves as [exit] says and the box is back to normal.
///
/// The line lives in its own layer and repaints from its controllers alone,
/// so the text field inside never rebuilds or repaints because of it.
class PolishBorder extends StatefulWidget {
  const PolishBorder({
    super.key,
    required this.active,
    required this.child,
    this.radius = 20,
    this.exit = PolishBorderExit.draw,
  });

  final bool active;
  final Widget child;
  final double radius;
  final PolishBorderExit exit;

  /// The light on the line, like a soft studio light on glass: a thin
  /// lavender-white base, a white highlight along the top, violet glow
  /// down the sides and a hot pink-violet spot at the bottom centre.
  /// Each is (colour, place on the outline 0..1 from the top centre,
  /// width, strength).
  static const base = Color(0xFFD8CCFF);
  static const lights = <(Color, double, double, double)>[
    (Colors.white, 0, 0.15, 1),
    (Color(0xFF9D6BFF), 0.25, 0.09, 0.8),
    (Color(0xFF9D6BFF), 0.75, 0.09, 0.8),
    (Color(0xFF8A5CFF), 0.5, 0.14, 1),
    (Color(0xFFE445FF), 0.5, 0.06, 1.8),
  ];

  @override
  State<PolishBorder> createState() => _PolishBorderState();
}

class _PolishBorderState extends State<PolishBorder>
    with TickerProviderStateMixin {
  /// Endless motion. One period holds a whole number of every loop (one
  /// sway, four breaths, six pulses), so it
  /// repeats without a seam.
  late final AnimationController _flow = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 12),
  );

  /// How much of the line is drawn: 0 → 1 on start, 1 → 0 on exit.
  late final AnimationController _drawn = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 800),
    reverseDuration: const Duration(milliseconds: 950),
  )..addStatusListener(_onDrawn);

  /// The line is leaving (retracting or fading) rather than arriving.
  bool _leaving = false;

  @override
  void initState() {
    super.initState();
    // Reads MediaQuery, so not before the first frame.
    if (widget.active) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && widget.active) _start();
      });
    }
  }

  @override
  void didUpdateWidget(covariant PolishBorder old) {
    super.didUpdateWidget(old);
    if (widget.active && !old.active) _start();
    if (!widget.active && old.active) _stop();
  }

  void _start() {
    _leaving = false;
    if (MediaQuery.maybeDisableAnimationsOf(context) ?? false) {
      _drawn.value = 1;
      return;
    }
    if (!_flow.isAnimating) _flow.repeat();
    _drawn.forward();
  }

  void _stop() {
    _leaving = true;
    if (_drawn.value == 0 ||
        (MediaQuery.maybeDisableAnimationsOf(context) ?? false)) {
      _drawn.value = 0;
      return _flow.stop();
    }
    _drawn.reverse();
  }

  void _onDrawn(AnimationStatus s) {
    // Nothing left to show: stop ticking until the next polish.
    if (s == AnimationStatus.dismissed) _flow.stop();
  }

  @override
  void dispose() {
    _flow.dispose();
    _drawn.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Stack(
    clipBehavior: Clip.none,
    children: [
      RepaintBoundary(child: widget.child),
      Positioned.fill(
        child: IgnorePointer(
          child: RepaintBoundary(
            child: CustomPaint(
              painter: _BorderPainter(
                flow: _flow,
                drawn: _drawn,
                radius: widget.radius,
                leaving: () => _leaving,
                exit: widget.exit,
              ),
            ),
          ),
        ),
      ),
    ],
  );
}

class _BorderPainter extends CustomPainter {
  _BorderPainter({
    required this.flow,
    required this.drawn,
    required this.radius,
    required this.leaving,
    required this.exit,
  }) : super(repaint: Listenable.merge([flow, drawn]));

  final Animation<double> flow, drawn;
  final double radius;
  final bool Function() leaving;
  final PolishBorderExit exit;

  Size? _size;
  late ui.PathMetric _metric;
  late RRect _box;

  /// The outline, starting at the top centre and running clockwise.
  ui.PathMetric _outline(Size size) {
    if (_size == size) return _metric;
    const inset = 0.75;
    final r = Rect.fromLTWH(
      inset,
      inset,
      size.width - 2 * inset,
      size.height - 2 * inset,
    );
    final rad = math.min(radius, r.shortestSide / 2);
    _box = RRect.fromRectAndRadius(r, Radius.circular(rad));
    final path = Path()
      ..moveTo(r.center.dx, r.top)
      ..lineTo(r.right - rad, r.top)
      ..arcToPoint(Offset(r.right, r.top + rad), radius: Radius.circular(rad))
      ..lineTo(r.right, r.bottom - rad)
      ..arcToPoint(
        Offset(r.right - rad, r.bottom),
        radius: Radius.circular(rad),
      )
      ..lineTo(r.left + rad, r.bottom)
      ..arcToPoint(Offset(r.left, r.bottom - rad), radius: Radius.circular(rad))
      ..lineTo(r.left, r.top + rad)
      ..arcToPoint(Offset(r.left + rad, r.top), radius: Radius.circular(rad))
      ..close();
    _size = size;
    return _metric = path.computeMetrics().first;
  }

  static const _tau = 2 * math.pi;

  @override
  void paint(Canvas canvas, Size size) {
    final d = drawn.value;
    if (d <= 0 || size.isEmpty) return;
    final metric = _outline(size);
    final len = metric.length;
    final half = len / 2;
    final out = leaving();
    final fadeOnly = out && exit == PolishBorderExit.fade;

    // ── Which part of the outline shows ──
    // Arriving: grows both ways from the top centre, meeting at the bottom.
    // Leaving after success: a short bright flash on the whole line, then
    // both ends pull back into the bottom centre. Fading: whole line dims.
    late final List<(double, double)> spans;
    var alpha = 1.0;
    var flash = 0.0;
    if (fadeOnly) {
      spans = [(0, len)];
      alpha = Curves.easeOut.transform(d);
    } else if (out) {
      flash = Curves.easeOut.transform(((d - 0.8) / 0.2).clamp(0.0, 1.0));
      flash = math.sin(flash * math.pi); // rises and settles
      final e = Curves.easeInOutCubic.transform((d / 0.8).clamp(0.0, 1.0));
      spans = [(half * (1 - e), half * (1 + e))];
      alpha = math.min(1.0, d * 5);
    } else {
      final e = Curves.easeOutCubic.transform(d);
      spans = [(0, half * e), (len - half * e, len)];
      alpha = math.min(1.0, d * 3);
    }
    final line = Path();
    for (final (a, b) in spans) {
      if (b > a) line.addPath(metric.extractPath(a, b), Offset.zero);
    }

    // ── Motion, all from one seamless 12 s loop ──
    // The light rig sways gently either way round the box (white
    // highlight along the top, glow at the bottom), the glow breathes
    // and the bottom spot pulses.
    final t = flow.value;
    final drift = 0.09 * math.sin(_tau * t) + 0.03 * math.sin(3 * _tau * t);
    final breath = 0.5 + 0.5 * math.sin(4 * _tau * t);
    final pulse = 0.85 + 0.15 * math.sin(6 * _tau * t);
    final shader = _lightShader(metric, size, drift, pulse);
    Paint stroke(double width, double opacity, [double blur = 0]) => Paint()
      ..shader = shader
      ..style = PaintingStyle.stroke
      ..strokeWidth = width
      ..strokeCap = StrokeCap.round
      ..color = Colors.white.withValues(alpha: opacity.clamp(0.0, 1.0))
      ..maskFilter = blur > 0 ? MaskFilter.blur(BlurStyle.normal, blur) : null;

    // Soft light spilling inside the edge.
    canvas
      ..save()
      ..clipRRect(_box);
    canvas.drawPath(
      line,
      stroke(8, (0.09 + 0.04 * breath + 0.3 * flash) * alpha, 5),
    );
    canvas.restore();

    // Bloom outside, then the thin crisp line.
    canvas.drawPath(
      line,
      stroke(
        8 + 3 * breath + 4 * flash,
        (0.7 + 0.2 * breath + 0.1 * flash) * alpha,
        9 + 3 * breath,
      ),
    );
    canvas.drawPath(line, stroke(1.5 + 0.6 * flash, alpha));

    // The hot spot's bloom: a soft pink-violet glow spreading along the
    // edge where the bottom light sits, plus a bright core on the line.
    final (_, spotAt, _, _) = PolishBorder.lights.last;
    final at = ((spotAt + drift) % 1) * len;
    var onLine = false;
    for (final (a, b) in spans) {
      if (at >= a && at <= b) onLine = true;
    }
    if (!onLine) return;
    final tan = metric.getTangentForOffset(at)!;
    final glow = (0.55 + 0.25 * breath) * pulse * alpha;
    canvas
      ..save()
      ..translate(tan.position.dx, tan.position.dy)
      ..rotate(-tan.angle)
      ..drawOval(
        Rect.fromCenter(center: Offset.zero, width: 150, height: 14),
        Paint()
          ..color = const Color(0xFFC34DFF).withValues(alpha: glow)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 12),
      )
      ..drawOval(
        Rect.fromCenter(center: Offset.zero, width: 70, height: 4),
        Paint()
          ..color = const Color(0xFFFFB8FF).withValues(alpha: glow)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4),
      )
      ..restore();
  }

  /// One sweep gradient whose stops sit exactly where each sampled point
  /// of the outline lies around the centre, so the colour follows the
  /// outline itself (a pure sweep would squash the light on a wide box).
  Shader _lightShader(
    ui.PathMetric metric,
    Size size,
    double drift,
    double pulse,
  ) {
    const n = 72;
    final len = metric.length;
    final c = size.center(Offset.zero);
    final colors = <Color>[];
    final stops = <double>[];
    var last = 0.0;
    for (var i = 0; i <= n; i++) {
      final f = i / n;
      final p = i == n
          ? metric.getTangentForOffset(0)!.position
          : metric.getTangentForOffset(f * len)!.position;
      var stop = i == 0
          ? 0.0
          : i == n
          ? 1.0
          : ((math.atan2(p.dy - c.dy, p.dx - c.dx) + math.pi / 2) % _tau) /
                _tau;
      stop = math.max(stop, last);
      last = stop;
      stops.add(stop);
      colors.add(_lightAt(f, drift, pulse));
    }
    // Angle 0 of the sweep turned to point straight up (the top centre).
    final turn = Matrix4.identity()
      ..translateByDouble(c.dx, c.dy, 0, 1)
      ..rotateZ(-math.pi / 2)
      ..translateByDouble(-c.dx, -c.dy, 0, 1);
    return ui.Gradient.sweep(
      c,
      colors,
      stops,
      TileMode.clamp,
      0,
      _tau,
      turn.storage,
    );
  }

  /// The colour at place [f] on the outline: the base plus every light,
  /// added like light.
  static Color _lightAt(double f, double drift, double pulse) {
    var r = 0.0, g = 0.0, b = 0.0, a = 0.0;
    void add(Color col, double k) {
      r += col.r * k;
      g += col.g * k;
      b += col.b * k;
      a += k;
    }

    add(PolishBorder.base, 0.4);
    for (final (i, (col, at, w, k)) in PolishBorder.lights.indexed) {
      var d = (f - at - drift) % 1;
      if (d > 0.5) d -= 1;
      final hot = i == PolishBorder.lights.length - 1 ? pulse : 1.0;
      add(col, k * hot * math.exp(-(d / w) * (d / w)));
    }
    if (a <= 0) return Colors.transparent;
    final o = math.min(1.0, a);
    return Color.from(
      alpha: o,
      red: math.min(1.0, r / a),
      green: math.min(1.0, g / a),
      blue: math.min(1.0, b / a),
    );
  }

  @override
  bool shouldRepaint(_BorderPainter old) =>
      old.radius != radius || old.exit != exit;
}
