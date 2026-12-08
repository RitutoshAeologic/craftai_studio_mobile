import 'dart:math' as math;
import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter/physics.dart';

import '../../../core/design/craft_theme.dart';

/// A dropdown list attached to the field that opened it.
///
/// It opens directly below [anchor] (8px gap), matching its left edge and
/// width, or above it when there is not enough room below; the list scrolls
/// if even the larger side is too short. Tapping outside or pressing back
/// dismisses it.
///
/// Motion matches the create (AI button) popup: it springs out of the
/// field's chevron corner with a subtle jelly stretch, the options pop in one
/// by one starting nearest the field, and closing plays the elastic in
/// reverse with the farthest option leaving first.
class DropdownMenuRoute<T> extends PopupRoute<T> {
  DropdownMenuRoute({
    required this.anchor,
    required this.title,
    required this.options,
    required this.current,
    required this.label,
    this.showTitle = false,
  });

  /// Shows [title] as a header above the options (otherwise it is only
  /// read by screen readers).
  final bool showTitle;

  /// The opening field's rect, in global coordinates.
  final Rect anchor;
  final String title;
  final List<T> options;
  final T current;
  final String Function(T) label;

  static const gap = 8.0;
  static const itemHeight = 46.0;
  static const headerHeight = 34.0;
  static const _vPad = 6.0;
  static const _margin = 16.0;
  static const _minWidth = 150.0;

  // ── Motion (same values as the create popup in HomeShell/CreateMenu) ──

  /// Panel open: lightly underdamped, ~1.5% overshoot, settles in ~0.35s.
  static final _openSpring = SpringDescription.withDampingRatio(
    mass: 1,
    stiffness: 380,
    ratio: 0.8,
  );
  static final _openSim = SpringSimulation(_openSpring, 0, 1, 0);

  /// Panel close: the open's elastic in reverse — a slight swell, then a
  /// quick squash back into the field.
  static const _closeCurve = Cubic(0.4, 0, 0.7, -0.45);
  static const _closeMs = 380.0;

  /// Options entering: 40ms after the panel, 55ms apart, 260ms each (the gap
  /// tightens for long lists so the sequence stays brisk).
  static const _rowDelayMs = 40.0, _rowMs = 260.0;
  double get _rowGapMs =>
      options.length < 2 ? 0 : math.min(55.0, 300 / (options.length - 1));
  double get _openMs =>
      math.max(420.0, _rowDelayMs + (options.length - 1) * _rowGapMs + _rowMs);

  /// Options leaving: farthest first, 30ms apart, 180ms each — all gone
  /// just before the panel is.
  static const _leaveGapMs = 30.0, _leaveMs = 180.0;

  @override
  Color? get barrierColor => Colors.transparent;

  @override
  bool get barrierDismissible => true;

  @override
  String? get barrierLabel => 'Close $title';

  @override
  Duration get transitionDuration => Duration(milliseconds: _openMs.round());

  @override
  Duration get reverseTransitionDuration =>
      Duration(milliseconds: _closeMs.round());

  /// Signed jelly deformation for a speed in px/s (see HomeShell._wobble).
  static double _wobble(double speed) {
    final x = speed / 500;
    return 0.10 * x / (1 + x.abs());
  }

  @override
  Widget buildPage(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
  ) {
    final screen = MediaQuery.sizeOf(context);
    final pad = MediaQuery.paddingOf(context);
    final reduceMotion = MediaQuery.disableAnimationsOf(context);

    final natural =
        options.length * itemHeight +
        _vPad * 2 +
        (showTitle ? headerHeight : 0);
    final below = screen.height - pad.bottom - _margin - anchor.bottom - gap;
    final above = anchor.top - pad.top - _margin - gap;
    final openBelow = natural <= below || below >= above;
    final height = math.min(natural, openBelow ? below : above);

    final width = math.min(
      math.max(anchor.width, _minWidth),
      screen.width - _margin * 2,
    );
    final double left = anchor.left.clamp(
      _margin,
      math.max(_margin, screen.width - _margin - width),
    );

    return Stack(
      children: [
        Positioned(
          left: left,
          width: width,
          top: openBelow ? anchor.bottom + gap : null,
          bottom: openBelow ? null : screen.height - anchor.top + gap,
          child: AnimatedBuilder(
            animation: animation,
            builder: (context, _) {
              final a = animation.value; // linear in time
              final closing = animation.status == AnimationStatus.reverse;

              // Panel progress v and its speed (per second).
              double v, dv;
              if (reduceMotion) {
                v = 1;
                dv = 0;
              } else if (closing) {
                final u = 1 - a;
                v = 1 - _closeCurve.transform(u);
                const e = 0.004;
                final d =
                    _closeCurve.transform(math.min(1, u + e)) -
                    _closeCurve.transform(math.max(0, u - e));
                dv = -d / (2 * e) / (_closeMs / 1000);
              } else {
                final secs = a * _openMs / 1000;
                final done = a >= 1 || _openSim.isDone(secs);
                v = done ? 1 : _openSim.x(secs);
                dv = done ? 0 : _openSim.dx(secs);
              }

              // Grows out of the field's chevron corner, like the create
              // popup out of its button, with the same capped swell...
              final base = (0.3 + 0.7 * v).clamp(0.25, 1.02);
              // ...and the same subtle jelly: taller and narrower while
              // growing, a touch wider as it settles.
              final w = _wobble(dv * height);
              final sx = base / (1 + w * 0.85);
              final sy = base * (1 + w);
              final towardField = (1 - v).clamp(0.0, 1.0) * 12;
              // Faded via tint and blur, not Opacity (see GlassBox).
              final fade = reduceMotion
                  ? a
                  : ((v - 0.02) / 0.5).clamp(0.0, 1.0);

              return Transform.translate(
                offset: Offset(0, openBelow ? -towardField : towardField),
                child: Transform(
                  alignment: openBelow
                      ? Alignment.topRight
                      : Alignment.bottomRight,
                  transform: Matrix4.diagonal3Values(sx, sy, 1),
                  child: _Menu<T>(
                    route: this,
                    height: height,
                    fade: fade,
                    openBelow: openBelow,
                    rowT: (i) =>
                        reduceMotion ? 1 : _rowT(i, a, closing, openBelow),
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }

  /// Appearance 0 → 1 of option [i] (list order) at route value [a].
  double _rowT(int i, double a, bool closing, bool openBelow) {
    final n = options.length;
    // 0 = nearest the field.
    final order = openBelow ? i : n - 1 - i;
    if (closing) {
      final ms = (1 - a) * _closeMs;
      final start = (n - 1 - order) * _leaveGapMs; // farthest leaves first
      return 1 - ((ms - start) / _leaveMs).clamp(0.0, 1.0);
    }
    final ms = a * _openMs;
    final start = _rowDelayMs + order * _rowGapMs;
    return ((ms - start) / _rowMs).clamp(0.0, 1.0);
  }
}

class _Menu<T> extends StatelessWidget {
  const _Menu({
    required this.route,
    required this.height,
    required this.fade,
    required this.openBelow,
    required this.rowT,
  });

  final DropdownMenuRoute<T> route;
  final double height;
  final double fade;
  final bool openBelow;
  final double Function(int) rowT;

  @override
  Widget build(BuildContext context) {
    const radius = BorderRadius.all(Radius.circular(22));
    final blur = 25 * fade;
    Widget panel = DecoratedBox(
      // Dark enough to read over the page, with the fields' white glass
      // sheen on top and a hairline edge.
      decoration: BoxDecoration(
        color: const Color(0xFF1A1A1A).withValues(alpha: 0.9 * fade),
        borderRadius: radius,
        border: Border.all(color: Colors.white.withValues(alpha: 0.12 * fade)),
      ),
      child: DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: radius,
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              Colors.white.withValues(alpha: 0.10 * fade),
              Colors.white.withValues(alpha: 0.02 * fade),
            ],
          ),
        ),
        child: Material(
          type: MaterialType.transparency,
          child: ListView(
            padding: const EdgeInsets.symmetric(
              vertical: DropdownMenuRoute._vPad,
            ),
            shrinkWrap: true,
            children: [
              if (route.showTitle)
                SizedBox(
                  height: DropdownMenuRoute.headerHeight,
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(20, 10, 20, 0),
                    child: Opacity(
                      opacity: rowT(0).clamp(0.0, 1.0),
                      child: Text(
                        route.title,
                        style: AppText.inter(
                          size: 12,
                          weight: FontWeight.w600,
                          color: AppColors.textLabel,
                          letterSpacing: 0.4,
                        ),
                      ),
                    ),
                  ),
                ),
              for (var i = 0; i < route.options.length; i++)
                _Item(
                  text: route.label(route.options[i]),
                  selected: route.options[i] == route.current,
                  t: rowT(i),
                  fromAbove: openBelow,
                  onTap: () => Navigator.of(context).pop(route.options[i]),
                ),
            ],
          ),
        ),
      ),
    );
    if (blur > 0.05) {
      panel = BackdropFilter(
        filter: ImageFilter.blur(sigmaX: blur, sigmaY: blur),
        child: panel,
      );
    }
    return Semantics(
      scopesRoute: true,
      namesRoute: true,
      explicitChildNodes: true,
      label: route.title,
      child: SizedBox(
        height: height,
        child: ClipRRect(borderRadius: radius, child: panel),
      ),
    );
  }
}

class _Item extends StatelessWidget {
  const _Item({
    required this.text,
    required this.selected,
    required this.t,
    required this.fromAbove,
    required this.onTap,
  });

  final String text;
  final bool selected;

  /// Appearance 0 → 1: pops in from 84% size, 12px toward the field, with a
  /// slight elastic settle (the create menu rows' curve); reversed on close.
  final double t;
  final bool fromAbove;
  final VoidCallback onTap;

  static const _pop = Cubic(0.3, 1.12, 0.6, 1);

  @override
  Widget build(BuildContext context) {
    final move = _pop.transform(t);
    final fade = Curves.easeOut.transform((t / 0.6).clamp(0.0, 1.0));
    final shift = (1 - move) * 12;
    return Semantics(
      button: true,
      selected: selected,
      child: Transform.translate(
        offset: Offset(0, fromAbove ? -shift : shift),
        child: Transform.scale(
          scale: 0.84 + 0.16 * move,
          child: Opacity(
            opacity: fade,
            child: InkWell(
              onTap: onTap,
              borderRadius: const BorderRadius.all(Radius.circular(16)),
              splashColor: const Color(0x14FFFFFF),
              highlightColor: const Color(0x0AFFFFFF),
              child: SizedBox(
                height: DropdownMenuRoute.itemHeight,
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 18),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          text,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppText.inter(
                            size: 15,
                            weight: selected
                                ? FontWeight.w600
                                : FontWeight.w400,
                            color: selected
                                ? Colors.white
                                : const Color(0xB3FFFFFF),
                            letterSpacing: AppText.track(15),
                          ),
                        ),
                      ),
                      if (selected)
                        const Icon(
                          Icons.check_rounded,
                          size: 18,
                          color: AppColors.brandPink,
                        ),
                    ],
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
