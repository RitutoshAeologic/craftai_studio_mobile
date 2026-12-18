import 'dart:math' as math;
import 'dart:ui' show ImageFilter;

import 'package:flutter/gestures.dart' show Drag;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:get/get.dart';

import '../../../core/design/craft_theme.dart';
import '../../../shared/widgets/designer/common.dart';
import '../controllers/template_controller.dart';
import '../models/app_template_model.dart';
import 'basic_create_screen.dart';
import '../../explore/views/search_screen.dart' show SearchPill, SearchRoute;

/// Basic Mode's home (Figma "AeoCraftAI Basic Mode": "1st", and "2nd" for
/// the whole feed once scrolled). The header and search bar stay put; below
/// them the theme styles and the Suggestion sheet scroll, the sheet rising
/// to just under the search bar.
///
/// All positions are the 440-wide design's, with the header placed under the
/// status bar like every other screen (design header top: 49).
class BasicHomeScreen extends StatefulWidget {
  const BasicHomeScreen({super.key, this.bottomInset = 0});

  /// Extra space kept clear at the bottom for the floating nav bar.
  final double bottomInset;

  @override
  State<BasicHomeScreen> createState() => _BasicHomeScreenState();
}

class _BasicHomeScreenState extends State<BasicHomeScreen> {
  final _scroll = ScrollController();

  /// The backdrop behind the header fades out over this far below it,
  /// ending just above "Theme style" once it has risen under the header
  /// (Figma "4th").
  static const _edge = 18.0;

  /// The theme section's height ("Theme style" to the labels' bottom).
  static const _themeH = 147.0;

  Drag? _drag;

  /// The applied search (filters the suggestions), and what it was opened
  /// from: the bar (also while it shrinks) or the round button.
  String _query = '';
  final _barKey = GlobalKey();
  final _circleKey = GlobalKey();

  late final TemplateController _catalog =
      Get.isRegistered<TemplateController>()
          ? Get.find<TemplateController>()
          : Get.put(TemplateController());

  Future<void> _openSearch(GlobalKey from) async {
    if (SearchRoute.flyingFrom.value != null) return;
    final nav = Navigator.of(context);
    final rect = SearchRoute.rectOf(from, nav);
    if (rect == null) return;
    HapticFeedback.selectionClick();
    final query = await nav.push(
      SearchRoute(sourceKey: from, sourceRect: rect, text: _query),
    );
    if (!mounted || query == null) return;
    final trimmed = query.trim();
    _catalog.searchQuery.value = trimmed;
    setState(() => _query = trimmed);
  }

  void _clearSearch() {
    HapticFeedback.selectionClick();
    _catalog.searchQuery.value = '';
    setState(() => _query = '');
  }

  /// Dynamic suggestions from Supabase/Backend (falls back to starter cards offline).
  List<BasicSuggestion> get _shown {
    if (_catalog.templates.isNotEmpty) {
      return _catalog.filteredTemplates
          .map(BasicSuggestion.fromTemplateModel)
          .toList();
    }
    final q = _query.toLowerCase();
    if (q.isEmpty) return _cards;
    return [
      for (final c in _cards)
        if ('${c.title} ${c.overlay ?? ''} ${c.scene}'.toLowerCase().contains(
          q,
        ))
          c,
    ];
  }

  /// Hides [child] while the Search page's copy of it is flying.
  Widget _hiddenWhileFlying(GlobalKey key, Widget child) =>
      ValueListenableBuilder<GlobalKey?>(
        valueListenable: SearchRoute.flyingFrom,
        builder: (context, flying, child) =>
            Opacity(opacity: flying == key ? 0 : 1, child: child),
        child: child,
      );

  /// Vertical drags on the theme section scroll the page.
  Widget _forwardDrags(Widget child) => GestureDetector(
    behavior: HitTestBehavior.translucent,
    onVerticalDragStart: (d) =>
        _drag = _scroll.position.drag(d, () => _drag = null),
    onVerticalDragUpdate: (d) => _drag?.update(d),
    onVerticalDragEnd: (d) => _drag?.end(d),
    onVerticalDragCancel: () => _drag?.cancel(),
    child: child,
  );

  /// Scrolling this far turns the search bar into the round Search button
  /// at the start of the theme row ("1st" → "4th": the row rises from
  /// design y 236 to 163).
  static const _morph = 73.0;

  /// The theme section's top: design y 190, rising with the page by up to
  /// [_morph] (to 117, just under the header).
  double _themeTop(double o) {
    final off = _scroll.hasClients ? _scroll.offset : 0.0;
    return 190 + o - off.clamp(0.0, _morph);
  }

  /// 0 before [from], 1 after [to], linear between.
  static double fade0(double p, double from, double to) =>
      ((p - from) / (to - from)).clamp(0.0, 1.0);

  /// The morph's sideways progress: quick, then settling.
  static double _sideways(double p) => Curves.easeOutQuart.transform(p);

  /// How far the search bar has turned into the round button: 0 at rest,
  /// 1 once scrolled [_morph] px, following the finger both ways.
  double get _p =>
      _scroll.hasClients ? (_scroll.offset / _morph).clamp(0.0, 1.0) : 0.0;

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  static const _themes = [
    ('AI Trending', 'theme_ai_trending', 'ai-trending'),
    ('Prewedding', 'theme_prewedding', 'prewedding'),
    ("Valentine's Day", 'theme_valentine', 'valentines-day'),
    ('Birthday’s', 'theme_birthday', 'birthdays'),
    ('Love', 'theme_love', 'love'),
  ];

  static const _cards = [
    BasicSuggestion(
      title: 'Pre Wedding Couple',
      image: 'card_prewedding',
      cost: 20,
      people: ['avatar_1', 'avatar_2'],
      couple: true,
      scene:
          'a romantic Indian pre-wedding portrait of a couple, the groom on '
          'the left in a cream sherwani and the bride on the right in a red '
          'and gold bridal lehenga with heavy gold jewellery and a dupatta '
          'over her head, close together, soft warm cinematic light',
      // "1st": the first card's button label is 16px.
      labelSize: 16,
    ),
    BasicSuggestion(
      title: 'Jai Hanuman',
      image: 'card_hanuman',
      cost: 20,
      people: ['avatar_big'],
      overlay: 'Jai Shree Ram',
      compose: true,
      video: 'basic_hanuman',
      scene:
          'a devotional portrait in front of a grand golden Lord Hanuman, '
          'warm temple light, saffron tones, festive and spiritual',
    ),
    BasicSuggestion(
      title: 'Jai Khatu Shayam',
      image: 'card_khatu',
      cost: 20,
      people: ['avatar_big'],
      compose: true,
      scene:
          'a devotional portrait at the Khatu Shyam temple, flowers and '
          'decorated shrine behind, warm festive light',
    ),
  ];

  void _create(BuildContext context, BasicSuggestion card) {
    HapticFeedback.lightImpact();
    Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => BasicCreateScreen(card: card)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final pad = MediaQuery.paddingOf(context);
    final headerTop = pad.top + 8;
    // Design y → screen y.
    final o = headerTop - 49;
    return ColoredBox(
      color: AppColors.background,
      child: Stack(
        children: [
          GlowBackground(dy: o),
          // Everything under the search bar scrolls (design y 190 on), on
          // up under the header and search bar.
          Positioned.fill(
            child: ListView(
              // Keeps the scroll place when Basic's nav switches away and
              // back (the page is rebuilt each time).
              key: const PageStorageKey('basic-home-feed'),
              controller: _scroll,
              padding: EdgeInsets.only(top: 190 + o),
              children: [
                // The theme section is drawn above the feed (it stops under
                // the header); this keeps its place.
                const SizedBox(height: _themeH),
                const SizedBox(height: 20),
                _suggestions(context, pad.bottom + widget.bottomInset),
              ],
            ),
          ),
          // Behind the header and the theme section: black with the same
          // glow as the page, so it can't be seen except where the feed
          // passes under it; its last few px fade, so the feed's top edge
          // slides softly out of sight instead of being cut.
          AnimatedBuilder(
            animation: _scroll,
            builder: (context, child) {
              final bottom = _themeTop(o) + _themeH;
              final h = bottom + _edge;
              return Positioned(
                left: 0,
                right: 0,
                top: 0,
                height: h,
                child: IgnorePointer(
                  child: ShaderMask(
                    blendMode: BlendMode.dstIn,
                    shaderCallback: (rect) => LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      stops: [0, bottom / h, 1],
                      colors: const [
                        Colors.white,
                        Colors.white,
                        Color(0x00FFFFFF),
                      ],
                    ).createShader(rect),
                    child: child,
                  ),
                ),
              );
            },
            child: ClipRect(
              child: Stack(
                children: [
                  const Positioned.fill(child: ColoredBox(color: Colors.black)),
                  GlowBackground(dy: o),
                ],
              ),
            ),
          ),
          // Theme style: scrolls up with the page until it reaches the
          // header (Figma "4th"), then stays while the feed scrolls under.
          AnimatedBuilder(
            animation: _scroll,
            builder: (context, _) => Positioned(
              left: 0,
              right: 0,
              top: _themeTop(o),
              height: _themeH,
              child: _forwardDrags(_themeStyles(_p)),
            ),
          ),
          Positioned(
            left: 0,
            right: 0,
            top: headerTop,
            child: const AppHeader(),
          ),
          // The search bar, shrinking into the round Search button as the
          // page scrolls (then the button scrolls on with the theme row).
          AnimatedBuilder(
            animation: _scroll,
            builder: (context, _) => _morphingSearch(o),
          ),
        ],
      ),
    );
  }

  /// "Theme style" / "View All", and the row of round theme pictures.
  Widget _themeStyles(double p) {
    // The pictures make room for the Search button as it arrives.
    final shift = 89 * _sideways(p);
    final title = AppText.inter(size: 16);
    return SizedBox(
      height: 147,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          // Dims briefly while the Search button passes over it.
          Positioned(
            left: 39,
            top: 8,
            child: Opacity(
              opacity: p >= 1 ? 1 : 1 - 0.92 * math.sin(math.pi * p),
              child: Text('Theme style'.tr, style: title),
            ),
          ),
          Positioned(right: 26, top: 8, child: Text('View All'.tr, style: title)),
          Positioned(
            left: 0,
            right: 0,
            top: 46,
            height: 101,
            // Pictures scrolled left fade out before they reach the
            // Search button, which stays fixed on top of them.
            child: ShaderMask(
              blendMode: BlendMode.dstIn,
              shaderCallback: (rect) {
                // Hidden under the (see-through) button, then fading in
                // over the gap before the first picture's resting place.
                final k = shift / 89;
                final from = 98 * k;
                final to = 118 * k;
                if (to <= 0) {
                  return const LinearGradient(
                    colors: [Colors.white, Colors.white],
                  ).createShader(rect);
                }
                return LinearGradient(
                  stops: [from / rect.width, to / rect.width],
                  colors: const [Color(0x00FFFFFF), Colors.white],
                ).createShader(rect);
              },
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                padding: EdgeInsets.only(left: 21 + shift, right: 21),
                itemCount: _themes.length,
                separatorBuilder: (_, _) => const SizedBox(width: 10),
                itemBuilder: (context, i) {
                  final (label, image, slug) = _themes[i];
                  return Obx(() {
                    final selected = _catalog.selectedThemeSlug.value == slug;
                    return GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: () {
                        HapticFeedback.selectionClick();
                        _catalog.selectedThemeSlug.value = slug;
                      },
                      child: SizedBox(
                        width: 79,
                        child: Stack(
                          clipBehavior: Clip.none,
                          alignment: Alignment.topCenter,
                          children: [
                            Container(
                              width: 79,
                              height: 79,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                border: selected
                                    ? Border.all(
                                        color: AppColors.brandPink,
                                        width: 2,
                                      )
                                    : null,
                              ),
                              child: ClipOval(
                                child: Image.asset(
                                  'assets/images/basic/$image.png',
                                  width: 79,
                                  height: 79,
                                  fit: BoxFit.cover,
                                ),
                              ),
                            ),
                            // Centred under its picture; may be wider than it.
                            Positioned(
                              top: 81,
                              child: Text(
                                label,
                                maxLines: 1,
                                softWrap: false,
                                style: AppText.inter(
                                  size: 12,
                                  color: selected
                                      ? Colors.white
                                      : AppColors.textMuted,
                                  weight: selected
                                      ? FontWeight.w600
                                      : FontWeight.w400,
                                  letterSpacing: AppText.track(12),
                                  height: 19.8 / 12,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  });
                },
              ),
            ),
          ),
          // The Search button's resting place; drawn here once the bar has
          // fully become it, so it then scrolls with the row.
          Positioned(
            left: 21,
            top: 46,
            width: 79,
            child: Visibility(
              visible: p >= 1,
              maintainState: true,
              maintainAnimation: true,
              maintainSize: true,
              child: Semantics(
                button: true,
                label: _query.isEmpty ? 'Search' : 'Search: $_query',
                excludeSemantics: true,
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () => _openSearch(_circleKey),
                  child: _hiddenWhileFlying(
                    _circleKey,
                    _SearchCircle(key: _circleKey, label: 1),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// The search bar on its way to the round button (Figma "1st" → "4th"):
  /// its box, the magnifier and the two "Search" labels are placed by the
  /// scroll offset itself, so it moves exactly with the finger.
  Widget _morphingSearch(double o) {
    final p = _p;
    if (p >= 1) return const SizedBox.shrink();
    final t = Curves.easeInOut.transform(p);
    final off = _scroll.hasClients ? _scroll.offset.clamp(0.0, _morph) : 0.0;
    // Bar (design 26, 117, 388×62) → button (21, row top, 79×79).
    final rowTop = 236 + o - off;
    final bar = Rect.fromLTWH(26, 117 + o, 388, 62);
    final dot = Rect.fromLTWH(21, rowTop, 79, 79);
    // Sideways (size, x, and the pictures making room) settles early, so
    // a compact button, not the wide bar, passes the "Theme style" line and
    // lands beside the pictures; up/down follows the scroll evenly.
    final h = _sideways(p);
    // Stretch: the bottom edge pulls ahead towards the button's spot
    // while the top lags behind, so the bar draws out into a tall, slim
    // capsule (thinner as it stretches) that settles into the circle. It is
    // all placed by the scroll offset, so it stretches back the same way.
    final lead = Curves.easeOutQuad.transform(p);
    final lag = Curves.easeInQuad.transform(p);
    final top = bar.top + (dot.top - bar.top) * lag;
    final bottom = bar.bottom + (dot.bottom - bar.bottom) * lead;
    final thin = 12 * math.sin(math.pi * p);
    final left = bar.left + (dot.left - bar.left) * h;
    final right = math.max(
      left + 20,
      bar.right + (dot.right - bar.right) * h - thin,
    );
    final r = Rect.fromLTRB(left + thin / 2, top, right, bottom);
    final radius = r.shortestSide / 2;
    // The magnifier: from the bar's white button to the circle's centre,
    // 16 → 24 px, dark on white → white on glass.
    // Rides at the stretching capsule's centre once off the white button.
    // Starts at the capsule's right end (where the bar's button is) and
    // slides to its centre, so it never leaves the capsule.
    final c = Offset.lerp(
      Offset(r.right - 6 - 22.5, r.center.dy),
      r.center,
      Curves.easeInOut.transform(fade0(p, 0, 0.6)),
    )!;
    final icon = 16 + 8 * t;
    final face = 45 * (1 - 0.35 * t);
    double fade(double from, double to) =>
        ((p - from) / (to - from)).clamp(0.0, 1.0);
    final hasQuery = _query.isNotEmpty;
    return Positioned.fill(
      child: _hiddenWhileFlying(
        _barKey,
        Stack(
          clipBehavior: Clip.none,
          children: [
            Positioned.fromRect(
              rect: r,
              child: Semantics(
                button: true,
                label: hasQuery ? 'Search: $_query' : 'Search',
                excludeSemantics: true,
                child: GestureDetector(
                  key: _barKey,
                  behavior: HitTestBehavior.opaque,
                  onTap: () => _openSearch(_barKey),
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: AppColors.surface,
                      borderRadius: BorderRadius.circular(radius),
                    ),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(radius),
                      child: Align(
                        alignment: Alignment.centerLeft,
                        child: Padding(
                          padding: const EdgeInsets.only(left: 27),
                          child: Opacity(
                            opacity: 1 - fade(0, 0.16),
                            child: Text(
                              hasQuery ? _query : SearchPill.hint.tr,
                              maxLines: 1,
                              softWrap: false,
                              overflow: TextOverflow.clip,
                              style: AppText.inter(size: 16),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
            // The white button behind the dark magnifier, fading away.
            Positioned(
              left: c.dx - face / 2,
              top: c.dy - face / 2,
              width: face,
              height: face,
              child: Opacity(
                opacity: 1 - fade(0.15, 0.7),
                // With a search applied, the button clears it (at rest).
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: hasQuery && p < 0.15
                      ? _clearSearch
                      : () => _openSearch(_barKey),
                  child: Semantics(
                    button: true,
                    label: hasQuery ? 'Clear search' : 'Search',
                    excludeSemantics: true,
                    child: const AppSvg('search_circle', width: 45, height: 45),
                  ),
                ),
              ),
            ),
            Positioned(
              left: c.dx - icon / 2,
              top: c.dy - icon / 2,
              width: icon,
              height: icon,
              // Taps go to the button under it.
              child: IgnorePointer(
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    Opacity(
                      opacity: 1 - fade(0.15, 0.7),
                      child: hasQuery
                          ? const Icon(
                              Icons.close_rounded,
                              size: 18,
                              color: Color(0xFF24282C),
                            )
                          : const AppSvg('search', width: 16, height: 16),
                    ),
                    Opacity(
                      opacity: fade(0.15, 0.7),
                      child: SvgPicture.asset(
                        'assets/images/basic/search_white.svg',
                      ),
                    ),
                  ],
                ),
              ),
            ),
            // The button's label, arriving under it.
            Positioned(
              left: dot.left,
              top: rowTop,
              width: 79,
              child: _SearchCircle(label: fade(0.55, 1), circle: false),
            ),
          ],
        ),
      ),
    );
  }

  /// The Suggestion sheet: full width, rounded top, the cards inside.
  Widget _suggestions(BuildContext context, double safeBottom) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: AppColors.surfaceSubtle,
        borderRadius: BorderRadius.circular(32),
      ),
      child: Padding(
        padding: EdgeInsets.only(top: 18, bottom: 44 + safeBottom),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.only(left: 39),
              child: Text('Suggestion', style: AppText.inter(size: 16)),
            ),
            const SizedBox(height: 16),
            Obx(() {
              final shown = _shown;
              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  for (final (i, card) in shown.indexed) ...[
                    if (i > 0) const SizedBox(height: 16),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 26),
                      child: BasicSuggestionCard(
                        card: card,
                        onCreate: () => _create(context, card),
                      ),
                    ),
                  ],
                  if (shown.isEmpty)
                    SizedBox(
                      width: double.infinity,
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(39, 48, 39, 240),
                        child: Text(
                          'No templates match “$_query”',
                          textAlign: TextAlign.center,
                          style: AppText.inter(
                            size: 14,
                            color: AppColors.textMuted,
                          ),
                        ),
                      ),
                    ),
                ],
              );
            }),
          ],
        ),
      ),
    );
  }
}

/// One suggestion: its picture, people, title and cost.
class BasicSuggestion {
  const BasicSuggestion({
    required this.title,
    required this.image,
    required this.cost,
    required this.people,
    this.templateId,
    this.remoteImageUrl,
    this.remoteVideoUrl,
    this.overlay,
    this.labelSize = 14,
    this.couple = false,
    this.scene = '',
    this.compose = false,
    this.video,
  });

  factory BasicSuggestion.fromTemplateModel(AppTemplateModel m) {
    final img = AppTemplateModel.stripAssetScheme(m.previewImageUrl);
    final vid = m.previewVideoUrl != null
        ? AppTemplateModel.stripAssetScheme(m.previewVideoUrl!)
        : null;
    final people = m.samplePeopleUrls.map((raw) {
      final stripped = AppTemplateModel.stripAssetScheme(raw);
      if (stripped.startsWith('http://') || stripped.startsWith('https://')) {
        return stripped;
      }
      return stripped.split('/').last.replaceAll(RegExp(r'\.\w+$'), '');
    }).toList();
    return BasicSuggestion(
      templateId: m.id,
      title: m.title,
      image: img,
      remoteImageUrl: img,
      remoteVideoUrl: vid,
      cost: m.creditCost.round(),
      people: people.isNotEmpty ? people : const ['avatar_big'],
      overlay: m.defaultOverlayText,
      couple: m.isCouple,
      scene: m.tagline ?? m.title,
      compose: m.isLocalCompose,
    );
  }

  final String? templateId;
  final String? remoteImageUrl;
  final String? remoteVideoUrl;

  /// Create video's template (file name, no extension, in assets/videos).
  final String? video;

  String? get videoPath {
    if (remoteVideoUrl != null && remoteVideoUrl!.isNotEmpty) {
      return remoteVideoUrl;
    }
    return video == null ? null : 'assets/videos/$video.mp4';
  }

  final bool compose;
  final bool couple;
  final String scene;
  final String title;
  final String image;
  final int cost;
  final List<String> people;
  final String? overlay;
  final double labelSize;

  String get imagePath =>
      (remoteImageUrl != null && remoteImageUrl!.isNotEmpty)
          ? remoteImageUrl!
          : 'assets/images/basic/$image.jpg';
}

/// A 388×522 suggestion card (design sizes).
class BasicSuggestionCard extends StatelessWidget {
  const BasicSuggestionCard({
    super.key,
    required this.card,
    required this.onCreate,
  });

  final BasicSuggestion card;
  final VoidCallback onCreate;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 388),
        child: AspectRatio(
          aspectRatio: 388 / 522,
          child: FittedBox(
            fit: BoxFit.contain,
            child: SizedBox(
              width: 388,
              height: 522,
              child: ClipRRect(
                borderRadius: BorderRadius.circular(25),
                child: Stack(
          children: [
            Positioned.fill(
              child: FeedPostImage(
                card.imagePath,
                fit: BoxFit.cover,
              ),
            ),
            if (card.overlay != null)
              Positioned(
                left: 77,
                top: 230,
                child: Text(
                  card.overlay!,
                  style: AppText.inter(
                    size: 32,
                    weight: FontWeight.w800,
                  ).copyWith(fontStyle: FontStyle.italic),
                ),
              ),
            // "AI": on templates the AI makes again with the user's face
            // (not on photo-on-template ones).
            if (!card.compose)
              Positioned(
                left: 13,
                top: 14,
                child: Semantics(
                  label: 'AI template',
                  child: GlassBox(
                    width: 46,
                    height: 46,
                    radius: 23,
                    blur: 34,
                    gradient: const LinearGradient(
                      begin: Alignment(5.50357 / 23 - 1, -50.0825 / 23 - 1),
                      end: Alignment(50.5258 / 23 - 1, 30.6495 / 23 - 1),
                      colors: [Color(0x4DFFFFFF), Color(0x1AFFFFFF)],
                    ),
                    child: Center(
                      child: ExcludeSemantics(
                        child: Text(
                          'AI',
                          style: AppText.inter(
                            size: 15,
                            weight: FontWeight.w600,
                            letterSpacing: AppText.track(15),
                            height: 18 / 15,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            // Like.
            const Positioned(
              left: 325,
              top: 14,
              width: 54,
              height: 54,
              child: Stack(
                alignment: Alignment.center,
                children: [
                  _BasicSvg('heart_circle', 54, 54),
                  _BasicSvg('heart', 28.588, 28.588),
                ],
              ),
            ),
            ..._people(),
            // The frosted strip along the bottom.
            Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              height: 85,
              child: ClipRRect(
                borderRadius: const BorderRadius.vertical(
                  bottom: Radius.circular(24),
                ),
                child: BackdropFilter(
                  filter: ImageFilter.blur(sigmaX: 2.5, sigmaY: 2.5),
                  child: const DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [Color(0x4D000000), Color(0x1A000000)],
                        stops: [0.65612, 0.82099],
                        transform: CssAngle(173.03),
                      ),
                    ),
                  ),
                ),
              ),
            ),
            Positioned(
              left: 19,
              top: 452,
              child: Text(
                card.title,
                style: AppText.inter(
                  size: 15,
                  weight: FontWeight.w600,
                  letterSpacing: AppText.track(15),
                  height: 18 / 15,
                ),
              ),
            ),
            // Creator.
            Positioned(
              left: 16,
              top: 476,
              width: 31,
              height: 31,
              child: Stack(
                alignment: Alignment.center,
                children: [
                  const _BasicSvg('creator_circle', 31, 31),
                  Image(
                    image: avatarEmoji(14.926),
                    width: 14.926,
                    height: 19.519,
                    fit: BoxFit.cover,
                  ),
                ],
              ),
            ),
            Positioned(
              left: 51.59,
              top: 480.59,
              child: Text(
                'Sachin Stark',
                style: AppText.inter(
                  size: 13.778,
                  color: const Color(0xFFEBEBEB),
                  letterSpacing: AppText.track(13.778),
                  height: 22.733 / 13.778,
                ),
              ),
            ),
            Positioned(
              left: 197,
              top: 459,
              width: 181,
              height: 48,
              child: Semantics(
                button: true,
                label: 'Create ${card.title}',
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: onCreate,
                  child: BrandPill(
                    child: Stack(
                      children: [
                        const Positioned(
                          left: 8,
                          top: 7,
                          width: 32,
                          height: 32,
                          child: Center(
                            child: AppSvg(
                              'fab_sparkle',
                              width: 23.2722,
                              height: 28.0007,
                            ),
                          ),
                        ),
                        Positioned(
                          left: 48,
                          top: 14,
                          child: Text(
                            '${'Create'.tr} | ${card.cost} ${'Pts'.tr}',
                            style: AppText.inter(
                              size: card.labelSize,
                              weight: FontWeight.w600,
                              color: Colors.black,
                              letterSpacing: AppText.track(card.labelSize),
                              height: 19.8 / card.labelSize,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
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
    );
  }

  List<Widget> _people() {
    if (card.people.length == 1) {
      return [
        Positioned(
          left: 15,
          top: 295,
          width: 124,
          height: 124,
          child: _round(card.people.first, 124),
        ),
      ];
    }
    return [
      for (var i = 0; i < card.people.length; i++)
        Positioned(
          left: 8 + 60.87 * i,
          top: 368,
          width: 56.128,
          height: 56.128,
          child: _round(card.people[i], 56.128),
        ),
    ];
  }

  Widget _round(String nameOrUrl, double size) {
    if (nameOrUrl.startsWith('http://') || nameOrUrl.startsWith('https://')) {
      return ClipOval(
        child: SizedBox(
          width: size,
          height: size,
          child: FeedPostImage(nameOrUrl, fit: BoxFit.cover),
        ),
      );
    }
    return Image.asset(
      'assets/images/basic/$nameOrUrl.png',
      width: size,
      height: size,
      fit: BoxFit.cover,
    );
  }
}

class _BasicSvg extends StatelessWidget {
  const _BasicSvg(this.name, this.width, this.height);

  final String name;
  final double width;
  final double height;

  @override
  Widget build(BuildContext context) => SvgPicture.asset(
    'assets/images/basic/$name.svg',
    width: width,
    height: height,
  );
}

/// The round Search button at the start of the theme row (Figma "4th"): a
/// 79 px glass circle with a 24 px white magnifier and "Search" under it.
/// [label] is the label's opacity; [circle] false draws the label alone.
class _SearchCircle extends StatelessWidget {
  const _SearchCircle({super.key, required this.label, this.circle = true});

  final double label;
  final bool circle;

  @override
  Widget build(BuildContext context) => SizedBox(
    width: 79,
    height: 101,
    child: Stack(
      clipBehavior: Clip.none,
      alignment: Alignment.topCenter,
      children: [
        if (circle)
          Container(
            width: 79,
            height: 79,
            decoration: const BoxDecoration(
              color: AppColors.surface,
              shape: BoxShape.circle,
            ),
            alignment: Alignment.center,
            child: SvgPicture.asset(
              'assets/images/basic/search_white.svg',
              width: 24,
              height: 24,
            ),
          ),
        Positioned(
          top: 81,
          child: Opacity(
            opacity: label,
            child: Text(
              'Search'.tr,
              maxLines: 1,
              softWrap: false,
              style: AppText.inter(
                size: 12,
                color: AppColors.textMuted,
                letterSpacing: AppText.track(12),
                height: 19.8 / 12,
              ),
            ),
          ),
        ),
      ],
    ),
  );
}
