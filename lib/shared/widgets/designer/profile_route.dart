import 'package:flutter/material.dart';

import '../../../core/design/craft_theme.dart';
import 'common.dart';
import 'profile_screen.dart';

/// The right end of [AppHeader]: the credits pill (134 × 49) with the
/// avatar at its right end. Tapping the avatar opens [ProfileScreen]: the
/// avatar flies to the page's big avatar while the pill, staying put,
/// shrinks to the page's compact pill. Back plays it in reverse.
///
/// A plain [Hero] can't be used: each Home tab has its own header, all in
/// one route, so the tag would not be unique. The route measures the
/// header it was opened from instead.
class HeaderAccount extends StatefulWidget {
  const HeaderAccount({super.key, this.credits = 240, this.showCredits = true});

  final int credits;
  final bool showCredits;

  static const width = 134.0;
  static const height = 49.0;

  @override
  State<HeaderAccount> createState() => _HeaderAccountState();
}

class _HeaderAccountState extends State<HeaderAccount> {
  final _avatar = GlobalKey();
  final _pill = GlobalKey();

  void _open() {
    if (ProfileRoute.flyingFrom.value != null) return; // already on its way
    final nav = Navigator.of(context);
    final from = ProfileRoute.rectOf(_avatar, nav);
    if (from == null) return;
    nav.push(
      ProfileRoute(
        sourceKey: _avatar,
        sourceRect: from,
        sourcePillKey: widget.showCredits ? _pill : null,
        sourcePillRect: widget.showCredits
            ? ProfileRoute.rectOf(_pill, nav)
            : null,
        credits: widget.credits,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<GlobalKey?>(
      valueListenable: ProfileRoute.flyingFrom,
      builder: (context, flying, _) {
        // Hidden while their copies animate or Profile is open, so there is
        // only ever one pill and one avatar on screen.
        final away = flying == _avatar;
        return SizedBox(
          width: HeaderAccount.width,
          height: HeaderAccount.height,
          child: Stack(
            children: [
              if (widget.showCredits)
                Positioned.fill(
                  child: Opacity(
                    opacity: away ? 0 : 1,
                    child: CreditsPill(key: _pill, credits: widget.credits),
                  ),
                ),
              Positioned(
                left: 87,
                top: 2,
                child: Semantics(
                  label: 'Profile',
                  button: true,
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: _open,
                    child: Opacity(
                      opacity: away ? 0 : 1,
                      child: SizedBox(
                        key: _avatar,
                        width: 45,
                        height: 45,
                        child: const ProfileAvatar(),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

/// The credits pill: sparkle and count on the translucent surface. Fills
/// the width it is given; [compact] 0 is the header's layout (sparkle 10px
/// in), 1 the profile page's (12px in), in between while it shrinks.
class CreditsPill extends StatelessWidget {
  const CreditsPill({super.key, required this.credits, this.compact = 0});

  final int credits;
  final double compact;

  @override
  Widget build(BuildContext context) {
    final inset = 10 + 2 * compact;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(32),
      ),
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          // 24px frame with the sparkle inset 6.25% / 13.64%.
          Positioned(
            left: inset + 3.27,
            top: 13 + 1.5,
            child: const AppSvg(
              'sparkle_credits',
              width: 17.4542,
              height: 21.0006,
            ),
          ),
          Positioned(
            left: inset + 33,
            top: 0,
            bottom: 0,
            child: Center(
              child: Text('$credits', style: AppText.inter(size: 16)),
            ),
          ),
        ],
      ),
    );
  }
}

/// Opens [ProfileScreen]: the avatar flies between the header and the page
/// while the page's content rises in, bottom first. Popping plays the same
/// timeline backwards, so both ways match frame for frame.
class ProfileRoute extends PageRoute<void> {
  ProfileRoute({
    required this.sourceKey,
    required this.sourceRect,
    this.sourcePillKey,
    this.sourcePillRect,
    this.credits = 240,
  });

  /// The header avatar it opened from, and where it was then (in the
  /// navigator's coordinates). Re-measured each frame while it is mounted.
  final GlobalKey sourceKey;
  final Rect sourceRect;

  /// The header's credits pill (none when that header hides credits).
  final GlobalKey? sourcePillKey;
  final Rect? sourcePillRect;
  final int credits;

  /// The big avatar on the page and the page's scroll position.
  final targetKey = GlobalKey();
  final targetPillKey = GlobalKey();
  final scroll = ScrollController();

  /// The header avatar currently standing in for the flying one (hidden).
  static final flyingFrom = ValueNotifier<GlobalKey?>(null);

  static const duration = Duration(milliseconds: 700);

  /// Going back is quicker: the same flight and fades, played faster.
  static const reverseDuration = Duration(milliseconds: 400);

  /// One curve both ways, so the return retraces the same path and pace.
  static const curve = Curves.easeInOutCubicEmphasized;

  @override
  Duration get transitionDuration => duration;

  @override
  Duration get reverseTransitionDuration => reverseDuration;

  @override
  bool get opaque => true;

  @override
  bool get maintainState => true;

  @override
  Color? get barrierColor => null;

  @override
  String? get barrierLabel => null;

  @override
  TickerFuture didPush() {
    final f = super.didPush();
    // Without a HeroController nothing toggles [offstage]: hand over after
    // the first frame either way.
    WidgetsBinding.instance.addPostFrameCallback((_) => _handOver());
    return f;
  }

  /// MaterialApp's HeroController builds a pushed route offstage for its
  /// first frame. The header avatar must stay until the copy can be seen,
  /// or that frame would show no avatar at all.
  @override
  set offstage(bool value) {
    super.offstage = value;
    _handOver();
  }

  void _handOver() {
    if (offstage || !isActive) return;
    if (animation?.status == AnimationStatus.dismissed) return;
    flyingFrom.value = sourceKey;
  }

  @override
  void dispose() {
    if (flyingFrom.value == sourceKey) flyingFrom.value = null;
    scroll.dispose();
    super.dispose();
  }

  @override
  void install() {
    super.install();
    // Back in the header the moment the flight home lands.
    animation!.addStatusListener((status) {
      if (status == AnimationStatus.dismissed &&
          flyingFrom.value == sourceKey) {
        flyingFrom.value = null;
      }
    });
  }

  /// [key]'s rect in [nav]'s coordinates, or null when it isn't laid out.
  static Rect? rectOf(GlobalKey key, NavigatorState nav) {
    final box = key.currentContext?.findRenderObject();
    final space = nav.overlay?.context.findRenderObject();
    if (box is! RenderBox || !box.attached || !box.hasSize) return null;
    if (space is! RenderBox || !space.attached) return null;
    final origin = box.localToGlobal(Offset.zero, ancestor: space);
    return origin & box.size;
  }

  @override
  Widget buildPage(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
  ) => ProfileScreen(
    avatarKey: targetKey,
    pillKey: sourcePillKey == null ? null : targetPillKey,
    scroll: scroll,
    credits: credits,
  );

  @override
  Widget buildTransitions(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    return Stack(
      children: [
        child,
        Positioned.fill(
          child: IgnorePointer(
            // The copies are drawn above the page's Material: without one of
            // their own, the count would get the debug "no Material" style
            // (yellow underline).
            child: Material(
              type: MaterialType.transparency,
              child: AnimatedBuilder(
                animation: animation,
                builder: (context, _) => _flyer(context, animation),
              ),
            ),
          ),
        ),
      ],
    );
  }

  /// The flying avatar, drawn only while the route animates: at rest the
  /// real ones (header or page) show instead, in the very same spot.
  Widget _flyer(BuildContext context, Animation<double> animation) {
    final status = animation.status;
    if (status == AnimationStatus.completed ||
        status == AnimationStatus.dismissed) {
      return const SizedBox.shrink();
    }
    final nav = navigator!;
    final from = rectOf(sourceKey, nav) ?? sourceRect;
    final to = rectOf(targetKey, nav) ?? _plannedTarget(context);
    final t = curve.transform(animation.value);
    // A gentle arc (like Material's hero flights), not a straight line.
    final r = MaterialRectArcTween(begin: from, end: to).transform(t)!;
    // The pill keeps its top and right edge and narrows, on the same
    // timeline as the avatar (which starts on top of it, as in the header).
    final pillFrom = sourcePillKey == null
        ? null
        : rectOf(sourcePillKey!, nav) ?? sourcePillRect;
    Rect? pill;
    if (pillFrom != null) {
      final pillTo =
          rectOf(targetPillKey, nav) ??
          Rect.fromLTWH(
            pillFrom.right - ProfileScreen.pillWidth,
            pillFrom.top,
            ProfileScreen.pillWidth,
            pillFrom.height,
          );
      pill = Rect.lerp(pillFrom, pillTo, t);
    }
    return Stack(
      children: [
        if (pill != null)
          Positioned.fromRect(
            rect: pill,
            child: CreditsPill(credits: credits, compact: t.clamp(0.0, 1.0)),
          ),
        Positioned.fromRect(
          rect: r,
          child: const FittedBox(child: ProfileAvatar.big()),
        ),
      ],
    );
  }

  /// Where the page puts its avatar, for the first frame (before the page
  /// has been laid out and can be measured).
  Rect _plannedTarget(BuildContext context) {
    final mq = MediaQuery.of(context);
    final offset = scroll.hasClients ? scroll.offset : 0.0;
    final top = ProfileScreen.avatarTop(mq.padding) - offset;
    const size = ProfileScreen.avatarSize;
    return Rect.fromLTWH((mq.size.width - size) / 2, top, size, size);
  }
}

/// Fades [child] in while it rises [rise] px into place, during its slot of
/// the route's animation. [order] 0 goes first; each next one 35 ms later.
class ProfileReveal extends StatelessWidget {
  const ProfileReveal({
    super.key,
    required this.animation,
    required this.order,
    required this.child,
    this.rise = defaultRise,
  });

  final Animation<double> animation;
  final int order;
  final Widget child;

  /// How far it rises into place; 0 fades it in where it stands.
  final double rise;

  static const defaultRise = 36.0;

  // Starts once the avatar is well on its way (and the page behind has
  // gone dark), the last section landing as the avatar does.
  static const _start = 0.32;
  static const _step = 0.05;
  static const _length = 0.38;

  @override
  Widget build(BuildContext context) {
    final begin = (_start + order * _step).clamp(0.0, 1 - _length);
    final slot = Interval(begin, begin + _length, curve: Curves.easeOutCubic);
    return AnimatedBuilder(
      animation: animation,
      child: child,
      builder: (context, child) {
        final v = slot.transform(animation.value);
        return Opacity(
          opacity: v.clamp(0.0, 1.0),
          child: rise == 0
              ? child
              : Transform.translate(
                  offset: Offset(0, (1 - v) * rise),
                  child: child,
                ),
        );
      },
    );
  }
}
