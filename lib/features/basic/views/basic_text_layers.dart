import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../core/design/craft_theme.dart';

/// Basic Mode "3rd b" text: any number of captions placed anywhere on the
/// template, each with its own font style, colour and animation.
///
/// Positions are in the 388×514 picture's design units (the caption's
/// centre), so the preview and the saved picture put them in the same place.
class TextLayer {
  TextLayer({
    required this.text,
    required this.centre,
    this.font = TextFont.boldItalic,
    this.paint = TextPaint.white,
    this.anim = TextAnim.none,
    this.scale = 1,
  });

  String text;
  Offset centre;
  TextFont font;
  TextPaint paint;
  TextAnim anim;

  /// Pinch size (1 = the design's 32px).
  double scale;

  static const baseSize = 32.0;
}

/// Font styles. The app bundles Inter; the serif, script and mono styles
/// use the phone's own fonts of that kind.
enum TextFont {
  boldItalic('Bold Italic'),
  bold('Bold'),
  classic('Classic'),
  light('Light'),
  spaced('Spaced'),
  serif('Serif'),
  script('Script'),
  mono('Mono'),
  shadow('Shadow');

  const TextFont(this.label);
  final String label;

  /// The text as drawn (Spaced is capitals).
  String shown(String text) => this == spaced ? text.toUpperCase() : text;

  TextStyle style(double size) {
    final base = AppText.inter(size: size, weight: FontWeight.w800);
    return switch (this) {
      boldItalic => base.copyWith(fontStyle: FontStyle.italic),
      bold => base,
      classic => AppText.inter(size: size, weight: FontWeight.w600),
      light => AppText.inter(size: size, weight: FontWeight.w300),
      spaced => AppText.inter(
        size: size * 0.8,
        weight: FontWeight.w600,
        letterSpacing: size * 0.14,
      ),
      serif => TextStyle(
        fontFamily: 'serif',
        fontFamilyFallback: const ['Georgia', 'Times New Roman'],
        fontSize: size,
        fontWeight: FontWeight.w700,
        color: Colors.white,
      ),
      script => TextStyle(
        fontFamily: 'cursive',
        fontFamilyFallback: const ['Snell Roundhand', 'Savoye LET'],
        fontSize: size * 1.1,
        fontWeight: FontWeight.w700,
        color: Colors.white,
      ),
      mono => TextStyle(
        fontFamily: 'monospace',
        fontFamilyFallback: const ['Menlo', 'Courier'],
        fontSize: size * 0.85,
        fontWeight: FontWeight.w700,
        color: Colors.white,
      ),
      shadow => base.copyWith(
        fontStyle: FontStyle.italic,
        shadows: [
          Shadow(
            color: Colors.black.withValues(alpha: 0.75),
            offset: Offset(size * 0.06, size * 0.08),
            blurRadius: size * 0.18,
          ),
        ],
      ),
    };
  }
}

/// [s] drawn with [fg] instead of its colour (a style can't have both).
TextStyle withForeground(TextStyle s, Paint fg) => TextStyle(
  fontFamily: s.fontFamily,
  fontFamilyFallback: s.fontFamilyFallback,
  fontSize: s.fontSize,
  fontWeight: s.fontWeight,
  fontStyle: s.fontStyle,
  letterSpacing: s.letterSpacing,
  height: s.height,
  shadows: s.shadows,
  fontFeatures: s.fontFeatures,
  fontVariations: s.fontVariations,
  foreground: fg,
);

/// A caption's fill: one colour, or a gradient across the text.
class TextPaint {
  const TextPaint.solid(Color this.color) : gradient = null;
  const TextPaint.gradient(Gradient this.gradient) : color = null;

  final Color? color;
  final Gradient? gradient;

  static const white = TextPaint.solid(Colors.white);

  /// The app's own colours first, then common caption colours.
  static const themes = <TextPaint>[
    white,
    TextPaint.gradient(AppGradients.brand),
    TextPaint.gradient(
      LinearGradient(colors: [Color(0xFFFFE29F), Color(0xFFFFA751)]),
    ),
    TextPaint.gradient(
      LinearGradient(colors: [Color(0xFFFF9933), Color(0xFFFF3F3F)]),
    ),
    TextPaint.solid(AppColors.brandPurple),
    TextPaint.solid(AppColors.brandPink),
    TextPaint.solid(AppColors.brandOrange),
    TextPaint.solid(Color(0xFFFFD54F)),
    TextPaint.solid(Color(0xFFFF9933)),
    TextPaint.solid(Color(0xFFFF3F3F)),
    TextPaint.solid(Color(0xFF6EC6FF)),
    TextPaint.solid(Color(0xFF3DDC84)),
    TextPaint.solid(Colors.black),
  ];

  bool same(TextPaint o) => color == o.color && gradient == o.gradient;

  /// [child] (drawn white) in this fill.
  Widget apply(Widget child) {
    final g = gradient;
    if (g == null) {
      return ColorFiltered(
        colorFilter: ColorFilter.mode(color!, BlendMode.srcIn),
        child: child,
      );
    }
    return ShaderMask(
      blendMode: BlendMode.srcIn,
      shaderCallback: g.createShader,
      child: child,
    );
  }

  /// A paint for drawing text of [size] in this fill.
  Paint foreground(Size size) {
    final p = Paint();
    final g = gradient;
    if (g == null) {
      p.color = color!;
    } else {
      p.shader = g.createShader(Offset.zero & size);
    }
    return p;
  }
}

/// Text animations, shown live on the create page (and on the third Aa
/// button). The saved picture shows the text at rest.
enum TextAnim {
  none('None'),
  pop('Pop'),
  fade('Fade'),
  slide('Slide up'),
  typewriter('Typewriter'),
  wave('Wave'),
  glow('Glow'),
  shimmer('Shimmer');

  const TextAnim(this.label);
  final String label;

  /// One loop's length (animating, then holding still).
  static const cycle = Duration(milliseconds: 2400);
}

/// Draws a caption with its font, fill and animation on a canvas: the one
/// painter behind the live preview, the saved picture and the exported
/// video, so all three look the same. [t] runs 0→1 over [TextAnim.cycle];
/// 1 is the caption at rest.
class LayerPainter {
  LayerPainter({
    required String text,
    required this.font,
    required this.fill,
    required this.anim,
    required this.size,
    required double maxWidth,
  }) : text = font.shown(text),
       _style = font.style(size) {
    _base = TextStyle(
      fontFamily: _style.fontFamily,
      fontFamilyFallback: _style.fontFamilyFallback,
      fontSize: _style.fontSize,
      fontWeight: _style.fontWeight,
      fontStyle: _style.fontStyle,
      letterSpacing: _style.letterSpacing,
      height: _style.height,
      color: Colors.white,
    );
    _full = _layout(this.text, TextAlign.center, maxWidth);
    box = _full.size;
  }

  final String text;
  final TextFont font;
  final TextPaint fill;
  final TextAnim anim;
  final double size;
  final TextStyle _style;
  late final TextStyle _base;
  late final TextPainter _full;

  /// The caption's size at rest; [paint] draws it with its top-left at the
  /// origin.
  late final Size box;

  TextPainter _layout(
    String s,
    TextAlign align,
    double maxWidth, [
    Paint? fg,
  ]) => TextPainter(
    text: TextSpan(
      text: s,
      style: fg == null ? _base : withForeground(_base, fg),
    ),
    textAlign: align,
    textDirection: TextDirection.ltr,
    maxLines: 2,
  )..layout(maxWidth: maxWidth);

  void dispose() => _full.dispose();

  /// Glyphs at animation time [t] drawn with [fg].
  void _glyphs(Canvas c, double t, Paint fg) {
    switch (anim) {
      case TextAnim.typewriter:
        final chars = text.characters.toList();
        final n = (chars.length * (t / 0.6).clamp(0.0, 1.0)).ceil();
        final tp = _layout(chars.take(n).join(), TextAlign.left, box.width, fg);
        // Starts where the full line starts, so it doesn't shift as it types.
        final x = _full
            .getOffsetForCaret(const TextPosition(offset: 0), Rect.zero)
            .dx;
        tp.paint(c, Offset(x, 0));
        tp.dispose();
      case TextAnim.wave:
        var offset = 0;
        for (final (i, ch) in text.characters.indexed) {
          final at = _full.getOffsetForCaret(
            TextPosition(offset: offset),
            Rect.zero,
          );
          offset += ch.length;
          final dy = -size * 0.18 * math.sin(2 * math.pi * (t * 2 - i * 0.08));
          final tp = _layout(ch, TextAlign.left, double.infinity, fg);
          tp.paint(c, at.translate(0, dy));
          tp.dispose();
        }
      default:
        final tp = _layout(text, TextAlign.center, box.width + 1, fg);
        tp.paint(c, Offset.zero);
        tp.dispose();
    }
  }

  void paint(Canvas c, double t) {
    final a = Curves.easeOutCubic.transform((t / 0.45).clamp(0.0, 1.0));
    final mid = box.center(Offset.zero);
    final room = (Offset.zero & box).inflate(size * 1.2);
    c.save();
    var alpha = 1.0;
    switch (anim) {
      case TextAnim.pop:
        final k =
            0.2 + 0.8 * Curves.elasticOut.transform((t / 0.55).clamp(0.0, 1.0));
        c.translate(mid.dx, mid.dy);
        c.scale(k);
        c.translate(-mid.dx, -mid.dy);
      case TextAnim.fade:
        alpha = a;
      case TextAnim.slide:
        alpha = a;
        c.translate(0, size * 0.9 * (1 - a));
      default:
        break;
    }
    if (alpha < 1) {
      c.saveLayer(room, Paint()..color = Color.fromRGBO(0, 0, 0, alpha));
    }

    // The font's own shadow, then the glow, under the letters.
    for (final sh in _style.shadows ?? const <Shadow>[]) {
      c.save();
      c.translate(sh.offset.dx, sh.offset.dy);
      _glyphs(
        c,
        t,
        Paint()
          ..color = sh.color
          ..maskFilter = MaskFilter.blur(BlurStyle.normal, sh.blurSigma),
      );
      c.restore();
    }
    if (anim == TextAnim.glow) {
      final g = 0.5 + 0.5 * math.sin(2 * math.pi * t);
      final col = fill.color ?? AppColors.brandPink;
      _glyphs(
        c,
        t,
        Paint()
          ..color = col.withValues(alpha: 0.9 * g)
          ..maskFilter = MaskFilter.blur(
            BlurStyle.normal,
            Shadow.convertRadiusToSigma(size * 0.6 * g + 0.5),
          ),
      );
      _glyphs(
        c,
        t,
        Paint()
          ..color = Colors.white.withValues(alpha: 0.6 * g)
          ..maskFilter = MaskFilter.blur(
            BlurStyle.normal,
            Shadow.convertRadiusToSigma(size * 0.25),
          ),
      );
    }

    // The letters in white, then coloured by the fill (and the shimmer).
    c.saveLayer(room, Paint());
    _glyphs(c, t, Paint()..color = Colors.white);
    final rect = Offset.zero & box;
    c.drawRect(room, fill.foreground(box)..blendMode = BlendMode.srcIn);
    if (anim == TextAnim.shimmer) {
      final x = -1.5 + 3 * t;
      c.drawRect(
        room,
        Paint()
          ..blendMode = BlendMode.srcATop
          ..shader = LinearGradient(
            begin: Alignment(x - 0.5, -0.3),
            end: Alignment(x + 0.5, 0.3),
            colors: const [
              Color(0x00FFFFFF),
              Color(0xCCFFFFFF),
              Color(0x00FFFFFF),
            ],
          ).createShader(rect),
      );
    }
    c.restore();
    if (alpha < 1) c.restore();
    c.restore();
  }
}

/// A caption on screen, drawn by [LayerPainter] at animation time [t].
class LayerText extends StatelessWidget {
  const LayerText({
    super.key,
    required this.text,
    required this.font,
    required this.paint,
    required this.anim,
    required this.size,
    this.t = 1,
    this.maxWidth = 364,
  });

  final String text;
  final TextFont font;
  final TextPaint paint;
  final TextAnim anim;
  final double size;
  final double t;
  final double maxWidth;

  @override
  Widget build(BuildContext context) {
    final p = LayerPainter(
      text: text,
      font: font,
      fill: paint,
      anim: anim,
      size: size,
      maxWidth: maxWidth,
    );
    return Semantics(
      label: p.text,
      child: CustomPaint(size: p.box, painter: _LayerCustomPainter(p, t)),
    );
  }
}

class _LayerCustomPainter extends CustomPainter {
  _LayerCustomPainter(this.p, this.t);
  final LayerPainter p;
  final double t;

  @override
  void paint(Canvas canvas, Size size) => p.paint(canvas, t);

  @override
  bool shouldRepaint(_LayerCustomPainter old) => true;
}

/// Repeats [TextAnim.cycle] while built and hands [builder] its 0→1 value.
class AnimLoop extends StatefulWidget {
  const AnimLoop({super.key, required this.builder, this.enabled = true});

  final Widget Function(BuildContext context, double t) builder;
  final bool enabled;

  @override
  State<AnimLoop> createState() => _AnimLoopState();
}

class _AnimLoopState extends State<AnimLoop>
    with SingleTickerProviderStateMixin {
  late final _c = AnimationController(vsync: this, duration: TextAnim.cycle);

  @override
  void initState() {
    super.initState();
    _sync();
  }

  @override
  void didUpdateWidget(AnimLoop old) {
    super.didUpdateWidget(old);
    _sync();
  }

  void _sync() {
    if (widget.enabled && !_c.isAnimating) {
      _c.repeat();
    } else if (!widget.enabled && _c.isAnimating) {
      _c.stop();
      _c.value = 1;
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: _c,
    builder: (context, _) =>
        widget.builder(context, widget.enabled ? _c.value : 1),
  );
}

/// The dark sheet the three Aa tools open in.
Future<T?> showTextToolSheet<T>(
  BuildContext context, {
  required String title,
  required Widget Function(BuildContext context, StateSetter set) builder,
}) {
  HapticFeedback.selectionClick();
  return showModalBottomSheet<T>(
    context: context,
    isScrollControlled: true,
    backgroundColor: const Color(0xFF161616),
    barrierColor: Colors.black54,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
    ),
    builder: (context) => StatefulBuilder(
      builder: (context, set) => Padding(
        padding: EdgeInsets.only(
          left: 20,
          right: 20,
          top: 14,
          bottom:
              20 +
              MediaQuery.viewInsetsOf(context).bottom +
              MediaQuery.paddingOf(context).bottom,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: Container(
                width: 38,
                height: 4,
                decoration: BoxDecoration(
                  color: Colors.white24,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const SizedBox(height: 14),
            Text(
              title,
              style: AppText.inter(size: 17, weight: FontWeight.w600),
            ),
            const SizedBox(height: 16),
            builder(context, set),
          ],
        ),
      ),
    ),
  );
}

/// A custom colour from hue and shade sliders.
class ColorPick extends StatelessWidget {
  const ColorPick({super.key, required this.hsv, required this.onChanged});

  final HSVColor hsv;
  final ValueChanged<HSVColor> onChanged;

  @override
  Widget build(BuildContext context) {
    Widget track(
      List<Color> colors,
      double v,
      ValueChanged<double> on,
      String label,
    ) {
      return Semantics(
        label: label,
        slider: true,
        value: '${(v * 100).round()}%',
        child: LayoutBuilder(
          builder: (context, box) {
            void at(Offset p) => on((p.dx / box.maxWidth).clamp(0.0, 1.0));
            return GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTapDown: (d) => at(d.localPosition),
              onHorizontalDragUpdate: (d) => at(d.localPosition),
              child: SizedBox(
                height: 34,
                child: Stack(
                  clipBehavior: Clip.none,
                  alignment: Alignment.centerLeft,
                  children: [
                    Container(
                      height: 14,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(7),
                        gradient: LinearGradient(colors: colors),
                      ),
                    ),
                    Positioned(
                      left: v * box.maxWidth - 11,
                      child: Container(
                        width: 22,
                        height: 22,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: Colors.white,
                          border: Border.all(color: Colors.black26),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        ),
      );
    }

    // One "shade" slider: dark → full colour → pale.
    final shade = hsv.saturation >= 1
        ? hsv.value / 2
        : 0.5 + (1 - hsv.saturation) / 2;
    HSVColor fromShade(double s) => s <= 0.5
        ? hsv.withSaturation(1).withValue((s * 2).clamp(0.0, 1.0))
        : hsv.withValue(1).withSaturation((1 - (s - 0.5) * 2).clamp(0.0, 1.0));
    final pure = hsv.withSaturation(1).withValue(1).toColor();
    return Column(
      children: [
        track(
          [
            for (var h = 0; h <= 360; h += 60)
              HSVColor.fromAHSV(1, (h % 360).toDouble(), 1, 1).toColor(),
          ],
          hsv.hue / 360,
          (v) => onChanged(hsv.withHue(v * 359.9)),
          'Hue',
        ),
        const SizedBox(height: 6),
        track(
          [Colors.black, pure, Colors.white],
          shade,
          (v) => onChanged(fromShade(v)),
          'Shade',
        ),
      ],
    );
  }
}
