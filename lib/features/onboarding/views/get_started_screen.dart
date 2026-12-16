import 'dart:math' as math;
import 'dart:ui' show ImageFilter;

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:get/get.dart';

import '../../../core/design/craft_theme.dart';
import '../../../shared/widgets/designer/common.dart';
import '../../../shared/widgets/designer/splash_gate.dart';

class GetStartedScreen extends StatefulWidget {
  const GetStartedScreen({super.key, required this.onContinue});

  final VoidCallback onContinue;

  static const frameH = 956.0;

  /// Decodes every picture of the screen ahead of time.
  static void precache(BuildContext context) {
    final names = {
      for (final c in _columns)
        for (final t in c) t.$3,
    };
    for (final n in names) {
      precacheImage(AssetImage('assets/images/onboarding/o_$n.jpg'), context);
    }
    precacheImage(
      const AssetImage('assets/images/onboarding/emblem.png'),
      context,
    );
  }

  /// The columns are turned 19.51° about the frame's top-left corner (the
  /// design's mask group sits 3 px above it).
  static const _tilt = 19.51 * math.pi / 180;
  // The whole poster group sits 49.78 px right and 34 px lower than the
  // corner (updated design).
  static const _origin = Offset(49.78, 31);

  /// Where the entrance starts (Figma "Get Started 1"): the same tilted
  /// columns, 1.667x larger (195 → 325.02 wide), filling the screen.
  static const _startScale = 325.017 / 195;

  /// Sideways offset of the zoomed-in view (across the columns) and the
  /// extra turn it starts with; both settle as it zooms out.
  static const _startSlide = Offset(-94.7, -33.5);
  static const _startTurn = 5 * math.pi / 180;

  /// Distance between a column's first and last tile tops' loop, and the
  /// gap between a column's last tile and its first (repeated).
  static const _period = 2338.0;

  /// Drift in design px per second: thrown very fast while zoomed in at
  /// the start, then gliding down to slow like a frisbee.
  static const _speed = 22.0;
  static const _fastSpeed = 1500.0;

  /// Left edge of each column in the tilted frame (tile width 195).
  static const _lefts = [-51.5, 153.5, 357.9, 562.9];

  /// Where the first tile of each column starts in the tilted frame.
  static const _tops = [-242.74, -242.74, -240.4, -240.4];

  /// Per column (top to bottom): tile top (from the first), height, image.
  static const _columns = <List<(double, double, String)>>[
    [
      (0, 310, '9c048'),
      (322, 240, 'bff51'),
      (570, 310, '34b8b'),
      (888, 270, '5d22e'),
      (1170, 310, '66648'),
      (1492, 240, '97d4d'),
      (1740, 310, '4f3d3'),
      (2058, 270, '88d2f'),
    ],
    [
      (0, 240, '3e35d'),
      (252, 279, '6b6d5'),
      (540, 270, 'f3dd5'),
      (819, 339, 'df769'),
      (1170, 240, 'b0fb4'),
      (1422, 279, '51f61'),
      (1710, 270, 'a2514'),
      (1989, 339, 'aac2c'),
    ],
    [
      (0, 310, '9c048'),
      (322, 240, '97d4d'),
      (570, 310, '4f3d3'),
      (888, 270, '88d2f'),
      (1170, 310, '66648'),
      (1492, 240, '34b8b'),
      (1740, 310, 'bff51'),
      (2058, 270, '5d22e'),
    ],
    [
      (0, 240, '51f61'),
      (252, 279, '3e35d'),
      (540, 270, 'df769'),
      (819, 339, 'aac2c'),
      (1170, 240, 'b0fb4'),
      (1422, 279, 'f3dd5'),
      (1710, 270, '6b6d5'),
      (1989, 339, 'a2514'),
    ],
  ];

  /// Columns 1 and 3 drift up, 2 and 4 down.
  static const _up = [true, false, true, false];

  @override
  State<GetStartedScreen> createState() => _GetStartedScreenState();
}

class _GetStartedScreenState extends State<GetStartedScreen>
    with TickerProviderStateMixin {
  /// How far the columns have scrolled (design px), and the ticker that
  /// moves them: fast while zoomed in, easing to slow as they zoom out.
  /// Each list's own position (px along it, in its tilted frame,
  /// wrapping every period): driven by the shared automatic scroll, or by
  /// a finger on that list alone.
  final _pos = List.generate(4, (_) => ValueNotifier<double>(0));

  /// Per list: held by a finger; the fling left after a swipe (px/s,
  /// easing off); how far the automatic scroll is back (0..1 after a
  /// release, eased in so the hand-back has no jump).
  final _held = List.filled(4, false);
  final _fling = List.filled(4, 0.0);
  final _auto = List.filled(4, 1.0);
  final _tracker = List<VelocityTracker?>.filled(4, null);
  final _lastY = List.filled(4, 0.0);

  /// Per list: the card last under the finger's line, for a tick each
  /// time the next card passes it (while dragging only), and when the
  /// last tick was.
  final _card = List.filled(4, -1);
  final _tickAt = List.filled(4, Duration.zero);

  /// One clock for every tick, dragging or gliding.
  final _hapticClock = Stopwatch()..start();

  /// Below this a released list's glide is too slow to tick (px/s): the
  /// ticks fade out with the glide and never come from the auto-scroll.
  static const _tickFloor = 140.0;

  /// A tick if the card under list [i]'s touch line changed: one per card
  /// that passes, so they come fast while it moves fast and slow down as
  /// it slows, in step with the cards.
  void _tickCard(int i) {
    final card = _cardAt(i, _lastY[i]);
    if (card == _card[i]) return;
    _card[i] = card;
    final now = _hapticClock.elapsed;
    if (now - _tickAt[i] < const Duration(milliseconds: 40)) return;
    _tickAt[i] = now;
    HapticFeedback.lightImpact();
  }

  /// Which card of list [i] is at [y] in the list's frame.
  int _cardAt(int i, double y) {
    const p = GetStartedScreen._period;
    final at = (y - (_pos[i].value - p)) % p;
    final tiles = GetStartedScreen._columns[i];
    var k = 0;
    for (var j = 0; j < tiles.length; j++) {
      if (tiles[j].$1 <= at) k = j;
    }
    return k;
  }

  /// How fast a fling eases off (per second) and how long the automatic
  /// scroll takes to come back after a release.
  static const _friction = 2.6;
  static const _autoBackS = 0.9;

  late final Ticker _drift = createTicker(_tick);
  Duration _last = Duration.zero;

  void _grab(int i, DragStartDetails d) {
    if (_exit.value > 0) return;
    _held[i] = true;
    _fling[i] = 0;
    _auto[i] = 0;
    _lastY[i] = d.localPosition.dy;
    _card[i] = _cardAt(i, d.localPosition.dy);
    // Felt as the list is caught.
    HapticFeedback.mediumImpact();
    _tracker[i] = VelocityTracker.withKind(d.kind ?? PointerDeviceKind.touch)
      ..addPosition(d.sourceTimeStamp ?? Duration.zero, d.localPosition);
  }

  void _drag(int i, DragUpdateDetails d) {
    if (!_held[i]) return;
    // Follows the finger exactly, in the list's own (tilted, zoomed)
    // frame.
    final dy = d.localPosition.dy - _lastY[i];
    _lastY[i] = d.localPosition.dy;
    _pos[i].value = (_pos[i].value + dy) % GetStartedScreen._period;
    // A tick as each card slides past the finger, like a detent.
    _tickCard(i);
    if (d.sourceTimeStamp != null) {
      _tracker[i]?.addPosition(d.sourceTimeStamp!, d.localPosition);
    }
  }

  void _release(int i, [DragEndDetails? d]) {
    if (!_held[i]) return;
    _held[i] = false;
    final v = _tracker[i]?.getVelocity().pixelsPerSecond.dy ?? 0;
    // The faster the swipe, the faster it carries on.
    _fling[i] = v.clamp(-7000.0, 7000.0);
    _tracker[i] = null;
  }

  void _tick(Duration elapsed) {
    final dt = (elapsed - _last).inMicroseconds / 1e6;
    _last = elapsed;
    final speed = _speedNow();
    final ease = math.exp(-_friction * dt);
    for (var i = 0; i < 4; i++) {
      if (_held[i]) continue;
      if (_auto[i] < 1) _auto[i] = math.min(1, _auto[i] + dt / _autoBackS);
      _fling[i] *= ease;
      if (_fling[i].abs() < 1) _fling[i] = 0;
      final dir = GetStartedScreen._up[i] ? -1.0 : 1.0;
      final auto = Curves.easeInOut.transform(_auto[i]);
      _pos[i].value =
          (_pos[i].value + (dir * speed * auto + _fling[i]) * dt) %
          GetStartedScreen._period;
      // The glide after a swipe keeps ticking, card by card, slowing
      // with it until it is too slow to feel.
      if (_fling[i].abs() > _tickFloor) _tickCard(i);
    }
  }

  /// Full speed while zoomed in, then slowing like a frisbee: quickly at
  /// first, then a long, gentle glide down to the resting drift.
  double _speedNow() {
    final glide = _at(_glide, Curves.easeOutCubic);
    final base =
        GetStartedScreen._fastSpeed +
        (GetStartedScreen._speed - GetStartedScreen._fastSpeed) * glide;
    if (_exit.value == 0) return base;
    // On Next, like screen 1 in reverse: the drift eases almost to a stop
    // (a breath in), then the lists whip away up and down at screen 1's
    // speed, staying fast through the fade.
    final burst = _ex(160, 820, const Cubic(0.55, 0, 0.25, 1));
    final hold = _ex(0, 200, Curves.easeOutCubic) * (1 - burst);
    return base * (1 - 0.7 * hold) +
        (GetStartedScreen._fastSpeed - base) * burst;
  }

  /// Motion blur along the columns, following the speed.
  double _motionBlur() {
    // Nothing to blur while hidden under the splash.
    if (_intro.value == 0) return 0;
    final v =
        (_speedNow() - GetStartedScreen._speed) /
        (GetStartedScreen._fastSpeed - GetStartedScreen._speed);
    return _maxBlur * v.clamp(0.0, 1.0);
  }

  bool _still = false;

  /// The entrance, one timeline for everything (ms):
  /// the posters fade in over 1 s, zoomed in and filling the screen,
  /// flying past very fast with motion blur (Figma "Get Started 1"); then
  /// they zoom out quickly into the layout ("Get Started"), the fade to
  /// black sweeping in and the scrolling gliding down like a frisbee, while the brand,
  /// headline and blurb rise in one after another and the arrow button
  /// arrives last.
  late final AnimationController _intro = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: _introMs),
  );

  /// The exit, on Next (ms): for the first second the scrolling slows
  /// while the posters blur fast and spin away like a frisbee, shrinking
  /// a little; the brand, text and button fade out first. Then Get Started
  /// fades out (the gate) as Home rises in, the spin carrying on through
  /// the fade so nothing stops abruptly.
  late final AnimationController _exit = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: _exitMs),
  )..addListener(_onExit);
  static const _exitMs = 1400;

  /// How far the posters spin on Next (rad) and the spin's blur.
  static const _spinTurn = -0.2 * math.pi;
  static const _spinBlur = 2.5;
  static const _exitHandOver = 600.0;
  bool _handedOver = false;

  /// Exit time in ms.
  double get _exitAt => _exit.value * _exitMs;

  /// Entrance and exit together, for everything that moves with both.
  late final Listenable _motion = Listenable.merge([_intro, _exit]);

  /// How much the brand, text and button have faded out on Next.
  double get _uiGone => _ex(0, 320, Curves.easeOutCubic);

  void _onExit() {
    if (!_handedOver && _exitAt >= _exitHandOver) {
      _handedOver = true;
      widget.onContinue();
    }
  }

  void _leave() {
    if (_exit.isAnimating || _handedOver) return;
    HapticFeedback.lightImpact();
    if (_still) {
      _handedOver = true;
      widget.onContinue();
      return;
    }
    _exit.forward();
  }

  /// Exit progress 0..1 over [from]..[to] ms, through [curve].
  double _ex(double from, double to, Curve curve) =>
      curve.transform(((_exitAt - from) / (to - from)).clamp(0.0, 1.0));
  static const _introMs = 2700;
  static const _fadeIn = (0.0, 1300.0);
  static const _glide = (700.0, 2400.0);
  static const _settle = (900.0, 2300.0);
  static const _brand = (1500.0, 2300.0);
  static const _title = (1600.0, 2400.0);
  static const _blurb = (1700.0, 2500.0);
  static const _cta = (1900.0, 2700.0);

  /// Motion blur at full speed (along the columns).
  static const _maxBlur = 14.0;

  /// How far the text starts below its place.
  static const _rise = 40.0;

  /// Progress 0..1 of a step of [_intro], through [curve].
  double _at((double, double) step, [Curve curve = Curves.easeOutCubic]) {
    final ms = _intro.value * _introMs;
    final t = ((ms - step.$1) / (step.$2 - step.$1)).clamp(0.0, 1.0);
    return curve.transform(t);
  }

  @override
  void initState() {
    super.initState();
    // Starts as the splash hands over (straight away without a splash).
    if (SplashGate.clock.value < 0) {
      SplashGate.clock.addListener(_onSplash);
    } else {
      _start();
    }
  }

  void _onSplash() {
    if (SplashGate.clock.value < 0) return;
    SplashGate.clock.removeListener(_onSplash);
    _start();
  }

  void _start() {
    if (!mounted) return;
    if (_still) {
      _intro.value = 1;
    } else {
      _intro.forward();
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Honour the system's "remove animations".
    _still = MediaQuery.disableAnimationsOf(context);
    if (_still) {
      if (_drift.isActive) _drift.stop();
      if (_intro.isAnimating) _intro.value = 1;
    } else if (!_drift.isActive) {
      _last = Duration.zero;
      _drift.start();
    }
  }

  @override
  void dispose() {
    SplashGate.clock.removeListener(_onSplash);
    _intro.dispose();
    _exit.dispose();
    _drift.dispose();
    for (final p in _pos) {
      p.dispose();
    }
    super.dispose();
  }

  /// [child] rising [_rise] px into place and fading in over [step].
  Widget _riseIn((double, double) step, Widget child) {
    return AnimatedBuilder(
      animation: _motion,
      child: child,
      builder: (context, child) {
        final k = _at(step);
        final fade = _at(step, const Interval(0, 0.7, curve: Curves.easeOut));
        // On Next: fading out and drifting up in reading order (brand,
        // headline, then subtitle), each a beat after the one above.
        final delay = step == _brand
            ? 0.0
            : step == _title
            ? 70.0
            : 140.0;
        final gone = _ex(delay, delay + 420, Curves.easeInOutCubic);
        return Opacity(
          opacity: fade * (1 - gone),
          child: Transform.translate(
            offset: Offset(0, _rise * (1 - k) - 28 * gone),
            child: child,
          ),
        );
      },
    );
  }

  late final List<Widget> _lists = [for (var i = 0; i < 4; i++) _column(i)];

  Widget _column(int i) {
    final tiles = GetStartedScreen._columns[i];
    Widget run(double dy) => Positioned(
      left: 0,
      top: dy,
      width: 195,
      height: GetStartedScreen._period,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          for (final (top, h, img) in tiles)
            Positioned(
              left: 0,
              top: top,
              width: 195,
              height: h,
              child: ClipRRect(
                borderRadius: BorderRadius.circular(25),
                child: Image.asset(
                  'assets/images/onboarding/o_$img.jpg',
                  fit: BoxFit.cover,
                  cacheWidth: 480,
                  filterQuality: FilterQuality.medium,
                ),
              ),
            ),
        ],
      ),
    );
    return AnimatedBuilder(
      animation: _pos[i],
      // Two copies one period apart: the column loops without a seam.
      // Recorded once; scrolling only moves the layer.
      child: RepaintBoundary(
        child: Stack(
          clipBehavior: Clip.none,
          children: [run(0), run(GetStartedScreen._period)],
        ),
      ),
      builder: (context, child) {
        return Transform.translate(
          offset: Offset(0, _pos[i].value - GetStartedScreen._period),
          child: child,
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      color: Colors.black,
      child: LayoutBuilder(
        builder: (context, box) {
          final h = box.maxHeight;
          // Everything below the posters keeps its distance from the
          // bottom edge, as in the 956 px design.
          final dy = h - GetStartedScreen.frameH;
          return Stack(
            clipBehavior: Clip.hardEdge,
            children: [
              // The screen is black, so the fade-out mask and the fade-in
              // are drawn as black on top: same look as masking the
              // posters, without an offscreen layer every frame (smooth
              // on Android too).
              const GlowBackground(centre: Offset(220.09, -98.906)),
              Positioned.fill(child: RepaintBoundary(child: _posters())),
              Positioned.fill(child: IgnorePointer(child: _fadeMask())),
              // Below the posters' fade, where they are fully faded.
              GlowBackground(centre: Offset(218.09, 1082.094 + dy)),
              // Glows and posters fade in together from black (the fast
              // first screen), smoothly over 1.3 s.
              Positioned.fill(
                child: IgnorePointer(
                  child: AnimatedBuilder(
                    animation: _intro,
                    builder: (context, _) {
                      final fade = _intro.value == 0
                          ? 0.0
                          : _at(_fadeIn, Curves.easeInOutSine);
                      if (fade >= 1) return const SizedBox.shrink();
                      return ColoredBox(
                        color: Color.fromRGBO(0, 0, 0, 1 - fade),
                      );
                    },
                  ),
                ),
              ),
              // The text never takes a touch: the lists under it scroll.
              Positioned.fill(
                child: SafeArea(
                  child: Padding(
                    padding: EdgeInsets.fromLTRB(
                      22.w,
                      16.h,
                      22.w,
                      20.h.clamp(12.0, 28.0),
                    ),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.end,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        IgnorePointer(
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: _texts(),
                          ),
                        ),
                        SizedBox(height: 16.h.clamp(10.0, 24.0)),
                        Align(
                          alignment: Alignment.centerRight,
                          child: _button(),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  /// The posters' fade to black towards the bottom-left (design mask:
  /// opaque at the top right to transparent at 69.7% of its diagonal),
  /// drawn as black over them. Absent at first (full screen), sweeping in
  /// as they zoom out.
  Widget _fadeMask() {
    return AnimatedBuilder(
      animation: _intro,
      builder: (context, _) {
        final k = _at(_settle, const Cubic(0.3, 1.2, 0.35, 1)).clamp(0.0, 1.0);
        if (k <= 0) return const SizedBox.shrink();
        return DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: const FractionalOffset(1, -22.5 / 959),
              end: const FractionalOffset(28.1918 / 440, 990.098 / 959),
              colors: [const Color(0x00000000), Color.fromRGBO(0, 0, 0, k)],
              stops: const [0, 0.697236],
            ),
          ),
        );
      },
    );
  }

  /// The tilted columns, scrolling, zooming out during the entrance.
  Widget _posters() {
    return AnimatedBuilder(
      animation: _motion,
      child: _columnsStack(),
      builder: (context, child) {
        // The zoom: fast out of the zoomed-in view, overshooting a touch
        // below size and settling back, round the middle of the screen.
        final z = _at(_settle, const Cubic(0.3, 1.2, 0.35, 1));
        // The drift and the turn settle smoothly with it.
        final e = _at(_settle, Curves.easeOutCubic);
        // Zoomed in (Figma "Get Started 1"), zooming out into the layout
        // ("Get Started") round the screen's middle, sliding across a
        // little and turning the last few degrees as it lands; always
        // scrolling.
        final c = MediaQuery.sizeOf(context).center(Offset.zero);
        final scale =
            GetStartedScreen._startScale +
            (1 - GetStartedScreen._startScale) * z;
        final slide = GetStartedScreen._startSlide * (1 - e);
        final m = Matrix4.identity()
          ..translateByDouble(c.dx + slide.dx, c.dy + slide.dy, 0, 1)
          ..scaleByDouble(scale, scale, 1, 1)
          ..translateByDouble(-c.dx, -c.dy, 0, 1)
          ..translateByDouble(
            GetStartedScreen._origin.dx,
            GetStartedScreen._origin.dy,
            0,
            1,
          )
          ..rotateZ(
            GetStartedScreen._tilt + GetStartedScreen._startTurn * (1 - e),
          );
        // On Next: the frisbee. Spinning away round the screen's middle,
        // picking up speed and carrying on through the fade, shrinking a
        // little as it goes.
        if (_exit.value > 0) {
          final spin = _ex(
            120,
            _exitMs.toDouble(),
            const Cubic(0.5, 0, 0.6, 1),
          );
          final away =
              1 - 0.12 * _ex(0, _exitMs.toDouble(), Curves.easeInCubic);
          final throwM = Matrix4.identity()
            ..translateByDouble(c.dx, c.dy, 0, 1)
            ..rotateZ(_spinTurn * spin)
            ..scaleByDouble(away, away, 1, 1)
            ..translateByDouble(-c.dx, -c.dy, 0, 1);
          m.setFrom(throwM.multiplied(m));
        }
        // Motion blur follows the scrolling speed (as on screen 1), plus a
        // light all-round blur from the spin.
        final throwBlur = _spinBlur * _ex(160, 820, Curves.easeInOutCubic);
        final blur = _motionBlur();
        Widget posters = ClipRect(
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              Positioned(
                left: 0,
                top: 0,
                child: Transform(transform: m, child: child),
              ),
            ],
          ),
        );
        // Motion blur along the (tilted) columns: mostly vertical, a little
        // across. Applied to the clipped screen only, so it costs
        // one screen of pixels, not the whole column strip.
        if (blur > 0.05 || throwBlur > 0.05) {
          posters = ImageFiltered(
            imageFilter: ImageFilter.blur(
              sigmaX: math.max(blur * 0.12, throwBlur),
              sigmaY: math.max(
                blur * math.cos(GetStartedScreen._tilt),
                throwBlur,
              ),
              tileMode: TileMode.clamp,
            ),
            child: posters,
          );
        }
        return posters;
      },
    );
  }

  /// The four columns in the tilted frame's own coordinates.
  Widget _columnsStack() {
    // Laid out [pad] in from the frame's origin and moved back, so every
    // list sits inside its parent's bounds and can be touched.
    const pad = 400.0;
    return Transform.translate(
      offset: const Offset(-pad, -pad),
      child: SizedBox(
        width: 562.9 + 195 + 2 * pad,
        height: GetStartedScreen._period + 2 * pad,
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            for (var i = 0; i < 4; i++)
              Positioned(
                left: GetStartedScreen._lefts[i] + pad,
                top: GetStartedScreen._tops[i] + pad,
                width: 195,
                height: GetStartedScreen._period,
                // Each list answers only its own finger.
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onVerticalDragStart: (d) => _grab(i, d),
                  onVerticalDragUpdate: (d) => _drag(i, d),
                  onVerticalDragEnd: (d) => _release(i, d),
                  onVerticalDragCancel: () => _release(i),
                  child: _lists[i],
                ),
              ),
          ],
        ),
      ),
    );
  }

  List<Widget> _texts() {
    final logoSize = 50.4.r.clamp(38.0, 50.4);
    return [
      _riseIn(
        _brand,
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            SizedBox(
              width: logoSize,
              height: logoSize,
              child: Image.asset('assets/images/onboarding/emblem.png'),
            ),
            SizedBox(width: 6.w),
            GradientText(
              'CraftAI',
              gradient: AppGradients.wordmark,
              style: AppText.inter(
                size: 20.16.sp.clamp(16.0, 21.0),
                weight: FontWeight.w800,
              ),
            ),
          ],
        ),
      ),
      SizedBox(height: 10.h.clamp(6.0, 14.0)),
      _riseIn(
        _title,
        ShaderMask(
          blendMode: BlendMode.srcIn,
          shaderCallback: (r) => const LinearGradient(
            begin: Alignment.bottomCenter,
            end: Alignment.topCenter,
            colors: [Color(0xFFEBEBEB), Colors.white],
            stops: [0.373, 0.51],
          ).createShader(r),
          child: Text(
            'Create Something Amazing Today'.tr,
            style: AppText.inter(
              size: 40.sp.clamp(28.0, 40.0),
              weight: FontWeight.w800,
              height: 48 / 40,
            ),
          ),
        ),
      ),
      SizedBox(height: 12.h.clamp(8.0, 16.0)),
      ConstrainedBox(
        constraints: BoxConstraints(maxWidth: 327.w),
        child: _riseIn(
          _blurb,
          Text(
            'Bring your wildest ideas to life with AI and watch them become stunning images and videos in seconds.'
                .tr,
            style: AppText.inter(
              size: 16.sp.clamp(13.5, 16.0),
              weight: FontWeight.w300,
              height: 23 / 16,
            ),
          ),
        ),
      ),
    ];
  }

  Widget _button() {
    final btnSize = 74.r.clamp(58.0, 74.0);
    return SizedBox(
      width: btnSize,
      height: btnSize,
      child: AnimatedBuilder(
        animation: _motion,
        builder: (context, child) {
          // Grows in with a soft settle, rising a little as it fades in;
          // on Next it presses in and fades with the text.
          final k = _at(_cta, const Cubic(0.34, 1.36, 0.64, 1));
          final fade = _at(_cta, const Interval(0, 0.6, curve: Curves.easeOut));
          final gone = _uiGone;
          return IgnorePointer(
            ignoring: fade < 0.5 || _exit.value > 0,
            child: Opacity(
              opacity: fade * (1 - gone),
              child: Transform.translate(
                offset: Offset(0, 16 * (1 - fade)),
                child: Transform.scale(
                  scale: (0.6 + 0.4 * k) * (1 - 0.15 * gone),
                  child: child,
                ),
              ),
            ),
          );
        },
        child: Semantics(
          button: true,
          label: 'Get started',
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: _leave,
            child: Stack(
              alignment: Alignment.center,
              children: [
                SvgPicture.asset(
                  'assets/images/onboarding/cta_circle.svg',
                  width: btnSize,
                  height: btnSize,
                ),
                Transform.rotate(
                  angle: math.pi / 2,
                  child: SvgPicture.asset(
                    'assets/images/onboarding/cta_arrow.svg',
                    width: btnSize * (24.6069 / 74),
                    height: btnSize * (30 / 74),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
