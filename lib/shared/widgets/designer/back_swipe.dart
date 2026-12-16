import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart' show DragStartBehavior;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show PredictiveBackEvent;

/// Back gestures for pages with their own transitions (Profile, Search,
/// post details, the full-size image):
///
/// * iOS: a swipe from the left edge, as on every iPhone app.
/// * Android: the system's predictive back gesture.
class BackSwipe extends StatefulWidget {
  const BackSwipe({super.key, required this.child});

  final Widget child;

  static const edge = 20.0;
  static const flick = 1.0;

  @override
  State<BackSwipe> createState() => _BackSwipeState();
}

class _BackSwipeState extends State<BackSwipe> with WidgetsBindingObserver {
  ModalRoute<dynamic>? _route;
  bool _active = false;
  double _progress = 1;

  static bool get _ios => defaultTargetPlatform == TargetPlatform.iOS;
  static bool get _android => defaultTargetPlatform == TargetPlatform.android;

  @override
  void initState() {
    super.initState();
    if (_android) WidgetsBinding.instance.addObserver(this);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _route = ModalRoute.of(context);
  }

  @override
  void dispose() {
    if (_android) WidgetsBinding.instance.removeObserver(this);
    if (_active) _route?.navigator?.didStopUserGesture();
    super.dispose();
  }

  bool get _canStart {
    final r = _route;
    return r != null &&
        r.isCurrent &&
        r.popGestureEnabled &&
        !(r.navigator?.userGestureInProgress ?? true);
  }

  void _start() {
    _active = true;
    _progress = 1;
    _route!.handleStartBackGesture(progress: 1);
  }

  void _update(double progress) {
    _progress = progress.clamp(0.0, 1.0);
    _route!.handleUpdateBackGestureProgress(progress: _progress);
  }

  void _finish({required bool close}) {
    _active = false;
    final route = _route!;
    if (!close) {
      route.handleCancelBackGesture();
      return;
    }
    final nav = route.navigator!;
    final anim = route.animation!;
    nav.pop();
    if (anim.isAnimating) {
      late final AnimationStatusListener done;
      done = (status) {
        if (status.isAnimating) return;
        anim.removeStatusListener(done);
        nav.didStopUserGesture();
      };
      anim.addStatusListener(done);
    } else {
      nav.didStopUserGesture();
    }
  }

  @override
  bool handleStartBackGesture(PredictiveBackEvent backEvent) {
    if (backEvent.isButtonEvent || !_canStart) return false;
    _start();
    _update(1 - backEvent.progress);
    return true;
  }

  @override
  void handleUpdateBackGestureProgress(PredictiveBackEvent backEvent) {
    if (_active) _update(1 - backEvent.progress);
  }

  @override
  void handleCommitBackGesture() {
    if (_active) _finish(close: true);
  }

  @override
  void handleCancelBackGesture() {
    if (_active) _finish(close: false);
  }

  double get _width => math.max(1, MediaQuery.sizeOf(context).width);

  @override
  Widget build(BuildContext context) {
    if (!_ios) return widget.child;
    final edge = math.max(BackSwipe.edge, MediaQuery.paddingOf(context).left);
    return Stack(
      children: [
        widget.child,
        PositionedDirectional(
          start: 0,
          width: edge,
          top: 0,
          bottom: 0,
          child: GestureDetector(
            behavior: HitTestBehavior.translucent,
            dragStartBehavior: DragStartBehavior.down,
            onHorizontalDragStart: (_) {
              if (_canStart) _start();
            },
            onHorizontalDragUpdate: (d) {
              if (_active) _update(_progress - d.primaryDelta! / _width);
            },
            onHorizontalDragEnd: (d) {
              if (!_active) return;
              final v = d.velocity.pixelsPerSecond.dx / _width;
              final close = v.abs() >= BackSwipe.flick
                  ? v > 0
                  : _progress < 0.5;
              _finish(close: close);
            },
            onHorizontalDragCancel: () {
              if (_active) _finish(close: false);
            },
          ),
        ),
      ],
    );
  }
}
