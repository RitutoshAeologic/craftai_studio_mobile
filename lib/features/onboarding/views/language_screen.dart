import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';

import '../models/onboarding_options.dart';
import '../../../core/design/craft_theme.dart';
import '../../../shared/widgets/designer/common.dart';
import '../../../shared/widgets/designer/splash_gate.dart';

/// Select Language (Figma 259:2001), shown once after the splash.
///
/// Animation: the corner glows (where the splash left them) breathe
/// slowly; the title drops in, then the four rows rise one after another
/// with a little overshoot, their arrow buttons popping in last. The
/// selected row carries a peach border with a light running around it.
/// Tapping a row selects it (border and gradient text cross-fade in, its
/// arrow button fills with the brand gradient and nudges right), then the
/// rows sweep away to the left and the page fades into what comes next.
class LanguageScreen extends StatefulWidget {
  const LanguageScreen({
    super.key,
    required this.onChosen,
    this.onLeave,
    this.initial,
  });

  /// Called as the exit starts (what's underneath can begin its entrance).
  final VoidCallback? onLeave;

  /// Called once the exit has played, with the language picked.
  final ValueChanged<AppLanguage> onChosen;

  /// Highlighted at first; none by default (nothing is preselected).
  final AppLanguage? initial;

  @override
  State<LanguageScreen> createState() => _LanguageScreenState();
}

class _LanguageScreenState extends State<LanguageScreen>
    with TickerProviderStateMixin {
  /// Nothing is selected until the user taps a language.
  late AppLanguage? _selected = widget.initial;
  bool _leaving = false;

  /// Entrance, once.
  late final _in = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1500),
  );

  @override
  void initState() {
    super.initState();
    // Plays as the splash hands over (it is built under the splash, which
    // keeps the clock negative while its video plays); straight away
    // otherwise.
    if (SplashGate.clock.value < 0) {
      SplashGate.clock.addListener(_onSplash);
    } else {
      _in.forward();
    }
  }

  void _onSplash() {
    if (SplashGate.clock.value < 0) return;
    SplashGate.clock.removeListener(_onSplash);
    if (mounted) _in.forward();
  }

  /// Glows breathing and the border light running round (endless).
  late final _ambient = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 6),
  )..repeat();

  /// The tapped row's arrow button: fill and nudge.
  late final _press = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 420),
  );

  /// Exit, after a choice.
  late final _out = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 900),
  );

  /// Where in the exit the page starts to dissolve into what's next.
  static const _fadeFrom = 0.45;

  @override
  void dispose() {
    SplashGate.clock.removeListener(_onSplash);
    _in.dispose();
    _ambient.dispose();
    _press.dispose();
    _out.dispose();
    super.dispose();
  }

  /// Tapping a row selects it (and can be changed); Continue moves on.
  void _pick(AppLanguage lang) {
    if (_leaving) return;
    HapticFeedback.selectionClick();
    setState(() => _selected = lang);
    _press.forward(from: 0);
  }

  Future<void> _continue() async {
    final lang = _selected;
    if (_leaving || lang == null) return;
    HapticFeedback.lightImpact();
    setState(() => _leaving = true);
    // Persistence is handled by the parent onboarding controller via onChosen.
    // The rows slide away first; as the page starts to dissolve, what's
    // next starts its entrance underneath, so the two overlap seamlessly.
    final exit = _out.forward();
    await Future<void>.delayed(_out.duration! * _fadeFrom);
    if (!mounted) return;
    widget.onLeave?.call();
    await exit;
    if (mounted) widget.onChosen(lang);
  }

  /// [t]'s progress through [start]..[end], curved.
  static double _part(
    double t,
    double start,
    double end, [
    Curve curve = Curves.easeOutCubic,
  ]) => curve.transform(((t - start) / (end - start)).clamp(0.0, 1.0));

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    // A Material, not a bare box: shown over the app with no Material
    // above it, text would get Flutter's yellow warning underline.
    // Transparent Material (no yellow text underline); the background is
    // inside the exit's fade, so what's next shows through as it fades.
    return Material(
      type: MaterialType.transparency,
      child: AnimatedBuilder(
        animation: Listenable.merge([_in, _ambient, _out]),
        builder: (context, _) {
          final t = _in.value * 1500; // ms
          final a = _ambient.value * 2 * math.pi;
          final out = _out.value;
          return Opacity(
            opacity: 1 - _part(out, _fadeFrom, 1, Curves.easeInOut),
            child: ColoredBox(
              color: AppColors.background,
              child: Stack(
                children: [
                  // Corner glows, as the splash leaves them, breathing.
                  GlowBackground(
                    centre: const Offset(-41.906, 7.094),
                    turn: math.sin(a) * 0.12,
                    scale: 1 + math.sin(a + 1) * 0.04,
                  ),
                  GlowBackground(
                    // Pinned to the bottom-right corner (as the splash has it).
                    centre: Offset(size.width + 18.094, size.height + 31.094),
                    turn: math.sin(a + 2) * 0.12,
                    scale: 1 + math.sin(a + 3) * 0.04,
                  ),
                  SafeArea(
                    child: Padding(
                      padding: EdgeInsets.fromLTRB(
                        20.w,
                        20.h.clamp(12.0, 28.0),
                        20.w,
                        16.h.clamp(10.0, 24.0),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Transform.translate(
                            offset: Offset(
                              0,
                              -18 * (1 - _part(t, 0, 600)) -
                                  30 * _part(out, 0, 0.6),
                            ),
                            child: Opacity(
                              opacity:
                                  _part(t, 0, 600) *
                                  (1 - _part(out, 0, 0.5, Curves.easeIn)),
                              child: Center(
                                child: OnboardingHeadline(
                                  'Select Language'.tr,
                                  spacing: 6 * (1 - _part(t, 0, 800)),
                                ),
                              ),
                            ),
                          ),
                          SizedBox(height: 20.h.clamp(12.0, 32.0)),
                          Expanded(
                            child: Column(
                              children: [
                                for (final (i, lang)
                                    in AppLanguage.values.indexed) ...[
                                  if (i > 0)
                                    SizedBox(height: 12.h.clamp(8.0, 16.0)),
                                  Expanded(
                                    child: ConstrainedBox(
                                      constraints: BoxConstraints(
                                        maxHeight: 103.h.clamp(68.0, 108.0),
                                      ),
                                      child: _row(i, lang, t, out),
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          ),
                          SizedBox(height: 16.h.clamp(10.0, 24.0)),
                          SizedBox(
                            height: 66.h.clamp(52.0, 66.0),
                            child: Transform.translate(
                              offset: Offset(
                                0,
                                40 * _part(out, 0.2, 0.7, Curves.easeIn),
                              ),
                              child: _ContinueButton(
                                shown: _selected != null,
                                onTap: _continue,
                              ),
                            ),
                          ),
                        ],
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

  Widget _row(int i, AppLanguage lang, double t, double out) {
    final start = 220.0 + 110 * i;
    final rise = _part(t, start, start + 700, Curves.easeOutBack);
    final fade = _part(t, start, start + 400);
    final pop = _part(t, start + 350, start + 850, Curves.elasticOut);
    final selected = lang == _selected;
    // Exit: the others first, the chosen one last.
    final order = selected ? 0.25 : 0.06 * i;
    final away = _part(out, order, order + 0.55, Curves.easeInCubic);
    return Transform.translate(
      offset: Offset(-460 * away, 70 * (1 - rise)),
      child: Transform.scale(
        scale: (0.92 + 0.08 * rise) * (selected ? 1 + 0.03 * _bump() : 1),
        child: Opacity(
          opacity: (fade * (1 - away)).clamp(0.0, 1.0),
          child: Semantics(
            button: true,
            selected: selected,
            label: lang == AppLanguage.hindi ? 'Hindi' : lang.label,
            excludeSemantics: true,
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () => _pick(lang),
              child: _LanguageRow(
                lang: lang,
                selected: selected,
                light: _ambient.value,
                pop: pop,
                press: selected ? _press : null,
              ),
            ),
          ),
        ),
      ),
    );
  }

  /// 0 → 1 → 0 over the press.
  double _bump() => math.sin(_press.value * math.pi);
}

class _LanguageRow extends StatelessWidget {
  const _LanguageRow({
    required this.lang,
    required this.selected,
    required this.light,
    required this.pop,
    required this.press,
  });

  final AppLanguage lang;
  final bool selected;

  /// 0..1, where the border light is on its way round.
  final double light;

  /// The arrow button's pop-in, 0..1 (overshoots).
  final double pop;

  final Animation<double>? press;

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween(end: selected ? 1 : 0),
      duration: const Duration(milliseconds: 380),
      curve: Curves.easeOutCubic,
      builder: (context, s, _) => Stack(
        clipBehavior: Clip.none,
        children: [
          // Fill (Figma: #8C8C8C at 20%, selected or not).
          Positioned.fill(
            child: DecoratedBox(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(32),
                color: const Color(0x338C8C8C),
              ),
            ),
          ),
          // Border (Figma: 1 px #E3A292) with a light running round it.
          if (s > 0)
            Positioned.fill(
              child: CustomPaint(
                painter: GlowBorderPainter(opacity: s, light: light),
              ),
            ),
          // Name: white, or the brand gradient when selected.
          Positioned(
            left: 35,
            top: 0,
            bottom: 0,
            child: Align(
              alignment: Alignment.centerLeft,
              child: Stack(
                children: [
                  Opacity(
                    opacity: 1 - s,
                    child: Text(
                      lang.label,
                      style: AppText.inter(
                        size: 24,
                        weight: FontWeight.w500,
                        color: const Color(0xCCFFFFFF),
                      ),
                    ),
                  ),
                  Opacity(
                    opacity: s,
                    child: OnboardingHeadline(lang.label, angle: -86.17),
                  ),
                ],
              ),
            ),
          ),
          // Arrow button (vertically centered to match the language name).
          Positioned(
            right: 20,
            top: 0,
            bottom: 0,
            child: Center(
              child: SizedBox(
                width: 49,
                height: 49,
                child: Transform.scale(
                  scale: pop,
                  child: _ArrowButton(press: press),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ArrowButton extends StatelessWidget {
  const _ArrowButton({required this.press});

  final Animation<double>? press;

  @override
  Widget build(BuildContext context) {
    final p = press?.value ?? 0;
    // Fills with the brand gradient, the arrow darts right and back.
    final fill = Curves.easeOut.transform((p * 2).clamp(0.0, 1.0));
    final nudge = math.sin(p * math.pi) * 6;
    return Stack(
      children: [
        const Positioned.fill(
          child: AppSvg('lang_circle', width: 49, height: 49),
        ),
        if (fill > 0)
          Positioned.fill(
            child: Transform.scale(
              scale: fill,
              child: const DecoratedBox(
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: AppGradients.brand,
                ),
              ),
            ),
          ),
        Positioned(
          left: 14.21 + nudge,
          top: 14.21,
          width: 20.58,
          height: 20.58,
          // The design's up-arrow, turned to point right.
          child: RotatedBox(
            quarterTurns: 1,
            child: Center(
              child: ColorFiltered(
                colorFilter: ColorFilter.mode(
                  Color.lerp(Colors.white, Colors.black, fill)!,
                  BlendMode.srcIn,
                ),
                child: const AppSvg('lang_arrow', width: 16.88, height: 20.58),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// The selected card's 1 px peach border (Figma #E3A292, radius 32) with a
/// soft light running round it ([light] 0..1 is where it is).
class GlowBorderPainter extends CustomPainter {
  GlowBorderPainter({required this.opacity, required this.light});

  final double opacity;
  final double light;

  @override
  void paint(Canvas canvas, Size size) {
    final r = RRect.fromRectAndRadius(
      (Offset.zero & size).deflate(0.5),
      const Radius.circular(32),
    );
    // The design's border, as Figma renders it: a faint 1 px stroke,
    // pinkish peach along the top shading to purple along the bottom
    // (about 25% strong; measured from the design's render).
    canvas.drawRRect(
      r,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1
        ..shader = ui.Gradient.linear(Offset.zero, Offset(0, size.height), [
          const Color(0xFFC48DB6).withValues(alpha: 0.26 * opacity),
          const Color(0xFFA176E0).withValues(alpha: 0.26 * opacity),
        ]),
    );
    // A soft light travelling round it.
    final c = size.center(Offset.zero);
    canvas.drawRRect(
      r,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.6
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 1.2)
        ..shader = ui.Gradient.sweep(
          c,
          [
            const Color(0x00FFFFFF),
            Colors.white.withValues(alpha: 0.35 * opacity),
            const Color(0x00FFFFFF),
          ],
          const [0.0, 0.06, 0.14],
          TileMode.clamp,
          0,
          2 * math.pi,
          Matrix4.rotationZ(light * 2 * math.pi).storage,
        ),
    );
  }

  @override
  bool shouldRepaint(GlowBorderPainter old) =>
      old.opacity != opacity || old.light != light;
}

/// The design's gradient headline: purple → pink → peach along [angle]
/// (CSS degrees), Inter Extra Bold 24, with a soft white glow at the top
/// centre.
class OnboardingHeadline extends StatelessWidget {
  const OnboardingHeadline(
    this.text, {
    super.key,
    this.angle = -73.16,
    this.spacing = 0,
    this.size = 24,
  });

  final String text;
  final double angle;
  final double spacing;
  final double size;

  @override
  Widget build(BuildContext context) {
    final style = AppText.inter(
      size: size,
      weight: FontWeight.w800,
      letterSpacing: spacing,
    ).copyWith(height: 29 / 24);
    return Stack(
      children: [
        GradientText(
          text,
          style: style,
          gradient: LinearGradient(
            // CssAngle turns a top-to-bottom gradient.
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            // CSS stops 2.2%, 60.5%, 114.7%: the last cut at 100%.
            colors: const [
              AppColors.brandPurple,
              AppColors.brandPink,
              Color(0xFFF0A388),
            ],
            stops: const [0.0222, 0.6048, 1],
            transform: CssAngle(angle),
          ),
        ),
        // Black 8% over the lower part (CSS 8.06°: 37.3% → 0 at 51%).
        GradientText(
          text,
          style: style,
          gradient: const LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0x14000000), Color(0x00000000)],
            stops: [0.3732, 0.5098],
            transform: CssAngle(8.064),
          ),
        ),
        // White 30% → 0, an ellipse as wide as the text from its top centre.
        ShaderMask(
          blendMode: BlendMode.srcIn,
          shaderCallback: (b) => ui.Gradient.radial(
            Offset(b.width / 2, 0),
            1,
            const [Color(0x4DFFFFFF), Color(0x00FFFFFF)],
            null,
            TileMode.clamp,
            (Matrix4.identity()
                  ..translateByDouble(b.width / 2, 0, 0, 1)
                  ..scaleByDouble(b.width / 2, b.height, 1, 1)
                  ..translateByDouble(-b.width / 2, 0, 0, 1))
                .storage,
          ),
          child: Text(text, style: style),
        ),
      ],
    );
  }
}

/// Shows [LanguageScreen] over [child] after the splash until a language
/// has been picked (once; the choice is saved). Under the splash at launch,
/// so the splash hands straight over to it.
class _ContinueButton extends StatefulWidget {
  const _ContinueButton({required this.shown, required this.onTap});

  final bool shown;
  final VoidCallback onTap;

  @override
  State<_ContinueButton> createState() => _ContinueButtonState();
}

class _ContinueButtonState extends State<_ContinueButton> {
  bool _down = false;

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween(end: widget.shown ? 1 : 0),
      duration: Duration(milliseconds: widget.shown ? 650 : 200),
      curve: widget.shown ? Curves.elasticOut : Curves.easeIn,
      builder: (context, v, child) => IgnorePointer(
        ignoring: !widget.shown,
        child: Transform.translate(
          offset: Offset(0, 90 * (1 - v)),
          child: Opacity(opacity: v.clamp(0.0, 1.0), child: child),
        ),
      ),
      child: Semantics(
        button: true,
        enabled: widget.shown,
        label: 'Continue',
        excludeSemantics: true,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTapDown: (_) => setState(() => _down = true),
          onTapCancel: () => setState(() => _down = false),
          onTapUp: (_) => setState(() => _down = false),
          onTap: widget.onTap,
          child: AnimatedScale(
            scale: _down ? 0.96 : 1,
            duration: const Duration(milliseconds: 120),
            curve: Curves.easeOut,
            child: BrandPill(
              child: Center(
                child: Text(
                  'Continue',
                  style: AppText.inter(
                    size: 16,
                    weight: FontWeight.w600,
                    color: Colors.black,
                    letterSpacing: AppText.track(16),
                    height: 19.8 / 16,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
