import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/physics.dart';
import 'package:flutter/services.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:get/get.dart';

import '../models/onboarding_options.dart';
import '../../../core/design/craft_theme.dart';
import '../../../shared/widgets/designer/common.dart';
import 'language_screen.dart' show GlowBorderPainter, OnboardingHeadline;

/// Select Religion (Figma 258:1795), shown after Basic Mode or Pro Mode is
/// picked, until a choice has been saved. Several can be picked; "All"
/// picks (or clears) every one. Continue (in the grid's free cell, beside
/// All) moves on.
///
/// Animation: the corner glows breathe; the title drops in; the tiles flip
/// up out of the page in a diagonal wave (tilted back, small, clear →
/// upright and full size, with a little overshoot), each one's symbol then
/// rising inside it and its name fading in. A selected tile has the peach
/// border with a light running round it, a gradient symbol and name, and a
/// check badge that springs in with a twist; tapping squeezes the tile.
/// On Continue the unpicked tiles fall away in a ripple out from it, the
/// picked ones lift off after them, and the page fades into what's next.
class ReligionScreen extends StatefulWidget {
  const ReligionScreen({
    super.key,
    required this.onChosen,
    this.onLeave,
    this.initial,
  });

  /// Called once the exit has played, with what was picked.
  final ValueChanged<Set<AppReligion>> onChosen;

  /// Called as the exit starts (what's underneath can start appearing).
  final VoidCallback? onLeave;

  /// Selected at first; none by default (nothing is preselected).
  final Set<AppReligion>? initial;

  @override
  State<ReligionScreen> createState() => _ReligionScreenState();
}

class _ReligionScreenState extends State<ReligionScreen>
    with TickerProviderStateMixin {
  late final Set<AppReligion> _selected = {...?widget.initial};
  bool _leaving = false;

  /// The last tile tapped (it squeezes); null for Continue.
  AppReligion? _pressed;
  bool _pressedContinue = false;

  static const _inMs = 1900.0;

  late final _in = AnimationController(
    vsync: this,
    duration: Duration(milliseconds: _inMs.round()),
  )..forward();

  late final _ambient = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 6),
  )..repeat();

  /// The tapped tile's squeeze.
  late final _press = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 460),
  );

  late final _out = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 950),
  );

  /// Where in the exit the page starts to dissolve into what's next.
  static const _fadeFrom = 0.58;

  @override
  void dispose() {
    _stopWave();
    _in.dispose();
    _ambient.dispose();
    _press.dispose();
    _out.dispose();
    super.dispose();
  }

  void _toggle(AppReligion r) {
    if (_leaving) return;
    HapticFeedback.selectionClick();
    setState(() {
      _pressed = r;
      _pressedContinue = false;
      if (r == AppReligion.all) {
        _startWave(on: !_selected.contains(AppReligion.all));
      } else {
        // A tap of its own stops a wave where it is.
        _stopWave();
        if (!_selected.remove(r)) _selected.add(r);
        // All is on exactly when every religion is.
        if (AppReligion.each.every(_selected.contains)) {
          _selected.add(AppReligion.all);
        } else {
          _selected.remove(AppReligion.all);
        }
      }
    });
    _press.forward(from: 0);
  }

  /// All's wave: the religions select (or clear) one after another in
  /// grid order, [_waveStep] apart, each on its own spring, rather than all
  /// at once. All itself answers the tap straight away.
  final _wave = <Timer>[];
  Set<AppReligion>? _waveEnd;
  static const _waveStep = Duration(milliseconds: 85);

  void _startWave({required bool on}) {
    _stopWave();
    final order = on
        ? AppReligion.each.where((r) => !_selected.contains(r)).toList()
        : AppReligion.each.reversed.where(_selected.contains).toList();
    if (on) {
      _selected.add(AppReligion.all);
    } else {
      _selected.remove(AppReligion.all);
    }
    _waveEnd = on ? {...AppReligion.values} : <AppReligion>{};
    for (var i = 0; i < order.length; i++) {
      final r = order[i];
      _wave.add(
        Timer(_waveStep * (i + 1), () {
          if (!mounted) return;
          HapticFeedback.selectionClick();
          setState(() => on ? _selected.add(r) : _selected.remove(r));
          if (i == order.length - 1) {
            _wave.clear();
            _waveEnd = null;
          }
        }),
      );
    }
    if (order.isEmpty) _waveEnd = null;
  }

  void _stopWave() {
    for (final t in _wave) {
      t.cancel();
    }
    _wave.clear();
    _waveEnd = null;
  }

  Future<void> _continue() async {
    // Continue during a wave counts it as done.
    final end = _waveEnd;
    if (end != null) {
      _stopWave();
      setState(() {
        _selected
          ..clear()
          ..addAll(end);
      });
    }
    if (_leaving || _selected.isEmpty) return;
    HapticFeedback.lightImpact();
    final picked = Set<AppReligion>.of(_selected);
    setState(() {
      _leaving = true;
      _pressed = null;
      _pressedContinue = true;
    });
    // Persistence is handled by the parent onboarding controller via onChosen.
    // The squeeze and the exit together (no wait between them). As the
    // page starts to dissolve, what's next starts its entrance under it.
    _press.forward(from: 0);
    final exit = _out.forward();
    await Future<void>.delayed(_out.duration! * _fadeFrom);
    if (!mounted) return;
    widget.onLeave?.call();
    await exit;
    if (mounted) widget.onChosen(picked);
  }

  static double _part(
    double t,
    double start,
    double end, [
    Curve curve = Curves.easeOutCubic,
  ]) => curve.transform(((t - start) / (end - start)).clamp(0.0, 1.0));

  // Design grid: two columns, four rows of 174 × 173 tiles.
  /// Continue sits in the free cell, beside All.
  static const _continueCell = (3, 1);

  (int, int) _cell(AppReligion r) => (r.index ~/ 2, r.index % 2);

  /// Squeeze on tap: in, past, settle.
  double _squeeze(bool pressed) {
    final p = pressed ? _press.value : 0.0;
    return 1 -
        0.06 * math.sin(math.min(p * 2, 1) * math.pi) +
        0.03 * math.sin(math.max(p * 2 - 1, 0) * math.pi);
  }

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
        animation: Listenable.merge([_in, _ambient, _out, _press]),
        builder: (context, _) {
          final t = _in.value * _inMs;
          final a = _ambient.value * 2 * math.pi;
          final out = _out.value;
          return Opacity(
            opacity: 1 - _part(out, _fadeFrom, 1, Curves.easeInOut),
            child: ColoredBox(
              color: AppColors.background,
              child: Stack(
                children: [
                  GlowBackground(
                    centre: const Offset(-41.906, 7.094),
                    turn: math.sin(a) * 0.12,
                    scale: 1 + math.sin(a + 1) * 0.04,
                  ),
                  GlowBackground(
                    centre: Offset(size.width + 18.094, size.height + 31.094),
                    turn: math.sin(a + 2) * 0.12,
                    scale: 1 + math.sin(a + 3) * 0.04,
                  ),
                  SafeArea(
                    child: Padding(
                      padding: EdgeInsets.fromLTRB(
                        24.w,
                        16.h.clamp(10.0, 28.0),
                        24.w,
                        16.h.clamp(10.0, 24.0),
                      ),
                      child: Column(
                        children: [
                          Transform.translate(
                            offset: Offset(
                              0,
                              -18 * (1 - _part(t, 0, 600)) -
                                  30 * _part(out, 0, 0.5),
                            ),
                            child: Opacity(
                              opacity:
                                  _part(t, 0, 600) *
                                  (1 - _part(out, 0, 0.45, Curves.easeIn)),
                              child: Center(
                                child: OnboardingHeadline(
                                  'Select Religion'.tr,
                                  angle: -74.93,
                                  spacing: 6 * (1 - _part(t, 0, 800)),
                                ),
                              ),
                            ),
                          ),
                          SizedBox(height: 16.h.clamp(10.0, 26.0)),
                          Expanded(
                            child: LayoutBuilder(
                              builder: (context, box) {
                                final gap = 12.r.clamp(8.0, 16.0);
                                final side = math.min(
                                  (box.maxWidth - gap) / 2,
                                  (box.maxHeight - 3 * gap) / 4,
                                );
                                final gridW = side * 2 + gap;
                                final gridH = side * 4 + 3 * gap;
                                final left0 = (box.maxWidth - gridW) / 2;
                                final top0 = (box.maxHeight - gridH) / 2;
                                return Stack(
                                  clipBehavior: Clip.none,
                                  children: [
                                    for (final r in AppReligion.values)
                                      _place(
                                        _cell(r),
                                        t,
                                        out,
                                        left0: left0,
                                        top0: top0,
                                        side: side,
                                        gap: gap,
                                        lifted: _selected.contains(r),
                                        pressed: _pressed == r,
                                        child: Semantics(
                                          button: true,
                                          selected: _selected.contains(r),
                                          label: r.label,
                                          excludeSemantics: true,
                                          // Toggles as the finger lands, not as it lifts.
                                          onTap: () => _toggle(r),
                                          child: GestureDetector(
                                            behavior: HitTestBehavior.opaque,
                                            onTapDown: (_) => _toggle(r),
                                            child: _Tile(
                                              religion: r,
                                              selected: _selected.contains(r),
                                              row: _cell(r).$1,
                                              rise: _part(
                                                t,
                                                _start(_cell(r)) + 160,
                                                _start(_cell(r)) + 760,
                                              ),
                                              label: _part(
                                                t,
                                                _start(_cell(r)) + 300,
                                                _start(_cell(r)) + 700,
                                              ),
                                              light: _ambient.value,
                                              // Once in, a selected Hindu tile settles from
                                              // Figma 258:1795 (big Om) into 261:2118 (small Om).
                                              settle: _part(
                                                t,
                                                _start(_cell(r)) + 900,
                                                _start(_cell(r)) + 1550,
                                                Curves.easeInOutCubic,
                                              ),
                                            ),
                                          ),
                                        ),
                                      ),
                                    _place(
                                      _continueCell,
                                      t,
                                      out,
                                      left0: left0,
                                      top0: top0,
                                      side: side,
                                      gap: gap,
                                      lifted: true,
                                      pressed: _pressedContinue,
                                      child: Semantics(
                                        button: true,
                                        enabled: _selected.isNotEmpty,
                                        label: 'Continue',
                                        excludeSemantics: true,
                                        child: GestureDetector(
                                          behavior: HitTestBehavior.opaque,
                                          onTap: _continue,
                                          child: _ContinueTile(
                                            count: _selected
                                                .where((r) => r != AppReligion.all)
                                                .length,
                                            label: _part(
                                              t,
                                              _start(_continueCell) + 300,
                                              _start(_continueCell) + 700,
                                            ),
                                          ),
                                        ),
                                      ),
                                    ),
                                  ],
                                );
                              },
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

  /// When a cell's entrance starts (ms): a diagonal wave.
  static double _start((int, int) cell) => 240.0 + 95 * (cell.$1 + cell.$2);

  /// A tile's place, entrance (flip up), squeeze and exit (ripple out from
  /// Continue; [lifted] ones — the picked tiles and Continue — rise off
  /// last, the rest fall away first).
  Widget _place(
    (int, int) cell,
    double t,
    double out, {
    required double left0,
    required double top0,
    required double side,
    required double gap,
    required bool lifted,
    required bool pressed,
    required Widget child,
  }) {
    final (row, col) = cell;
    final start = _start(cell);
    final flip = _part(t, start, start + 760, Curves.easeOutBack);
    final fade = _part(t, start, start + 380);
    final (cr, cc) = _continueCell;
    final dist = math.sqrt(math.pow(row - cr, 2) + math.pow(col - cc, 2));
    final at = (lifted ? 0.34 : 0.0) + 0.06 * dist;
    final gone = _part(out, at, at + 0.4, Curves.easeInCubic);
    final scale =
        (0.7 + 0.3 * flip) *
        _squeeze(pressed) *
        (lifted ? 1 + 0.08 * gone : 1 - 0.35 * gone);
    return Positioned(
      left: left0 + col * (side + gap),
      top: top0 + row * (side + gap),
      width: side,
      height: side,
      child: Transform(
        alignment: Alignment.center,
        transform: Matrix4.identity()
          ..setEntry(3, 2, 0.0012)
          ..translateByDouble(0, (lifted ? -40 : 30) * gone, 0, 1)
          ..rotateX((1 - flip) * 0.9)
          ..scaleByDouble(scale, scale, 1, 1),
        child: FittedBox(
          fit: BoxFit.contain,
          child: SizedBox(
            width: 174,
            height: 173,
            child: Opacity(
              opacity: (fade * (1 - gone)).clamp(0.0, 1.0),
              child: child,
            ),
          ),
        ),
      ),
    );
  }
}

/// Continue: a brand-gradient tile with the count picked and an arrow.
/// Dimmed while nothing is picked.
class _ContinueTile extends StatelessWidget {
  const _ContinueTile({required this.count, required this.label});

  /// Religions picked (All counts as every one).
  final int count;

  /// Its text fading in, 0..1.
  final double label;

  @override
  Widget build(BuildContext context) {
    return AnimatedOpacity(
      duration: const Duration(milliseconds: 250),
      opacity: count == 0 ? 0.35 : 1,
      child: DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(32),
          gradient: const LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              AppColors.brandPurple,
              AppColors.brandPink,
              AppColors.brandOrange,
            ],
            stops: [0, 0.536458, 1],
          ),
        ),
        child: Opacity(
          opacity: label,
          child: Stack(
            children: [
              Positioned(
                left: 0,
                right: 0,
                top: 40,
                child: Center(
                  child: Container(
                    width: 49,
                    height: 49,
                    decoration: const BoxDecoration(
                      shape: BoxShape.circle,
                      color: Color(0x33000000),
                    ),
                    alignment: Alignment.center,
                    child: const RotatedBox(
                      quarterTurns: 1,
                      child: AppSvg('lang_arrow', width: 16.88, height: 20.58),
                    ),
                  ),
                ),
              ),
              Positioned(
                left: 0,
                right: 0,
                top: 104,
                child: Center(
                  child: Text(
                    'Continue',
                    style: AppText.inter(
                      size: 22,
                      weight: FontWeight.w700,
                      color: Colors.black,
                    ),
                  ),
                ),
              ),
              Positioned(
                left: 0,
                right: 0,
                top: 134,
                child: Center(
                  // The number changing rolls up.
                  child: AnimatedSwitcher(
                    duration: const Duration(milliseconds: 220),
                    transitionBuilder: (c, a) => FadeTransition(
                      opacity: a,
                      child: SlideTransition(
                        position: Tween(
                          begin: const Offset(0, 0.5),
                          end: Offset.zero,
                        ).animate(a),
                        child: c,
                      ),
                    ),
                    child: Text(
                      count == 0 ? 'Pick at least one' : '$count selected',
                      key: ValueKey(count),
                      style: AppText.inter(
                        size: 13,
                        weight: FontWeight.w500,
                        color: const Color(0xB3000000),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Tile extends StatefulWidget {
  const _Tile({
    required this.religion,
    required this.selected,
    required this.row,
    required this.rise,
    required this.label,
    required this.light,
    this.settle = 1,
  });

  final AppReligion religion;
  final bool selected;
  final int row;

  /// The symbol rising into place, 0..1.
  final double rise;

  /// The name fading in, 0..1.
  final double label;

  final double light;

  /// The entrance holding the selected look at its first frame (the big
  /// symbol) until the tile is in, 0..1.
  final double settle;

  @override
  State<_Tile> createState() => _TileState();
}

class _TileState extends State<_Tile> with SingleTickerProviderStateMixin {
  /// Selecting, on a spring: starts the moment the tile is touched and
  /// overshoots a little (the symbol dips past its small size and back).
  static const _spring = SpringDescription(
    mass: 1,
    stiffness: 320,
    damping: 19,
  );

  late final _v = AnimationController.unbounded(
    vsync: this,
    value: widget.selected ? 1 : 0,
  );

  @override
  void didUpdateWidget(_Tile old) {
    super.didUpdateWidget(old);
    if (old.selected != widget.selected) {
      _v.animateWith(
        SpringSimulation(
          _spring,
          _v.value,
          widget.selected ? 1 : 0,
          _v.velocity,
        ),
      );
    }
  }

  @override
  void dispose() {
    _v.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: _v,
    builder: (context, _) {
      final v = _v.value;
      return _build(
        // Colour, border and name: quickly, without the overshoot.
        Curves.easeOut.transform((v * 1.7).clamp(0.0, 1.0)),
        // The symbol: all of the spring (a little past either end).
        v.clamp(-0.25, 1.25) * widget.settle,
      );
    },
  );

  AppReligion get religion => widget.religion;
  bool get selected => widget.selected;

  /// [s]: how selected it looks; [compact]: the symbol settled small.
  Widget _build(double s, double compact) => Stack(
    clipBehavior: Clip.none,
    children: [
      // Fill (Figma: #8C8C8C at 20%, radius 32).
      Positioned.fill(
        child: DecoratedBox(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(32),
            color: const Color(0x338C8C8C),
          ),
        ),
      ),
      // Symbol, rising in: the designed white art, or, selected, the
      // brand-coloured symbol shrinking whole into the middle.
      Positioned.fill(
        child: Transform.translate(
          offset: Offset(0, 24 * (1 - widget.rise)),
          child: Opacity(
            opacity: widget.rise,
            child: Stack(
              fit: StackFit.expand,
              children: [
                if (s < 1) Opacity(opacity: 1 - s, child: _plain()),
                if (s > 0)
                  Opacity(opacity: s, child: _SymbolMorph(religion, compact)),
              ],
            ),
          ),
        ),
      ),
      if (s > 0)
        Positioned.fill(
          child: CustomPaint(
            painter: GlowBorderPainter(opacity: s, light: widget.light),
          ),
        ),
      // Name (Figma: Inter Bold 24, white; Extra Bold gradient selected).
      Positioned(
        left: 0,
        right: 0,
        top: widget.row < 2 ? 128 : 125,
        child: Opacity(
          opacity: widget.label,
          child: Center(
            child: Stack(
              alignment: Alignment.center,
              children: [
                Opacity(
                  opacity: 1 - s,
                  child: Text(
                    religion.label,
                    style: AppText.inter(
                      size: 24,
                      weight: FontWeight.w700,
                    ).copyWith(height: 29 / 24),
                  ),
                ),
                Opacity(
                  opacity: s,
                  child: OnboardingHeadline(religion.label, angle: -83.84),
                ),
              ],
            ),
          ),
        ),
      ),
      // Check badge: springs in with a twist.
      Positioned(
        left: 131,
        top: 10,
        width: 33,
        height: 33,
        child: TweenAnimationBuilder<double>(
          tween: Tween(end: selected ? 1 : 0),
          duration: Duration(milliseconds: selected ? 650 : 220),
          curve: selected ? Curves.elasticOut : Curves.easeIn,
          builder: (context, b, child) => b <= 0
              ? const SizedBox.shrink()
              : Transform.rotate(
                  angle: (1 - b) * -0.8,
                  child: Transform.scale(scale: b, child: child),
                ),
          child: const Stack(
            children: [
              _Svg('check_circle', 33, 33),
              Positioned(left: 9, top: 12, child: _Svg('check', 15, 10.7935)),
            ],
          ),
        ),
      ),
    ],
  );

  /// The unselected symbol as designed: white, faint, fading downwards.
  /// Hindu's is drawn in the gradient, so it is recoloured to match.
  Widget _plain() {
    if (religion == AppReligion.christian) {
      // The cross comes unclipped and 175 × 253: clip it to the tile and
      // give it the others' 20%.
      return ClipRRect(
        borderRadius: BorderRadius.circular(32),
        child: const OverflowBox(
          alignment: Alignment.topLeft,
          maxWidth: 175,
          maxHeight: 253,
          child: Opacity(opacity: 0.2, child: _Svg('christian', 175, 253)),
        ),
      );
    }
    final art = _Svg(religion.icon, 174, 173);
    if (religion != AppReligion.hindu) return art;
    return ShaderMask(
      blendMode: BlendMode.dstIn,
      shaderCallback: (b) => const LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [Color(0x80FFFFFF), Color(0x00FFFFFF)],
      ).createShader(b),
      child: ShaderMask(
        blendMode: BlendMode.srcATop,
        shaderCallback: (b) => const LinearGradient(
          colors: [Colors.white, Colors.white],
        ).createShader(b),
        child: art,
      ),
    );
  }
}

class _Svg extends StatelessWidget {
  const _Svg(this.name, this.width, this.height);

  final String name;
  final double width, height;

  @override
  Widget build(BuildContext context) => SvgPicture.asset(
    'assets/images/religion/$name.svg',
    width: width,
    height: height,
  );
}

/// A selected symbol, from big and cropped by the tile ([compact] 0, as in
/// Figma 258:1795) to small, whole and centred above the name ([compact] 1,
/// as Hindu in 261:2118), scaled about the point the two share and clipped
/// to the tile. Values a little past 0 or 1 come from the spring.
///
/// Hindu's small Om is designed: it is drawn scaled up to the big one
/// (46.9% × 47.5% apart), crossing over from the designed big art near 0.
/// The others have no small design: their whole symbol (the tile's art with
/// its crop removed, `full/`) shrinks to the small Om's size and centre,
/// in the brand gradient at the art's 20%.
class _SymbolMorph extends StatelessWidget {
  const _SymbolMorph(this.religion, this.compact);

  final AppReligion religion;
  final double compact;

  /// (asset, its size, where its top-left sits in the tile, scale when
  /// big, scale when small, fixed point). The `full/` art's drawing area
  /// covers the whole symbol (the tile's art reaches past the tile), so
  /// nothing of it is cut off once it is small.
  static const _specs = {
    AppReligion.hindu: (
      'hindu_selected',
      Size(174, 173),
      Offset.zero,
      Offset(1 / 0.4688, 1 / 0.4747),
      Offset(1, 1),
      Offset(93.05, 51.40),
    ),
    AppReligion.islam: (
      'full/islam',
      Size(219, 218),
      Offset(-4, -5),
      Offset(1, 1),
      Offset(0.4291, 0.4291),
      Offset(71.53, 51.84),
    ),
    AppReligion.christian: (
      'full/christian',
      Size(179, 257),
      Offset(-2, -2),
      Offset(1, 1),
      Offset(0.3715, 0.3715),
      Offset(85.35, 43.28),
    ),
    AppReligion.jain: (
      'full/jain',
      Size(180, 248),
      Offset(-1, -5),
      Offset(1, 1),
      Offset(0.3868, 0.3868),
      Offset(84.48, 45.68),
    ),
    AppReligion.buddhist: (
      'full/buddhist',
      Size(240, 240),
      Offset(-33, -2),
      Offset(1, 1),
      Offset(0.3898, 0.3898),
      Offset(85.61, 46.22),
    ),
    AppReligion.sikh: (
      'full/sikh',
      Size(181, 217),
      Offset(-4, -2),
      Offset(1, 1),
      Offset(0.4413, 0.4413),
      Offset(85.87, 48.69),
    ),
    AppReligion.all: (
      'full/all',
      Size(111, 111),
      Offset(32, 17),
      Offset(1, 1),
      // Already whole: shrunk to the others' visual weight (~65 square).
      Offset(0.62, 0.62),
      Offset(83.95, 76.97),
    ),
  };

  @override
  Widget build(BuildContext context) {
    final (asset, size, origin, big, small, anchor) = _specs[religion]!;
    final k = compact;
    final sx = big.dx + (small.dx - big.dx) * k;
    final sy = big.dy + (small.dy - big.dy) * k;
    final hindu = religion == AppReligion.hindu;
    Widget art = _Svg(asset, size.width, size.height);
    if (!hindu) {
      // Solid white art → the brand gradient (purple right → peach left,
      // as on the small Om), at the tile art's 20%.
      art = Opacity(
        opacity: 0.2,
        child: ShaderMask(
          blendMode: BlendMode.srcIn,
          shaderCallback: (b) => const LinearGradient(
            begin: Alignment.centerRight,
            end: Alignment.centerLeft,
            colors: [
              AppColors.brandPurple,
              AppColors.brandPink,
              Color(0xFFF3B178),
            ],
            stops: [0, 0.536458, 1],
          ).createShader(b),
          child: art,
        ),
      );
    }
    final morph = ClipRRect(
      borderRadius: BorderRadius.circular(32),
      child: OverflowBox(
        alignment: Alignment.topLeft,
        minWidth: size.width,
        maxWidth: size.width,
        minHeight: size.height,
        maxHeight: size.height,
        child: Transform(
          transform: Matrix4.identity()
            ..translateByDouble(anchor.dx, anchor.dy, 0, 1)
            ..scaleByDouble(sx, sy, 1, 1)
            ..translateByDouble(-anchor.dx, -anchor.dy, 0, 1)
            ..translateByDouble(origin.dx, origin.dy, 0, 1),
          child: art,
        ),
      ),
    );
    if (!hindu) return morph;
    final swap = (k * 6).clamp(0.0, 1.0);
    return Stack(
      fit: StackFit.expand,
      children: [
        if (swap < 1)
          Opacity(opacity: 1 - swap, child: const _Svg('hindu', 174, 173)),
        if (swap > 0) Opacity(opacity: swap, child: morph),
      ],
    );
  }
}
