import 'package:flutter/material.dart';
import 'package:flutter/physics.dart';
import 'package:get/get.dart';

import '../controllers/shell_controller.dart';
import '../../explore/controllers/explore_controller.dart';
import '../../library/controllers/library_controller.dart';
import '../../studio/presentation/controllers/studio_controller.dart';
import '../../tools/controllers/tools_controller.dart';
import '../../wallet/controllers/wallet_controller.dart';

import '../../../core/design/designer_ai_facade.dart';
import '../../../core/design/designer_catalog.dart';
import '../../../core/design/craft_theme.dart';
import '../../../shared/widgets/designer/bottom_bar.dart';
import '../../../shared/widgets/designer/splash_gate.dart';
import '../../studio/presentation/views/create_screen.dart';
import '../../studio/presentation/views/result_screen.dart';
import '../../tools/views/tool_screen.dart';
import '../../library/views/library_screen.dart';
import '../../explore/views/explore_screen.dart';
import '../../../shared/widgets/designer/top_notification.dart';

/// Holds the Explore / Library tabs, the floating nav bar and the create menu.
class HomeShellView extends StatefulWidget {
  const HomeShellView({super.key});

  @override
  State<HomeShellView> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShellView> with TickerProviderStateMixin {
  HomeTab _tab = HomeTab.explore;
  bool _menuOpen = false;

  /// Create button visibility: 1 = shown (Explore), 0 = tucked behind the nav
  /// pill (Library). Driven by springs so it moves elastically.
  late final AnimationController _fab = AnimationController.unbounded(
    vsync: this,
    value: 1,
  );

  /// Create menu: 0 = closed, 1 = open. Same springs and jelly as the button.
  late final AnimationController _menu = AnimationController.unbounded(
    vsync: this,
  );

  /// True while the menu is open or still closing, so the button stays above
  /// the dimmed backdrop until the close animation has finished.
  bool _menuLayer = false;

  /// Keeps one button (and its state) while it moves between layers: under
  /// the nav pill normally, above the dimmed backdrop while the menu is open.
  final _fabKey = GlobalKey();

  // Slow, near-critically damped springs: the button glides with no bounce;
  // the jelly feel comes from the deformation in [_createButton] instead.
  static final _showSpring = SpringDescription.withDampingRatio(
    mass: 1,
    stiffness: 175,
    ratio: 0.9,
  );
  static final _hideSpring = SpringDescription.withDampingRatio(
    mass: 1,
    stiffness: 200,
    ratio: 0.95,
  );

  // Create menu: a lightly underdamped spring, so the panel eases just past
  // full size (~1.5%) and settles with no visible bounce; ~0.35s in all.
  static final _menuOpenSpring = SpringDescription.withDampingRatio(
    mass: 1,
    stiffness: 380,
    ratio: 0.8,
  );
  // Closing is the open's elastic in reverse: the panel swells ~5% (the
  // mirror of the open's overshoot), then squashes quickly back into the
  // button. A back-in curve rather than a spring, which would dip below 0.
  static const _menuCloseCurve = Cubic(0.4, 0, 0.7, -0.45);
  static const _menuCloseDuration = Duration(milliseconds: 380);

  /// Rows run on their own clock so their one-by-one entrance is visible:
  /// the panel's spring reaches full size in ~0.16s, too quick to read as a
  /// sequence. See [CreateMenu] for each row's slot.
  late final AnimationController _rows = AnimationController(
    vsync: this,
    duration: CreateMenu.entranceDuration,
    reverseDuration: const Duration(milliseconds: 300),
  );

  /// Signed jelly deformation for a speed in px/s: positive while the panel
  /// grows, negative as it springs back — so it stretches tall, then squashes
  /// wide, then settles. Kept subtle: soft-saturating at about ±7%.
  static double _wobble(double speed) {
    final x = speed / 500;
    return 0.10 * x / (1 + x.abs());
  }

  @override
  void initState() {
    super.initState();
    if (!Get.isRegistered<ShellController>()) Get.put(ShellController());
    if (!Get.isRegistered<ExploreController>()) Get.put(ExploreController());
    if (!Get.isRegistered<StudioController>()) Get.put(StudioController());
    if (!Get.isRegistered<WalletController>()) Get.put(WalletController());
    if (!Get.isRegistered<LibraryController>()) Get.put(LibraryController());
    if (!Get.isRegistered<ToolsController>()) Get.put(ToolsController());
    GenerationService.instance.onFinished = (job) {
      if (ResultScreen.isVisible) return;
      final ctx = Get.overlayContext ?? appNavigatorKey.currentContext;
      if (ctx == null || !ctx.mounted) return;
      if (job.status == JobStatus.succeeded) {
        TopNotification.success(
          ctx,
          job.savedToLibrary
              ? 'Your creation is ready! Saved to Library.'
              : 'Your creation is ready!',
        );
      } else if (job.status == JobStatus.failed) {
        TopNotification.error(
          ctx,
          job.error ?? 'Generation failed. Credits refunded.',
        );
      }
    };
  }

  @override
  void dispose() {
    _fab.dispose();
    _menu.dispose();
    _rows.dispose();
    super.dispose();
  }

  void _setTab(HomeTab tab) {
    if (tab == _tab) return;
    setState(() => _tab = tab);
    // Hidden on Library; it comes back only when Explore is chosen.
    final target = tab == HomeTab.explore ? 1.0 : 0.0;
    if (MediaQuery.disableAnimationsOf(context)) {
      _fab.value = target;
      return;
    }
    final spring = target == 1 ? _showSpring : _hideSpring;
    _fab
        .animateWith(
          SpringSimulation(spring, _fab.value, target, _fab.velocity),
        )
        .then((_) {
          if (mounted) _fab.value = target;
        });
  }

  /// Liquid stretch amount for a speed in px/s: soft-saturating, ~15% peak.
  static double _jelly(double speed) {
    final x = speed.abs() / 420;
    return 0.26 * x / (1 + x);
  }

  void _setMenu(bool open) {
    if (open == _menuOpen) return;
    setState(() {
      _menuOpen = open;
      if (open) _menuLayer = true;
    });
    final target = open ? 1.0 : 0.0;
    if (MediaQuery.disableAnimationsOf(context)) {
      _menu.value = target;
      _rows.value = target;
      if (!open) setState(() => _menuLayer = false);
      return;
    }
    // Rows enter bottom-up after the panel starts; they leave top-down
    // (the same timeline reversed) and are gone just before the panel is.
    open ? _rows.forward() : _rows.reverse();
    final TickerFuture run = open
        ? _menu.animateWith(
            SpringSimulation(
              _menuOpenSpring,
              _menu.value,
              target,
              _menu.velocity,
            ),
          )
        : _menu.animateTo(
            target,
            duration: _menuCloseDuration * _menu.value.clamp(0.3, 1.0),
            curve: _menuCloseCurve,
          );
    run.then((_) {
      if (!mounted) return;
      _menu.value = target;
      if (!open) setState(() => _menuLayer = false);
    });
  }

  Widget _createButton(double navBottom) {
    return Positioned(
      key: _fabKey,
      right: 19,
      bottom: navBottom + 7,
      child: AnimatedBuilder(
        animation: Listenable.merge([_fab, _menu]),
        builder: (context, child) {
          final v = _fab.value;
          // Slide left until the button's centre sits ~50px inside the pill's
          // right edge (18px gap + half the 65px button + 50).
          const travel = 18 + 32.5 + 50;
          final dx = (1 - v) * -travel;
          final hidden = v < 0.6;

          // Liquid squash & stretch from speed: elongate along the direction
          // of travel and thin out vertically (area stays roughly constant).
          // Anchored at the trailing edge so the front looks pulled forward.
          final speed = _fab.velocity * travel; // px per second, + = rightwards
          // Soft saturation (x / (1 + x)) instead of a hard cap, so the
          // stretch swells and relaxes smoothly; peaks around 15%.
          final stretch = _jelly(speed);
          // As the menu pours out of (or back into) the button, the button
          // squashes softly upward — half the menu's stretch.
          final push = _jelly(_menu.velocity * _menuTravel) * 0.5;
          final sx = (1 + stretch) / (1 + push * 0.85);
          final sy = (1 + push) / (1 + stretch * 0.85);
          final base = (0.55 + 0.45 * v).clamp(0.45, 1.0);

          return IgnorePointer(
            ignoring: hidden,
            child: ExcludeSemantics(
              excluding: hidden,
              child: Opacity(
                // Fades out before it is fully tucked in, and in only once it
                // has started to emerge.
                opacity: ((v - 0.15) / 0.85).clamp(0.0, 1.0),
                child: Transform.translate(
                  offset: Offset(dx, 0),
                  child: Transform(
                    alignment: push > stretch
                        ? Alignment.bottomCenter
                        : speed < 0
                        ? Alignment
                              .centerRight // moving left: trail is right
                        : Alignment.centerLeft,
                    transform: Matrix4.diagonal3Values(base * sx, base * sy, 1),
                    child: child,
                  ),
                ),
              ),
            ),
          );
        },
        child: CreateFab(open: _menuOpen, onTap: _toggleMenu),
      ),
    );
  }

  void _toggleMenu() => _setMenu(!_menuOpen);

  /// The Explore/Library pill. While the create menu opens it tucks in
  /// beside the button — the mirror of the button hiding behind the pill on
  /// Library: it slides right (under the button, which is drawn on top),
  /// shrinks towards it and fades, with the same liquid stretch. It runs on
  /// the menu's own animation, so it starts the moment the popup does, and
  /// comes back out as the popup closes.
  Widget _navPill(double navBottom) {
    return Positioned(
      right: 19 + 65 + 18, // pill ends where the FAB begins
      bottom: navBottom,
      child: AnimatedBuilder(
        animation: _menu,
        builder: (context, child) {
          final raw = _menu.value;
          final h = raw.clamp(0.0, 1.0); // 1 = tucked in
          // Same travel as the button's, mirrored: the pill's right end
          // slides ~50px past the button's centre.
          const travel = 18 + 32.5 + 50;
          // Stretch only while actually moving (not during the popup's
          // small overshoot/swell past fully open).
          final moving = raw > 0 && raw < 1;
          final stretch = moving ? _jelly(_menu.velocity * travel) : 0.0;
          final base = 1 - 0.45 * h;
          return IgnorePointer(
            ignoring: h > 0.4,
            child: ExcludeSemantics(
              excluding: h > 0.4,
              child: Transform.translate(
                offset: Offset(h * travel, 0),
                child: Transform(
                  // Pulled into the button: anchored at the end nearest it,
                  // so the stretch trails behind.
                  alignment: Alignment.centerRight,
                  transform: Matrix4.diagonal3Values(
                    base * (1 + stretch),
                    base / (1 + stretch * 0.85),
                    1,
                  ),
                  child: NavPill(
                    tab: _tab,
                    onChanged: _setTab,
                    // Gone just before it is fully tucked in.
                    fade: ((1 - h - 0.15) / 0.85).clamp(0.0, 1.0),
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  /// How far (px) the menu's motion is treated as travelling, for its speed.
  static const _menuTravel = 260.0;

  Widget _menuPanel(double navBottom) {
    return Positioned(
      right: 19,
      bottom: 110 - 23 + navBottom,
      child: IgnorePointer(
        ignoring: !_menuOpen,
        child: AnimatedBuilder(
          animation: Listenable.merge([_menu, _rows]),
          builder: (context, child) {
            final v = _menu.value;
            final speed = _menu.velocity * _menuTravel; // + = growing
            // Grows out of the button's corner and rises into place; the
            // spring's small overshoot makes it swell just past full size.
            final base = (0.3 + 0.7 * v).clamp(0.25, 1.02);
            final dy = (1 - v).clamp(0.0, 1.0) * 36;
            // Jelly: taller and narrower while growing, shorter and wider as
            // it springs back, keeping its area roughly constant.
            final w = _wobble(speed);
            final sx = base / (1 + w * 0.85);
            final sy = base * (1 + w);
            // Faded via CreateMenu's tint/blur, not Opacity (see GlassBox).
            final fade = ((v - 0.02) / 0.5).clamp(0.0, 1.0);
            return Visibility(
              visible: v > 0.001,
              maintainState: true,
              child: Transform.translate(
                offset: Offset(0, dy),
                child: Transform(
                  // Always anchored at the corner beside the button, so the
                  // panel pours out of it and collapses back into it.
                  alignment: Alignment.bottomRight,
                  transform: Matrix4.diagonal3Values(sx, sy, 1),
                  child: CreateMenu(
                    progress: _rows.value,
                    opacity: fade,
                    onSelect: _openTool,
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }

  void _openTool(CreateTool tool) {
    _setMenu(false);
    if (tool.label == 'AI Generation') {
      Navigator.of(
        context,
      ).push(MaterialPageRoute(builder: (_) => const CreateScreen()));
    } else {
      final t = AppTool.byLabel(tool.label);
      if (t == null) {
        TopNotification.info(context, '${tool.label} is coming soon');
        return;
      }
      Navigator.of(
        context,
      ).push(MaterialPageRoute(builder: (_) => ToolScreen(tool: t)));
    }
  }

  @override
  Widget build(BuildContext context) {
    final safeBottom = MediaQuery.paddingOf(context).bottom;
    // Design: nav pill sits 23px above the bottom, 19px from the right.
    final navBottom = 23 + safeBottom;

    return PopScope(
      canPop: !_menuOpen && _tab == HomeTab.explore,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) return;
        if (_menuOpen) {
          _setMenu(false);
        } else if (_tab != HomeTab.explore) {
          _setTab(HomeTab.explore);
        }
      },
      child: Scaffold(
        backgroundColor: AppColors.background,
        // No field of its own: the Search page's keyboard must not resize
        // (and relayout) Home on every frame while it rises.
        resizeToAvoidBottomInset: false,
        body: Stack(
          children: [
            Positioned.fill(
              child: IndexedStack(
                index: _tab.index,
                children: [
                  ExploreScreen(bottomInset: 76 + navBottom + 24),
                  LibraryScreen(bottomInset: 76 + navBottom + 24),
                ],
              ),
            ),
            // Fade to black behind the nav bar (133px in the design).
            Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              height: 133 + safeBottom,
              child: const IgnorePointer(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [Color(0x00000000), Colors.black],
                    ),
                  ),
                ),
              ),
            ),
            // Drawn before the pill so it can hide behind it. Both rise in
            // last after the splash (no fade: they're frosted glass).
            Positioned.fill(
              child: SplashEntrance(
                order: 6,
                fade: false,
                child: Stack(
                  children: [
                    if (!_menuLayer) _createButton(navBottom),
                    _navPill(navBottom),
                  ],
                ),
              ),
            ),
            // Dimmed backdrop + menu.
            Positioned.fill(
              child: IgnorePointer(
                ignoring: !_menuOpen,
                child: AnimatedBuilder(
                  animation: _menu,
                  builder: (context, child) => Opacity(
                    opacity: _menu.value.clamp(0.0, 1.0),
                    child: child,
                  ),
                  child: GestureDetector(
                    onTap: _toggleMenu,
                    child: const ColoredBox(color: Color(0xCC000000)),
                  ),
                ),
              ),
            ),
            _menuPanel(navBottom),
            // While the menu is open it sits above the backdrop as the ✕.
            if (_menuLayer) _createButton(navBottom),
          ],
        ),
      ),
    );
  }
}
