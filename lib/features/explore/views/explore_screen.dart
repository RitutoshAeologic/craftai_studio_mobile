import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart' show HapticFeedback;
import 'package:get/get.dart';

import '../../../data/models/explore_card_model.dart';
import '../../auth/presentation/widgets/guest_auth_gate.dart';
import '../../library/controllers/collection_controller.dart';
import '../../library/widgets/save_to_collection_sheet.dart';
import '../controllers/explore_controller.dart';

import '../../../core/design/designer_ai_facade.dart';
import '../../../core/design/designer_catalog.dart';
import '../../../core/design/craft_theme.dart';
import '../../../shared/widgets/designer/common.dart';
import '../../../shared/widgets/designer/dropdown_menu.dart';
import '../../../shared/widgets/designer/feed_card.dart';
import '../../../features/studio/presentation/views/create_screen.dart';
import '../../../features/explore/views/template_screen.dart';
import '../../../features/explore/views/post_details_screen.dart';
import '../../../features/explore/views/search_screen.dart';
import '../../../shared/widgets/designer/splash_gate.dart';

/// Home feed ("Explore" tab).
///
/// One continuous scroll, with no sudden swaps:
/// * the search bar scrolls up and sticks 9px under the header once it gets
///   there, and the filter chips stick 14px under it the same way;
/// * the headline and "Trending Ideas" fade out as they scroll up;
/// * the bar behind the stuck search/chips fades in as the chips arrive, with
///   a soft gradient edge so the feed fades out under it instead of being cut.
class ExploreScreen extends StatefulWidget {
  const ExploreScreen({super.key, required this.bottomInset});

  /// Space kept free at the bottom for the floating nav bar.
  final double bottomInset;

  @override
  State<ExploreScreen> createState() => _ExploreScreenState();
}

/// Positions of the scroll content's parts, in scroll-content coordinates
/// (their on-screen y at scroll offset 0). Measured after layout.
class _Layout {
  const _Layout({
    required this.headlineTop,
    required this.headlineHeight,
    required this.searchTop,
    required this.trendTop,
    required this.chipsTop,
  });

  final double headlineTop;
  final double headlineHeight;
  final double searchTop;
  final double trendTop;
  final double chipsTop;

  bool closeTo(_Layout o) =>
      (headlineTop - o.headlineTop).abs() < 0.5 &&
      (headlineHeight - o.headlineHeight).abs() < 0.5 &&
      (searchTop - o.searchTop).abs() < 0.5 &&
      (trendTop - o.trendTop).abs() < 0.5 &&
      (chipsTop - o.chipsTop).abs() < 0.5;
}

class _ExploreScreenState extends State<ExploreScreen> {
  final _scroll = ScrollController();
  // Search: the query applied to the feed, and Home's search bar (the
  // Search page's field flies from and back to it).
  String _query = '';
  final _searchKey = GlobalKey();
  final _stackKey = GlobalKey();
  final _headlineKey = GlobalKey();
  final _searchSlotKey = GlobalKey();
  final _trendKey = GlobalKey();
  final _chipsSlotKey = GlobalKey();
  int _filter = 0;

  // Feed filters (Category / Trending / Models chips).
  String _category = 'All';
  FeedSort _sort = FeedSort.forYou;
  String _model = allModels;

  /// Chip whose menu is open (its chevron points up meanwhile).
  int? _openMenu;
  _Layout? _layout;
  Drag? _drag;

  // Stuck layout below the header: 9 → search (62) → 14 → chips (31) → 15.
  static const _searchGap = 9.0;
  static const _searchH = 62.0;
  static const _chipsGap = 14.0;
  static const _chipsH = 31.0;
  static const _barBottomGap = 15.0;

  /// Gap between the header and the headline at rest.
  static const _introTop = 37.0;

  /// Height of the soft fade under the stuck bar.
  static const _edge = 36.0;

  /// Scroll distance over which the bar fades in as the chips arrive.
  static const _barFade = 28.0;

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  double get _offset => _scroll.hasClients ? _scroll.offset : 0;

  void _scheduleMeasure() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final stack = _stackKey.currentContext?.findRenderObject() as RenderBox?;
      double? top(GlobalKey k) {
        final b = k.currentContext?.findRenderObject() as RenderBox?;
        if (stack == null || b == null || !b.attached) return null;
        return b.localToGlobal(Offset.zero, ancestor: stack).dy + _offset;
      }

      final headline = top(_headlineKey);
      final search = top(_searchSlotKey);
      final trend = top(_trendKey);
      final chips = top(_chipsSlotKey);
      if (headline == null ||
          search == null ||
          trend == null ||
          chips == null) {
        return;
      }
      final next = _Layout(
        headlineTop: headline,
        headlineHeight: _headlineKey.currentContext!.size!.height,
        searchTop: search,
        trendTop: trend,
        chipsTop: chips,
      );
      if (_layout == null || !_layout!.closeTo(next)) {
        setState(() => _layout = next);
      }
    });
  }

  // The stuck search bar and chips sit outside the scroll view, so drags that
  // start on them are handed to it (keeping momentum and overscroll).
  void _dragStart(DragStartDetails d) =>
      _drag = _scroll.position.drag(d, () => _drag = null);
  void _dragUpdate(DragUpdateDetails d) => _drag?.update(d);
  void _dragEnd(DragEndDetails d) => _drag?.end(d);
  void _dragCancel() => _drag?.cancel();

  Widget _forwardDrags(Widget child) => GestureDetector(
    behavior: HitTestBehavior.translucent,
    onVerticalDragStart: _dragStart,
    onVerticalDragUpdate: _dragUpdate,
    onVerticalDragEnd: _dragEnd,
    onVerticalDragCancel: _dragCancel,
    child: child,
  );

  @override
  Widget build(BuildContext context) {
    _scheduleMeasure();
    final headerTop = MediaQuery.paddingOf(context).top + 8;
    final glowDy = headerTop - 49;
    final headerBottom = headerTop + 49;
    final searchStuck = headerBottom + _searchGap;
    final chipsStuck = searchStuck + _searchH + _chipsGap;
    final barBottom = chipsStuck + _chipsH + _barBottomGap;
    final layout = _layout;

    return Stack(
      key: _stackKey,
      children: [
        GlowBackground(dy: glowDy),
        CustomScrollView(
          controller: _scroll,
          slivers: [
            SliverPadding(
              padding: EdgeInsets.only(top: headerBottom + _introTop),
              sliver: SliverToBoxAdapter(
                child: _intro(headerBottom, searchStuck),
              ),
            ),
            SliverToBoxAdapter(
              child: SplashEntrance(order: 5, fade: false, child: _feedPanel()),
            ),
          ],
        ),
        // Background behind the header and the stuck bar: black with the same
        // glow, so content passes underneath seamlessly. The header part is
        // always solid; the bar part fades in as the chips arrive, and ends
        // in a soft gradient edge.
        Positioned(
          left: 0,
          right: 0,
          top: 0,
          height: barBottom + _edge,
          child: IgnorePointer(
            child: AnimatedBuilder(
              animation: _scroll,
              builder: (context, child) {
                final chipsY = layout == null
                    ? double.infinity
                    : layout.chipsTop - _offset;
                final p = ((chipsStuck + _barFade - chipsY) / _barFade).clamp(
                  0.0,
                  1.0,
                );
                final h = barBottom + _edge;
                return ShaderMask(
                  blendMode: BlendMode.dstIn,
                  shaderCallback: (rect) => LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    stops: [
                      0,
                      headerBottom / h,
                      (headerBottom + 24) / h,
                      barBottom / h,
                      1,
                    ],
                    colors: [
                      Colors.white,
                      Colors.white,
                      Colors.white.withValues(alpha: p),
                      Colors.white.withValues(alpha: p),
                      Colors.white.withValues(alpha: 0),
                    ],
                  ).createShader(rect),
                  child: child,
                );
              },
              child: ClipRect(
                child: Stack(
                  children: [
                    const Positioned.fill(
                      child: ColoredBox(color: Colors.black),
                    ),
                    GlowBackground(dy: glowDy),
                  ],
                ),
              ),
            ),
          ),
        ),
        Positioned(
          left: 0,
          right: 0,
          top: headerTop,
          child: SplashEntrance(
            order: 0,
            fade: false,
            child: AppHeader(wordmarkKey: SplashGate.wordmarkKey),
          ),
        ),
        // The one search bar: scrolls with the page until it reaches the
        // header, then stays there.
        if (layout != null)
          AnimatedBuilder(
            animation: _scroll,
            builder: (context, child) => Positioned(
              left: 0,
              right: 0,
              top: (layout.searchTop - _offset).clamp(
                searchStuck,
                double.infinity,
              ),
              child: child!,
            ),
            child: SplashEntrance(
              order: 2,
              fade: false,
              child: _forwardDrags(
                _SearchRow(
                  pillKey: _searchKey,
                  query: _query,
                  onOpen: _openSearch,
                  onClear: () => setState(() => _query = ''),
                ),
              ),
            ),
          ),
        // The one chips row: same, stopping just under the search bar, where
        // it eases into the stuck style.
        if (layout != null)
          AnimatedBuilder(
            animation: _scroll,
            builder: (context, _) {
              final y = layout.chipsTop - _offset;
              final stuck = ((chipsStuck + _barFade - y) / _barFade).clamp(
                0.0,
                1.0,
              );
              return Positioned(
                left: 0,
                right: 0,
                top: y.clamp(chipsStuck, double.infinity),
                child: SplashEntrance(
                  order: 4,
                  fade: false,
                  child: _forwardDrags(_filterChips(stuck: stuck)),
                ),
              );
            },
          ),
      ],
    );
  }

  /// Fades [child] out as it scrolls up past [line]: fully shown while its
  /// top is at least [distance] below the line, gone when it reaches it.
  Widget _fadeAbove({
    required Widget child,
    required double Function(_Layout) top,
    required double line,
    required double distance,
  }) {
    return AnimatedBuilder(
      animation: _scroll,
      builder: (context, child) {
        final layout = _layout;
        final o = layout == null
            ? 1.0
            : ((top(layout) - _offset - line) / distance).clamp(0.0, 1.0);
        return Opacity(opacity: o, child: child);
      },
      child: child,
    );
  }

  Widget _intro(double headerBottom, double searchStuck) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Headline: fades from the first pixel of scroll and is gone just as
        // its top reaches the header, so it never looks clipped by it.
        _fadeAbove(
          top: (l) => l.headlineTop,
          line: headerBottom,
          distance: _introTop,
          child: SplashEntrance(
            order: 1,
            child: Padding(
              key: _headlineKey,
              padding: const EdgeInsets.symmetric(horizontal: 31),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 325),
                child: Text(
                  'Bring Your ideas to life with CraftAI'.tr,
                  style: AppText.inter(size: 32, weight: FontWeight.w800),
                ),
              ),
            ),
          ),
        ),
        const SizedBox(height: 23),
        // The search bar itself is drawn above the page (see build).
        SizedBox(key: _searchSlotKey, height: _searchH),
        const SizedBox(height: 23),
        // Trending: fades as it rises towards the stuck search bar — gone
        // as its top meets the bar's bottom edge.
        _fadeAbove(
          top: (l) => l.trendTop,
          line: searchStuck + _searchH,
          distance: 60,
          child: SplashEntrance(
            order: 3,
            child: Column(
              key: _trendKey,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.only(left: 31),
                  child: Text(
                    'Trending Ideas'.tr,
                    style: AppText.inter(
                      size: 16,
                      letterSpacing: AppText.track(16),
                      height: 19.8 / 16,
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                const _TrendingRow(),
              ],
            ),
          ),
        ),
        const SizedBox(height: 14),
      ],
    );
  }

  Widget _feedPanel() {
    return DecoratedBox(
      decoration: const BoxDecoration(
        color: AppColors.surfaceSubtle,
        borderRadius: BorderRadius.vertical(top: Radius.circular(32)),
      ),
      child: Padding(
        padding: EdgeInsets.only(top: 20, bottom: widget.bottomInset),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // The chips are drawn above the page (see build).
            SizedBox(key: _chipsSlotKey, height: _chipsH),
            const SizedBox(height: 23),
            Obx(() {
              if (Get.isRegistered<ExploreController>()) {
                final ctrl = Get.find<ExploreController>();
                if (ctrl.isInitialLoading.value) {
                  return const Padding(
                    padding: EdgeInsets.symmetric(vertical: 48),
                    child: Center(
                      child: CircularProgressIndicator(
                        color: AppColors.brandPink,
                      ),
                    ),
                  );
                }
                final remote = ctrl.filteredCards;
                if (remote.isNotEmpty || ctrl.cards.isNotEmpty) {
                  final items = _mapRemoteCards(_sortRemoteCards(remote));
                  return MasonryFeed(items: items, onClear: _clearFilters);
                }
              }
              return MasonryFeed(
                items: filterFeed(
                  category: _category,
                  model: _model,
                  sort: _sort,
                  query: _query,
                ),
                onClear: _clearFilters,
              );
            }),
          ],
        ),
      ),
    );
  }

  /// Chip [i]'s label: its name, or the value picked in its menu.
  String _chipLabel(int i) => switch (i) {
    0 => (_category == 'All' ? feedFilters[0] : _category).tr,
    1 => (_sort == FeedSort.forYou ? feedFilters[1] : _sort.label).tr,
    _ => (_model == allModels ? feedFilters[2] : _model).tr,
  };

  bool _chipActive(int i) => switch (i) {
    0 => _category != 'All',
    1 => _sort != FeedSort.forYou,
    _ => _model != allModels,
  };

  Widget _filterChips({required double stuck}) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.symmetric(horizontal: 31),
      child: Row(
        children: [
          for (var i = 0; i < feedFilters.length; i++) ...[
            if (i > 0) const SizedBox(width: 7),
            Builder(
              builder: (chipContext) => _FilterChip(
                label: _chipLabel(i),
                spec: _ChipSpec.all[i],
                selected: _filter == i || _chipActive(i) || _openMenu == i,
                open: _openMenu == i,
                stuck: stuck,
                onTap: () => _openFilter(i, chipContext),
              ),
            ),
          ],
        ],
      ),
    );
  }

  /// Opens chip [i]'s menu attached to it, and applies the pick.
  Future<void> _openFilter(int i, BuildContext chip) async {
    if (_openMenu != null) return;
    final box = chip.findRenderObject() as RenderBox?;
    if (box == null || !box.attached) return;
    final nav = Navigator.of(context);
    final rect =
        box.localToGlobal(
          Offset.zero,
          ancestor: nav.context.findRenderObject(),
        ) &
        box.size;
    HapticFeedback.selectionClick();
    setState(() {
      _filter = i;
      _openMenu = i;
    });
    final dynamicCategories = Get.isRegistered<ExploreController>()
        ? Get.find<ExploreController>().categories.toList()
        : feedCategories;
    final categoryOptions = dynamicCategories.isEmpty
        ? feedCategories
        : [
            if (!dynamicCategories.any((c) => c.toLowerCase() == 'all')) 'All',
            ...dynamicCategories,
          ];
    final (title, options, current) = switch (i) {
      0 => ('Category', categoryOptions, _category),
      1 => (
        'Sort feed',
        [for (final s in FeedSort.values) s.label],
        _sort.label,
      ),
      _ => (
        'Models',
        [allModels, for (final m in ModelCatalog.imageModels) m.name],
        _model,
      ),
    };
    final picked = await nav.push(
      DropdownMenuRoute<String>(
        anchor: rect,
        title: title.tr,
        options: options,
        current: current,
        label: (o) => o.tr,
      ),
    );
    if (!mounted) return;
    setState(() {
      _openMenu = null;
      if (picked == null) return;
      switch (i) {
        case 0:
          _category = picked;
          if (Get.isRegistered<ExploreController>()) {
            Get.find<ExploreController>().setCategory(picked);
          }
        case 1:
          _sort = FeedSort.values.firstWhere((s) => s.label == picked);
        default:
          _model = picked;
          if (Get.isRegistered<ExploreController>()) {
            Get.find<ExploreController>().setModel(picked);
          }
      }
    });
  }

  /// Opens the Search page from the search bar; applies what it returns.
  Future<void> _openSearch() async {
    if (SearchRoute.flyingFrom.value != null) return;
    final nav = Navigator.of(context);
    final from = SearchRoute.rectOf(_searchKey, nav);
    if (from == null) return;
    HapticFeedback.selectionClick();
    final query = await nav.push(
      SearchRoute(sourceKey: _searchKey, sourceRect: from, text: _query),
    );
    if (!mounted || query == null) return;
    setState(() => _query = query);
    if (Get.isRegistered<ExploreController>()) {
      Get.find<ExploreController>().setSearchQuery(query);
    }
  }

  List<ExploreCardModel> _sortRemoteCards(List<ExploreCardModel> source) {
    final list = List<ExploreCardModel>.from(source);
    switch (_sort) {
      case FeedSort.forYou:
        return list;
      case FeedSort.trending:
        double score(ExploreCardModel c) {
          final engagement =
              (c.likeCount * 2.0) +
              (c.remixCount * 4.0) +
              (c.downloadCount * 1.5) +
              (c.isTrending ? 50.0 : 0.0);
          final dt = DateTime.tryParse(c.createdAt);
          final ageHours = dt == null
              ? 24.0
              : DateTime.now().difference(dt).inHours.clamp(0, 720).toDouble();
          return engagement / math.pow(ageHours + 2.0, 1.5);
        }
        list.sort((a, b) => score(b).compareTo(score(a)));
        return list;
      case FeedSort.liked:
        list.sort((a, b) => b.likeCount.compareTo(a.likeCount));
        return list;
      case FeedSort.newest:
        list.sort((a, b) {
          final da = DateTime.tryParse(a.createdAt) ?? DateTime(2000);
          final db = DateTime.tryParse(b.createdAt) ?? DateTime(2000);
          return db.compareTo(da);
        });
        return list;
    }
  }

  List<FeedItem> _mapRemoteCards(List<ExploreCardModel> cards) {
    return List.generate(cards.length, (i) {
      final c = cards[i];
      final h = switch (c.aspectRatio) {
        '9:16' || '3:4' || '4:5' => 272.0,
        '16:9' => 184.0,
        _ => (i.isEven ? 236.0 : 210.0),
      };
      final created = DateTime.tryParse(c.createdAt);
      final daysAgo = created == null
          ? 0
          : DateTime.now().difference(created).inDays.clamp(0, 3650);
      return FeedItem(
        c.id,
        FeedPost(
          image: c.previewUrl,
          title: c.title,
          author: c.authorName,
          prompt: c.fullPrompt,
          category: c.category,
          model: c.modelUsed,
          style: c.toolApplied,
          likes: c.likeCount,
          views: c.remixCount * 12,
          daysAgo: daysAgo,
          downloads: c.downloadCount,
          seed: c.seed,
          remixFee: c.remixFee,
          creatorRoyaltyCut: c.creatorRoyaltyCut,
          sourceCard: c,
        ),
        h,
      );
    });
  }

  void _clearFilters() {
    setState(() {
      _query = '';
      _category = 'All';
      _sort = FeedSort.forYou;
      _model = allModels;
    });
    if (Get.isRegistered<ExploreController>()) {
      Get.find<ExploreController>().resetFilters();
    }
  }
}

class _SearchRow extends StatelessWidget {
  const _SearchRow({
    required this.pillKey,
    required this.query,
    required this.onOpen,
    required this.onClear,
  });

  final GlobalKey pillKey;
  final String query;
  final VoidCallback onOpen;
  final VoidCallback onClear;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 26),
      child: Row(
        children: [
          Expanded(
            // Opens the Search page; hidden while its copy is flying there
            // and back (or the page is open).
            child: ValueListenableBuilder<GlobalKey?>(
              valueListenable: SearchRoute.flyingFrom,
              builder: (context, flying, child) =>
                  Opacity(opacity: flying == pillKey ? 0 : 1, child: child),
              child: Semantics(
                button: true,
                label: query.isEmpty ? 'Search' : 'Search: $query',
                // Not excluded: the clear button inside must stay reachable.
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: onOpen,
                  child: SearchPill(
                    key: pillKey,
                    text: query,
                    // With a query applied, the button clears it.
                    trailing: query.isEmpty
                        ? _CircleButton(
                            semanticLabel: 'Search',
                            onTap: onOpen,
                            child: const SearchButtonFace(),
                          )
                        : _CircleButton(
                            semanticLabel: 'Clear search',
                            onTap: onClear,
                            child: const SizedBox(
                              width: 45,
                              height: 45,
                              child: Stack(
                                alignment: Alignment.center,
                                children: [
                                  AppSvg(
                                    'search_circle',
                                    width: 45,
                                    height: 45,
                                  ),
                                  Icon(
                                    Icons.close_rounded,
                                    size: 18,
                                    // Same dark as the search icon on the
                                    // white circle.
                                    color: Color(0xFF24282C),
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
        ],
      ),
    );
  }
}

class _CircleButton extends StatelessWidget {
  const _CircleButton({
    required this.child,
    required this.onTap,
    required this.semanticLabel,
  });

  final Widget child;
  final VoidCallback onTap;
  final String semanticLabel;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: semanticLabel,
      child: Material(
        type: MaterialType.transparency,
        shape: const CircleBorder(),
        clipBehavior: Clip.antiAlias,
        child: InkWell(onTap: onTap, child: child),
      ),
    );
  }
}

class _TrendingRow extends StatelessWidget {
  const _TrendingRow();

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 79 + 2 + 20,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 21),
        itemCount: trendingIdeas.length,
        separatorBuilder: (_, _) => const SizedBox(width: 10),
        itemBuilder: (context, i) {
          final idea = trendingIdeas[i];
          return GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute(builder: (_) => TemplateScreen(idea: idea)),
            ),
            child: SizedBox(
              width: 79,
              child: Column(
                children: [
                  Image.asset(idea.image, width: 79, height: 79),
                  const SizedBox(height: 2),
                  Text(
                    idea.label,
                    maxLines: 1,
                    softWrap: false,
                    overflow: TextOverflow.visible,
                    style: AppText.inter(
                      size: 12,
                      color: AppColors.textMuted,
                      letterSpacing: AppText.track(12),
                      height: 19.8 / 12,
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

/// Per-chip layout from the exported SVG (314×31 row, chips 104/98/98 wide —
/// Trending widened to 104 for its chevron —
/// 7px apart): label inset, and the half-pixel vertical offsets of the label
/// baseline (19.5 or 20) and chevron (centred at 15.5 or 16).
class _ChipSpec {
  const _ChipSpec({
    required this.width,
    this.left,
    this.right,
    this.chevron = false,
    this.textDy = 0,
    this.chevronDy = 0,
  });

  final double width;
  final double? left; // null → label centred (no chevron)
  final double? right;
  final bool chevron;
  final double textDy;
  final double chevronDy;

  static const all = [
    // Category: label at x≈15.5, chevron x 79–89 (15px from the edge).
    _ChipSpec(width: 104, left: 15.5, right: 15, chevron: true, textDy: -0.36),
    // Trending: opens a menu too (Sort feed), so it gets the same chevron,
    // laid out like Category (label 15.5px in, chevron 15px from the edge).
    _ChipSpec(
      width: 104,
      left: 15.5,
      right: 15,
      chevron: true,
      textDy: 0.14,
      chevronDy: 0.5,
    ),
    // Models: label at x≈22.5, chevron 14px from the edge.
    _ChipSpec(
      width: 98,
      left: 22.5,
      right: 14,
      chevron: true,
      textDy: 0.14,
      chevronDy: 0.5,
    ),
  ];
}

class _FilterChip extends StatelessWidget {
  const _FilterChip({
    required this.label,
    required this.spec,
    required this.selected,
    required this.stuck,
    required this.onTap,
    this.open = false,
  });

  final String label;
  final _ChipSpec spec;
  final bool selected;

  /// Its menu is showing: the chevron points up.
  final bool open;

  /// 0 = in the feed (exported SVG style), 1 = stuck under the search bar
  /// (scrolled Home frame: no idle fill, #EAEAEA selected stroke). Blended
  /// continuously as the chips arrive, so the style never switches abruptly.
  final double stuck;
  final VoidCallback onTap;

  static const _height = 31.0;
  static const _radius = 15.5;

  // Selected fill: white 30% → 10% at 70% fill opacity, between the SVG's
  // exact points (12.4429, −33.7512) → (23.9807, 35.6577) on the 104×31 chip.
  static const _onFill = LinearGradient(
    begin: Alignment(12.4429 / 104 * 2 - 1, -33.7512 / 31 * 2 - 1),
    end: Alignment(23.9807 / 104 * 2 - 1, 35.6577 / 31 * 2 - 1),
    colors: [Color(0x4DFFFFFF), Color(0x1AFFFFFF)],
  );

  // Selected stroke: #555555 → #BBBBBB at 50%, from (−26, −19.5) to
  // (124.992, 55.3873).
  static const _onStroke = LinearGradient(
    begin: Alignment(-26 / 104 * 2 - 1, -19.5 / 31 * 2 - 1),
    end: Alignment(124.992 / 104 * 2 - 1, 55.3873 / 31 * 2 - 1),
    colors: [Color(0x80555555), Color(0x80BBBBBB)],
  );

  /// The design's width, or wider to fit a longer picked value.
  double _width(TextStyle style) {
    final tp = TextPainter(
      text: TextSpan(text: label, style: style),
      textDirection: TextDirection.ltr,
      maxLines: 1,
    )..layout();
    final w = tp.width;
    tp.dispose();
    final need = spec.left == null
        ? w + 2 * 16
        : spec.left! + w + 8 + (spec.chevron ? 10 : 0) + spec.right!;
    return math.max(spec.width, need.ceilToDouble());
  }

  @override
  Widget build(BuildContext context) {
    final width = _width(
      AppText.inter(size: 12, letterSpacing: AppText.track(12)),
    );
    final text = Transform.translate(
      offset: Offset(0, spec.textDy),
      child: Text(
        label,
        maxLines: 1,
        softWrap: false,
        overflow: TextOverflow.fade,
        style: AppText.inter(
          size: 12,
          color: selected ? Colors.white : AppColors.textMuted,
          letterSpacing: AppText.track(12),
          height: 19.8 / 12,
        ),
      ),
    );
    final content = spec.left == null
        ? Center(child: text)
        : Padding(
            padding: EdgeInsets.only(left: spec.left!, right: spec.right!),
            child: Row(
              children: [
                Expanded(
                  child: Align(alignment: Alignment.centerLeft, child: text),
                ),
                if (spec.chevron)
                  Transform.translate(
                    offset: Offset(0, spec.chevronDy),
                    // Down chevron, 10×5, #5E5E5E; turns up while open.
                    child: AnimatedRotation(
                      turns: open ? 0.5 : 0,
                      duration: const Duration(milliseconds: 340),
                      curve: const Cubic(0.3, 1.12, 0.6, 1),
                      child: const RotatedBox(
                        quarterTurns: 1,
                        child: AppSvg('chevron_small', width: 5, height: 10),
                      ),
                    ),
                  ),
              ],
            ),
          );

    final Widget chip;
    if (selected) {
      chip = GlassBox(
        key: const ValueKey('on'),
        width: width,
        height: _height,
        radius: _radius,
        fillOpacity: 0.7,
        gradient: _onFill,
        child: CustomPaint(
          foregroundPainter: _StrokePainter(
            radius: _radius,
            gradient: _onStroke,
            color: AppColors.chipBorderPinned,
            mix: stuck,
          ),
          child: content,
        ),
      );
    } else {
      chip = SizedBox(
        key: const ValueKey('off'),
        width: width,
        height: _height,
        child: DecoratedBox(
          decoration: BoxDecoration(
            // #0E0E0E in the feed, fading out as the row sticks.
            color: AppColors.chipIdleFill.withValues(alpha: 1 - stuck),
            // 1px #1C1C1C stroke, drawn inside the 31px pill.
            border: Border.all(color: AppColors.chipIdleBorder),
            borderRadius: BorderRadius.circular(_radius),
          ),
          child: content,
        ),
      );
    }

    return Semantics(
      button: true,
      selected: selected,
      child: GestureDetector(
        onTap: onTap,
        child: AnimatedSwitcher(
          duration: const Duration(milliseconds: 150),
          child: chip,
        ),
      ),
    );
  }
}

/// 1px pill outline centred 0.5px inside the edge, as in the SVG; painted
/// with a gradient (BoxBorder cannot take one).
class _StrokePainter extends CustomPainter {
  const _StrokePainter({
    required this.radius,
    required this.gradient,
    required this.color,
    this.mix = 0,
  });

  final double radius;
  final Gradient gradient;
  final Color color;

  /// 0 = [gradient] stroke, 1 = solid [color] stroke, cross-faded between.
  final double mix;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final rrect = RRect.fromRectAndRadius(
      rect.deflate(0.5),
      Radius.circular(radius - 0.5),
    );
    Paint stroke() => Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1;
    if (mix < 1) {
      canvas.saveLayer(
        rect.inflate(1),
        Paint()..color = Colors.white.withValues(alpha: 1 - mix),
      );
      canvas.drawRRect(rrect, stroke()..shader = gradient.createShader(rect));
      canvas.restore();
    }
    if (mix > 0) {
      canvas.drawRRect(rrect, stroke()..color = color.withValues(alpha: mix));
    }
  }

  @override
  bool shouldRepaint(_StrokePainter old) =>
      old.gradient != gradient ||
      old.color != color ||
      old.radius != radius ||
      old.mix != mix;
}

/// What a post's Like, Save and Generate do, wherever the post is shown
/// (home feed, its details page, the Library's Saved tab).
Future<void> handlePostAction(
  BuildContext context,
  FeedItem item,
  PostAction action,
) async {
  switch (action) {
    case PostAction.like:
      if (!await GuestAuthGate.ensureSignedIn(
        context,
        title: 'Sign in to like posts'.tr,
        message: 'Sign in to like creations and sync your favorites.'.tr,
      )) {
        return;
      }
      if (Get.isRegistered<ExploreController>()) {
        final ctrl = Get.find<ExploreController>();
        final idx = ctrl.cards.indexWhere((c) => c.id == item.id);
        if (idx != -1) {
          await ctrl.toggleLike(item.id);
          final nowLiked = ctrl.cards[idx].isLiked;
          final next = {...feedLikes.value};
          nowLiked ? next.add(item.id) : next.remove(item.id);
          feedLikes.value = next;
          break;
        }
      }
      toggleFeedLike(item.id);
      if (Get.isRegistered<ExploreController>()) {
        final nowLiked = feedLikes.value.contains(item.id);
        final ok = await Get.find<ExploreController>().syncLikeToCloud(item.id, nowLiked);
        if (!ok) {
          toggleFeedLike(item.id); // revert if Supabase write failed
        }
      }
    case PostAction.generate:
      await Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => CreateScreen(initialPrompt: item.post.prompt),
        ),
      );
    case PostAction.save:
      if (!await GuestAuthGate.ensureSignedIn(
        context,
        title: 'Sign in to save'.tr,
        message: 'Sign in to save creations to your collections.'.tr,
      )) {
        return;
      }
      if (!context.mounted) return;
      HapticFeedback.lightImpact();
      if (!Get.isRegistered<CollectionController>()) {
        Get.put(CollectionController());
      }
      SaveToCollectionSheet.show(
        context,
        itemId: item.id,
        imageUrl: item.image,
      );
  }
}

/// The two-column feed of [FeedCard]s (Home, and the Search page's results).
class MasonryFeed extends StatelessWidget {
  const MasonryFeed({super.key, required this.items, required this.onClear});

  /// The filtered, sorted cards.
  final List<FeedItem> items;

  /// Resets the filters (from the empty state).
  final VoidCallback onClear;

  @override
  Widget build(BuildContext context) {
    void act(FeedItem item, PostAction action) =>
        handlePostAction(context, item, action);
    Widget column(List<FeedItem> items) => Column(
      children: [
        for (var i = 0; i < items.length; i++) ...[
          if (i > 0) const SizedBox(height: 12),
          RepaintBoundary(
            child: FeedCard(
              key: ValueKey(items[i].id),
              item: items[i],
              onAction: act,
              onOpen: () => openPostDetails(context, items[i], onAction: act),
            ),
          ),
        ],
      ],
    );

    if (items.isEmpty) {
      return SizedBox(
        width: double.infinity,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(31, 48, 31, 200),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Text(
                'No posts match these filters'.tr,
                textAlign: TextAlign.center,
                style: AppText.inter(size: 15, color: AppColors.textMuted),
              ),
              const SizedBox(height: 14),
              GestureDetector(
                onTap: onClear,
                child: SizedBox(
                  width: 150,
                  height: 40,
                  child: BrandPill(
                    child: Center(
                      child: Text(
                        'Clear filters'.tr,
                        style: AppText.inter(
                          size: 14,
                          weight: FontWeight.w600,
                          color: Colors.black,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      );
    }

    final (left, right) = feedColumns(items);
    // Re-lays out smoothly when a filter changes.
    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 280),
      switchInCurve: Curves.easeOutCubic,
      switchOutCurve: Curves.easeInCubic,
      transitionBuilder: (child, a) => FadeTransition(
        opacity: a,
        child: SlideTransition(
          position: Tween(
            begin: const Offset(0, 0.02),
            end: Offset.zero,
          ).animate(a),
          child: child,
        ),
      ),
      layoutBuilder: (current, previous) => Stack(
        alignment: Alignment.topCenter,
        children: [
          // The outgoing copy shares hero tags with the new one.
          for (final p in previous) HeroMode(enabled: false, child: p),
          ?current,
        ],
      ),
      child: Padding(
        key: ValueKey([for (final i in items) i.id].join()),
        padding: const EdgeInsets.symmetric(horizontal: 21),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(child: column(left)),
            const SizedBox(width: 10),
            Expanded(child: column(right)),
          ],
        ),
      ),
    );
  }
}
