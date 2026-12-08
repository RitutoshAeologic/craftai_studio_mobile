import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/scheduler.dart';
import 'package:video_player/video_player.dart';

import '../../../core/design/craft_theme.dart';
import 'common.dart';

/// The launch splash (design: 440 × 956 frame): pure black with the brand
/// glow in the top-left and bottom-right corners, the logo animation video
/// (assets/videos/logo_animation.mp4) centred at its own aspect ratio with
/// the logo ~150 px wide, and the white "CraftAI" wordmark beneath it.
/// Everything is laid out in the design frame and scaled to the screen's
/// width; vertical places are kept as fractions of the screen's height.
///
/// It plays over [child] (Home):
///
/// 1. The video plays once, whole and muted (it never interrupts the
///    user's music). Until its first frame is ready the screen is plain
///    black, like the launch screen, so the hand-over is seamless. The
///    wordmark fades in as the logo forms.
/// 2. When the video ends, the black fades off while Home enters section
///    by section ([SplashEntrance]: header, headline, search, Trending
///    Ideas, chips, feed, nav bar), each rising and fading in [_step] ms
///    after the one before.
///
/// If the video can't be loaded or stalls, Home is shown anyway rather
/// than leaving the user on a black screen.
class SplashGate extends StatefulWidget {
  const SplashGate({
    super.key,
    required this.child,
    this.enabled = true,
    this.onVideoEnded,
  });

  final Widget child;

  /// False skips the splash (tests).
  final bool enabled;

  /// Optional callback invoked when the splash video finishes playing.
  final VoidCallback? onVideoEnded;

  /// On Home's header wordmark.
  static final wordmarkKey = GlobalKey(debugLabel: 'home wordmark');

  static const video = 'assets/videos/logo_animation.mp4';

  /// The video's own aspect ratio, used until it reports its size.
  static const videoAspect = 1920 / 1080;

  /// Longest wait for the video to load before going to Home without it.
  static const loadTimeout = Duration(seconds: 6);

  /// Extra time allowed past the video's length for stutters before
  /// going to Home regardless.
  static const stallGrace = Duration(seconds: 4);

  /// The black fading off Home after the video.
  static const fadeOut = Duration(milliseconds: 600);

  /// Playback speed of the video.
  static const speed = 1.5;

  /// The video fades in over its first this many ms of video time (200 ms
  /// at 1.5×); it ends on its last frame, without fading.
  static const videoFade = 300.0;

  /// The video is paused this many ms (video time) before its end, on its
  /// last frames, so that frame stays on screen.
  static const _holdAt = 70.0;

  /// Starts loading the video before the first frame (call from main), so
  /// it is ready to play as soon as the splash shows.
  static void preload() {
    if (fakeVideo != null || _preload != null) return;
    final v = VideoPlayerController.asset(
      video,
      videoPlayerOptions: VideoPlayerOptions(mixWithOthers: true),
    );
    _preload = (v, v.initialize());
  }

  static (VideoPlayerController, Future<void>)? _preload;

  /// The wordmark fades in as the logo forms (video time, ms).
  static const wordIn = 1300.0, wordInEnd = 2000.0;

  // ── Composition, in the 440 × 956 design frame ──
  static const frameW = 440.0, frameH = 955.5;

  /// The video's width on screen: its finished logo (840 of its 1920 px)
  /// then measures 149.5 px, as designed.
  static const videoW = 341.7;

  /// The logo's middle: 46.77% down the screen. The logo sits 3.6 px
  /// above the video's middle and ends 62.3 px below it.
  static const logoMiddle = 446.9 / frameH;
  static const logoAboveMiddle = 3.6, logoBelowMiddle = 62.3;

  /// "CraftAI": 155.3 px wide, its capitals' top 33.4 px under the logo.
  static const wordW = 155.3, wordGap = 33.4;

  /// Inter's capital height, as a fraction of the font size.
  static const _capHeight = 0.727;

  /// Corner glows (centres of the design's 516 px rotated boxes).
  static const _topGlow = Offset(-41.906, 7.094);
  static const _bottomGlow = Offset(458.094 - 440, 987.094 - 956);

  /// Replaces the video in tests (no video plugin there): the splash
  /// shows a black 16:9 box and "plays" for this long.
  @visibleForTesting
  static Duration? fakeVideo;

  /// Home's sections: the first starts rising as the video ends, each
  /// next one [_step] later, each taking [_enter].
  static const _step = 55.0, _enter = 650.0;

  /// Milliseconds since the video ended, for [SplashEntrance]; negative
  /// while it plays and infinite once the splash is over (or skipped), so
  /// everything rests in place.
  static final clock = ValueNotifier<double>(double.infinity);

  /// Entrance progress 0..1 of Home section [order] at [ms].
  static double entrance(int order, double ms) {
    final a = order * _step;
    return curve.transform(((ms - a) / _enter).clamp(0.0, 1.0));
  }

  /// The one curve of the transition.
  static const curve = Cubic(0.65, 0, 0.35, 1);

  /// How far below its place each Home section starts its rise.
  static const rise = 56.0;

  /// When the last Home section has settled.
  static double get _settled => 6 * _step + _enter;

  @override
  State<SplashGate> createState() => _SplashGateState();
}

class _SplashGateState extends State<SplashGate> with TickerProviderStateMixin {
  VideoPlayerController? _video;
  bool _done = false;
  bool _ending = false;

  /// Video time shown (ms), for the fades. Counted from the moment play
  /// starts, at [SplashGate.speed] (the player reports its position too
  /// rarely for smooth fades).
  final _videoMs = ValueNotifier<double>(0);

  /// Video length (ms of video time).
  double _videoLength = 0;

  /// Counts [_videoMs] while the video plays.
  Ticker? _play;

  /// A position query to the player is in flight.
  bool _asking = false;

  /// Fake playback (tests).
  Ticker? _fake;

  /// The hand-over: ms since the video ended.
  Ticker? _out;
  Timer? _watchdog;

  @override
  void initState() {
    super.initState();
    if (!widget.enabled) {
      _done = true;
      return;
    }
    AppHeader.splashReveal.value = 0;
    AppHeader.splashMark.value = 0;
    SplashGate.clock.value = -1;
    final fake = SplashGate.fakeVideo;
    if (fake != null) {
      _videoLength = fake.inMicroseconds / 1000;
      _fake = createTicker((elapsed) {
        _videoMs.value = elapsed.inMicroseconds / 1000 * SplashGate.speed;
        if (_videoMs.value >= _videoLength) _end();
      })..start();
    } else {
      _load();
    }
  }

  Future<void> _load() async {
    SplashGate.preload();
    final (v, loading) = SplashGate._preload!;
    SplashGate._preload = null;
    _video = v;
    _watchdog = Timer(SplashGate.loadTimeout, () {
      if (!v.value.isInitialized) {
        debugPrint('Splash: video not ready in time');
        _end();
      }
    });
    try {
      await loading;
      if (!mounted || _ending) return;
      await v.setVolume(0);
      await v.setLooping(false);
      await v.setPlaybackSpeed(SplashGate.speed);
      v.addListener(_onVideo);
      _videoLength = v.value.duration.inMicroseconds / 1000;
      _watchdog?.cancel();
      _watchdog = Timer(
        v.value.duration * (1 / SplashGate.speed) + SplashGate.stallGrace,
        () {
          debugPrint('Splash: video stalled');
          _end();
        },
      );
      setState(() {}); // its real size
      await v.play();
      if (!mounted || _ending) return;
      _play = createTicker((elapsed) {
        _videoMs.value = math.min(
          elapsed.inMicroseconds / 1000 * SplashGate.speed,
          _videoLength,
        );
        // Near the end, ask the player where it really is, and stop on the
        // last frame ourselves: letting it complete makes the plugin seek
        // to the very end, where Android shows no frame (the logo would
        // vanish before the hand-over).
        if (_videoMs.value >= _videoLength - 500 && !_asking) {
          _asking = true;
          v.position.then((p) {
            _asking = false;
            if (_ending || p == null) return;
            if (p.inMicroseconds / 1000 >= _videoLength - SplashGate._holdAt) {
              v.pause();
              _end();
            }
          });
        }
      })..start();
    } catch (e) {
      debugPrint('Splash: video failed: $e');
      _end();
    }
  }

  void _onVideo() {
    final v = _video!.value;
    final atEnd =
        v.isCompleted ||
        (v.duration > Duration.zero &&
            !v.isPlaying &&
            v.position >= v.duration - const Duration(milliseconds: 40));
    if (atEnd) _end();
  }

  /// The video has finished (or can't play): fade to Home.
  void _end() {
    if (_ending || !mounted) return;
    _ending = true;
    _watchdog?.cancel();
    _fake?.dispose();
    _fake = null;
    _play?.dispose();
    _play = null;
    _videoMs.value = _videoLength;
    // The header's wordmark and "Studio" enter with the header.
    AppHeader.splashMark.value = 1;
    AppHeader.splashReveal.value = 1;
    SplashGate.clock.value = 0;
    _out = createTicker((elapsed) {
      final ms = elapsed.inMicroseconds / 1000;
      final total = math.max(
        SplashGate._settled,
        SplashGate.fadeOut.inMilliseconds.toDouble(),
      );
      if (ms >= total) {
        _finish();
      } else {
        SplashGate.clock.value = ms;
      }
    })..start();
  }

  void _finish() {
    _out?.dispose();
    _out = null;
    SplashGate.clock.value = double.infinity;
    _video?.removeListener(_onVideo);
    _video?.dispose();
    _video = null;
    if (mounted) setState(() => _done = true);
    widget.onVideoEnded?.call();
  }

  @override
  void dispose() {
    _watchdog?.cancel();
    _fake?.dispose();
    _play?.dispose();
    _out?.dispose();
    _video?.removeListener(_onVideo);
    _video?.dispose();
    _videoMs.dispose();
    if (!_done) {
      AppHeader.splashReveal.value = 1;
      AppHeader.splashMark.value = 1;
      SplashGate.clock.value = double.infinity;
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // Home keeps one fixed place in the tree, before, during and after the
    // splash, so it is never rebuilt at the hand-over. Its sections
    // animate themselves (SplashEntrance).
    final home = RepaintBoundary(child: widget.child);
    return Stack(
      children: [
        home,
        if (!_done)
          // Drawn above Home's Scaffold: without a Material of its own its
          // text would get Flutter's yellow "no Material" underline.
          Positioned.fill(
            child: Material(
              type: MaterialType.transparency,
              child: ValueListenableBuilder<double>(
                valueListenable: SplashGate.clock,
                builder: (context, ms, _) => _splash(context, ms),
              ),
            ),
          ),
      ],
    );
  }

  Widget _splash(BuildContext context, double ms) {
    // The black (and everything on it) fades off as Home rises.
    final cover = ms < 0
        ? 1.0
        : 1 -
              SplashGate.curve.transform(
                (ms / SplashGate.fadeOut.inMilliseconds).clamp(0.0, 1.0),
              );
    final size = MediaQuery.sizeOf(context);
    // Design px → screen: by width, but never so big the logo and text
    // don't fit the height.
    final k = math.min(
      size.width / SplashGate.frameW,
      size.height / SplashGate.frameH,
    );
    final v = _video;
    final ready = v != null && v.value.isInitialized;
    final aspect = ready && v.value.aspectRatio > 0
        ? v.value.aspectRatio
        : SplashGate.videoAspect;
    final w = SplashGate.videoW * k;
    final h = w / aspect;
    final logoMid = size.height * SplashGate.logoMiddle;
    final videoTop = logoMid + SplashGate.logoAboveMiddle * k - h / 2;
    final logoBottom =
        logoMid + (SplashGate.logoAboveMiddle + SplashGate.logoBelowMiddle) * k;

    // "CraftAI" sized to the design's width; placed by its capitals' top.
    final probe = TextPainter(
      text: TextSpan(text: 'CraftAI', style: _wordStyle(100)),
      textDirection: TextDirection.ltr,
      textScaler: TextScaler.noScaling,
    )..layout();
    final font = 100 * SplashGate.wordW * k / probe.width;
    final ascent100 = probe.computeLineMetrics().first.ascent;
    probe.dispose();
    final capTopInBox = (ascent100 - SplashGate._capHeight * 100) * font / 100;
    final wordTop = logoBottom + SplashGate.wordGap * k - capTopInBox;

    final wordmark = ValueListenableBuilder<double>(
      valueListenable: _videoMs,
      child: GradientText(
        'CraftAI',
        key: const ValueKey('splash wordmark'),
        // White, a touch greyer at the foot, as in the design.
        gradient: const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFFFFFFFF), Color(0xFFE6E6E6)],
        ),
        style: _wordStyle(font),
      ),
      builder: (context, t, child) {
        final p = Curves.easeOut.transform(
          ((t - SplashGate.wordIn) / (SplashGate.wordInEnd - SplashGate.wordIn))
              .clamp(0.0, 1.0),
        );
        return Opacity(
          opacity: math.max(p, 0.004),
          child: Transform.translate(
            offset: Offset(0, 10 * (1 - p)),
            child: child,
          ),
        );
      },
    );

    return IgnorePointer(
      ignoring: cover < 0.5,
      child: Opacity(
        opacity: cover.clamp(0.0, 1.0),
        child: ColoredBox(
          color: Colors.black,
          child: Stack(
            children: [
              const GlowBackground(centre: SplashGate._topGlow),
              GlowBackground(centre: size.bottomRight(SplashGate._bottomGlow)),
              Positioned(
                left: (size.width - w) / 2,
                top: videoTop,
                width: w,
                height: h,
                child: ValueListenableBuilder<double>(
                  key: const ValueKey('splash video'),
                  valueListenable: _videoMs,
                  child: ready ? VideoPlayer(v) : const SizedBox(),
                  // Fades in as it starts.
                  builder: (context, t, child) =>
                      Opacity(opacity: _videoOpacity(t), child: child),
                ),
              ),
              Positioned(
                left: 0,
                right: 0,
                top: wordTop,
                child: Center(child: wordmark),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// The video's opacity at video time [t] ms.
  double _videoOpacity(double t) {
    if (t <= 0 || _videoLength <= 0) return 0;
    return Curves.easeInOut.transform(
      (t / SplashGate.videoFade).clamp(0.0, 1.0),
    );
  }

  static TextStyle _wordStyle(double size) =>
      AppText.inter(size: size, weight: FontWeight.w800).copyWith(height: 1);
}

/// One of Home's sections entering after the splash: it rises
/// [SplashGate.rise] px and fades in, in turn ([order] 0 first).
///
/// The offset is applied when painting only, so layout and measurements
/// (Explore's sticky search bar, the header the wordmark lands on) always
/// see the resting place. Without [fade] it only rises: for frosted glass,
/// which must not be drawn inside an opacity layer.
class SplashEntrance extends StatelessWidget {
  const SplashEntrance({
    super.key,
    required this.order,
    required this.child,
    this.fade = true,
  });

  final int order;

  /// Fade in as well as rise. Off for anything containing glass: a
  /// BackdropFilter inside an opacity layer costs an offscreen pass every
  /// frame and isn't drawn reliably on every device (the splash cover
  /// fades over it instead).
  final bool fade;
  final Widget child;

  @override
  Widget build(BuildContext context) => ValueListenableBuilder<double>(
    valueListenable: SplashGate.clock,
    child: child,
    builder: (context, ms, child) {
      final p = SplashGate.entrance(order, ms);
      return _Entrance(
        dy: SplashGate.rise * (1 - p),
        opacity: fade ? p : 1,
        child: child,
      );
    },
  );
}

class _Entrance extends SingleChildRenderObjectWidget {
  const _Entrance({required this.dy, required this.opacity, super.child});

  final double dy;
  final double opacity;

  @override
  _RenderEntrance createRenderObject(BuildContext context) =>
      _RenderEntrance(dy, opacity);

  @override
  void updateRenderObject(BuildContext context, _RenderEntrance r) => r
    ..dy = dy
    ..opacity = opacity;
}

class _RenderEntrance extends RenderProxyBox {
  _RenderEntrance(this._dy, this._opacity);

  double _dy;
  set dy(double v) {
    if (v == _dy) return;
    _dy = v;
    markNeedsPaint();
  }

  double _opacity;
  set opacity(double v) {
    if (v == _opacity) return;
    final wasLayered = _opacity < 1;
    _opacity = v;
    if (wasLayered != (v < 1)) markNeedsCompositingBitsUpdate();
    markNeedsPaint();
  }

  @override
  bool get alwaysNeedsCompositing => child != null && _opacity < 1;

  @override
  void paint(PaintingContext context, Offset offset) {
    final child = this.child;
    if (child == null) return;
    final at = offset.translate(0, _dy);
    if (_opacity >= 1) {
      layer = null;
      context.paintChild(child, at);
      return;
    }
    if (_opacity <= 0) {
      layer = null;
      return;
    }
    layer = context.pushOpacity(
      at,
      (_opacity * 255).round(),
      (context, offset) => context.paintChild(child, offset),
      oldLayer: layer as OpacityLayer?,
    );
  }
}
