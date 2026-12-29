import 'dart:io';
import 'dart:math' as math;

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:gal/gal.dart';
import 'package:get/get.dart';
import 'package:image_picker/image_picker.dart';

import '../../../core/constants/app_dimens.dart';
import '../../../core/constants/app_strings.dart';
import '../../../core/utils/permission_helper.dart';
import '../../../core/design/designer_catalog.dart';
import '../../../core/design/craft_theme.dart';
import '../../../data/models/explore_card_model.dart';
import '../../explore/controllers/explore_controller.dart';
import '../../library/controllers/collection_controller.dart';
import '../../remix/views/remix_chat_view.dart';
import '../../studio/presentation/controllers/studio_controller.dart';
import '../../studio/presentation/views/create_screen.dart';
import '../../../shared/widgets/designer/common.dart';
import '../../../shared/widgets/designer/feed_card.dart';
import '../../../shared/widgets/designer/top_notification.dart';
import '../../../shared/widgets/image_upload_overlay.dart';

/// Opens [item]'s details page: the tapped card's image springs up into
/// the page with an elastic stretch (shared-element transition) while the
/// details fade and rise in.
Future<void> openPostDetails(
  BuildContext context,
  FeedItem item, {
  required void Function(FeedItem item, PostAction action) onAction,
  String? heroTag,
}) {
  return Navigator.of(context).push(
    PageRouteBuilder<void>(
      transitionDuration: const Duration(milliseconds: 820),
      reverseTransitionDuration: const Duration(milliseconds: 460),
      pageBuilder: (_, _, _) =>
          PostDetailsScreen(item: item, onAction: onAction, heroTag: heroTag),
      transitionsBuilder: (context, anim, _, child) {
        // The page's backdrop darkens in behind the flying image.
        final fade = CurvedAnimation(
          parent: anim,
          curve: const Interval(0, 0.6, curve: Curves.easeOut),
          reverseCurve: const Interval(0.3, 1, curve: Curves.easeIn),
        );
        return FadeTransition(opacity: fade, child: child);
      },
    ),
  );
}

/// Fill of the details cards: a faint frosted white.
const _cardFill = LinearGradient(
  begin: Alignment.topLeft,
  end: Alignment.bottomRight,
  colors: [Color(0x17FFFFFF), Color(0x0AFFFFFF)],
);

/// Hero tag shared by a feed card's image and its details page.
String postHeroTag(FeedItem item) => 'post-${item.id}';

/// Wraps a post image in its [Hero] (feed card and details page alike).
/// In flight the card's info bar fades out on the way up (and back in on
/// the way down); the corners stay rounded throughout.
class PostHero extends StatelessWidget {
  const PostHero({
    super.key,
    required this.item,
    required this.child,
    this.tag,
  });

  final FeedItem item;
  final Widget child;

  /// Overrides [postHeroTag] (the Library's Saved tab, so its flight never
  /// pairs with the same post's card on the home feed).
  final String? tag;

  @override
  Widget build(BuildContext context) => Hero(
    tag: tag ?? postHeroTag(item),
    createRectTween: (begin, end) => ElasticRectTween(begin: begin, end: end),
    flightShuttleBuilder: (context, anim, dir, from, to) => AnimatedBuilder(
      animation: anim,
      // The flight is drawn in the overlay, outside any page's Material:
      // without one, its title and author text get Flutter's yellow
      // "missing Material" underline.
      builder: (context, _) => Material(
        type: MaterialType.transparency,
        child: LayoutBuilder(
          builder: (context, box) => PostImage(
            item: item,
            height: box.maxHeight,
            infoOpacity: (1 - anim.value * 2.5).clamp(0.0, 1.0),
          ),
        ),
      ),
    ),
    child: child,
  );
}

/// The flying image's path. Opening (growing), it springs: the height
/// leads and the width lags, so the image first stretches tall, then both
/// overshoot a little and settle, like an elastic band. Closing
/// (shrinking), it glides back smoothly with a slight squash.
class ElasticRectTween extends RectTween {
  ElasticRectTween({super.begin, super.end});

  bool get _opening =>
      begin != null &&
      end != null &&
      end!.width * end!.height > begin!.width * begin!.height;

  /// Hero eases its clock with [Curves.fastOutSlowIn]; undo that so the
  /// spring runs on real time.
  static double _linear(double t) {
    if (t <= 0 || t >= 1) return t;
    var lo = 0.0, hi = 1.0;
    for (var i = 0; i < 18; i++) {
      final mid = (lo + hi) / 2;
      if (Curves.fastOutSlowIn.transform(mid) < t) {
        lo = mid;
      } else {
        hi = mid;
      }
    }
    return (lo + hi) / 2;
  }

  /// Damped spring from 0 to 1 over [p] 0..1 ([zeta] lower = bouncier),
  /// scaled so it lands exactly on 1 at the end.
  static double spring(double p, double zeta, [double omega = 11]) {
    double raw(double x) {
      final wd = omega * math.sqrt(1 - zeta * zeta);
      return 1 -
          math.exp(-zeta * omega * x) *
              (math.cos(wd * x) +
                  zeta / math.sqrt(1 - zeta * zeta) * math.sin(wd * x));
    }

    if (p <= 0) return 0;
    if (p >= 1) return 1;
    return raw(p) / raw(1);
  }

  @override
  Rect? lerp(double t) {
    final b = begin, e = end;
    if (b == null || e == null) return super.lerp(t);
    final p = _linear(t);
    if (p >= 1) return e;
    final double move, w, h;
    if (_opening) {
      move = spring(p, 0.78);
      h = spring(p, 0.5);
      // Width starts a beat later: the stretch.
      w = spring(((p - 0.07) / 0.93).clamp(0.0, 1.0), 0.52);
    } else {
      move = Curves.easeInOutCubic.transform(p);
      w = Curves.easeInOutCubic.transform(p);
      h = Curves.easeInOutCubic.transform(((p - 0.06) / 0.94).clamp(0.0, 1.0));
    }
    double mix(double a, double z, double k) => a + (z - a) * k;
    return Rect.fromCenter(
      center: Offset(
        mix(b.center.dx, e.center.dx, move),
        mix(b.center.dy, e.center.dy, move),
      ),
      width: math.max(1, mix(b.width, e.width, w)),
      height: math.max(1, mix(b.height, e.height, h)),
    );
  }
}

/// A feed post's full page: the image, who made it, its stats, the prompt
/// behind it and the image's details, with Like, Save and Generate.
class PostDetailsScreen extends StatelessWidget {
  const PostDetailsScreen({
    super.key,
    required this.item,
    required this.onAction,
    this.heroTag,
  });

  final FeedItem item;
  final void Function(FeedItem item, PostAction action) onAction;

  /// See [PostHero.tag].
  final String? heroTag;

  @override
  Widget build(BuildContext context) {
    final post = item.post;
    final size = MediaQuery.sizeOf(context);
    final pad = MediaQuery.paddingOf(context);
    final imageH = (size.height * 0.52).clamp(320.0, 520.0);
    final route = ModalRoute.of(context)?.animation;

    // Details rise and fade in one after another once the image has landed.
    Widget rise(int i, Widget child) {
      if (route == null) return child;
      final start = (0.35 + i * 0.07).clamp(0.0, 0.8);
      final a = CurvedAnimation(
        parent: route,
        curve: Interval(
          start,
          (start + 0.45).clamp(0.0, 1.0),
          curve: Curves.easeOutCubic,
        ),
        reverseCurve: const Interval(0, 0.4, curve: Curves.easeIn),
      );
      return FadeTransition(
        opacity: a,
        child: SlideTransition(
          position: Tween(
            begin: const Offset(0, 0.25),
            end: Offset.zero,
          ).animate(a),
          child: child,
        ),
      );
    }

    final sections = <Widget>[
      _Header(post: post),
      _Stats(item: item),
      _Actions(item: item, onAction: onAction),
      _MonetizationAndRemix(item: item),
      _PromptCard(prompt: post.prompt),
      _InfoGrid(post: post),
    ];

    return Scaffold(
      backgroundColor: Colors.black,
      body: Stack(
        children: [
          ListView(
            padding: EdgeInsets.fromLTRB(16, pad.top + 64, 16, pad.bottom + 32),
            children: [
              GestureDetector(
                onTap: () => _viewFull(context),
                child: PostHero(
                  item: item,
                  tag: heroTag,
                  child: PostImage(item: item, height: imageH, infoOpacity: 0),
                ),
              ),
              const SizedBox(height: 20),
              for (var i = 0; i < sections.length; i++) ...[
                rise(i, sections[i]),
                const SizedBox(height: 18),
              ],
            ],
          ),
          // Back button over a soft top fade.
          Positioned(
            left: 0,
            right: 0,
            top: 0,
            child: IgnorePointer(
              child: Container(
                height: pad.top + 70,
                decoration: const BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [Colors.black, Color(0x00000000)],
                  ),
                ),
              ),
            ),
          ),
          Positioned(
            left: 16,
            top: pad.top + 10,
            child: rise(
              0,
              const AppBackButton(),
            ),
          ),
        ],
      ),
    );
  }

  /// Full image, uncropped, with pinch-to-zoom.
  void _viewFull(BuildContext context) {
    Navigator.of(context).push(
      PageRouteBuilder<void>(
        opaque: false,
        barrierColor: Colors.black,
        transitionDuration: const Duration(milliseconds: 260),
        pageBuilder: (context, _, __) => GestureDetector(
          onTap: () => Navigator.of(context).pop(),
          child: Scaffold(
            backgroundColor: Colors.black,
            body: Center(
              child: InteractiveViewer(
                maxScale: 5,
                child: FeedPostImage(item.image, fit: BoxFit.contain),
              ),
            ),
          ),
        ),
        transitionsBuilder: (_, a, __, child) =>
            FadeTransition(opacity: a, child: child),
      ),
    );
  }
}

class _Header extends StatelessWidget {
  const _Header({required this.post});
  final FeedPost post;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(
        post.title,
        style: AppText.inter(
          size: 22,
          weight: FontWeight.w600,
          letterSpacing: AppText.track(22),
          height: 28 / 22,
        ),
      ),
      const SizedBox(height: 10),
      Row(
        children: [
          Container(
            width: 30,
            height: 30,
            decoration: const BoxDecoration(
              color: Color(0xFFF78160),
              shape: BoxShape.circle,
            ),
            alignment: Alignment.center,
            child: Image.asset(
              'assets/images/avatar_emoji.png',
              width: 14.4,
              height: 18.9,
              fit: BoxFit.cover,
            ),
          ),
          const SizedBox(width: 9),
          Text(post.author, style: AppText.inter(size: 14)),
          Text(
            '  ·  ${_ago(post.daysAgo)}',
            style: AppText.inter(size: 13, color: AppColors.textMuted),
          ),
        ],
      ),
    ],
  );
}

String _ago(int days) => switch (days) {
  0 => 'Today',
  1 => '1 day ago',
  < 7 => '$days days ago',
  < 14 => '1 week ago',
  _ => '${days ~/ 7} weeks ago',
};

/// "2.5k" style counts.
String compactCount(int n) {
  if (n < 1000) return '$n';
  final k = n / 1000;
  return '${k >= 10 ? k.round() : (k * 10).round() / 10}k';
}

class _Stats extends StatelessWidget {
  const _Stats({required this.item});
  final FeedItem item;

  @override
  Widget build(BuildContext context) => ValueListenableBuilder<Set<String>>(
    valueListenable: feedLikes,
    builder: (context, liked, _) => Obx(() {
      final remoteCard = Get.isRegistered<ExploreController>()
          ? Get.find<ExploreController>().cards.firstWhereOrNull(
              (c) => c.id == item.id,
            )
          : null;
      final likes = remoteCard != null
          ? remoteCard.likeCount
          : item.post.likes + (liked.contains(item.id) ? 1 : 0);
      final downloads = remoteCard != null
          ? remoteCard.downloadCount
          : item.post.downloads;
      Widget stat(IconData icon, String value, String label) => Expanded(
        child: GlassBox(
          radius: 18,
          height: 64,
          gradient: _cardFill,
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(icon, size: 15, color: Colors.white),
                  const SizedBox(width: 6),
                  Text(
                    value,
                    style: AppText.inter(size: 15, weight: FontWeight.w600),
                  ),
                ],
              ),
              const SizedBox(height: 3),
              Text(
                label,
                style: AppText.inter(size: 11, color: AppColors.textMuted),
              ),
            ],
          ),
        ),
      );
      return Row(
        children: [
          stat(Icons.favorite_rounded, compactCount(likes), AppStrings.likesStatLabel.tr),
          const SizedBox(width: 10),
          stat(Icons.download_rounded, compactCount(downloads), AppStrings.downloadsStatLabel.tr),
          const SizedBox(width: 10),
          stat(
            Icons.local_fire_department_rounded,
            '#${_trendRank(item.post)}',
            AppStrings.trendingStatLabel.tr,
          ),
        ],
      );
    }),
  );
}

/// The post's place when the feed is sorted by "Trending now".
int _trendRank(FeedPost post) {
  final posts = {
    for (final i in [...feedLeft, ...feedRight]) i.post,
  }.toList()..sort((a, b) => b.views.compareTo(a.views));
  return posts.indexOf(post) + 1;
}

class _Actions extends StatelessWidget {
  const _Actions({required this.item, required this.onAction});
  final FeedItem item;
  final void Function(FeedItem item, PostAction action) onAction;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      ValueListenableBuilder<Set<String>>(
        valueListenable: feedLikes,
        builder: (context, liked, _) => Obx(() {
          final remoteCard = Get.isRegistered<ExploreController>()
              ? Get.find<ExploreController>().cards.firstWhereOrNull(
                  (c) => c.id == item.id,
                )
              : null;
          final on = remoteCard != null
              ? remoteCard.isLiked
              : liked.contains(item.id);
          return _RoundButton(
            size: 54,
            active: on,
            semantics: on ? 'Unlike' : 'Like',
            onTap: () {
              HapticFeedback.lightImpact();
              onAction(item, PostAction.like);
            },
            child: AnimatedSwitcher(
              duration: const Duration(milliseconds: 250),
              transitionBuilder: (c, a) => ScaleTransition(
                scale: CurvedAnimation(parent: a, curve: Curves.easeOutBack),
                child: c,
              ),
              child: AppSvg(
                on ? 'post_heart_bold' : 'post_heart',
                key: ValueKey(on),
                width: 22,
                height: 20,
              ),
            ),
          );
        }),
      ),
      const SizedBox(width: 10),
      Obx(() {
        final on =
            Get.isRegistered<CollectionController>() &&
            Get.find<CollectionController>().isItemSavedAnywhere(item.id);
        return _RoundButton(
          size: 54,
          active: on,
          semantics: on ? 'Remove from Saved' : 'Save to Collection',
          onTap: () => onAction(item, PostAction.save),
          child: AnimatedSwitcher(
            duration: const Duration(milliseconds: 250),
            transitionBuilder: (c, a) => ScaleTransition(
              scale: CurvedAnimation(parent: a, curve: Curves.easeOutBack),
              child: c,
            ),
            child: on
                ? const Icon(
                    Icons.bookmark_rounded,
                    key: ValueKey(true),
                    color: Colors.white,
                    size: 24,
                  )
                : const AppSvg(
                    'post_save',
                    key: ValueKey(false),
                    width: 20,
                    height: 20,
                  ),
          ),
        );
      }),
      const SizedBox(width: 10),
      _DownloadButton(item: item),
      const SizedBox(width: 10),
      Expanded(
        child: Semantics(
          button: true,
          label: 'Generate with this prompt',
          child: _Springy(
            onTap: () {
              HapticFeedback.lightImpact();
              onAction(item, PostAction.generate);
            },
            child: SizedBox(
              height: 54,
              child: BrandPill(
                child: Center(
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const AppSvg('post_generate', width: 18, height: 18),
                      const SizedBox(width: 8),
                      Text(
                        'Generate',
                        style: AppText.inter(
                          size: 15.sp,
                          weight: FontWeight.w600,
                          color: Colors.black,
                          letterSpacing: AppText.track(15),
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
    ],
  );
}

class _MonetizationAndRemix extends StatelessWidget {
  const _MonetizationAndRemix({required this.item});
  final FeedItem item;

  ExploreCardModel _toExploreCard(FeedPost post) {
    if (post.sourceCard != null) return post.sourceCard!;
    return ExploreCardModel(
      id: item.id,
      authorName: post.author,
      authorHandle: '@${post.author.toLowerCase().replaceAll(' ', '_')}',
      authorAvatar: '',
      title: post.title,
      previewUrl: post.image,
      category: post.category,
      maskedSummary: post.prompt,
      remixFee: post.remixFee,
      creatorRoyaltyCut: post.creatorRoyaltyCut,
      remixCount: 0,
      likeCount: post.likes,
      modelUsed: post.model,
      toolApplied: post.style,
      aspectRatio: post.aspect,
      dimensions: '${post.width}x${post.height}',
      seed: post.seed,
      fullPrompt: post.prompt,
    );
  }

  Future<void> _remixWithMyPhoto(BuildContext context) async {
    HapticFeedback.lightImpact();
    final picked = await ImageUploadTracker.pick<XFile>(
      () => AppPermissionHelper.pickImageSafely(source: ImageSource.gallery),
    );
    if (picked == null || !context.mounted) return;
    final card = _toExploreCard(item.post);
    if (Get.isRegistered<StudioController>()) {
      await ImageUploadTracker.run(
        () async => Get.find<StudioController>().remixOnMyPhoto(card, File(picked.path)),
        label: 'Uploading photo...',
      );
    }
    final cleanPrompt =
        card.fullPrompt.isNotEmpty &&
            !card.fullPrompt.contains('[Secret Recipe Encrypted]')
        ? card.fullPrompt
        : card.maskedSummary.replaceAll(' • [Secret Recipe Encrypted]', '');
    if (!context.mounted) return;
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => CreateScreen(
          initialPrompt:
              'DO NOT CHANGE THE HUMAN SUBJECT. HUMAN SUBJECT — ABSOLUTE LOCK. $cleanPrompt',
          initialReferenceFile: picked.path,
          templateName: 'Remix with My Photo',
        ),
      ),
    );
  }

  void _openRemixChat() {
    HapticFeedback.mediumImpact();
    final card = _toExploreCard(item.post);
    final royaltyPercent = card.remixFee > 0
        ? (card.creatorRoyaltyCut / card.remixFee * 100).round()
        : 40;
    Get.to(
      () => const RemixChatView(),
      arguments: {
        'anchorImageUrl': card.previewUrl,
        'sourceType': 'explore',
        'remixedFromPromptId': card.id,
        'initialPrompt':
            card.fullPrompt.isNotEmpty &&
                !card.fullPrompt.contains('[Secret Recipe Encrypted]')
            ? card.fullPrompt
            : card.maskedSummary.replaceAll(' • [Secret Recipe Encrypted]', ''),
        'authorName': card.authorName,
        'royaltyPercent': royaltyPercent,
      },
      transition: Transition.rightToLeft,
    );
  }

  @override
  Widget build(BuildContext context) {
    final post = item.post;
    final royaltyPct = post.remixFee > 0
        ? (post.creatorRoyaltyCut / post.remixFee * 100).round()
        : 40;

    return GlassBox(
      radius: AppDimens.designerCardRadius,
      gradient: _cardFill,
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        AppStrings.remixFeeLabel.tr,
                        style: AppText.inter(
                          size: 11,
                          color: AppColors.textMuted,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '${post.remixFee.toStringAsFixed(1)} ${AppStrings.credits.tr}',
                        style: AppText.inter(size: 14, weight: FontWeight.w600),
                      ),
                    ],
                  ),
                ),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        AppStrings.creatorRoyaltyCutLabel.tr,
                        style: AppText.inter(
                          size: 11,
                          color: AppColors.textMuted,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '${post.creatorRoyaltyCut.toStringAsFixed(1)} ${AppStrings.cr.tr} ($royaltyPct%)',
                        style: AppText.inter(
                          size: 14,
                          weight: FontWeight.w600,
                          color: AppColors.brandPink,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: _Springy(
                    onTap: () => _remixWithMyPhoto(context),
                    child: Container(
                      height: AppDimens.designerButtonHeight,
                      decoration: BoxDecoration(
                        color: AppColors.brandPurple.withValues(alpha: 0.16),
                        borderRadius: BorderRadius.circular(
                          AppDimens.designerPillRadius,
                        ),
                        border: Border.all(
                          color: AppColors.brandPurple.withValues(alpha: 0.45),
                        ),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          const Icon(
                            Icons.face_retouching_natural,
                            size: 16,
                            color: Colors.white,
                          ),
                          const SizedBox(width: 6),
                          Text(
                            AppStrings.remixWithMyPhotoLabel.tr,
                            style: AppText.inter(
                              size: 13,
                              weight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                _Springy(
                  onTap: _openRemixChat,
                  child: Container(
                    height: AppDimens.designerButtonHeight,
                    padding: const EdgeInsets.symmetric(horizontal: 14),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.08),
                      borderRadius: BorderRadius.circular(
                        AppDimens.designerPillRadius,
                      ),
                      border: Border.all(
                        color: Colors.white.withValues(alpha: 0.16),
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(
                          Icons.shuffle_rounded,
                          size: 16,
                          color: Colors.white,
                        ),
                        const SizedBox(width: 6),
                        Text(
                          AppStrings.remixLabLabel.tr,
                          style: AppText.inter(
                            size: 13,
                            weight: FontWeight.w600,
                          ),
                        ),
                      ],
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

/// Downloads the post's image to the phone's photo gallery; shows a
/// spinner while saving and a tick once it is in.
class _DownloadButton extends StatefulWidget {
  const _DownloadButton({required this.item});
  final FeedItem item;

  @override
  State<_DownloadButton> createState() => _DownloadButtonState();
}

class _DownloadButtonState extends State<_DownloadButton> {
  bool _busy = false, _done = false;

  Future<void> _download() async {
    if (_busy || _done) return;
    HapticFeedback.lightImpact();
    setState(() => _busy = true);
    try {
      if (!await AppPermissionHelper.ensureGallerySavePermission(
        context: context,
      )) {
        return;
      }
      final Uint8List bytes;
      if (widget.item.image.startsWith('http://') ||
          widget.item.image.startsWith('https://')) {
        final res = await Dio().get<List<int>>(
          widget.item.image,
          options: Options(responseType: ResponseType.bytes),
        );
        bytes = Uint8List.fromList(res.data ?? const []);
      } else {
        final data = await rootBundle.load(widget.item.image);
        bytes = data.buffer.asUint8List();
      }
      if (bytes.isEmpty) {
        if (mounted) {
          TopNotification.error(context, AppStrings.downloadDataError.tr);
        }
        return;
      }
      await Gal.putImageBytes(
        bytes,
        name:
            'craftai_${widget.item.post.title.toLowerCase().replaceAll(' ', '_')}',
      );
      if (Get.isRegistered<ExploreController>()) {
        Get.find<ExploreController>().incrementDownload(widget.item.id);
      }
      if (!mounted) return;
      setState(() => _done = true);
      TopNotification.success(context, AppStrings.downloadedToGallerySuccess.tr);
    } on GalException catch (e) {
      if (mounted) {
        TopNotification.error(
          context,
          'Couldn’t save to the gallery: ${e.type.message}',
        );
      }
    } catch (_) {
      if (mounted) {
        TopNotification.error(context, AppStrings.downloadDataError.tr);
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => _RoundButton(
    size: 54,
    active: _done,
    semantics: _done ? 'Downloaded to gallery' : 'Download to gallery',
    onTap: _download,
    child: AnimatedSwitcher(
      duration: const Duration(milliseconds: 250),
      transitionBuilder: (c, a) => ScaleTransition(
        scale: CurvedAnimation(parent: a, curve: Curves.easeOutBack),
        child: c,
      ),
      child: _busy
          ? const SizedBox(
              key: ValueKey('busy'),
              width: 20,
              height: 20,
              child: CircularProgressIndicator(
                strokeWidth: 2,
                color: Colors.white,
              ),
            )
          : Icon(
              _done ? Icons.download_done_rounded : Icons.download_rounded,
              key: ValueKey(_done),
              color: Colors.white,
              size: 24,
            ),
    ),
  );
}

class _PromptCard extends StatelessWidget {
  const _PromptCard({required this.prompt});
  final String prompt;

  @override
  Widget build(BuildContext context) => GlassBox(
    radius: 20,
    gradient: _cardFill,
    child: Padding(
      padding: const EdgeInsets.fromLTRB(18, 12, 12, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'Prompt',
                  style: AppText.inter(size: 13, color: AppColors.textMuted),
                ),
              ),
              _RoundButton(
                size: 36,
                semantics: 'Copy prompt',
                onTap: () {
                  HapticFeedback.selectionClick();
                  Clipboard.setData(ClipboardData(text: prompt));
                  TopNotification.success(context, 'Prompt copied');
                },
                child: const Icon(
                  Icons.copy_rounded,
                  size: 16,
                  color: Colors.white,
                ),
              ),
            ],
          ),
          Padding(
            padding: const EdgeInsets.only(right: 10),
            child: SelectableText(
              prompt,
              style: AppText.inter(
                size: 14,
                letterSpacing: AppText.track(14),
                height: 21 / 14,
              ),
            ),
          ),
        ],
      ),
    ),
  );
}

class _InfoGrid extends StatelessWidget {
  const _InfoGrid({required this.post});
  final FeedPost post;

  @override
  Widget build(BuildContext context) {
    final rows = <(String, String)>[
      ('Model', post.model),
      ('Style', post.style),
      ('Category', post.category),
      ('Size', '${post.width} × ${post.height}'),
      ('Aspect ratio', post.aspect),
      ('Seed', '${post.seed}'),
      ('Created', _ago(post.daysAgo)),
    ];
    return GlassBox(
      radius: 20,
      gradient: _cardFill,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(18, 14, 18, 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Image details',
              style: AppText.inter(size: 13, color: AppColors.textMuted),
            ),
            const SizedBox(height: 6),
            for (var i = 0; i < rows.length; i++)
              Container(
                padding: const EdgeInsets.symmetric(vertical: 11),
                decoration: BoxDecoration(
                  border: i == rows.length - 1
                      ? null
                      : const Border(
                          bottom: BorderSide(color: Color(0x1FFFFFFF)),
                        ),
                ),
                child: Row(
                  children: [
                    Text(
                      rows[i].$1,
                      style: AppText.inter(
                        size: 14,
                        color: AppColors.textMuted,
                      ),
                    ),
                    const Spacer(),
                    Text(rows[i].$2, style: AppText.inter(size: 14)),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// Round icon button in the app's glass style: the same frosted circle as
/// Home's filter button (white 30% → 10%, diagonal), springing in a little
/// when pressed. [active] fills it with the brand gradient instead.
class _RoundButton extends StatefulWidget {
  const _RoundButton({
    required this.child,
    required this.onTap,
    required this.semantics,
    this.size = 44,
    this.active = false,
  });

  final Widget child;
  final VoidCallback onTap;
  final String semantics;
  final double size;
  final bool active;

  /// Home's filter circle fill, as a gradient relative to the button.
  static const fill = LinearGradient(
    begin: Alignment(-0.76, -3.18),
    end: Alignment(1.2, 0.33),
    colors: [Color(0x4DFFFFFF), Color(0x1AFFFFFF)],
  );

  @override
  State<_RoundButton> createState() => _RoundButtonState();
}

class _RoundButtonState extends State<_RoundButton> {
  bool _down = false;

  void _press(bool down) {
    if (_down != down) setState(() => _down = down);
  }

  @override
  Widget build(BuildContext context) {
    final size = widget.size;
    return Semantics(
      button: true,
      selected: widget.active,
      label: widget.semantics,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: (_) => _press(true),
        onTapUp: (_) => _press(false),
        onTapCancel: () => _press(false),
        onTap: widget.onTap,
        child: AnimatedScale(
          scale: _down ? 0.88 : 1,
          duration: Duration(milliseconds: _down ? 90 : 420),
          curve: _down ? Curves.easeOut : Curves.elasticOut,
          child: SizedBox(
            width: size,
            height: size,
            child: Stack(
              children: [
                Positioned.fill(
                  child: GlassBox(
                    radius: size / 2,
                    gradient: _RoundButton.fill,
                    child: const SizedBox.expand(),
                  ),
                ),
                Positioned.fill(
                  child: AnimatedOpacity(
                    opacity: widget.active ? 1 : 0,
                    duration: const Duration(milliseconds: 220),
                    child: BrandPill(radius: size / 2),
                  ),
                ),
                Center(child: widget.child),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Presses in slightly and springs back, like the round buttons.
class _Springy extends StatefulWidget {
  const _Springy({required this.child, required this.onTap});

  final Widget child;
  final VoidCallback onTap;

  @override
  State<_Springy> createState() => _SpringyState();
}

class _SpringyState extends State<_Springy> {
  bool _down = false;

  void _press(bool down) {
    if (_down != down) setState(() => _down = down);
  }

  @override
  Widget build(BuildContext context) => GestureDetector(
    behavior: HitTestBehavior.opaque,
    onTapDown: (_) => _press(true),
    onTapUp: (_) => _press(false),
    onTapCancel: () => _press(false),
    onTap: widget.onTap,
    child: AnimatedScale(
      scale: _down ? 0.95 : 1,
      duration: Duration(milliseconds: _down ? 90 : 450),
      curve: _down ? Curves.easeOut : Curves.elasticOut,
      child: widget.child,
    ),
  );
}
