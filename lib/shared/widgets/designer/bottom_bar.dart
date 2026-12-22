import 'dart:math' as math;
import 'dart:ui' show lerpDouble;

import 'package:flutter/material.dart';
import 'package:flutter/physics.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';

import '../../../core/design/craft_theme.dart';
import '../../../core/constants/app_strings.dart';
import '../../../core/design/designer_catalog.dart';
import 'common.dart';

enum HomeTab { explore, library }

/// Glass pill with the Explore / Library tabs (Figma "Button" component).
///
/// The selected highlight is one pill that slides between the tabs on springs:
/// its leading edge springs ahead and the trailing edge follows more softly, so
/// it stretches, overshoots a little and settles with a small elastic bounce.
class NavPill extends StatefulWidget {
  const NavPill({
    super.key,
    required this.tab,
    required this.onChanged,
    this.fade = 1,
  });

  final HomeTab tab;
  final ValueChanged<HomeTab> onChanged;

  /// 1 = fully shown. Fades the glass through its tint and blur and the
  /// content separately, never via an Opacity over the blur (which some
  /// devices then fail to draw).
  final double fade;

  static const width = 237.0; // 320 × (1 − 25.94%)
  static const height = 76.0;

  /// Exact fill from the exported SVG: white 30% → 10% along the line
  /// (28.3553, −82.745) → (58.6579, 86.7017) in the 237×76 box, converted to
  /// alignments (x / w · 2 − 1, y / h · 2 − 1). Backdrop blur 25 is applied by
  /// [GlassBox].
  static const _background = LinearGradient(
    begin: Alignment(28.3553 / width * 2 - 1, -82.745 / height * 2 - 1),
    end: Alignment(58.6579 / width * 2 - 1, 86.7017 / height * 2 - 1),
    colors: [Color(0x4DFFFFFF), Color(0x1AFFFFFF)],
  );

  @override
  State<NavPill> createState() => _NavPillState();
}

class _NavPillState extends State<NavPill> with TickerProviderStateMixin {
  // Inner area (pill minus 7px padding) and highlight geometry from Figma.
  static const _inner = NavPill.width - 14; // 223
  static const _selW = 143.0;
  static const _idleW = _inner - _selW; // 80
  static const _h = 62.0;

  // Leading edge: quick and bouncy. Trailing edge: softer, lags behind.
  static final _lead = SpringDescription.withDampingRatio(
    mass: 1,
    stiffness: 520,
    ratio: 0.55,
  );
  static final _trail = SpringDescription.withDampingRatio(
    mass: 1,
    stiffness: 240,
    ratio: 0.72,
  );

  /// 0 = Explore, 1 = Library, for the highlight's left and right edges.
  late final AnimationController _left;
  late final AnimationController _right;

  double get _target => widget.tab == HomeTab.library ? 1 : 0;

  @override
  void initState() {
    super.initState();
    _left = AnimationController.unbounded(vsync: this, value: _target);
    _right = AnimationController.unbounded(vsync: this, value: _target);
  }

  @override
  void didUpdateWidget(NavPill old) {
    super.didUpdateWidget(old);
    if (old.tab == widget.tab) return;
    if (MediaQuery.disableAnimationsOf(context)) {
      _left.value = _target;
      _right.value = _target;
      return;
    }
    final toRight = widget.tab == HomeTab.library;
    _spring(_left, toRight ? _trail : _lead);
    _spring(_right, toRight ? _lead : _trail);
  }

  void _spring(AnimationController c, SpringDescription d) {
    final target = _target;
    // A spring stops within a small tolerance of its target; snap the last
    // fraction of a pixel when it completes (an interrupted run never does).
    c.animateWith(SpringSimulation(d, c.value, target, c.velocity)).then((_) {
      if (mounted) c.value = target;
    });
  }

  @override
  void dispose() {
    _left.dispose();
    _right.dispose();
    super.dispose();
  }

  void _select(HomeTab tab) {
    if (tab == widget.tab) return;
    HapticFeedback.selectionClick();
    widget.onChanged(tab);
  }

  @override
  Widget build(BuildContext context) {
    final fade = widget.fade.clamp(0.0, 1.0);
    return GlassBox(
      width: NavPill.width,
      height: NavPill.height,
      radius: 38,
      gradient: NavPill._background,
      fillOpacity: fade,
      blur: 25 * fade,
      child: Opacity(
        opacity: fade,
        child: Padding(
          padding: const EdgeInsets.all(7),
          child: AnimatedBuilder(
            animation: Listenable.merge([_left, _right]),
            builder: (context, _) {
              var left = lerpDouble(0, _idleW, _left.value)!;
              var right = lerpDouble(_selW, _inner, _right.value)!;
              left = left.clamp(-6.0, _idleW + 6);
              right = right.clamp(_selW - 6, _inner + 6);
              final width = math.max(right - left, _selW - 12);
              // Squash a little while stretched, like a jelly.
              final stretch = (width - _selW).clamp(0.0, _idleW);
              final height = _h - stretch * 0.07;
              // Progress of the highlight's centre: drives icons and labels.
              final c = (_left.value + _right.value) / 2;
              final explore = (1 - c).clamp(0.0, 1.0);
              final library = c.clamp(0.0, 1.0);

              return Stack(
                clipBehavior: Clip.none,
                children: [
                  Positioned(
                    left: left,
                    top: (_h - height) / 2,
                    width: width,
                    height: height,
                    child: const _Highlight(),
                  ),
                  _TabContent(
                    label: 'Explore'.tr,
                    icon: 'nav_explore',
                    iconIdle: 'nav_explore_alt',
                    // Selected: 18px into the highlight. Idle: centred in 80px.
                    iconX: lerpDouble(18, (_idleW - 24) / 2, c)!,
                    selectedness: explore,
                  ),
                  _TabContent(
                    label: 'Library'.tr,
                    icon: 'nav_library_alt',
                    iconIdle: 'nav_library',
                    iconX: lerpDouble(
                      _selW + (_idleW - 24) / 2,
                      _idleW + 18,
                      c,
                    )!,
                    selectedness: library,
                  ),
                  // Tap targets follow the settled layout, not the animation.
                  Positioned(
                    left: 0,
                    top: 0,
                    bottom: 0,
                    width: widget.tab == HomeTab.explore ? _selW : _idleW,
                    child: _TapTarget(
                      label: 'Explore'.tr,
                      selected: widget.tab == HomeTab.explore,
                      onTap: () => _select(HomeTab.explore),
                    ),
                  ),
                  Positioned(
                    right: 0,
                    top: 0,
                    bottom: 0,
                    width: widget.tab == HomeTab.library ? _selW : _idleW,
                    child: _TapTarget(
                      label: 'Library'.tr,
                      selected: widget.tab == HomeTab.library,
                      onTap: () => _select(HomeTab.library),
                    ),
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}

/// The selected-tab highlight: layer 1 of the exported SVG (#9E9E9E at 20%,
/// rx 31) plus [_HighlightOverlays] for layers 2 and 3.
class _Highlight extends StatelessWidget {
  const _Highlight();

  @override
  Widget build(BuildContext context) {
    return const ClipRRect(
      borderRadius: BorderRadius.all(Radius.circular(31)),
      child: ColoredBox(color: Color(0x339E9E9E), child: _HighlightOverlays()),
    );
  }
}

/// Icon + label for one tab. [selectedness] runs 0 → 1 as the highlight
/// arrives: the icon cross-fades to its filled version and the label fades and
/// slides in next to it.
class _TabContent extends StatelessWidget {
  const _TabContent({
    required this.label,
    required this.icon,
    required this.iconIdle,
    required this.iconX,
    required this.selectedness,
  });

  final String label;
  final String icon;
  final String iconIdle;
  final double iconX;
  final double selectedness;

  @override
  Widget build(BuildContext context) {
    // Label shows only in the last part of the arrival, so it never overlaps
    // the other tab while the highlight is still travelling.
    final labelT = ((selectedness - 0.45) / 0.55).clamp(0.0, 1.0);
    return Positioned(
      left: iconX,
      top: 0,
      bottom: 0,
      child: IgnorePointer(
        child: Row(
          children: [
            SizedBox(
              width: 24,
              height: 24,
              child: Stack(
                children: [
                  Opacity(
                    opacity: 1 - selectedness,
                    child: AppSvg(iconIdle, width: 24, height: 24),
                  ),
                  Opacity(
                    opacity: selectedness,
                    child: AppSvg(icon, width: 24, height: 24),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 9),
            Opacity(
              opacity: labelT,
              child: Transform.translate(
                offset: Offset((1 - labelT) * -8, 0),
                child: Text(
                  label,
                  maxLines: 1,
                  softWrap: false,
                  style: AppText.inter(
                    size: 16,
                    weight: FontWeight.w600,
                    letterSpacing: AppText.track(16),
                    height: 19.8 / 16,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _TapTarget extends StatelessWidget {
  const _TapTarget({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: selected,
      label: label,
      child: GestureDetector(behavior: HitTestBehavior.opaque, onTap: onTap),
    );
  }
}

/// Round brand-gradient button that opens / closes the create menu.
class CreateFab extends StatelessWidget {
  const CreateFab({super.key, required this.open, required this.onTap});

  final bool open;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: open ? 'Close create menu' : 'Create',
      child: GestureDetector(
        onTap: onTap,
        child: SizedBox(
          width: 65,
          height: 65,
          child: AnimatedSwitcher(
            duration: const Duration(milliseconds: 180),
            transitionBuilder: (child, a) => RotationTransition(
              turns: Tween(begin: 0.85, end: 1.0).animate(a),
              child: FadeTransition(opacity: a, child: child),
            ),
            child: open
                ? const AppSvg(
                    'fab_close',
                    key: ValueKey('close'),
                    width: 65,
                    height: 65,
                  )
                : const Stack(
                    key: ValueKey('open'),
                    alignment: Alignment.center,
                    children: [
                      AppSvg('fab_circle', width: 65, height: 65),
                      AppSvg('fab_sparkle', width: 23.2722, height: 28.0007),
                    ],
                  ),
          ),
        ),
      ),
    );
  }
}

/// Frosted panel listing the creation tools (third Figma frame).
class CreateMenu extends StatelessWidget {
  const CreateMenu({
    super.key,
    required this.onSelect,
    this.progress = 1,
    this.opacity = 1,
  });

  final ValueChanged<CreateTool> onSelect;

  /// Row timeline 0 → 1. Opening, rows pop in one after another from the
  /// bottom (nearest the button) up; reversed, they leave top-down.
  final double progress;

  /// Panel fade, applied to its tint and blur (never via [Opacity], which
  /// would stop the blurred rows from drawing on some devices).
  final double opacity;

  // Row k (0 = bottom, nearest the button) enters over its own slot:
  // starting 40ms after the panel, 55ms after the row below, 260ms long.
  static const _delayMs = 40.0, _gapMs = 55.0, _rowMs = 260.0;
  static const _totalMs = _delayMs + 5 * _gapMs + _rowMs;

  /// Length of the whole row sequence, opening.
  static const entranceDuration = Duration(milliseconds: 575);

  double _rowT(int order) {
    final start = (_delayMs + order * _gapMs) / _totalMs;
    return ((progress - start) / (_rowMs / _totalMs)).clamp(0.0, 1.0);
  }

  @override
  Widget build(BuildContext context) {
    return GlassBox(
      width: 284,
      radius: 30,
      fillOpacity: opacity,
      blur: 25 * opacity,
      gradient: AppGradients.glass(
        angleDeg: 138.35,
        startStop: 0.3607,
        endStop: 0.82099,
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(10, 14, 13, 23),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (var i = 0; i < createTools.length; i++) ...[
              if (i > 0) const SizedBox(height: 10),
              _MenuItem(
                tool: createTools[i],
                t: _rowT(createTools.length - 1 - i),
                onTap: () => onSelect(createTools[i]),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _MenuItem extends StatelessWidget {
  const _MenuItem({required this.tool, required this.onTap, this.t = 1});

  final CreateTool tool;
  final VoidCallback onTap;

  /// Appearance 0 → 1. Entering, the row pops up from 84% size and 18px low
  /// with a slight elastic settle; reversed on close, it swells a touch,
  /// then sinks away.
  final double t;

  // Very gentle back-ease: ~1.5% overshoot, a soft settle with no bounce.
  static const _pop = Cubic(0.3, 1.12, 0.6, 1);

  @override
  Widget build(BuildContext context) {
    final move = _pop.transform(t);
    final fade = Curves.easeOut.transform((t / 0.6).clamp(0.0, 1.0));
    return Semantics(
      button: true,
      label: tool.label,
      child: GestureDetector(
        onTap: onTap,
        child: Transform.translate(
          offset: Offset(0, (1 - move) * 18),
          child: Transform.scale(
            scale: 0.84 + 0.16 * move,
            child: _buildRow(fade),
          ),
        ),
      ),
    );
  }

  Widget _buildRow(double t) {
    return GlassBox(
      width: 261,
      height: 61,
      radius: 100,
      fillOpacity: t,
      // No backdrop blur of its own: the panel behind already blurs the
      // page, and a BackdropFilter nested inside the panel's (scaled)
      // BackdropFilter is dropped by Impeller on many devices — which
      // made the rows disappear entirely.
      blur: 0,
      gradient: AppGradients.glass(angleDeg: 172.57, from: 0.09, to: 0.03),
      child: Opacity(
        opacity: t,
        child: Row(
          children: [
            const SizedBox(width: 9),
            Image.asset(tool.image, width: 44, height: 44),
            const SizedBox(width: 14),
            Expanded(
              child: Text(
                tool.label.tr,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppText.inter(
                  size: 15,
                  weight: FontWeight.w600,
                  letterSpacing: AppText.track(15),
                  height: 18 / 15,
                ),
              ),
            ),
            // Chevron SVG includes its stroke bleed (−0.85px each side).
            const AppSvg('chevron_right', width: 6.95, height: 12.2),
            const SizedBox(width: 19.15),
          ],
        ),
      ),
    );
  }
}

/// Layers 2 and 3 of the exported selected-tab SVG (143×62, rx 31); layer 1,
/// #9E9E9E at 20%, is the container colour.
class _HighlightOverlays extends StatelessWidget {
  const _HighlightOverlays();

  // White 30% → 0 radial, centred at the top, radii 143 × 62 (box-sized).
  static const _radial = AppGradients.topHighlight;

  // Black → transparent from (71.5, 46.5) to (77.4759, 32.323), at 8% fill
  // opacity; the area past the start stays black 8% (SVG pad spread).
  static const _shade = LinearGradient(
    begin: Alignment(71.5 / 143 * 2 - 1, 46.5 / 62 * 2 - 1),
    end: Alignment(77.4759 / 143 * 2 - 1, 32.323 / 62 * 2 - 1),
    colors: [Color(0x14000000), Color(0x00000000)],
  );

  @override
  Widget build(BuildContext context) {
    return const DecoratedBox(
      decoration: BoxDecoration(gradient: _radial),
      child: DecoratedBox(decoration: BoxDecoration(gradient: _shade)),
    );
  }
}

/// Basic Mode tabs.
enum BasicTab { home, library }

/// Basic Mode floating navigation pill (Home + Library, no Create button).
class BasicNavPill extends StatefulWidget {
  const BasicNavPill({super.key, required this.tab, required this.onChanged});

  final BasicTab tab;
  final ValueChanged<BasicTab> onChanged;

  static const _pad = 5.0;
  static const _selW = 106.0;
  static const _idleW = 52.0;
  static const _h = 50.0;
  static const height = _h + _pad * 2;
  static const width = _selW + _idleW + _pad * 2;

  static List<(BasicTab, String, String, String)> get _tabs => [
    (BasicTab.home, 'Explore'.tr, 'nav_home_alt', 'nav_home'),
    (BasicTab.library, AppStrings.basicLibraryTab.tr, 'nav_library_alt', 'nav_library'),
  ];

  @override
  State<BasicNavPill> createState() => _BasicNavPillState();
}

class _BasicNavPillState extends State<BasicNavPill>
    with TickerProviderStateMixin {
  static const _selW = BasicNavPill._selW;
  static const _idleW = BasicNavPill._idleW;
  static const _h = BasicNavPill._h;
  static const _icon = 20.0;

  static final _lead = _NavPillState._lead;
  static final _trail = _NavPillState._trail;

  late final _left = AnimationController.unbounded(vsync: this, value: _target);
  late final _right = AnimationController.unbounded(
    vsync: this,
    value: _target,
  );

  double get _target => widget.tab.index.toDouble();

  @override
  void didUpdateWidget(BasicNavPill old) {
    super.didUpdateWidget(old);
    if (old.tab == widget.tab) return;
    if (MediaQuery.disableAnimationsOf(context)) {
      _left.value = _target;
      _right.value = _target;
      return;
    }
    final toRight = widget.tab.index > old.tab.index;
    _spring(_left, toRight ? _trail : _lead);
    _spring(_right, toRight ? _lead : _trail);
  }

  void _spring(AnimationController c, SpringDescription d) {
    final target = _target;
    c.animateWith(SpringSimulation(d, c.value, target, c.velocity)).then((_) {
      if (mounted) c.value = target;
    });
  }

  @override
  void dispose() {
    _left.dispose();
    _right.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return GlassBox(
      width: BasicNavPill.width,
      height: BasicNavPill.height,
      radius: BasicNavPill.height / 2,
      gradient: NavPill._background,
      child: Padding(
        padding: const EdgeInsets.all(BasicNavPill._pad),
        child: AnimatedBuilder(
          animation: Listenable.merge([_left, _right]),
          builder: (context, _) {
            var left = _left.value * _idleW;
            var right = _right.value * _idleW + _selW;
            left = left.clamp(-5.0, _idleW + 5);
            right = right.clamp(_selW - 5, _selW + _idleW + 5);
            final width = math.max(right - left, _selW - 10);
            final stretch = (width - _selW).clamp(0.0, _idleW);
            final height = _h - stretch * 0.07;
            final c = (_left.value + _right.value) / 2;
            return Stack(
              clipBehavior: Clip.none,
              children: [
                Positioned(
                  left: left,
                  top: (_h - height) / 2,
                  width: width,
                  height: height,
                  child: const ClipRRect(
                    borderRadius: BorderRadius.all(Radius.circular(25)),
                    child: ColoredBox(
                      color: Color(0x339E9E9E),
                      child: _HighlightOverlays(),
                    ),
                  ),
                ),
                for (final (i, t) in BasicNavPill._tabs.indexed)
                  _tab(i, t.$2, t.$3, t.$4, c),
                for (final (i, t) in BasicNavPill._tabs.indexed)
                  Positioned(
                    left: i == 0 ? 0 : (widget.tab.index == 0 ? _selW : _idleW),
                    top: 0,
                    bottom: 0,
                    width: i == widget.tab.index ? _selW : _idleW,
                    child: _TapTarget(
                      label: t.$2,
                      selected: widget.tab == t.$1,
                      onTap: () {
                        if (t.$1 == widget.tab) return;
                        HapticFeedback.selectionClick();
                        widget.onChanged(t.$1);
                      },
                    ),
                  ),
              ],
            );
          },
        ),
      ),
    );
  }

  double _tabLeft(int i, double c) {
    final t = c.clamp(0.0, 1.0);
    final center = i == 0
        ? lerpDouble(_selW / 2, _idleW / 2, t)!
        : lerpDouble(_selW + _idleW / 2, _idleW + _selW / 2, t)!;
    return center - _selW / 2;
  }

  Widget _tab(
    int i,
    String label,
    String activeIcon,
    String idleIcon,
    double c,
  ) {
    final sel = (1 - (c - i).abs()).clamp(0.0, 1.0);
    final left = _tabLeft(i, c);
    return Positioned(
      left: left,
      top: 0,
      bottom: 0,
      width: _selW,
      child: IgnorePointer(
        child: Center(
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              AppSvg(
                sel > 0.5 ? activeIcon : idleIcon,
                width: _icon,
                height: _icon,
              ),
              if (sel > 0.2) ...[
                const SizedBox(width: 7),
                Opacity(
                  opacity: sel,
                  child: Text(
                    label.tr,
                    style: AppText.inter(
                      size: 13,
                      weight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
