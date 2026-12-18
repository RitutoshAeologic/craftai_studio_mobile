import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../../core/design/designer_catalog.dart';
import '../../../core/design/search_history.dart';
import '../../../core/design/craft_theme.dart';
import '../../../shared/widgets/designer/common.dart';
import 'explore_screen.dart';

/// The search pill (62px high, 32px radius): [text] (or the "Search" hint)
/// 27px in, and an optional [trailing] button 6px from the right end.
///
/// Home's search bar, the Search page's field and the copy that flies
/// between them all draw it the same way.
class SearchPill extends StatelessWidget {
  const SearchPill({super.key, this.text = '', this.field, this.trailing});

  final String text;

  /// Replaces the text (the Search page's live text field).
  final Widget? field;
  final Widget? trailing;

  static const height = 62.0;
  static const hint = 'Search';

  @override
  Widget build(BuildContext context) {
    return Container(
      height: height,
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(32),
      ),
      padding: const EdgeInsets.only(left: 27, right: 6),
      child: Row(
        children: [
          Expanded(
            child:
                field ??
                Text(
                  text.isEmpty ? hint.tr : text,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppText.inter(size: 16),
                ),
          ),
          ?trailing,
        ],
      ),
    );
  }
}

/// The 45px search button at the right end of Home's search bar.
class SearchButtonFace extends StatelessWidget {
  const SearchButtonFace({super.key});

  @override
  Widget build(BuildContext context) => const SizedBox(
    width: 45,
    height: 45,
    child: Stack(
      alignment: Alignment.center,
      children: [
        AppSvg('search_circle', width: 45, height: 45),
        AppSvg('search', width: 16, height: 16),
      ],
    ),
  );
}

/// Opens [SearchScreen] from Home's search bar: the bar flies up and widens
/// into the field under the header while the page darkens and the keyboard
/// rises; past searches drop in below it once it lands. Closing plays it
/// back.
///
/// Pops with the query to search for, or null when cancelled.
class SearchRoute extends PageRoute<String> {
  SearchRoute({
    required this.sourceKey,
    required this.sourceRect,
    String text = '',
  }) : text = TextEditingController(text: text);

  /// Home's search bar and where it was when tapped (navigator space).
  final GlobalKey sourceKey;
  final Rect sourceRect;

  /// The query being typed (shared by the field and the flying copy).
  final TextEditingController text;
  final focus = FocusNode();

  /// The page's field.
  final fieldKey = GlobalKey();

  /// The Home search bar standing in for the flying copy (hidden).
  static final flyingFrom = ValueNotifier<GlobalKey?>(null);

  static const duration = Duration(milliseconds: 520);
  static const reverseDuration = Duration(milliseconds: 400);

  /// Material's standard ease: a soft start and a long, gentle landing, the
  /// same both ways (so reversing mid-flight never jumps).
  static const curve = Curves.fastOutSlowIn;

  /// Figma 148:357: the field 35px under the header (y 133), the card 8px
  /// under the field (y 203), both 388 wide with 26px a side.
  static const headerGap = 35.0;
  static const cardGap = 8.0;
  static const side = 26.0;

  /// The search button sits 7px from the field's right end (Home's, 6px).
  static const buttonInset = 1.0;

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
    WidgetsBinding.instance.addPostFrameCallback((_) => _handOver());
    return f;
  }

  /// The first frame of a push is built offstage (HeroController): keep
  /// Home's bar until the copy can be seen.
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
  bool didPop(String? result) {
    // The keyboard goes down while the bar flies home.
    focus.unfocus();
    return super.didPop(result);
  }

  @override
  void install() {
    super.install();
    animation!.addStatusListener((status) {
      if (status == AnimationStatus.dismissed &&
          flyingFrom.value == sourceKey) {
        flyingFrom.value = null;
      }
    });
  }

  @override
  void dispose() {
    if (flyingFrom.value == sourceKey) flyingFrom.value = null;
    text.dispose();
    focus.dispose();
    super.dispose();
  }

  /// [key]'s rect in [nav]'s coordinates, or null when it isn't laid out.
  static Rect? rectOf(GlobalKey key, NavigatorState nav) {
    final box = key.currentContext?.findRenderObject();
    final space = nav.overlay?.context.findRenderObject();
    if (box is! RenderBox || !box.attached || !box.hasSize) return null;
    if (space is! RenderBox || !space.attached) return null;
    return box.localToGlobal(Offset.zero, ancestor: space) & box.size;
  }

  /// Where the page's field sits: full width less 26px a side, 35px under
  /// the 49px header (which is 8px below the status bar, as on every
  /// screen).
  ///
  /// Reads only the safe area and the screen size, so the keyboard's rise
  /// rebuilds nothing.
  static Rect fieldRect(BuildContext context) => Rect.fromLTWH(
    side,
    MediaQuery.paddingOf(context).top + 8 + 49 + headerGap,
    MediaQuery.sizeOf(context).width - side * 2,
    SearchPill.height,
  );

  @override
  Widget buildPage(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
  ) => SearchScreen(route: this);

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
            // Its own Material, so the copy's text has no debug underline.
            child: Material(
              type: MaterialType.transparency,
              child: AnimatedBuilder(
                animation: Listenable.merge([animation, text]),
                builder: (context, _) => _flyer(context, animation),
              ),
            ),
          ),
        ),
      ],
    );
  }

  /// The flying bar, only while the route animates; at rest the real ones
  /// (Home's bar or the page's field) show, in the very same place.
  Widget _flyer(BuildContext context, Animation<double> animation) {
    final status = animation.status;
    if (status == AnimationStatus.completed ||
        status == AnimationStatus.dismissed) {
      return const SizedBox.shrink();
    }
    final nav = navigator!;
    final from = rectOf(sourceKey, nav) ?? sourceRect;
    final to = rectOf(fieldKey, nav) ?? fieldRect(context);
    final t = curve.transform(animation.value);
    return Stack(
      children: [
        Positioned.fromRect(
          rect: Rect.lerp(from, to, t)!,
          child: SearchPill(
            text: text.text,
            // The search button rides along, easing 1px in to its place.
            trailing: Padding(
              padding: EdgeInsets.only(right: buttonInset * t),
              child: const SearchButtonFace(),
            ),
          ),
        ),
      ],
    );
  }
}

/// Search page (Figma "Search", node 148:357): the field under the header
/// and, below it, the past searches matching what is typed.
class SearchScreen extends StatefulWidget {
  const SearchScreen({super.key, required this.route});

  final SearchRoute route;

  @override
  State<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends State<SearchScreen> {
  late List<String> _suggestions;
  late List<FeedItem> _results;
  bool _submitted = false;
  String _lastText = '';

  TextEditingController get _text => widget.route.text;

  SearchHistory get _history => SearchHistory.instance;

  List<String> _filteredSuggestions(String raw) {
    final trimmed = raw.trim().toLowerCase();
    if (_submitted || trimmed.isEmpty) return const [];
    return _history
        .matching(raw)
        .where((s) => s.trim().toLowerCase() != trimmed)
        .toList();
  }

  @override
  void initState() {
    super.initState();
    _lastText = _text.text;
    _suggestions = _filteredSuggestions(_text.text);
    _results = filterFeed(query: _text.text);
    _text.addListener(_update);
    _history.addListener(_update);
    _history.load();
  }

  @override
  void dispose() {
    _text.removeListener(_update);
    _history.removeListener(_update);
    super.dispose();
  }

  /// Past searches matching what is typed (none for an empty field or exact
  /// entered text), and the posts it finds, live. Rebuilds only when needed.
  void _update() {
    if (_text.text != _lastText) {
      _lastText = _text.text;
      _submitted = false;
    }
    final next = _filteredSuggestions(_text.text);
    final found = filterFeed(query: _text.text);
    if (_same(next, _suggestions) &&
        _same(
          [for (final i in found) i.id],
          [for (final i in _results) i.id],
        )) {
      return;
    }
    setState(() {
      _suggestions = next;
      _results = found;
    });
  }

  static bool _same<T>(List<T> a, List<T> b) =>
      a.length == b.length &&
      [for (var i = 0; i < a.length; i++) a[i] == b[i]].every((x) => x);

  /// Runs the search in place: records history, dismisses keyboard, and keeps
  /// results visible on [SearchScreen] without popping back to Home.
  void _search(String query) {
    final q = query.trim();
    if (q.isNotEmpty) {
      _history.add(q);
    }
    widget.route.focus.unfocus();
    setState(() {
      _submitted = true;
      _suggestions = const [];
      _results = filterFeed(query: q);
    });
  }

  void _pick(String suggestion) {
    _lastText = suggestion;
    _text.value = TextEditingValue(
      text: suggestion,
      selection: TextSelection.collapsed(offset: suggestion.length),
    );
    _search(suggestion);
  }

  @override
  Widget build(BuildContext context) {
    final route = widget.route;
    final anim = route.animation ?? kAlwaysCompleteAnimation;
    final headerTop = MediaQuery.paddingOf(context).top + 8;
    final field = SearchRoute.fieldRect(context);

    return Scaffold(
      backgroundColor: Colors.transparent,
      resizeToAvoidBottomInset: false,
      body: Stack(
        children: [
          // Backdrop and header: darken in softly over Home (whose header
          // and glow are in the same place). Tapping the empty area closes.
          Positioned.fill(
            child: FadeTransition(
              opacity: anim.drive(
                CurveTween(curve: const Interval(0, 0.55, curve: Curves.ease)),
              ),
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () {
                  if (_text.text.trim().isNotEmpty || _submitted) {
                    widget.route.focus.unfocus();
                    return;
                  }
                  Navigator.of(context).maybePop();
                },
                child: Stack(
                  children: [
                    const Positioned.fill(
                      child: ColoredBox(color: AppColors.background),
                    ),
                    GlowBackground(dy: headerTop - 49),
                    Positioned(
                      left: 0,
                      right: 0,
                      top: headerTop,
                      child: AppHeader(
                        leading: AppBackButton(
                          onTap: () =>
                              Navigator.of(context).pop(_text.text.trim()),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          // Under the field: past searches (8px below it), then the posts
          // found, 14px further down (Figma: card at 203, feed at 437).
          Positioned(
            left: 0,
            right: 0,
            top: field.bottom + SearchRoute.cardGap,
            bottom: 0,
            child: ListView(
              padding: EdgeInsets.zero,
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
              children: [
                // The card drops in as the field lands; out first on close.
                _Reveal(
                  animation: anim,
                  interval: const Interval(0.5, 1, curve: Curves.easeOutCubic),
                  dy: -10,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: SearchRoute.side,
                    ),
                    child: _SuggestionCard(
                      suggestions: _suggestions,
                      onPick: _pick,
                    ),
                  ),
                ),
                // The feed glides up from where Home's sat.
                _Reveal(
                  animation: anim,
                  interval: const Interval(0.3, 1, curve: Curves.easeOutCubic),
                  dy: 48,
                  child: _Results(
                    items: _results,
                    query: _text.text,
                    onClear: _text.clear,
                  ),
                ),
                const _KeyboardSpace(),
              ],
            ),
          ),
          // The field: hidden while its copy flies (it still has the focus,
          // so the keyboard rises with the flight).
          Positioned.fromRect(
            rect: field,
            child: AnimatedBuilder(
              animation: anim,
              builder: (context, child) => Opacity(
                opacity: anim.status == AnimationStatus.completed ? 1 : 0,
                child: child,
              ),
              child: SizedBox(
                key: route.fieldKey,
                child: SearchPill(
                  field: TextField(
                    controller: _text,
                    focusNode: route.focus,
                    autofocus: true,
                    cursorColor: Colors.white,
                    textInputAction: TextInputAction.search,
                    onSubmitted: _search,
                    style: AppText.inter(size: 16),
                    decoration: InputDecoration(
                      isCollapsed: true,
                      border: InputBorder.none,
                      hintText: SearchPill.hint.tr,
                      hintStyle: AppText.inter(size: 16),
                    ),
                  ),
                  trailing: Padding(
                    padding: const EdgeInsets.only(
                      right: SearchRoute.buttonInset,
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (_text.text.isNotEmpty)
                          GestureDetector(
                            behavior: HitTestBehavior.opaque,
                            onTap: () {
                              _text.clear();
                              _submitted = false;
                              widget.route.focus.requestFocus();
                            },
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 8,
                              ),
                              child: Icon(
                                Icons.close_rounded,
                                size: 18,
                                color: Colors.white.withValues(alpha: 0.7),
                              ),
                            ),
                          ),
                        Semantics(
                          button: true,
                          label: 'Run search',
                          child: GestureDetector(
                            behavior: HitTestBehavior.opaque,
                            onTap: () => _search(_text.text),
                            child: const SearchButtonFace(),
                          ),
                        ),
                      ],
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

/// Fades [child] in over [interval] of the route's animation while it
/// slides [dy] px into place. Its child is a repaint boundary, so the
/// images under it are not redrawn every frame.
class _Reveal extends StatelessWidget {
  const _Reveal({
    required this.animation,
    required this.interval,
    required this.dy,
    required this.child,
  });

  final Animation<double> animation;
  final Curve interval;
  final double dy;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final v = animation.drive(CurveTween(curve: interval));
    return FadeTransition(
      opacity: v,
      child: AnimatedBuilder(
        animation: v,
        builder: (context, child) => Transform.translate(
          offset: Offset(0, (1 - v.value) * dy),
          child: child,
        ),
        child: RepaintBoundary(child: child),
      ),
    );
  }
}

/// The posts matching what is typed (all of them for an empty field), in
/// Home's two-column feed.
class _Results extends StatelessWidget {
  const _Results({
    required this.items,
    required this.query,
    required this.onClear,
  });

  final List<FeedItem> items;
  final String query;
  final VoidCallback onClear;

  @override
  Widget build(BuildContext context) {
    if (items.isEmpty) {
      return Padding(
        padding: const EdgeInsets.fromLTRB(31, 24, 31, 0),
        child: Text(
          'No posts found for “${query.trim()}”',
          textAlign: TextAlign.center,
          style: AppText.inter(size: 14, color: AppColors.textMuted),
        ),
      );
    }
    // Home's feed is in the page below: its cards' hero tags stay there.
    return HeroMode(
      enabled: false,
      child: MasonryFeed(items: items, onClear: onClear),
    );
  }
}

/// Room at the end of the list for the keyboard, so the last posts can be
/// scrolled above it. Only this rebuilds as the keyboard moves.
class _KeyboardSpace extends StatelessWidget {
  const _KeyboardSpace();

  @override
  Widget build(BuildContext context) =>
      SizedBox(height: MediaQuery.viewInsetsOf(context).bottom + 24);
}

/// The matching past searches (Figma 148:467: 388 wide, 25px radius, rows
/// at 14px / 2.62 line height from 21px down, text 27px in; at most
/// [SearchHistory.limit] rows). Grows and shrinks smoothly as the list
/// changes; new rows fade in one after another. Hidden when nothing matches.
class _SuggestionCard extends StatelessWidget {
  const _SuggestionCard({required this.suggestions, required this.onPick});

  final List<String> suggestions;
  final ValueChanged<String> onPick;

  static const rowHeight = 14 * 2.62;

  /// Design: rows from y 224 on the card at 203; card ends 15.6 below the
  /// fifth row (423).
  static const padTop = 21.0;
  static const padBottom = 423 - 224 - 5 * rowHeight; // 15.6

  /// The feed starts 14px under the card (Figma: 423 → 437), or 14px under
  /// the field when there is no card.
  static const feedGap = 14.0;

  @override
  Widget build(BuildContext context) {
    // Grows and shrinks smoothly (the feed below follows); the card fades
    // in and out pinned to its top edge, never re-centred.
    return AnimatedSize(
      duration: const Duration(milliseconds: 300),
      curve: Curves.easeInOutCubic,
      alignment: Alignment.topCenter,
      child: AnimatedSwitcher(
        duration: const Duration(milliseconds: 220),
        switchInCurve: Curves.easeOut,
        switchOutCurve: Curves.easeIn,
        layoutBuilder: (current, previous) => Stack(
          alignment: Alignment.topCenter,
          children: [...previous, ?current],
        ),
        child: suggestions.isEmpty
            ? const SizedBox(
                key: ValueKey('none'),
                width: double.infinity,
                height: feedGap - SearchRoute.cardGap,
              )
            : Padding(
                key: const ValueKey('withCard'),
                padding: const EdgeInsets.only(bottom: feedGap),
                child: Container(
                  key: const ValueKey('card'),
                  width: double.infinity,
                  padding: const EdgeInsets.only(
                    top: padTop,
                    bottom: padBottom,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.surface,
                    borderRadius: BorderRadius.circular(25),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      for (final (i, s) in suggestions.indexed)
                        _SuggestionRow(
                          key: ValueKey(s),
                          text: s,
                          order: i,
                          onTap: () => onPick(s),
                        ),
                    ],
                  ),
                ),
              ),
      ),
    );
  }
}

/// One suggestion; fades and rises 6px in when it first appears, [order]
/// × 35 ms after the first.
class _SuggestionRow extends StatefulWidget {
  const _SuggestionRow({
    super.key,
    required this.text,
    required this.order,
    required this.onTap,
  });

  final String text;
  final int order;
  final VoidCallback onTap;

  @override
  State<_SuggestionRow> createState() => _SuggestionRowState();
}

class _SuggestionRowState extends State<_SuggestionRow>
    with SingleTickerProviderStateMixin {
  static const _rise = 260;
  static const _step = 35;

  // The wait before this row is part of its own animation (no timer).
  late final _delay = _step * widget.order;
  late final _in = AnimationController(
    vsync: this,
    duration: Duration(milliseconds: _delay + _rise),
  )..forward();

  @override
  void dispose() {
    _in.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: widget.text,
      excludeSemantics: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: widget.onTap,
        child: AnimatedBuilder(
          animation: _in,
          builder: (context, child) {
            final v = Interval(
              _delay / (_delay + _rise),
              1,
              curve: Curves.easeOutCubic,
            ).transform(_in.value);
            return Opacity(
              opacity: v,
              child: Transform.translate(
                offset: Offset(0, (1 - v) * 6),
                child: child,
              ),
            );
          },
          child: SizedBox(
            height: _SuggestionCard.rowHeight,
            child: Padding(
              padding: const EdgeInsets.only(left: 27, right: 21),
              child: Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  widget.text,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppText.inter(
                    size: 14,
                    color: const Color(0xFFB8B8B8),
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
