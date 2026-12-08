import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

import '../../../core/design/craft_theme.dart';

/// Generation loader from the Figma design (node 133:1797): a blurred
/// colour blob behind two frosted glass circles, with up to five frosted
/// bubbles naming what the prompt describes floating around it.
///
/// All geometry is in the design's units (a 400 × 400 square around the
/// glass circles' centre) and scaled to [size].
class GlassOrb extends StatefulWidget {
  const GlassOrb({
    super.key,
    this.size = 400,
    this.words = defaultWords,
    this.clock,
  });

  /// Width and height of the design square.
  final double size;

  /// Bubble labels, up to 5, in [slots] order; see [names].
  final List<String> words;

  static const defaultWords = [
    'Character',
    'Scene',
    'Environment',
    'Lighting',
    'Style',
  ];

  /// Seconds driving the motion; runs its own clock when null.
  final ValueListenable<double>? clock;

  /// The names in [prompt] (characters, places, things), up to 5 and in
  /// order, for the bubbles; [defaultWords] when it names nothing.
  static List<String> names(String prompt) {
    final out = <String>[];
    for (final raw in prompt.split(RegExp(r'[^A-Za-z0-9\u00C0-\uFFFF]+'))) {
      final w = raw.toLowerCase();
      // Skip filler, framing words and actions ("fighting", "standing").
      if (w.length < 2 || _skip.contains(w)) continue;
      if (w.length > 5 && w.endsWith('ing')) continue;
      if (RegExp(r'^\d+$').hasMatch(w)) continue;
      var label = w[0].toUpperCase() + w.substring(1);
      if (label.length > 12) label = '${label.substring(0, 11)}…';
      if (!out.contains(label)) out.add(label);
      if (out.length == 5) break;
    }
    return out.isEmpty ? defaultWords : out;
  }

  static const _skip = {
    'a',
    'an',
    'the',
    'and',
    'or',
    'of',
    'on',
    'in',
    'at',
    'to',
    'with',
    'for',
    'from',
    'by',
    'is',
    'are',
    'was',
    'be',
    'it',
    'its',
    'as',
    'into',
    'onto',
    'over',
    'under',
    'near',
    'this',
    'that',
    'very',
    'some',
    'his',
    'her',
    'their',
    'my',
    'your',
    'while',
    'who',
    'which',
    'he',
    'she',
    'they',
    'them',
    'him',
    'against',
    'between',
    'behind',
    'above',
    'below',
    'around',
    'through',
    'during',
    'up',
    'down',
    'out',
    'off',
    'background',
    'photo',
    'image',
    'picture',
    'portrait',
    'closeup',
    'close',
    'shot',
    'view',
    'beautiful',
    'realistic',
    'photorealistic',
    'cinematic',
    'detailed',
    'highly',
    'high',
    'quality',
    'hd',
    'sharp',
    'focus',
    'natural',
    'style',
    'ultra',
    'masterpiece',
    'best',
    'epic',
    'stunning',
  };

  /// Per-bubble drift: (x period, y period, x phase, y phase, x reach,
  /// y reach). Periods don't share a beat, so no two bubbles ever move in
  /// step.
  static const _drift = <(double, double, double, double, double, double)>[
    (4.1, 2.9, 0.0, 1.1, 7, 10),
    (3.3, 4.6, 2.3, 0.4, 9, 8),
    (5.2, 3.6, 4.0, 2.7, 6, 11),
    (2.7, 5.0, 1.4, 3.9, 8, 7),
    (4.7, 3.1, 5.1, 5.6, 10, 9),
  ];

  /// Bubble [i]'s offset from its slot at [t] seconds (design units).
  static Offset drift(int i, double t) {
    final (px, py, fx, fy, ax, ay) = _drift[i % _drift.length];
    return Offset(
      ax * math.sin(2 * math.pi * t / px + fx),
      ay * math.sin(2 * math.pi * t / py + fy),
    );
  }

  /// Bubble [i]'s gentle breathing scale and tilt (radians) at [t].
  static (double, double) sway(int i, double t) => (
    1 + 0.03 * math.sin(2 * math.pi * t / (3.5 + i * 0.7) + i * 2.1),
    0.026 * math.sin(2 * math.pi * t / (5.3 - i * 0.4) + i * 1.7),
  );

  /// Capsule slots in word order: (centre from the circles' centre,
  /// height, minimum width, side padding). The first is the larger
  /// subject capsule.
  static const slots = <(Offset, double, double, double)>[
    (Offset(76, -117.5), 47, 136, 30),
    (Offset(-141, -18.5), 37, 106, 24),
    (Offset(-90, 97.5), 37, 106, 24),
    (Offset(135, 50.5), 37, 106, 24),
    // Fifth bubble, below the circles (not in the 4-capsule frame).
    (Offset(58, 142), 37, 106, 24),
  ];

  @override
  State<GlassOrb> createState() => _GlassOrbState();
}

class _GlassOrbState extends State<GlassOrb>
    with SingleTickerProviderStateMixin {
  ValueNotifier<double>? _own;
  Ticker? _ticker;

  ValueListenable<double> get _clock => widget.clock ?? _own!;

  @override
  void initState() {
    super.initState();
    if (widget.clock == null) {
      _own = ValueNotifier(0);
      _ticker = createTicker((e) => _own!.value = e.inMicroseconds / 1e6)
        ..start();
    }
  }

  @override
  void dispose() {
    _ticker?.dispose();
    _own?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.size / 400;
    final still = MediaQuery.disableAnimationsOf(context);
    final words = widget.words;
    return Semantics(
      label: 'Generating',
      child: SizedBox.square(
        dimension: widget.size,
        child: ValueListenableBuilder<double>(
          valueListenable: _clock,
          builder: (context, clock, _) {
            final t = still ? 3.0 : clock;
            final breathe = 1 + 0.04 * math.sin(t * 2 * math.pi / 4);
            final glass = 1 + 0.025 * math.sin(t * 2 * math.pi / 3);
            return Stack(
              clipBehavior: Clip.none,
              alignment: Alignment.center,
              children: [
                // Blurred colour blob, slowly turning.
                Transform.rotate(
                  angle: t * 2 * math.pi / 10,
                  child: Transform.scale(
                    scale: breathe,
                    child: ImageFiltered(
                      imageFilter: ui.ImageFilter.blur(
                        sigmaX: 75 * s,
                        sigmaY: 75 * s,
                        tileMode: TileMode.decal,
                      ),
                      child: CustomPaint(
                        size: Size.square(widget.size),
                        painter: _BlobPainter(),
                      ),
                    ),
                  ),
                ),
                // Outer glass circle (20% opacity in the design).
                Transform.scale(
                  scale: glass,
                  child: Opacity(
                    opacity: 0.2,
                    child: _Glass(
                      width: 252 * s,
                      height: 252 * s,
                      blur: 25 * s,
                      end: const Alignment(1.20, 0.33),
                      firstStop: 0.2,
                    ),
                  ),
                ),
                // Inner glass circle.
                Transform.scale(
                  scale: 2 - glass,
                  child: _Glass(
                    width: 172 * s,
                    height: 172 * s,
                    blur: 25 * s,
                    end: const Alignment(1.20, 0.33),
                    firstStop: 0.2,
                  ),
                ),
                for (
                  var i = 0;
                  i < math.min(words.length, GlassOrb.slots.length);
                  i++
                )
                  _capsule(i, words[i], t, s),
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _capsule(int i, String word, double t, double s) {
    final (centre, h, minW, pad) = GlassOrb.slots[i];
    // Pops in one after another, then floats.
    final enter = Curves.easeOutBack.transform(
      ((t - 0.15 - i * 0.18) / 0.5).clamp(0.0, 1.0),
    );
    final float = GlassOrb.drift(i, t) * s;
    final (bob, tilt) = GlassOrb.sway(i, t);
    final style = AppText.inter(
      size: 16 * s,
      weight: FontWeight.w400,
      color: Colors.white,
    );
    final tp = TextPainter(
      text: TextSpan(text: word, style: style),
      textDirection: TextDirection.ltr,
      maxLines: 1,
    )..layout();
    final w = math.max(minW * s, tp.width + 2 * pad * s);
    tp.dispose();
    final c = centre * s + float;
    return Positioned(
      left: widget.size / 2 + c.dx - w / 2,
      top: widget.size / 2 + c.dy - h * s / 2,
      child: Opacity(
        opacity: enter.clamp(0.0, 1.0),
        child: Transform.rotate(
          angle: tilt,
          child: Transform.scale(
            scale: (0.6 + 0.4 * enter) * bob,
            child: _Glass(
              width: w,
              height: h * s,
              blur: 25 * s,
              end: const Alignment(-0.46, 1.26),
              firstStop: 0,
              child: Text(word, maxLines: 1, softWrap: false, style: style),
            ),
          ),
        ),
      ),
    );
  }
}

/// A frosted shape: backdrop blur, then a white 30% → 10% gradient. A
/// circle when [width] == [height], else a stadium.
class _Glass extends StatelessWidget {
  const _Glass({
    required this.width,
    required this.height,
    required this.blur,
    required this.end,
    required this.firstStop,
    this.child,
  });

  final double width, height, blur;
  final Alignment end;
  final double firstStop;
  final Widget? child;

  @override
  Widget build(BuildContext context) {
    final r = BorderRadius.circular(height / 2);
    return ClipRRect(
      borderRadius: r,
      child: BackdropFilter(
        filter: ui.ImageFilter.blur(sigmaX: blur, sigmaY: blur),
        child: Container(
          width: width,
          height: height,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            borderRadius: r,
            gradient: LinearGradient(
              begin: const Alignment(-0.76, -3.18),
              end: end,
              stops: [firstStop, 1],
              colors: const [Color(0x4DFFFFFF), Color(0x1AFFFFFF)],
            ),
          ),
          child: child,
        ),
      ),
    );
  }
}

/// The blob's three shapes before blurring, clipped to the design's
/// rotated square. Design coordinates, origin at the circles' centre.
class _BlobPainter extends CustomPainter {
  static const _centre = Offset(390.146, 320.118);
  static Offset _p(double x, double y) => Offset(x, y) - _centre;

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width / 400;
    canvas
      ..save()
      ..translate(size.width / 2, size.height / 2)
      ..scale(s);

    // Clip: a 365 square rotated 144.715° around its corner (652.925, 376.063).
    canvas
      ..save()
      ..translate(652.925 - _centre.dx, 376.063 - _centre.dy)
      ..rotate(144.715 * math.pi / 180)
      ..clipRect(const Rect.fromLTWH(0, 0, 365, 365))
      ..rotate(-144.715 * math.pi / 180)
      ..translate(-(652.925 - _centre.dx), -(376.063 - _centre.dy));

    // Violet → magenta disc.
    final a = _p(222.202, 301.228), b = _p(529.859, 353.9);
    canvas.drawCircle(
      Offset.lerp(a, b, 0.5)!,
      (b - a).distance / 2,
      Paint()
        ..shader = ui.Gradient.linear(
          a,
          b,
          const [Color(0xFF5449FF), Color(0xFF7F36FF), Color(0xFFFF02FF)],
          const [0.31, 0.46, 0.91],
        ),
    );

    // Teal rim.
    final tc = _p(398.531, 332.515);
    canvas.drawCircle(
      tc,
      182.5,
      Paint()
        ..shader = ui.Gradient.radial(
          tc,
          182.496,
          const [
            Color(0x0000C3BB),
            Color(0x0500C4BC),
            Color(0x1700C8BF),
            Color(0x3000CEC4),
            Color(0x5700D7CB),
            Color(0x8A00E3D4),
            Color(0xC400F0DF),
            Color(0xFF00FFEB),
          ],
          const [0.57, 0.61, 0.66, 0.72, 0.78, 0.85, 0.92, 0.98],
        ),
    );

    // Coral spot.
    canvas.drawCircle(
      _p(217.742, 263.905),
      67.7358,
      Paint()..color = const Color(0xFFFF6C6C),
    );

    canvas
      ..restore()
      ..restore();
  }

  @override
  bool shouldRepaint(_BlobPainter old) => false;
}
