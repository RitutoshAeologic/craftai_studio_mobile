import 'package:flutter/material.dart';
import 'package:craftai_studio_mobile/shared/widgets/designer/common.dart' show AppBackButton;
import 'package:flutter/services.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:get/get.dart';
import 'package:craftai_studio_mobile/core/constants/app_colors.dart';
import 'package:craftai_studio_mobile/core/constants/app_dimens.dart';
import 'package:craftai_studio_mobile/core/constants/app_text_styles.dart';
import 'package:craftai_studio_mobile/data/models/explore_card_model.dart';
import 'package:craftai_studio_mobile/features/explore/controllers/explore_controller.dart';
import 'package:craftai_studio_mobile/features/explore/widgets/template_photo_remix_bottom_sheet.dart';

/// [TrendingTemplatesView] provides a dedicated, immersive full-screen discovery
/// experience for curated trending AI styles & templates, matching ChatGPT / Midjourney.
/// 
/// Tapping on any template card triggers [TemplatePhotoRemixBottomSheet] from the bottom
/// allowing the user to snap a selfie or select a photo to remix.
class TrendingTemplatesView extends StatefulWidget {
  const TrendingTemplatesView({super.key});

  @override
  State<TrendingTemplatesView> createState() => _TrendingTemplatesViewState();
}

class _TrendingTemplatesViewState extends State<TrendingTemplatesView> {
  final RxInt _selectedTab = 0.obs; // 0 = Trending, 1 = Templates
  final RxBool _isRefreshing = false.obs;
  late final ExploreController _exploreCtrl;

  @override
  void initState() {
    super.initState();
    _exploreCtrl = Get.isRegistered<ExploreController>()
        ? Get.find<ExploreController>()
        : Get.put(ExploreController());
    if (_exploreCtrl.cards.isEmpty && !_exploreCtrl.isInitialLoading.value) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && _exploreCtrl.cards.isEmpty && !_exploreCtrl.isInitialLoading.value) {
          _exploreCtrl.fetchExploreCards(isRefresh: true);
        }
      });
    }
  }

  @override
  void dispose() {
    super.dispose();
  }

  Future<void> _handleRefresh() async {
    if (_isRefreshing.value) return;
    HapticFeedback.lightImpact();
    _isRefreshing.value = true;
    try {
      await _exploreCtrl.refreshCards();
      if (!mounted) return;
      final hasError = _exploreCtrl.paginationError.value != null;
      final messenger = ScaffoldMessenger.maybeOf(context);
      messenger?.hideCurrentSnackBar();
      messenger?.showSnackBar(
        SnackBar(
          content: Text(
            hasError ? 'Unable to sync latest templates right now' : 'Templates refreshed',
            style: AppTextStyles.caption.copyWith(
              color: Colors.white,
              fontWeight: FontWeight.w600,
            ),
          ),
          behavior: SnackBarBehavior.floating,
          duration: const Duration(milliseconds: 1600),
          backgroundColor: hasError ? AppColors.accentError : AppColors.textPrimary,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppDimens.radiusMd),
          ),
          margin: EdgeInsets.fromLTRB(16.w, 0, 16.w, 16.h),
        ),
      );
    } finally {
      _isRefreshing.value = false;
    }
  }

  Widget _buildHeaderIconButton({
    required IconData icon,
    required String tooltip,
    required VoidCallback? onTap,
    bool isLoading = false,
  }) {
    return Tooltip(
      message: tooltip,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(AppDimens.radiusMd),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 200),
            width: 38.r,
            height: 38.r,
            decoration: BoxDecoration(
              color: AppColors.surfaceLight,
              borderRadius: BorderRadius.circular(AppDimens.radiusMd),
              border: Border.all(
                color: isLoading
                    ? AppColors.primary.withValues(alpha: 0.5)
                    : AppColors.border,
              ),
            ),
            child: Center(
              child: isLoading
                  ? SizedBox(
                      width: 16.r,
                      height: 16.r,
                      child: CircularProgressIndicator(
                        strokeWidth: 2.0,
                        valueColor: AlwaysStoppedAnimation<Color>(AppColors.primary),
                      ),
                    )
                  : Icon(
                      icon,
                      size: 18.sp,
                      color: AppColors.textPrimary,
                    ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildSegmentedTab({
    required int index,
    required String label,
    required bool isSelected,
  }) {
    return GestureDetector(
      onTap: () {
        if (_selectedTab.value == index) return;
        HapticFeedback.selectionClick();
        _selectedTab.value = index;
      },
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 7.h),
        decoration: BoxDecoration(
          color: isSelected ? AppColors.surfaceLight : Colors.transparent,
          borderRadius: BorderRadius.circular(AppDimens.radiusRound),
          border: isSelected ? Border.all(color: AppColors.border) : null,
        ),
        child: Text(
          label,
          style: AppTextStyles.captionBold.copyWith(
            fontSize: 13.sp,
            fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
            color: isSelected ? AppColors.textPrimary : AppColors.textSecondary,
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final ExploreController exploreCtrl = _exploreCtrl;

    return Scaffold(
      backgroundColor: AppColors.background,
      body: Column(
        children: [
          Container(
            color: AppColors.surface,
            child: SafeArea(
              bottom: false,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  // Cohesive Top Bar Row (matches Creation Studio & AI Tools spacing)
                  Padding(
                    padding: EdgeInsets.fromLTRB(16.w, 10.h, 16.w, 8.h),
                    child: Row(
                      children: [
                        AppBackButton(
                          tooltip: 'Back',
                          onTap: () {
                            HapticFeedback.lightImpact();
                            Get.back();
                          },
                        ),
                        SizedBox(width: 12.w),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                'Trending Templates',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: AppTextStyles.titleMedium.copyWith(
                                  fontWeight: FontWeight.w800,
                                  fontSize: 17.sp,
                                  color: AppColors.textPrimary,
                                  letterSpacing: -0.2,
                                ),
                              ),
                              SizedBox(height: 1.h),
                              Text(
                                'Pick a style & remix your photo',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: AppTextStyles.captionXs.copyWith(
                                  color: AppColors.textSecondary,
                                ),
                              ),
                            ],
                          ),
                        ),
                        SizedBox(width: 10.w),
                        Obx(() {
                          final busy = _isRefreshing.value || exploreCtrl.isInitialLoading.value;
                          return _buildHeaderIconButton(
                            icon: Icons.refresh_rounded,
                            tooltip: 'Refresh Templates',
                            isLoading: busy,
                            onTap: busy ? null : _handleRefresh,
                          );
                        }),
                      ],
                    ),
                  ),

                  // Minimal ChatGPT-style Tab Pills: Trending | Templates
                  Padding(
                    padding: EdgeInsets.fromLTRB(16.w, 2.h, 16.w, 10.h),
                    child: Obx(() {
                      final tab = _selectedTab.value;
                      return Row(
                        children: [
                          _buildSegmentedTab(
                            index: 0,
                            label: 'Trending',
                            isSelected: tab == 0,
                          ),
                          SizedBox(width: 6.w),
                          _buildSegmentedTab(
                            index: 1,
                            label: 'Templates',
                            isSelected: tab == 1,
                          ),
                        ],
                      );
                    }),
                  ),
                  Obx(() {
                    final busy = _isRefreshing.value || exploreCtrl.isInitialLoading.value;
                    if (busy) {
                      return SizedBox(
                        height: 2.h,
                        child: LinearProgressIndicator(
                          color: AppColors.primary,
                          backgroundColor: AppColors.borderSubtle,
                        ),
                      );
                    }
                    return Divider(height: 1, thickness: 1, color: AppColors.border);
                  }),
                ],
              ),
            ),
          ),
          Expanded(
            child: Obx(() {
              final isTrendingTab = _selectedTab.value == 0;

              // Separate Trending (viral/hot styles) vs Templates (curated style catalog)
              final trendingCards = exploreCtrl.cards
                  .where((c) => c.isTrending || c.id.startsWith('10000000-'))
                  .toList()
                ..sort((a, b) => b.remixesCount.compareTo(a.remixesCount));
              final templateCards = exploreCtrl.cards
                  .where((c) => !c.isTrending && !c.id.startsWith('10000000-'))
                  .toList();

              final filteredList = isTrendingTab
                  ? (trendingCards.isNotEmpty ? trendingCards : exploreCtrl.cards.toList())
                  : (templateCards.isNotEmpty ? templateCards : exploreCtrl.cards.toList());

              if (exploreCtrl.isInitialLoading.value && filteredList.isEmpty) {
                return Center(
                  child: CircularProgressIndicator(color: AppColors.primary),
                );
              }

              if (filteredList.isEmpty) {
                return Center(
                  child: Padding(
                    padding: EdgeInsets.symmetric(horizontal: 32.w),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(Icons.style_outlined, size: 54.sp, color: AppColors.textMuted),
                        SizedBox(height: 14.h),
                        Text(
                          'No templates found',
                          style: AppTextStyles.bodyMediumBold.copyWith(color: AppColors.textPrimary),
                        ),
                        SizedBox(height: 6.h),
                        Text(
                          'Tap refresh to sync latest templates',
                          textAlign: TextAlign.center,
                          style: AppTextStyles.caption.copyWith(color: AppColors.textSecondary),
                        ),
                        SizedBox(height: 16.h),
                        ElevatedButton.icon(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: AppColors.surfaceLight,
                            foregroundColor: AppColors.primary,
                            side: BorderSide(color: AppColors.border),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(AppDimens.radiusRound),
                            ),
                          ),
                          onPressed: _handleRefresh,
                          icon: const Icon(Icons.refresh_rounded, size: 18),
                          label: const Text('Refresh'),
                        ),
                      ],
                    ),
                  ),
                );
              }

              return RefreshIndicator(
                color: AppColors.primary,
                onRefresh: _handleRefresh,
                child: GridView.builder(
                  padding: EdgeInsets.all(14.w),
                  physics: const AlwaysScrollableScrollPhysics(
                    parent: BouncingScrollPhysics(),
                  ),
                  gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 2,
                    crossAxisSpacing: 12.w,
                    mainAxisSpacing: 12.h,
                    childAspectRatio: 0.78,
                  ),
                  itemCount: filteredList.length,
                  itemBuilder: (context, index) {
                    final card = filteredList[index];
                    return _FullScreenTemplateCard(
                      card: card,
                      onTap: () {
                        HapticFeedback.lightImpact();
                        // Open Photo Remix bottom sheet over this full screen view
                        TemplatePhotoRemixBottomSheet.show(context, card);
                      },
                    );
                  },
                ),
              );
            }),
          ),
        ],
      ),
    );
  }
}

class _FullScreenTemplateCard extends StatelessWidget {
  final ExploreCardModel card;
  final VoidCallback onTap;

  const _FullScreenTemplateCard({required this.card, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        decoration: BoxDecoration(
          color: AppColors.surfaceLight,
          borderRadius: BorderRadius.circular(AppDimens.radiusMd),
          border: Border.all(color: AppColors.border),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.22),
              blurRadius: 10.r,
              offset: const Offset(0, 3),
            ),
          ],
        ),
        clipBehavior: Clip.antiAlias,
        child: Stack(
          fit: StackFit.expand,
          children: [
            // Template Visual Image
            CachedNetworkImage(
              imageUrl: card.previewUrl,
              fit: BoxFit.cover,
              placeholder: (_, __) => Container(color: AppColors.surfaceLight),
              errorWidget: (_, __, ___) => Container(
                color: AppColors.surfaceLight,
                child: Center(
                  child: Icon(Icons.broken_image_rounded, color: AppColors.textMuted),
                ),
              ),
            ),

            // Subtle bottom gradient for clean ChatGPT-style title readability
            Positioned.fill(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      Colors.transparent,
                      Colors.black.withValues(alpha: 0.55),
                      Colors.black.withValues(alpha: 0.82),
                    ],
                    stops: const [0.55, 0.84, 1.0],
                  ),
                ),
              ),
            ),

            // Clean Bottom Title Only
            Positioned(
              bottom: 10.h,
              left: 10.w,
              right: 10.w,
              child: Text(
                card.title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppTextStyles.captionBold.copyWith(
                  color: Colors.white,
                  fontSize: 12.5.sp,
                  fontWeight: FontWeight.w700,
                  height: 1.2,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
