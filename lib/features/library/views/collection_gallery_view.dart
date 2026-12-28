import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_staggered_grid_view/flutter_staggered_grid_view.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:get/get.dart';
import 'package:craftai_studio_mobile/core/constants/app_colors.dart';
import 'package:craftai_studio_mobile/core/constants/app_dimens.dart';
import 'package:craftai_studio_mobile/core/constants/app_text_styles.dart';
import 'package:craftai_studio_mobile/data/models/collection_model.dart';
import 'package:craftai_studio_mobile/data/models/explore_card_model.dart';
import 'package:craftai_studio_mobile/features/explore/views/explore_image_detail_view.dart';
import 'package:craftai_studio_mobile/features/shell/controllers/shell_controller.dart';
import 'package:craftai_studio_mobile/core/design/craft_theme.dart' show AppText;
import 'package:craftai_studio_mobile/shared/widgets/designer/common.dart' show AppBackButton, BrandPill;
import '../controllers/collection_controller.dart';
import '../../../shared/widgets/app_empty_state.dart';
import '../../../shared/widgets/interactions/bouncy_tap.dart';

/// [CollectionGalleryView] displays all saved images within a specific user collection.
/// Users can browse their saved images in an organic masonry grid, tap to view full details,
/// and manage/remove items from the collection.
class CollectionGalleryView extends StatelessWidget {
  final CollectionModel collection;

  const CollectionGalleryView({
    super.key,
    required this.collection,
  });

  @override
  Widget build(BuildContext context) {
    final CollectionController controller = Get.isRegistered<CollectionController>()
        ? Get.find<CollectionController>()
        : Get.put(CollectionController());

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.surface,
        elevation: 0,
        centerTitle: false,
        titleSpacing: 12,
        leadingWidth: 60,
        leading: Padding(
          padding: const EdgeInsets.only(left: 16),
          child: Center(child: AppBackButton(onTap: () => Get.back())),
        ),
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              collection.name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppTextStyles.titleMedium.copyWith(
                fontWeight: FontWeight.w800,
                color: AppColors.textPrimary,
              ),
            ),
            Obx(() {
              final items = controller.getCollectionItems(collection.id);
              final count = items.length;
              return Text(
                '$count saved image${count == 1 ? '' : 's'}',
                style: AppTextStyles.captionXs.copyWith(
                  color: AppColors.textSecondary,
                ),
              );
            }),
          ],
        ),
        actions: [
          IconButton(
            icon: Icon(Icons.delete_outline_rounded, color: AppColors.textPrimary),
            tooltip: 'Delete Collection',
            onPressed: () => _confirmDeleteCollection(context, controller, collection),
          ),
        ],
        bottom: PreferredSize(
          preferredSize: Size.fromHeight(1.h),
          child: Container(color: AppColors.border, height: 1.h),
        ),
      ),
      body: SafeArea(
        top: false,
        child: Obx(() {
          final items = controller.getCollectionItems(collection.id);

          if (items.isEmpty) {
          return AppEmptyState(
            icon: Icons.photo_library_outlined,
            title: 'No Images Saved',
            subtitle: 'This collection doesn\'t have any saved images yet. Bookmark artwork from Explore or Studio to organize them here.',
            actionLabel: 'Explore Artworks',
            onAction: () {
              HapticFeedback.lightImpact();
              Get.back();
              if (Get.isRegistered<ShellController>()) {
                Get.find<ShellController>().switchTab(0);
              }
            },
          );
        }

        return RefreshIndicator(
          color: AppColors.primary,
          backgroundColor: AppColors.surface,
          onRefresh: controller.fetchCollections,
          child: MasonryGridView.count(
            crossAxisCount: 2,
            mainAxisSpacing: 10.w,
            crossAxisSpacing: 10.w,
            padding: EdgeInsets.symmetric(
              horizontal: AppDimens.spacingMd,
              vertical: AppDimens.vSpacingMd,
            ),
            itemCount: items.length,
            itemBuilder: (context, index) {
              final item = items[index];
              final imageUrl = item['image_url'] as String? ?? '';
              final title = item['title'] as String? ?? 'Artwork';
              final itemId = item['id']?.toString() ?? item['item_id']?.toString() ?? '$index';
              final category = item['category'] as String? ?? 'Community';

              return GestureDetector(
                onTap: () {
                  HapticFeedback.lightImpact();
                  final exploreCard = ExploreCardModel(
                    id: itemId,
                    title: title,
                    previewUrl: imageUrl,
                    category: category,
                    maskedSummary: title,
                    fullPrompt: title,
                    authorName: 'Community Creator',
                    authorHandle: '@creator',
                    authorAvatar: 'https://images.unsplash.com/photo-1535713875002-d1d0cf377fde?w=100&auto=format&fit=crop',
                    likeCount: 24,
                    remixCount: 8,
                    remixFee: 1.0,
                    creatorRoyaltyCut: 0.2,
                    isBookmarked: true,
                    createdAt: 'Just now',
                  );
                  Get.to(() => ExploreImageDetailView(card: exploreCard));
                },
                child: Container(
                  decoration: BoxDecoration(
                    color: AppColors.surface,
                    borderRadius: BorderRadius.circular(AppDimens.radiusMd),
                    border: Border.all(color: AppColors.border),
                    boxShadow: [
                      BoxShadow(
                        color: AppColors.black.withValues(alpha: 0.04),
                        blurRadius: 6,
                        offset: const Offset(0, 2),
                      ),
                    ],
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Stack(
                        children: [
                          AspectRatio(
                            aspectRatio: (index % 3 == 0) ? 0.75 : 1.0,
                            child: CachedNetworkImage(
                              imageUrl: imageUrl,
                              fit: BoxFit.cover,
                              placeholder: (_, __) => Container(
                                color: AppColors.surfaceLight,
                                child: const Center(
                                  child: SizedBox(
                                    width: 20,
                                    height: 20,
                                    child: CircularProgressIndicator(strokeWidth: 2, color: AppColors.primary),
                                  ),
                                ),
                              ),
                              errorWidget: (_, __, ___) => Container(
                                color: AppColors.surfaceLight,
                                child: Icon(Icons.broken_image, color: AppColors.textMuted),
                              ),
                            ),
                          ),
                          Positioned(
                            top: 8.h,
                            right: 8.w,
                            child: Tooltip(
                              message: 'Unsave from collection',
                              child: BouncyTap(
                                onTap: () async {
                                  HapticFeedback.mediumImpact();
                                  await controller.removeItemFromCollection(
                                    collectionId: collection.id,
                                    itemId: itemId,
                                  );
                                  Get.snackbar(
                                    'Image Unsaved',
                                    'Removed from "${collection.name}"',
                                    snackPosition: SnackPosition.BOTTOM,
                                    backgroundColor: AppColors.surface,
                                    colorText: AppColors.textPrimary,
                                    margin: const EdgeInsets.all(16),
                                    borderRadius: 12,
                                    duration: const Duration(seconds: 2),
                                    icon: Icon(Icons.bookmark_remove_rounded, color: AppColors.textPrimary),
                                  );
                                },
                                child: ClipOval(
                                  child: BackdropFilter(
                                    filter: ImageFilter.blur(sigmaX: 8, sigmaY: 8),
                                    child: Container(
                                      padding: EdgeInsets.all(6.r),
                                      decoration: BoxDecoration(
                                        color: Colors.white.withValues(alpha: 0.85),
                                        shape: BoxShape.circle,
                                        border: Border.all(
                                          color: Colors.white.withValues(alpha: 0.90),
                                          width: 1.2.w,
                                        ),
                                        boxShadow: [
                                          BoxShadow(
                                            color: Colors.black.withValues(alpha: 0.15),
                                            blurRadius: 6,
                                            offset: const Offset(0, 2),
                                          ),
                                        ],
                                      ),
                                      child: Icon(
                                        Icons.bookmark_remove_rounded,
                                        color: Colors.black,
                                        size: 15.sp,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                      Padding(
                        padding: EdgeInsets.all(8.r),
                        child: Text(
                          title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppTextStyles.captionBold.copyWith(
                            color: AppColors.textPrimary,
                            fontSize: 11.5.sp,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        );
      }),
      ),
    );
  }

  /// Frosted glass confirmation dialog to delete this collection
  void _confirmDeleteCollection(
    BuildContext context,
    CollectionController controller,
    CollectionModel col,
  ) {
    bool isDeleting = false;
    Get.dialog(
      StatefulBuilder(
        builder: (dialogCtx, setDialogState) {
          return Dialog(
            backgroundColor: Colors.transparent,
            elevation: 0,
            insetPadding: EdgeInsets.symmetric(horizontal: 28.w),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(24.r),
              child: BackdropFilter(
                filter: ImageFilter.blur(sigmaX: 20, sigmaY: 20),
                child: Container(
                  padding: EdgeInsets.all(22.w),
                  decoration: BoxDecoration(
                    color: AppColors.surface.withValues(alpha: 0.95),
                    borderRadius: BorderRadius.circular(24.r),
                    border: Border.all(
                      color: AppColors.border,
                      width: 1.2.w,
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.12),
                        blurRadius: 28.r,
                        offset: const Offset(0, 8),
                      ),
                    ],
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: 56.r,
                        height: 56.r,
                        decoration: const BoxDecoration(
                          color: Color(0xFF2C2C2E),
                          shape: BoxShape.circle,
                        ),
                        alignment: Alignment.center,
                        child: Icon(
                          Icons.delete_outline_rounded,
                          color: Colors.white,
                          size: 24.sp,
                        ),
                      ),
                      SizedBox(height: 16.h),
                      Text(
                        'Delete Collection?'.tr,
                        textAlign: TextAlign.center,
                        style: AppText.inter(
                          size: 20.sp,
                          weight: FontWeight.w700,
                          color: Colors.white,
                        ),
                      ),
                      SizedBox(height: 8.h),
                      Text(
                        'Are you sure you want to delete "${col.name}"? Saved artwork will remain in your library.',
                        textAlign: TextAlign.center,
                        style: AppText.inter(
                          size: 14.sp,
                          color: Colors.white.withValues(alpha: 0.65),
                          height: 1.4,
                        ),
                      ),
                      SizedBox(height: 24.h),
                      GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTap: isDeleting
                            ? null
                            : () async {
                                setDialogState(() => isDeleting = true);
                                final ok = await controller.deleteCollection(col.id);
                                if (!ok) {
                                  if (dialogCtx.mounted) {
                                    setDialogState(() => isDeleting = false);
                                  }
                                  Get.snackbar(
                                    'Delete Failed',
                                    'Could not delete collection right now. Please try again.',
                                    snackPosition: SnackPosition.BOTTOM,
                                    backgroundColor: AppColors.surface,
                                    colorText: AppColors.accentWarning,
                                    margin: const EdgeInsets.all(16),
                                    borderRadius: 12,
                                    duration: const Duration(seconds: 2),
                                  );
                                  return;
                                }
                                Get.back(); // Dismiss dialog
                                Get.back(); // Pop back to collections list view
                                Get.snackbar(
                                  'Collection Deleted 🗑️',
                                  '"${col.name}" removed from your collections',
                                  snackPosition: SnackPosition.BOTTOM,
                                  backgroundColor: AppColors.surface,
                                  colorText: AppColors.textPrimary,
                                  margin: const EdgeInsets.all(16),
                                  borderRadius: 12,
                                  duration: const Duration(seconds: 2),
                                  icon: Icon(Icons.check_circle_rounded, color: AppColors.accentSuccess),
                                );
                              },
                        child: SizedBox(
                          width: double.infinity,
                          height: AppDimens.footerButtonHeight.h,
                          child: BrandPill(
                            child: Center(
                              child: isDeleting
                                  ? SizedBox(
                                      width: 20.w,
                                      height: 20.w,
                                      child: const CircularProgressIndicator(
                                        strokeWidth: 2,
                                        color: Colors.black,
                                      ),
                                    )
                                  : Text(
                                      'Delete'.tr,
                                      style: AppText.inter(
                                        size: 15.sp,
                                        weight: FontWeight.w600,
                                        color: Colors.black,
                                        letterSpacing: AppText.track(15),
                                        height: 1.2,
                                      ),
                                    ),
                            ),
                          ),
                        ),
                      ),
                      SizedBox(height: 10.h),
                      GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTap: isDeleting ? null : () => Get.back(),
                        child: Container(
                          width: double.infinity,
                          height: AppDimens.footerButtonHeight.h,
                          decoration: BoxDecoration(
                            color: const Color(0xFF2C2C2E),
                            borderRadius: BorderRadius.circular(100.r),
                          ),
                          alignment: Alignment.center,
                          child: Text(
                            'Cancel'.tr,
                            style: AppText.inter(
                              size: 15.sp,
                              weight: FontWeight.w600,
                              color: Colors.white,
                              letterSpacing: AppText.track(15),
                              height: 1.2,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}
