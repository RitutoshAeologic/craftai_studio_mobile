import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';
import 'package:craftai_studio_mobile/core/constants/app_colors.dart';
import 'package:craftai_studio_mobile/core/constants/app_dimens.dart';
import 'package:craftai_studio_mobile/core/constants/app_text_styles.dart';
import 'package:craftai_studio_mobile/data/models/job_model.dart';
import 'package:craftai_studio_mobile/features/explore/controllers/explore_controller.dart';
import 'package:craftai_studio_mobile/features/explore/data/repositories/category_repository.dart';
import 'package:craftai_studio_mobile/core/services/supabase_service.dart';
import 'package:craftai_studio_mobile/core/utils/app_logger.dart';

/// [PublishCreationSheet] allows users to publish their personal creation from
/// Library to the public Explore community feed with 40% creator royalty enabled.
class PublishCreationSheet extends StatefulWidget {
  final JobModel job;

  const PublishCreationSheet({super.key, required this.job});

  static void show(BuildContext context, JobModel job) {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      useSafeArea: false,
      builder: (_) => PublishCreationSheet(job: job),
    );
  }

  @override
  State<PublishCreationSheet> createState() => _PublishCreationSheetState();
}

class _PublishCreationSheetState extends State<PublishCreationSheet> {
  late final TextEditingController _titleController;
  late String _selectedCategory;
  bool _isPublishing = false;
  late final List<String> _categories;

  @override
  void initState() {
    super.initState();
    final words = widget.job.prompt.split(' ');
    final defaultTitle = words.take(5).join(' ');
    _titleController = TextEditingController(text: defaultTitle.isNotEmpty ? defaultTitle : 'AI Visual Creation');

    final repoCategories = CategoryRepository.instance
        .getCachedCategories()
        .where((c) => c.slug.toLowerCase() != 'all')
        .map((c) => c.name)
        .toList();

    _categories = repoCategories.isNotEmpty
        ? repoCategories
        : const [
            'Photorealism',
            'Anime',
            'Cyberpunk',
            '3D Render',
            'Character',
            'Architecture',
            'Product',
          ];

    final canonical = CategoryRepository.instance.getCanonicalCategory(widget.job.category);
    _selectedCategory = _categories.firstWhere(
      (c) => c.toLowerCase() == canonical.toLowerCase(),
      orElse: () => _categories.first,
    );
  }

  @override
  void dispose() {
    _titleController.dispose();
    super.dispose();
  }

  Future<void> _handlePublish() async {
    final title = _titleController.text.trim();
    if (title.isEmpty) {
      Get.snackbar(
        'Title Required',
        'Please enter a title for your community creation.',
        snackPosition: SnackPosition.BOTTOM,
        backgroundColor: AppColors.surface,
        colorText: AppColors.accentWarning,
      );
      return;
    }

    final user = SupabaseService.client.auth.currentUser;
    if (user == null) {
      Get.snackbar(
        'Sign In Required',
        'Please sign in to publish creations to the Explore community.',
        snackPosition: SnackPosition.BOTTOM,
        backgroundColor: AppColors.surface,
        colorText: AppColors.accentWarning,
      );
      return;
    }

    final previewUrl = widget.job.previewUrl.trim();
    if (!previewUrl.startsWith('http://') && !previewUrl.startsWith('https://')) {
      Get.snackbar(
        'Upload Required',
        'Only cloud-synced creations can be published to Explore.',
        snackPosition: SnackPosition.BOTTOM,
        backgroundColor: AppColors.surface,
        colorText: AppColors.accentWarning,
      );
      return;
    }

    setState(() => _isPublishing = true);

    try {
      final existing = await SupabaseService.client
          .from('explore_prompts')
          .select('id')
          .eq('author_id', user.id)
          .eq('preview_image_url', previewUrl)
          .maybeSingle();
      if (existing != null) {
        if (mounted) setState(() => _isPublishing = false);
        Get.snackbar(
          'Already Published',
          'This creation is already live on the Explore feed.',
          snackPosition: SnackPosition.BOTTOM,
          backgroundColor: AppColors.surface,
          colorText: AppColors.accentWarning,
        );
        return;
      }

      final exploreCtrl = Get.isRegistered<ExploreController>()
          ? Get.find<ExploreController>()
          : Get.put(ExploreController());

      final authorName = user.userMetadata?['name'] as String? ??
          user.userMetadata?['full_name'] as String? ??
          user.email?.split('@').first ??
          'Creator';
      final authorHandle = '@${user.userMetadata?['user_name'] ?? user.email?.split('@').first ?? 'creator'}';
      final authorAvatar = (user.userMetadata?['avatar_url'] as String?) ?? '';
      final modelUsed = widget.job.metadata?['model'] as String? ??
          widget.job.metadata?['engine'] as String? ??
          'FLUX.1 Schnell';

      // 1. Persist to Supabase explore_prompts with full metadata parity
      final insertedRow = await SupabaseService.client
          .from('explore_prompts')
          .insert({
            'author_id': user.id,
            'title': title,
            'author_name': authorName,
            'author_handle': authorHandle,
            if (authorAvatar.isNotEmpty) 'author_avatar': authorAvatar,
            'preview_url': previewUrl,
            'preview_image_url': previewUrl,
            'image_url': previewUrl,
            'category': _selectedCategory,
            'masked_prompt_summary': widget.job.prompt,
            'masked_summary': widget.job.prompt,
            'prompt': widget.job.prompt,
            'model_used': modelUsed,
            'aspect_ratio': widget.job.aspectRatio,
            'dimensions': widget.job.dimensions,
            'seed': widget.job.seed,
            'tool_applied': widget.job.toolApplied,
            'base_remix_fee': 4.0,
            'author_royalty_cut': 1.6,
            'likes_count': 0,
            'remixes_count': 0,
            'total_remixes': 0,
            'is_marketplace_public': true,
          })
          .select('id')
          .maybeSingle();
      final insertedId = insertedRow?['id']?.toString();
      if (insertedId == null || insertedId.isEmpty) {
        throw Exception('Failed to obtain published post ID from Supabase');
      }
      AppLogger.s('Published creation with full metadata to Supabase explore_prompts (id: $insertedId)', tag: 'EXPLORE_PUBLISH');

      // 1b. Mirror to public.artworks table for instant Web Explore visibility
      try {
        await SupabaseService.client.from('artworks').insert({
          'id': insertedId,
          'user_id': user.id,
          'title': title,
          'author_name': authorName,
          'author_handle': authorHandle,
          if (authorAvatar.isNotEmpty) 'author_avatar': authorAvatar,
          'image_url': previewUrl,
          'category': _selectedCategory,
          'prompt': widget.job.prompt,
          'model': modelUsed,
          'seed': widget.job.seed,
          'likes_count': 0,
          'remixes_count': 0,
        });
        AppLogger.s('Mirrored published creation to Supabase artworks', tag: 'EXPLORE_PUBLISH');
      } catch (e) {
        AppLogger.d('Artworks table mirror skipped: $e', tag: 'EXPLORE_PUBLISH');
      }

      // 2. Add to local Explore feed state with real job specs
      exploreCtrl.publishCreation(
        id: insertedId,
        title: title,
        prompt: widget.job.prompt,
        previewUrl: previewUrl,
        category: _selectedCategory,
        modelUsed: modelUsed,
        aspectRatio: widget.job.aspectRatio,
        dimensions: widget.job.dimensions,
        seed: widget.job.seed,
        authorName: authorName,
        authorHandle: authorHandle,
        authorAvatar: authorAvatar,
        remixFee: 4.0,
        creatorRoyaltyCut: 1.6,
      );

      Get.back(); // close sheet

      Get.snackbar(
        'Published to Community Feed! 🚀',
        'Your creation is now live on Explore with 40% creator royalty enabled.',
        snackPosition: SnackPosition.BOTTOM,
        backgroundColor: AppColors.surface,
        colorText: AppColors.primary,
        duration: const Duration(seconds: 4),
      );
    } catch (e) {
      AppLogger.e('Error publishing creation to Explore: $e', tag: 'EXPLORE_PUBLISH');
      Get.snackbar(
        'Publish Failed',
        'Could not publish to Explore feed. Please check your connection and try again.',
        snackPosition: SnackPosition.BOTTOM,
        backgroundColor: AppColors.surface,
        colorText: AppColors.accentWarning,
      );
    } finally {
      if (mounted) setState(() => _isPublishing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final viewInsetsBottom = MediaQuery.of(context).viewInsets.bottom;
    final paddingBottom = MediaQuery.of(context).padding.bottom;
    final effectiveBottom = viewInsetsBottom > 0
        ? viewInsetsBottom + 12.h
        : (paddingBottom > 0 ? paddingBottom + 12.h : 20.h);

    return Container(
      constraints: BoxConstraints(maxHeight: 0.85.sh),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.vertical(top: Radius.circular(20.r)),
      ),
      padding: EdgeInsets.fromLTRB(20.w, 14.h, 20.w, effectiveBottom),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
              // Pill Handle
              Center(
                child: Container(
                  width: 38.w,
                  height: 4.h,
                  margin: EdgeInsets.only(bottom: 14.h),
                  decoration: BoxDecoration(
                    color: AppColors.border,
                    borderRadius: BorderRadius.circular(AppDimens.radiusRound),
                  ),
                ),
              ),

              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'Publish to Explore Feed',
                    style: AppTextStyles.h2.copyWith(fontSize: 17.sp),
                  ),
                  Container(
                    padding: EdgeInsets.symmetric(horizontal: 8.w, vertical: 3.h),
                    decoration: BoxDecoration(
                      color: AppColors.accentSuccess.withValues(alpha: 0.15),
                      borderRadius: BorderRadius.circular(AppDimens.radiusSm),
                    ),
                    child: Text(
                      '40% Royalty',
                      style: AppTextStyles.captionBold.copyWith(color: AppColors.accentSuccess),
                    ),
                  ),
                ],
              ),
              SizedBox(height: 6.h),
              Text(
                'Share your masterpiece with the community. You earn 1.6 Credits every time someone remixes your creation.',
                style: AppTextStyles.captionXs.copyWith(color: AppColors.textSecondary),
              ),

              SizedBox(height: 16.h),

              // Title Field
              Text('Title', style: AppTextStyles.captionBold.copyWith(color: AppColors.textPrimary)),
              SizedBox(height: 6.h),
              TextField(
                controller: _titleController,
                style: TextStyle(color: AppColors.textPrimary, fontSize: 13.sp),
                decoration: InputDecoration(
                  hintText: 'Enter creation title...'.tr,
                  hintStyle: TextStyle(color: AppColors.textMuted, fontSize: 13.sp),
                  filled: true,
                  fillColor: AppColors.surfaceLight,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(10.r),
                    borderSide: BorderSide(color: AppColors.border),
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(10.r),
                    borderSide: BorderSide(color: AppColors.border),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(10.r),
                    borderSide: BorderSide(color: AppColors.primary),
                  ),
                  contentPadding: EdgeInsets.symmetric(horizontal: 14.w, vertical: 12.h),
                ),
              ),

              SizedBox(height: 16.h),

              // Category Selector Chips
              Text('Select Category', style: AppTextStyles.captionBold.copyWith(color: AppColors.textPrimary)),
              SizedBox(height: 8.h),
              Wrap(
                spacing: 8.w,
                runSpacing: 8.h,
                children: _categories.map((cat) {
                  final isSelected = cat == _selectedCategory;
                  return GestureDetector(
                    onTap: () => setState(() => _selectedCategory = cat),
                    child: Container(
                      padding: EdgeInsets.symmetric(horizontal: 12.w, vertical: 6.h),
                      decoration: BoxDecoration(
                        color: isSelected ? AppColors.primary : AppColors.surfaceLight,
                        borderRadius: BorderRadius.circular(AppDimens.radiusRound),
                        border: Border.all(
                          color: isSelected ? AppColors.primary : AppColors.border,
                        ),
                      ),
                      child: Text(
                        cat,
                        style: TextStyle(
                          fontSize: 12.sp,
                          fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
                          color: isSelected ? Colors.white : AppColors.textSecondary,
                        ),
                      ),
                    ),
                  );
                }).toList(),
              ),

              SizedBox(height: 20.h),

              // Publish Action Button
              SizedBox(
                width: double.infinity,
                height: 48.h,
                child: ElevatedButton(
                  onPressed: _isPublishing ? null : _handlePublish,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.black,
                    foregroundColor: Colors.white,
                    disabledBackgroundColor: Colors.black38,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12.r)),
                  ),
                  child: _isPublishing
                      ? SizedBox(
                          width: 20.w,
                          height: 20.w,
                          child: const CircularProgressIndicator(strokeWidth: 2, valueColor: AlwaysStoppedAnimation<Color>(Colors.white)),
                        )
                      : Text(
                          'Confirm & Publish (Free)',
                          style: AppTextStyles.bodyMediumBold.copyWith(color: Colors.white),
                        ),
                ),
              ),
            ],
          ),
        ),
      );
  }
}
