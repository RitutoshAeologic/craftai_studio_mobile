import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:video_player/video_player.dart';

import '../../../core/design/craft_theme.dart';
import 'common.dart';

/// The launch splash (design: 440 × 956 frame): pure black with the brand
/// glow in the top-left and bottom-right corners, `assets/videos/logo_animation.mp4`
/// centred at its own aspect ratio, and the white "CraftAI" wordmark beneath it.
///
/// Child mounting (`_showChild`) is deferred until the video finishes so
/// heavy app routes/controllers never block frame 1 while the video plays.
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

  /// Optional callback invoked when the splash finishes.
  final VoidCallback? onVideoEnded;

  /// On Home's header wordmark.
  static final wordmarkKey = GlobalKey(debugLabel: 'home wordmark');

  static const video = 'assets/videos/logo_animation.mp4';
  static const videoAspect = 1920 / 1080;
  static const loadTimeout = Duration(seconds: 5);
  static const stallGrace = Duration(seconds: 4);
  static const fadeOut = Duration(milliseconds: 600);
  static const speed = 1.5;
  static const videoFade = 300.0;
  static const _holdAt = 70.0;

  static const wordIn = 1300.0, wordInEnd = 2000.0;

  // ── Composition, in the 440 × 956 design frame ──
  static const frameW = 440.0, frameH = 955.5;
  static const videoW = 341.7;
  static const logoMiddle = 447 / 956;
  static const logoAboveMiddle = 3.6;
  static const logoBelowMiddle = 52.0;
  static const wordGap = 15.0;
  static const wordW = 113.0;
  static const _capHeight = 0.727;

  static const _topGlow = Offset(-41.906, 7.094);
  static const _bottomGlow = Offset(18.094, 31.094);

  /// Home entrance cadence ([SplashEntrance]).
  static const _step = 55.0;
  static const _span = 460.0;
  static const _lastOrder = 6;
  static const _settled = _lastOrder * _step + _span;
  static const rise = 24.0;
  static const curve = Curves.easeOutCubic;

  /// Milliseconds since the video ended, for [SplashEntrance]; negative
  /// while the video plays, `double.infinity` once settled.
  static final clock = ValueNotifier<double>(double.infinity);

  /// Progress 0..1 of section [order]'s entrance at [ms] past hand-over.
  static double entrance(int order, double ms) {
    if (ms < 0) return 0;
    if (ms.isInfinite) return 1;
    final start = order * _step;
    return curve.transform(((ms - start) / _span).clamp(0.0, 1.0));
  }

  /// Optional test hook for fake video playback duration.
  static Duration? fakeVideo;

  @override
  State<SplashGate> createState() => _SplashGateState();
}

class _SplashGateState extends State<SplashGate> with TickerProviderStateMixin {
  VideoPlayerController? _video;
  bool _done = false;
  bool _ending = false;
  bool _showChild = false;

  final _videoMs = ValueNotifier<double>(0);
  double _videoLength = 0;

  Ticker? _play;
  bool _asking = false;
  Ticker? _fake;
  Ticker? _out;
  Timer? _watchdog;

  @override
  void initState() {
    super.initState();
    if (!widget.enabled) {
      _done = true;
      _showChild = true;
      SplashGate.clock.value = double.infinity;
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
      // Start after the first frame paints so cold-start frame setup doesn't
      // race with video initialization.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && !_ending) _load();
      });
    }
  }

  Future<void> _load() async {
    final v = VideoPlayerController.asset(
      SplashGate.video,
      videoPlayerOptions: VideoPlayerOptions(mixWithOthers: true),
    );
    _video = v;
    _watchdog = Timer(SplashGate.loadTimeout, () {
      if (!v.value.isInitialized) {
        debugPrint('Splash: video not ready in time');
        _end();
      }
    });
    try {
      await v.initialize();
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
      setState(() {});
      await v.play();
      if (!mounted || _ending) return;
      _play = createTicker((elapsed) {
        _videoMs.value = math.min(
          elapsed.inMicroseconds / 1000 * SplashGate.speed,
          _videoLength,
        );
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
    final v = _video?.value;
    if (v == null) return;
    final atEnd =
        v.isCompleted ||
        (v.duration > Duration.zero &&
            !v.isPlaying &&
            v.position >= v.duration - const Duration(milliseconds: 40));
    if (atEnd) _end();
  }

  void _end() {
    if (_ending || !mounted) return;
    _ending = true;
    _watchdog?.cancel();
    _fake?.dispose();
    _fake = null;
    _play?.dispose();
    _play = null;
    _videoMs.value = _videoLength;

    if (!_showChild) {
      setState(() => _showChild = true);
    }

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
    return Stack(
      children: [
        if (_showChild)
          RepaintBoundary(child: widget.child)
        else
          const Positioned.fill(child: ColoredBox(color: Colors.black)),
        if (!_done)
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
    final cover = ms < 0
        ? 1.0
        : 1 -
              SplashGate.curve.transform(
                (ms / SplashGate.fadeOut.inMilliseconds).clamp(0.0, 1.0),
              );
    final size = MediaQuery.sizeOf(context);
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

    final content = ColoredBox(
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
              // Fade a black scrim *above* VideoPlayer instead of wrapping
              // Android's VideoPlayer Texture in Opacity/saveLayer.
              builder: (context, t, child) {
                final scrim = ready ? (1 - _videoOpacity(t)) : 1.0;
                return Stack(
                  fit: StackFit.expand,
                  children: [
                    child!,
                    if (scrim > 0.01)
                      ColoredBox(color: Color.fromRGBO(0, 0, 0, scrim)),
                  ],
                );
              },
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
    );

    return IgnorePointer(
      ignoring: cover < 0.5,
      child: cover >= 0.999
          ? content
          : Opacity(opacity: cover.clamp(0.0, 1.0), child: content),
    );
  }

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
class SplashEntrance extends StatelessWidget {
  const SplashEntrance({
    super.key,
    required this.order,
    required this.child,
    this.fade = true,
  });

  final int order;
  final Widget child;
  final bool fade;

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<double>(
      valueListenable: SplashGate.clock,
      builder: (context, ms, child) {
        final p = SplashGate.entrance(order, ms);
        final out = Transform.translate(
          offset: Offset(0, SplashGate.rise * (1 - p)),
          child: child,
        );
        if (!fade) return out;
        return Opacity(opacity: math.max(p, 0.004), child: out);
      },
      child: child,
    );
  }
}
