import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:get/get.dart';

import '../../../core/design/craft_theme.dart';
import '../../../shared/widgets/designer/splash_gate.dart' show SplashGate;
import '../../../shared/widgets/designer/common.dart';

/// Basic / Pro choice (Figma "Basic / Mode"), shown right after the splash,
/// before Get Started.
///
/// Pro calls [onPro]. Basic calls [onBasic]; while that is null (its page
/// isn't wired up yet) Basic does nothing at all: no tap, no haptic, no
/// transition.
class ModeScreen extends StatefulWidget {
  const ModeScreen({super.key, required this.onPro, this.onBasic});

  final VoidCallback onPro;
  final VoidCallback? onBasic;

  /// Height of the design frame.
  static const frameH = 956.0;

  @override
  State<ModeScreen> createState() => _ModeScreenState();
}

class _ModeScreenState extends State<ModeScreen>
    with SingleTickerProviderStateMixin {
  static const _entranceMs = 1050.0;

  late final AnimationController _local = AnimationController(
    vsync: this,
    duration: Duration(milliseconds: _entranceMs.round()),
  );

  bool _useLocal = false;

  @override
  void initState() {
    super.initState();
    // If SplashGate already finished (e.g. coming from LanguageScreen), run a
    // dedicated local entrance clock so dome/headline/button animate smoothly.
    if (SplashGate.clock.value >= _entranceMs) {
      _useLocal = true;
      _local.forward();
    }
  }

  @override
  void dispose() {
    _local.dispose();
    super.dispose();
  }

  /// Entrance step [start]..[start]+[dur] ms of the shared hand-over clock
  /// ([SplashGate.clock]) or local entrance clock.
  static double _p(
    double ms,
    double start,
    double dur, [
    Curve curve = Curves.easeOutCubic,
  ]) => curve.transform(((ms - start) / dur).clamp(0.0, 1.0));

  @override
  Widget build(BuildContext context) {
    if (_useLocal) {
      return AnimatedBuilder(
        animation: _local,
        builder: (context, _) => _build(context, _local.value * _entranceMs),
      );
    }
    return ValueListenableBuilder<double>(
      valueListenable: SplashGate.clock,
      builder: (context, ms, _) => _build(context, ms),
    );
  }

  /// Entrance: the glows bloom, the dome drops in from above, then each
  /// mode's headline rises and its arrow button pops in with a slight
  /// overshoot, Basic then Pro.
  Widget _build(BuildContext context, double ms) {
    final glow = _p(ms, 0, 600);
    final dome = _p(ms, 40, 600);
    return ColoredBox(
      color: Colors.black,
      child: LayoutBuilder(
        builder: (context, box) {
          // The bottom glow keeps its distance from the bottom edge.
          final dy = box.maxHeight - ModeScreen.frameH;
          return Stack(
            clipBehavior: Clip.hardEdge,
            children: [
              // Brand glows, top left and bottom right.
              Positioned.fill(
                child: Opacity(
                  opacity: glow,
                  child: Stack(
                    children: [
                      GlowBackground(
                        centre: const Offset(-41.906, 7.094),
                        scale: 0.85 + 0.15 * glow,
                      ),
                      GlowBackground(
                        centre: Offset(458.094, 987.094 + dy),
                        scale: 0.85 + 0.15 * glow,
                      ),
                    ],
                  ),
                ),
              ),
              // The soft grey dome behind Basic.
              Positioned(
                left: (box.maxWidth - 674.w) / 2,
                top: -216.h - 90 * (1 - dome),
                width: 674.w,
                height: 691.h,
                child: Opacity(
                  opacity: dome,
                  child: SvgPicture.asset(
                    'assets/images/mode/top_ellipse.svg',
                    width: 674.w,
                    height: 691.h,
                  ),
                ),
              ),
              SafeArea(
                child: Column(
                  children: [
                    Expanded(
                      child: _choice(
                        label: 'Basic Mode'.tr,
                        semanticsLabel: 'Basic Mode',
                        onTap: widget.onBasic,
                        title: _p(ms, 120, 500),
                        button: _p(ms, 220, 680, Curves.easeOutBack),
                      ),
                    ),
                    Expanded(
                      child: _choice(
                        label: 'Pro Mode'.tr,
                        semanticsLabel: 'Pro Mode',
                        onTap: widget.onPro,
                        title: _p(ms, 260, 500),
                        button: _p(ms, 320, 660, Curves.easeOutBack),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  /// A mode's headline and its arrow button; both open it. With no
  /// [onTap] they are inert.
  Widget _choice({
    required String label,
    required String semanticsLabel,
    required VoidCallback? onTap,
    double title = 1,
    double button = 1,
  }) {
    final btnSize = 100.r.clamp(74.0, 100.0);
    final fontSize = 44.448.sp.clamp(32.0, 46.0);
    Widget tappable(Widget child) => onTap == null
        ? child
        : GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () {
              HapticFeedback.lightImpact();
              onTap();
            },
            child: child,
          );
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Transform.translate(
            offset: Offset(0, 40 * (1 - title)),
            child: Opacity(
              opacity: title,
              child: ExcludeSemantics(
                child: tappable(
                  ShaderMask(
                    blendMode: BlendMode.srcIn,
                    // White, a touch darker towards the bottom left.
                    shaderCallback: (r) => const LinearGradient(
                      begin: Alignment.bottomLeft,
                      end: Alignment.topRight,
                      colors: [Color(0xFFEBEBEB), Colors.white],
                      stops: [0.373, 0.51],
                    ).createShader(r),
                    child: Text(
                      label,
                      maxLines: 1,
                      style: AppText.inter(
                        size: fontSize,
                        weight: FontWeight.w800,
                        color: Colors.white,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
          SizedBox(height: 16.h.clamp(10.0, 22.0)),
          SizedBox(
            width: btnSize,
            height: btnSize,
            child: Opacity(
              opacity: (button * 1.6).clamp(0.0, 1.0),
              child: Transform.scale(
                scale: 0.4 + 0.6 * button,
                child: Semantics(
                  button: true,
                  enabled: onTap != null,
                  label: semanticsLabel,
                  child: tappable(
                    _PressScale(
                      enabled: onTap != null,
                      child: Stack(
                        alignment: Alignment.center,
                        children: [
                          SvgPicture.asset(
                            'assets/images/mode/button_circle.svg',
                            width: btnSize,
                            height: btnSize,
                          ),
                          Transform.rotate(
                            angle: math.pi / 2,
                            child: SvgPicture.asset(
                              'assets/images/mode/arrow.svg',
                              width: btnSize * 0.3445,
                              height: btnSize * 0.42,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Shrinks a little while pressed (only when it does something).
class _PressScale extends StatefulWidget {
  const _PressScale({required this.enabled, required this.child});

  final bool enabled;
  final Widget child;

  @override
  State<_PressScale> createState() => _PressScaleState();
}

class _PressScaleState extends State<_PressScale> {
  bool _down = false;

  void _set(bool v) {
    if (widget.enabled && v != _down) setState(() => _down = v);
  }

  @override
  Widget build(BuildContext context) {
    return Listener(
      onPointerDown: (_) => _set(true),
      onPointerUp: (_) => _set(false),
      onPointerCancel: (_) => _set(false),
      child: AnimatedScale(
        scale: _down ? 0.92 : 1,
        duration: const Duration(milliseconds: 140),
        curve: Curves.easeOut,
        child: widget.child,
      ),
    );
  }
}
