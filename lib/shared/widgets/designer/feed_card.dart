import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/physics.dart';
import 'package:flutter/rendering.dart' show CustomSemanticsAction;
import 'package:flutter/services.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:get/get.dart';

import '../../../core/design/designer_catalog.dart';
import '../../../features/explore/controllers/explore_controller.dart';
import '../../../features/explore/views/post_details_screen.dart' show PostHero;
import '../../../core/design/craft_theme.dart';
import '../../../features/library/controllers/collection_controller.dart';
import 'common.dart';

/// Posts the user has liked (card ids), shared by the feed and its popup.
final feedLikes = ValueNotifier<Set<String>>(const {});

void toggleFeedLike(String id) {
  final s = {...feedLikes.value};
  s.contains(id) ? s.remove(id) : s.add(id);
  feedLikes.value = s;
}

/// The three actions of a post's long-press popup.
enum PostAction { save, like, generate }

/// Home feed post (Figma "iPhone 18 Pro Max - 9"): the image with a frosted
/// bar along its bottom holding the image's title and its author, and a
/// heart badge when liked.
///
/// Press and hold anywhere on it to open the action popup ("iPhone 18 Pro
/// Max - 6") right under the finger.
class FeedCard extends StatefulWidget {
  const FeedCard({
    super.key,
    required this.item,
    required this.onAction,
    this.onOpen,
  });

  final FeedItem item;
  final void Function(FeedItem item, PostAction action) onAction;

  /// Tap: open the post's details page.
  final VoidCallback? onOpen;

  @override
  State<FeedCard> createState() => _FeedCardState();
}

class _FeedCardState extends State<FeedCard> {
  bool _open = false;
  _Finger? _finger;
  OverlayEntry? _entry;
  final _menu = GlobalKey<_PostMenuState>();

  void _longPress(LongPressStartDetails d) async {
    // A press that ends up scrolling the feed is not a long press.
    final scrolling =
        Scrollable.maybeOf(context)?.position.isScrollingNotifier.value ??
        false;
    if (scrolling || _open) return;
    final box = context.findRenderObject() as RenderBox?;
    if (box == null || !box.hasSize) return;
    final rect = box.localToGlobal(Offset.zero) & box.size;
    HapticFeedback.mediumImpact();
    setState(() => _open = true);

    // Keep holding and slide onto an action, then let go to pick it.
    final finger = _finger = _Finger(d.globalPosition);
    final done = Completer<PostAction?>();
    final entry = _entry = OverlayEntry(
      builder: (_) => _PostMenu(
        key: _menu,
        item: widget.item,
        cardRect: rect,
        touch: d.globalPosition,
        finger: finger,
        onDone: (a) {
          if (!done.isCompleted) done.complete(a);
        },
      ),
    );
    Overlay.of(context, rootOverlay: true).insert(entry);
    final action = await done.future;
    entry.remove();
    _entry = null;
    _finger = null;
    finger.dispose();
    if (!mounted) return;
    setState(() => _open = false);
    if (action != null) widget.onAction(widget.item, action);
  }

  /// Finger down on the card (a tap, before it opens).
  bool _down = false;

  void _press(bool down) {
    if (_down != down && mounted) setState(() => _down = down);
  }

  @override
  void dispose() {
    _entry?.remove();
    _finger?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final item = widget.item;
    return PopScope(
      // Back closes the popup first.
      canPop: !_open,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _menu.currentState?.close();
      },
      child: Semantics(
        image: true,
        label: '${item.post.title}, by ${item.post.author}',
        hint: 'Tap for details. Long press for Save, Like and Generate',
        customSemanticsActions: {
          for (final a in PostAction.values)
            CustomSemanticsAction(label: _actionLabel(a, item)): () =>
                widget.onAction(item, a),
        },
        child: GestureDetector(
          onTapDown: (_) => _press(true),
          onTapUp: (_) => _press(false),
          onTapCancel: () => _press(false),
          onTap: widget.onOpen,
          onLongPressStart: _longPress,
          onLongPressMoveUpdate: (d) => _finger?.move(d.globalPosition),
          onLongPressEnd: (_) => _finger?.lift(),
          onLongPressCancel: () => _finger?.lift(),
          // The lifted copy in the popup stands in for the card meanwhile.
          // Presses in a touch, then springs back as the image flies up.
          child: AnimatedScale(
            scale: _down ? 0.96 : 1,
            duration: Duration(milliseconds: _down ? 100 : 380),
            curve: _down ? Curves.easeOut : Curves.easeOutBack,
            child: Opacity(
              opacity: _open ? 0 : 1,
              // Flies into the details page when tapped.
              child: PostHero(
                item: item,
                child: PostImage(item: item, height: item.height),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The finger still held down after the popup opened (fed by the card's
/// long-press gesture, which keeps tracking it: the popup is an overlay, not
/// a route, as pushing a route would cancel the finger).
class _Finger extends ChangeNotifier {
  _Finger(this.position);

  Offset position;
  bool down = true;

  void move(Offset p) {
    position = p;
    notifyListeners();
  }

  void lift() {
    if (!down) return;
    down = false;
    notifyListeners();
  }
}

bool _isItemLiked(String itemId) {
  if (Get.isRegistered<ExploreController>()) {
    final card = Get.find<ExploreController>().cards.firstWhereOrNull(
      (c) => c.id == itemId,
    );
    if (card != null) return card.isLiked;
  }
  return feedLikes.value.contains(itemId);
}

bool _isItemInCollection(String itemId) =>
    Get.isRegistered<CollectionController>() &&
    Get.find<CollectionController>().isItemSavedAnywhere(itemId);

String _actionLabel(PostAction a, FeedItem item) => switch (a) {
  PostAction.save => _isItemInCollection(item.id) ? 'Saved' : 'Save',
  PostAction.like => _isItemLiked(item.id) ? 'Unlike' : 'Like',
  PostAction.generate => 'Generate',
};

/// The card's picture and info bar (also drawn lifted inside the popup).
class PostImage extends StatelessWidget {
  const PostImage({
    super.key,
    required this.item,
    required this.height,
    this.infoOpacity = 1,
  });

  final FeedItem item;
  final double height;
  final double infoOpacity;

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(25),
      child: SizedBox(
        height: height,
        width: double.infinity,
        child: Stack(
          fit: StackFit.expand,
          children: [
            FeedPostImage(item.image, fit: BoxFit.cover),
            if (infoOpacity > 0)
              Positioned(
                left: 0,
                right: 0,
                bottom: 0,
                height: 62,
                child: Opacity(
                  opacity: infoOpacity,
                  child: _InfoBar(item.post),
                ),
              ),
            Positioned(
              top: 8,
              right: 8,
              child: ValueListenableBuilder<Set<String>>(
                valueListenable: feedLikes,
                builder: (context, liked, _) => Obx(
                  () => _LikedBadge(visible: _isItemLiked(item.id)),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Figma: 62 tall, black 30% → 10% glass (5 blur); title Inter SemiBold 15,
/// author avatar 23.2 and name Inter 10.3.
class _InfoBar extends StatelessWidget {
  const _InfoBar(this.post);
  final FeedPost post;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0x990A0A0F), Color(0xCC0A0A0F)],
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 9, 14, 0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  post.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppText.inter(
                    size: 15,
                    weight: FontWeight.w600,
                    letterSpacing: AppText.track(15),
                    height: 18 / 15,
                  ),
                ),
                const SizedBox(height: 4),
                Row(
                  children: [
                    const _Avatar(),
                    const SizedBox(width: 3.4),
                    Expanded(
                      child: Text(
                        post.author,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppText.inter(
                          size: 10.318,
                          color: const Color(0xFFEBEBEB),
                          letterSpacing: AppText.track(10.318),
                          height: 17.024 / 10.318,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        );
  }
}

class _Avatar extends StatelessWidget {
  const _Avatar();

  @override
  Widget build(BuildContext context) => Container(
    width: 23.215,
    height: 23.215,
    decoration: const BoxDecoration(
      color: Color(0xFFF78160),
      shape: BoxShape.circle,
    ),
    alignment: Alignment.center,
    child: Image.asset(
      'assets/images/avatar_emoji.png',
      width: 11.178,
      height: 14.617,
      fit: BoxFit.cover,
    ),
  );
}

/// Figma: 34 circle, white 31% badge, bold white heart.
class _LikedBadge extends StatelessWidget {
  const _LikedBadge({required this.visible});
  final bool visible;

  @override
  Widget build(BuildContext context) {
    if (!visible) return const SizedBox.shrink();
    return AnimatedScale(
      scale: 1,
      duration: const Duration(milliseconds: 220),
      curve: Curves.easeOutBack,
      child: Container(
        width: 34,
        height: 34,
        decoration: const BoxDecoration(
          color: Color(0x66000000),
          shape: BoxShape.circle,
        ),
        alignment: Alignment.center,
        child: SvgPicture.asset(
          'assets/icons/post_heart_bold.svg',
          width: 18,
          height: 18,
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Long-press popup

class _PostMenu extends StatefulWidget {
  const _PostMenu({
    super.key,
    required this.item,
    required this.cardRect,
    required this.touch,
    required this.onDone,
    this.finger,
  });

  final FeedItem item;
  final Rect cardRect;
  final Offset touch;
  final _Finger? finger;

  /// Closed, with the chosen action (or none).
  final ValueChanged<PostAction?> onDone;

  @override
  State<_PostMenu> createState() => _PostMenuState();
}

class _PostMenuState extends State<_PostMenu> with TickerProviderStateMixin {
  /// Time since opening, in seconds (the springs are evaluated against it).
  late final AnimationController _clock = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1400),
  )..forward();

  /// Closing, 0 → 1.
  late final AnimationController _exit = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 240),
  );

  // Jelly: a lightly underdamped spring (≈10% overshoot, one soft rebound).
  static final _spring = SpringDescription.withDampingRatio(
    mass: 1,
    stiffness: 420,
    ratio: 0.58,
  );
  static final _sim = SpringSimulation(_spring, 0, 1, 0);

  bool _closing = false;

  /// Hover pop of each action as the held finger slides over it.
  late final List<AnimationController> _hover = [
    for (var i = 0; i < 3; i++)
      AnimationController(
        vsync: this,
        duration: const Duration(milliseconds: 260),
        reverseDuration: const Duration(milliseconds: 180),
      ),
  ];

  /// Action under the held finger (index), -1 for none, 3 for close.
  int _hovered = -1;

  /// The finger has slid away from where it pressed.
  bool _moved = false;

  /// Where things were last laid out, for hit-testing the finger.
  Offset _centre = Offset.zero;

  /// How the arc is turned round the finger to fit on screen.
  _ArcFit? _fit;

  @override
  void initState() {
    super.initState();
    widget.finger?.addListener(_onFinger);
  }

  void _onFinger() {
    final f = widget.finger!;
    if ((f.position - widget.touch).distance > 14) _moved = true;
    final over = _hitTest(f.position);
    if (over != _hovered) {
      if (over >= 0 && over < 3) HapticFeedback.selectionClick();
      for (var i = 0; i < 3; i++) {
        i == over ? _hover[i].forward() : _hover[i].reverse();
      }
      setState(() => _hovered = over);
    }
    if (!f.down) {
      f.removeListener(_onFinger);
      if (over >= 0 && over < 3) {
        close(PostAction.values[over]);
      } else if (over == 3) {
        close();
      } else {
        // Let go elsewhere: the popup stays open for a tap.
        for (final h in _hover) {
          h.reverse();
        }
        setState(() => _hovered = -1);
      }
    }
  }

  /// Which action the finger at [p] is over (generous targets).
  int _hitTest(Offset p) {
    for (var i = 0; i < 3; i++) {
      if ((p - _buttonCentre(i, _centre)).distance < 34) return i;
    }
    if (_moved && (p - _centre).distance < _closeD / 2 + 6) return 3;
    return -1;
  }

  /// Delay of each part's spring, in seconds: arc and close first, then the
  /// buttons one after another along the arc.
  static const _buttonDelay = [0.05, 0.09, 0.13];

  double _x(double delay) {
    final t = _clock.value * 1.4 - delay;
    return t <= 0 ? 0 : _sim.x(t);
  }

  double _v(double delay) {
    final t = _clock.value * 1.4 - delay;
    return t <= 0 ? 0 : _sim.dx(t);
  }

  Future<void> close([PostAction? action]) async {
    if (_closing) return;
    _closing = true;
    if (action != null) HapticFeedback.lightImpact();
    if (MediaQuery.disableAnimationsOf(context)) {
      _exit.value = 1;
    } else {
      await _exit.forward();
    }
    widget.onDone(action);
  }

  @override
  void dispose() {
    widget.finger?.removeListener(_onFinger);
    _clock.dispose();
    _exit.dispose();
    for (final h in _hover) {
      h.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final reduce = MediaQuery.disableAnimationsOf(context);
    if (reduce && _clock.value < 1) _clock.value = 1;
    return Material(
      type: MaterialType.transparency,
      child: AnimatedBuilder(
        animation: Listenable.merge([_clock, _exit, ..._hover]),
        builder: (context, _) => _layout(context),
      ),
    );
  }

  Widget _layout(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    final pad = MediaQuery.paddingOf(context);
    final e = Curves.easeInCubic.transform(_exit.value);
    final open = _x(0);
    final shown = open.clamp(0.0, 1.0) * (1 - e);

    // The popup opens from the finger and stays there: the close button is
    // always right under it. To stay on screen near an edge, the arc turns
    // (or flips below) instead of the popup moving away.
    final c = widget.touch;
    _centre = c;
    _fit ??= _fitArc(size, pad);

    // Jelly squash and stretch from the spring's speed.
    double stretch(double delay) => (_v(delay) / 14).clamp(-0.12, 0.12);
    final sx = open * (1 + stretch(0)) * (1 - 0.35 * e);
    final sy = open * (1 - stretch(0)) * (1 - 0.35 * e);

    final card = widget.cardRect;
    final lift = 1 + 0.072 * _x(0) * (1 - e);

    return Stack(
      children: [
        // Dim everything (Figma: black 80%); tap outside to close.
        Positioned.fill(
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () => close(),
            child: ColoredBox(color: Color.fromRGBO(0, 0, 0, 0.8 * shown)),
          ),
        ),
        // The card, lifted (Figma: 195×310 → 209×332) with a 20% tint.
        Positioned.fromRect(
          rect: card,
          child: IgnorePointer(
            // Grows round the finger, on the popup's spring.
            child: Transform(
              origin: widget.touch - card.topLeft,
              transform: Matrix4.diagonal3Values(lift, lift, 1),
              child: Stack(
                fit: StackFit.expand,
                children: [
                  PostImage(
                    item: widget.item,
                    height: card.height,
                    infoOpacity: 1 - shown,
                  ),
                  DecoratedBox(
                    decoration: BoxDecoration(
                      color: Color.fromRGBO(1, 1, 1, 0.2 * shown),
                      borderRadius: BorderRadius.circular(25),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        // Frosted arc behind the buttons.
        Positioned.fill(
          child: IgnorePointer(
            child: Opacity(
              opacity: (1 - e).clamp(0.0, 1.0),
              child: _Arc(centre: c, fit: _fit!, scaleX: sx, scaleY: sy),
            ),
          ),
        ),
        // Save, Like, Generate along the arc.
        for (var i = 0; i < 3; i++) _button(i, c, e),
        // Name of the action under the held finger.
        for (var i = 0; i < 3; i++) _label(i, c, e),
        // Close, right under the finger.
        _closeButton(c, sx, sy, e),
      ],
    );
  }

  /// From the Figma SVG (145×118), relative to the close button's centre.
  static const _offsets = [
    Offset(-47.19, -46.36), // Save
    Offset(0.93, -69.73), // Like
    Offset(50.42, -44.99), // Generate
  ];
  static const _buttonD = 41.244;
  static const _closeD = 48.729;

  Offset _buttonCentre(int i, Offset c) =>
      c + (_fit ?? const _ArcFit(0, false)).apply(_offsets[i]);

  /// The smallest turn of the arc (preferring it above the finger) that
  /// keeps every button on screen; in a tight corner, the turn that leaves
  /// the least of them off it.
  _ArcFit _fitArc(Size size, EdgeInsets pad) {
    const m = _buttonD / 2 + 4;
    final area = Rect.fromLTRB(
      4 + m,
      pad.top + 4 + m,
      size.width - 4 - m,
      size.height - pad.bottom - 4 - m,
    );
    double overflow(_ArcFit f) {
      var sum = 0.0;
      for (final o in _offsets) {
        final p = widget.touch + f.apply(o);
        sum +=
            math.max(0, area.left - p.dx) +
            math.max(0, p.dx - area.right) +
            math.max(0, area.top - p.dy) +
            math.max(0, p.dy - area.bottom);
      }
      return sum;
    }

    // Near the left edge turn clockwise (buttons swing right), and the
    // other way near the right edge.
    final away = widget.touch.dx < size.width / 2 ? 1.0 : -1.0;
    var best = const _ArcFit(0, false);
    var bestOver = double.infinity;
    for (final flip in [false, true]) {
      for (var deg = 0; deg <= 90; deg += 5) {
        for (final sign in [away, -away]) {
          final f = _ArcFit(sign * deg * math.pi / 180, flip);
          final over = overflow(f);
          if (over == 0) return f;
          if (over < bestOver - 0.5) {
            best = f;
            bestOver = over;
          }
          if (deg == 0) break;
        }
      }
    }
    return best;
  }

  Widget _button(int i, Offset c, double e) {
    final b = _x(_buttonDelay[i]);
    final h = Curves.easeOutBack.transform(_hover[i].value);
    final o = _buttonCentre(i, c) - c;
    final outward = o / o.distance;
    // Out along the arc from the centre; lifts outward when hovered.
    final pos = c + o * b * (1 - 0.6 * e) + outward * 8 * h;
    final dimmed = _hovered >= 0 && _hovered < 3 && _hovered != i;
    final scale = b * (1 - e) * (1 + 0.22 * h);
    final action = PostAction.values[i];
    final visual = switch (action) {
      PostAction.save => Obx(() {
        final saved = _isItemInCollection(widget.item.id);
        return _GlassCircle(
          child: saved
              ? const Icon(Icons.bookmark_rounded, color: Colors.white, size: 24)
              : const _Icon('assets/icons/post_save.svg', 20.62),
        );
      }),
      PostAction.like => ValueListenableBuilder<Set<String>>(
        valueListenable: feedLikes,
        builder: (context, _, _) {
          Widget buildButton() {
            final isLiked = _isItemLiked(widget.item.id);
            return _GlassCircle(
              child: _Icon(
                isLiked
                    ? 'assets/icons/post_heart_bold.svg'
                    : 'assets/icons/post_heart.svg',
                22,
                color: isLiked ? AppColors.brandPink : null,
              ),
            );
          }

          return Get.isRegistered<ExploreController>()
              ? Obx(buildButton)
              : buildButton();
        },
      ),
      PostAction.generate => const _BrandCircle(),
    };
    const hit = 52.0;
    return Positioned(
      left: pos.dx - hit / 2,
      top: pos.dy - hit / 2,
      width: hit,
      height: hit,
      child: Semantics(
        button: true,
        label: _actionLabel(action, widget.item),
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () => close(action),
          child: Center(
            child: AnimatedOpacity(
              opacity: dimmed ? 0.55 : 1,
              duration: const Duration(milliseconds: 160),
              child: Transform.scale(
                scale: math.max(0, scale),
                child: _Press(
                  child: _HoverGlow(amount: h, child: visual),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _label(int i, Offset c, double e) {
    final h = _hover[i].value;
    if (h <= 0.01) return const SizedBox.shrink();
    final k = Curves.easeOutCubic.transform(h);
    final b = _buttonCentre(i, c);
    // Just beyond the button, away from the finger.
    final out = (b - c) / (b - c).distance;
    final at = b + out * (_buttonD / 2 * 1.22 + 22 + 6 * k);
    return Positioned(
      left: at.dx - 60,
      width: 120,
      top: at.dy - 13,
      height: 26,
      child: IgnorePointer(
        child: Opacity(
          opacity: k * (1 - e),
          child: Transform.scale(
            scale: 0.85 + 0.15 * k,
            child: Center(
              child: ClipRRect(
                borderRadius: BorderRadius.circular(13),
                child: BackdropFilter(
                  filter: ui.ImageFilter.blur(sigmaX: 20, sigmaY: 20),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    alignment: Alignment.center,
                    color: const Color(0x66000000),
                    child: Text(
                      _actionLabel(PostAction.values[i], widget.item),
                      style: AppText.inter(
                        size: 12.5,
                        weight: FontWeight.w600,
                        letterSpacing: AppText.track(12.5),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _closeButton(Offset c, double sx, double sy, double e) {
    const d = _closeD;
    final h = _hovered == 3 ? 1.12 : 1.0;
    return Positioned(
      left: c.dx - d / 2,
      top: c.dy - d / 2,
      width: d,
      height: d,
      child: Semantics(
        button: true,
        label: 'Close',
        child: GestureDetector(
          onTap: () => close(),
          child: Transform(
            alignment: Alignment.center,
            transform: Matrix4.diagonal3Values(
              math.max(0, sx) * h,
              math.max(0, sy) * h,
              1,
            )..rotateZ(-0.25 * math.pi * (1 - _x(0).clamp(0.0, 1.0))),
            child: const CustomPaint(painter: _ClosePainter()),
          ),
        ),
      ),
    );
  }
}

/// A slight press-in for the action buttons.
class _Press extends StatefulWidget {
  const _Press({required this.child});
  final Widget child;

  @override
  State<_Press> createState() => _PressState();
}

class _PressState extends State<_Press> {
  bool _down = false;

  @override
  Widget build(BuildContext context) => Listener(
    onPointerDown: (_) => setState(() => _down = true),
    onPointerUp: (_) => setState(() => _down = false),
    onPointerCancel: (_) => setState(() => _down = false),
    child: AnimatedScale(
      scale: _down ? 0.86 : 1,
      duration: const Duration(milliseconds: 120),
      child: widget.child,
    ),
  );
}

class _Icon extends StatelessWidget {
  const _Icon(this.asset, this.size, {this.color});
  final String asset;
  final double size;
  final Color? color;

  @override
  Widget build(BuildContext context) => SvgPicture.asset(
    asset,
    width: size,
    height: size,
    colorFilter: color == null
        ? null
        : ColorFilter.mode(color!, BlendMode.srcIn),
  );
}

/// Figma glass circle (30): grey 20%, white glow from the top, black 8%.
class _GlassCircle extends StatelessWidget {
  const _GlassCircle({required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) => Container(
    width: _PostMenuState._buttonD,
    height: _PostMenuState._buttonD,
    decoration: const BoxDecoration(
      shape: BoxShape.circle,
      color: Color(0x339E9E9E),
      gradient: RadialGradient(
        center: Alignment.topCenter,
        radius: 1,
        colors: [Color(0x4DFFFFFF), Color(0x00FFFFFF)],
      ),
    ),
    foregroundDecoration: const BoxDecoration(
      shape: BoxShape.circle,
      color: Color(0x14000000),
    ),
    alignment: Alignment.center,
    child: child,
  );
}

/// Figma "Generate" circle: the brand gradient with the black AI sparkle.
class _BrandCircle extends StatelessWidget {
  const _BrandCircle();

  @override
  Widget build(BuildContext context) => Container(
    width: _PostMenuState._buttonD,
    height: _PostMenuState._buttonD,
    decoration: const BoxDecoration(
      shape: BoxShape.circle,
      gradient: LinearGradient(
        colors: [
          AppColors.brandPurple,
          AppColors.brandPink,
          AppColors.brandOrange,
        ],
        stops: [0, 0.536, 1],
      ),
    ),
    foregroundDecoration: const BoxDecoration(
      shape: BoxShape.circle,
      gradient: RadialGradient(
        center: Alignment.topCenter,
        radius: 1,
        colors: [Color(0x4DFFFFFF), Color(0x00FFFFFF)],
      ),
    ),
    alignment: Alignment.center,
    child: SvgPicture.asset(
      'assets/icons/post_generate.svg',
      width: 18.0,
      height: 21.66,
    ),
  );
}

/// Figma close button: white 43.4 circle with a top glow and a black ✕.
class _ClosePainter extends CustomPainter {
  const _ClosePainter();

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final r = size.shortestSide / 2;
    canvas.drawCircle(c, r, Paint()..color = Colors.white);
    canvas.drawCircle(
      c,
      r,
      Paint()
        ..shader = ui.Gradient.radial(Offset(c.dx, c.dy - r), r * 2, const [
          Color(0x4DFFFFFF),
          Color(0x00FFFFFF),
        ]),
    );
    final x = Paint()
      ..color = Colors.black
      ..strokeWidth = 3.889
      ..strokeCap = StrokeCap.round;
    const h = 4.777; // half of the ✕'s 9.55 span
    canvas.drawLine(c + const Offset(-h, -h), c + const Offset(h, h), x);
    canvas.drawLine(c + const Offset(-h, h), c + const Offset(h, -h), x);
  }

  @override
  bool shouldRepaint(_ClosePainter old) => false;
}

/// Figma: a 35-wide round-capped arc (black 19% over a 25 blur) of radius
/// ≈49.5 round the close button, spanning the three buttons.
class _Arc extends StatelessWidget {
  const _Arc({
    required this.centre,
    required this.fit,
    required this.scaleX,
    required this.scaleY,
  });

  final Offset centre;
  final _ArcFit fit;
  final double scaleX, scaleY;

  // Figma SVG: 48.1 wide, radius 62.3, centred 6.7 above the close button.
  static const _r = 62.318;
  static const _half = 24.059;
  static const _lift = 6.727;
  static const _a0 = -0.7813 * math.pi;
  static const _a1 = -0.2078 * math.pi;

  Path _path() {
    // Built round the origin pointing up, then scaled (jelly), flipped when
    // it opens below, turned to fit, and moved to the finger.
    final p = Path();
    const sweep = _a1 - _a0;
    Rect circle(double r, [Offset at = Offset.zero]) =>
        Rect.fromCircle(center: at, radius: r);
    Offset at(double a) => Offset(math.cos(a), math.sin(a)) * _r;
    const o = Offset(0.693, -_lift);
    p.arcTo(circle(_r + _half, o), _a0, sweep, true);
    p.arcTo(circle(_half, o + at(_a1)), _a1, math.pi, false);
    p.arcTo(circle(_r - _half, o), _a1, -sweep, false);
    p.arcTo(circle(_half, o + at(_a0)), _a0 + math.pi, math.pi, false);
    p.close();
    final m = Matrix4.identity()
      ..translateByDouble(centre.dx, centre.dy, 0, 1)
      ..rotateZ(fit.angle)
      ..scaleByDouble(
        math.max(0.001, scaleX),
        math.max(0.001, scaleY) * (fit.flip ? -1 : 1),
        1,
        1,
      );
    return p.transform(m.storage);
  }

  @override
  Widget build(BuildContext context) {
    if (scaleX <= 0.01) return const SizedBox.shrink();
    return ClipPath(
      clipper: _PathClipper(_path()),
      child: BackdropFilter(
        filter: ui.ImageFilter.blur(sigmaX: 34.37, sigmaY: 34.37),
        child: const ColoredBox(color: Color(0x30000000)),
      ),
    );
  }
}

class _PathClipper extends CustomClipper<Path> {
  _PathClipper(this.path);
  final Path path;

  @override
  Path getClip(Size size) => path;

  @override
  bool shouldReclip(_PathClipper old) => true;
}

/// Soft white halo behind an action while the finger is over it.
class _HoverGlow extends StatelessWidget {
  const _HoverGlow({required this.amount, required this.child});
  final double amount;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    if (amount <= 0.01) return child;
    return DecoratedBox(
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        boxShadow: [
          BoxShadow(
            color: Colors.white.withValues(alpha: 0.35 * amount.clamp(0, 1)),
            blurRadius: 18,
            spreadRadius: 1,
          ),
        ],
      ),
      child: child,
    );
  }
}

/// Orientation of the arc round the finger: mirrored below it ([flip]),
/// then turned by [angle] (radians, clockwise).
class _ArcFit {
  const _ArcFit(this.angle, this.flip);
  final double angle;
  final bool flip;

  Offset apply(Offset o) {
    final y = flip ? -o.dy : o.dy;
    final c = math.cos(angle), s = math.sin(angle);
    return Offset(o.dx * c - y * s, o.dx * s + y * c);
  }
}
