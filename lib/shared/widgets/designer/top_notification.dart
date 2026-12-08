import 'dart:async';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';

import '../../../core/design/craft_theme.dart';

/// The app's navigator, so notifications can be shown from anywhere
/// (e.g. when a background generation finishes).
final appNavigatorKey = GlobalKey<NavigatorState>();

enum NotifyKind { success, error, info }

/// Rounded dark-glass notification that drops in at the top of the screen,
/// stays for [visibleFor] and dismisses itself. One at a time: a new one
/// replaces the one showing. Swipe it up to dismiss early.
///
/// Every success message, alert and status in the app goes through here,
/// so they all look the same.
class TopNotification {
  TopNotification._();

  static const visibleFor = Duration(seconds: 2);
  static const _anim = Duration(milliseconds: 220);

  static OverlayEntry? _entry;
  static GlobalKey<_BannerState>? _key;

  static void success(
    BuildContext? context,
    String message, {
    String? actionLabel,
    VoidCallback? onAction,
  }) => show(
    context,
    message,
    kind: NotifyKind.success,
    actionLabel: actionLabel,
    onAction: onAction,
  );

  static void error(
    BuildContext? context,
    String message, {
    String? actionLabel,
    VoidCallback? onAction,
  }) => show(
    context,
    message,
    kind: NotifyKind.error,
    actionLabel: actionLabel,
    onAction: onAction,
  );

  static void info(
    BuildContext? context,
    String message, {
    String? actionLabel,
    VoidCallback? onAction,
  }) => show(
    context,
    message,
    kind: NotifyKind.info,
    actionLabel: actionLabel,
    onAction: onAction,
  );

  static void show(
    BuildContext? context,
    String message, {
    NotifyKind kind = NotifyKind.info,
    String? actionLabel,
    VoidCallback? onAction,
  }) {
    final overlay =
        (context != null && context.mounted
            ? Overlay.maybeOf(context, rootOverlay: true)
            : null) ??
        appNavigatorKey.currentState?.overlay;
    if (overlay == null) return;
    dismiss(immediately: true);
    final key = GlobalKey<_BannerState>();
    late final OverlayEntry entry;
    entry = OverlayEntry(
      builder: (_) => _Banner(
        key: key,
        message: message,
        kind: kind,
        actionLabel: actionLabel,
        onAction: onAction,
        onGone: () {
          if (identical(_entry, entry)) {
            _entry = null;
            _key = null;
          }
          entry.remove();
        },
      ),
    );
    _entry = entry;
    _key = key;
    overlay.insert(entry);
    final view = ui.PlatformDispatcher.instance.implicitView;
    if (view != null) {
      SemanticsService.sendAnnouncement(view, message, TextDirection.ltr);
    }
  }

  /// Hides the notification showing, if any.
  static void dismiss({bool immediately = false}) {
    final entry = _entry, key = _key;
    if (entry == null) return;
    _entry = null;
    _key = null;
    if (immediately || key?.currentState == null) {
      if (entry.mounted) entry.remove();
    } else {
      key!.currentState!.hide();
    }
  }
}

class _Banner extends StatefulWidget {
  const _Banner({
    super.key,
    required this.message,
    required this.kind,
    required this.onGone,
    this.actionLabel,
    this.onAction,
  });

  final String message;
  final NotifyKind kind;
  final String? actionLabel;
  final VoidCallback? onAction;
  final VoidCallback onGone;

  @override
  State<_Banner> createState() => _BannerState();
}

class _BannerState extends State<_Banner> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: TopNotification._anim,
  );
  Timer? _timer;
  double _drag = 0;
  bool _hiding = false;

  @override
  void initState() {
    super.initState();
    _c.forward();
    _timer = Timer(TopNotification.visibleFor, hide);
  }

  @override
  void dispose() {
    _timer?.cancel();
    _c.dispose();
    super.dispose();
  }

  Future<void> hide() async {
    if (_hiding || !mounted) return;
    _hiding = true;
    _timer?.cancel();
    await _c.reverse();
    widget.onGone();
  }

  @override
  Widget build(BuildContext context) {
    final top = MediaQuery.paddingOf(context).top + 10;
    final (icon, tint) = switch (widget.kind) {
      NotifyKind.success => (Icons.check_circle_rounded, AppColors.brandPink),
      NotifyKind.error => (
        Icons.error_outline_rounded,
        const Color(0xFFFF8A80),
      ),
      NotifyKind.info => (Icons.info_outline_rounded, Colors.white),
    };
    final reduce = MediaQuery.disableAnimationsOf(context);
    final curve = CurvedAnimation(
      parent: _c,
      curve: Curves.easeOutCubic,
      reverseCurve: Curves.easeInCubic,
    );

    return Positioned(
      left: 16,
      right: 16,
      top: top,
      child: AnimatedBuilder(
        animation: curve,
        builder: (context, child) => Opacity(
          opacity: curve.value,
          child: Transform.translate(
            offset: Offset(0, (reduce ? 0 : -24 * (1 - curve.value)) + _drag),
            child: child,
          ),
        ),
        child: GestureDetector(
          onVerticalDragUpdate: (d) =>
              setState(() => _drag = (_drag + d.delta.dy).clamp(-80.0, 0.0)),
          onVerticalDragEnd: (d) {
            if (_drag < -24 || d.primaryVelocity! < -300) {
              hide();
            } else {
              setState(() => _drag = 0);
            }
          },
          child: Material(
            type: MaterialType.transparency,
            child: Semantics(
              container: true,
              liveRegion: true,
              child: ClipRRect(
                borderRadius: BorderRadius.circular(22),
                child: BackdropFilter(
                  filter: ui.ImageFilter.blur(sigmaX: 25, sigmaY: 25),
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: const Color(0xE61C1C1C),
                      borderRadius: BorderRadius.circular(22),
                      border: Border.all(
                        color: Colors.white.withValues(alpha: 0.10),
                      ),
                    ),
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(minHeight: 52),
                      child: Padding(
                        padding: EdgeInsets.fromLTRB(
                          16,
                          10,
                          widget.actionLabel == null ? 18 : 6,
                          10,
                        ),
                        child: Row(
                          children: [
                            Icon(icon, color: tint, size: 20),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Text(
                                widget.message,
                                maxLines: 3,
                                overflow: TextOverflow.ellipsis,
                                style: AppText.inter(
                                  size: 14,
                                  height: 1.35,
                                  letterSpacing: AppText.track(14),
                                ),
                              ),
                            ),
                            if (widget.actionLabel != null)
                              TextButton(
                                onPressed: () {
                                  widget.onAction?.call();
                                  hide();
                                },
                                style: TextButton.styleFrom(
                                  foregroundColor: AppColors.brandPink,
                                  minimumSize: const Size(48, 40),
                                  shape: const StadiumBorder(),
                                ),
                                child: Text(
                                  widget.actionLabel!,
                                  style: AppText.inter(
                                    size: 14,
                                    weight: FontWeight.w600,
                                    color: AppColors.brandPink,
                                  ),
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
          ),
        ),
      ),
    );
  }
}
