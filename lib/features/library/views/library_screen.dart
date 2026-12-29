import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:gal/gal.dart';
import 'package:get/get.dart';

import '../../../core/constants/app_dimens.dart';
import '../../../core/constants/app_strings.dart';
import '../../../core/utils/permission_helper.dart';
import '../../../core/design/designer_ai_facade.dart';
import '../../../core/design/craft_theme.dart';
import '../../../data/models/collection_model.dart';
import '../../../data/models/job_model.dart';
import '../../../features/studio/presentation/views/result_screen.dart';
import '../../../features/tools/views/tool_screen.dart' show CheckerboardPainter;
import '../../../shared/widgets/designer/before_after.dart';
import '../../../shared/widgets/designer/common.dart';
import '../../../shared/widgets/designer/top_notification.dart';
import '../../../shared/widgets/designer/video_view.dart';
import '../controllers/collection_controller.dart';
import '../controllers/library_controller.dart';
import '../widgets/download_paywall_sheet.dart';
import '../widgets/publish_creation_sheet.dart';
import 'collection_gallery_view.dart';

/// The user's creations, newest first, with any running generation on top.
class LibraryScreen extends StatefulWidget {
  const LibraryScreen({super.key, required this.bottomInset});

  /// Space kept clear for the floating nav bar.
  final double bottomInset;

  @override
  State<LibraryScreen> createState() => _LibraryScreenState();
}

class _LibraryScreenState extends State<LibraryScreen> {
  /// 0: the user's creations; 1: posts saved from Home.
  int _tab = 0;

  late final CollectionController _collections;

  @override
  void initState() {
    super.initState();
    _collections = Get.isRegistered<CollectionController>()
        ? Get.find<CollectionController>()
        : Get.put(CollectionController());
    LibraryStore.instance.load();
    _collections.fetchCollections();
  }

  Future<void> _showCreateCollectionDialog() async {
    final nameController = TextEditingController();
    final descController = TextEditingController();
    final created = await showDialog<bool>(
      context: context,
      builder: (c) => Dialog(
        backgroundColor: Colors.transparent,
        insetPadding: const EdgeInsets.symmetric(horizontal: 24),
        child: Container(
          padding: const EdgeInsets.fromLTRB(20, 24, 20, 20),
          decoration: BoxDecoration(
            color: const Color(0xFF1C1C1E),
            borderRadius: BorderRadius.circular(28),
            border: Border.all(color: Colors.white.withValues(alpha: 0.10)),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                AppStrings.newCollection.tr,
                textAlign: TextAlign.center,
                style: AppText.inter(
                  size: 20,
                  weight: FontWeight.w700,
                  color: Colors.white,
                ),
              ),
              const SizedBox(height: 16),
              TextField(
                controller: nameController,
                autofocus: true,
                style: AppText.inter(size: 14, color: Colors.white),
                decoration: InputDecoration(
                  hintText: 'Collection name'.tr,
                  hintStyle: AppText.inter(size: 14, color: AppColors.textMuted),
                  filled: true,
                  fillColor: const Color(0xFF2C2C2E),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                    borderSide: BorderSide.none,
                  ),
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: descController,
                style: AppText.inter(size: 14, color: Colors.white),
                decoration: InputDecoration(
                  hintText: 'Description (optional)'.tr,
                  hintStyle: AppText.inter(size: 14, color: AppColors.textMuted),
                  filled: true,
                  fillColor: const Color(0xFF2C2C2E),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                    borderSide: BorderSide.none,
                  ),
                ),
              ),
              const SizedBox(height: 22),
              GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () => Navigator.pop(c, true),
                child: SizedBox(
                  width: double.infinity,
                  height: AppDimens.footerButtonHeight,
                  child: BrandPill(
                    child: Center(
                      child: Text(
                        'Create'.tr,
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
              const SizedBox(height: 10),
              GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () => Navigator.pop(c, false),
                child: Container(
                  width: double.infinity,
                  height: AppDimens.footerButtonHeight,
                  decoration: BoxDecoration(
                    color: const Color(0xFF2C2C2E),
                    borderRadius: BorderRadius.circular(100),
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
    );
    if (created == true && nameController.text.trim().isNotEmpty) {
      await _collections.createCollection(
        name: nameController.text.trim(),
        description: descController.text.trim().isEmpty
            ? null
            : descController.text.trim(),
      );
    }
    nameController.dispose();
    descController.dispose();
  }

  Future<void> _confirmDeleteCollection(CollectionModel col) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => Dialog(
        backgroundColor: Colors.transparent,
        insetPadding: const EdgeInsets.symmetric(horizontal: 24),
        child: Container(
          padding: const EdgeInsets.fromLTRB(20, 24, 20, 20),
          decoration: BoxDecoration(
            color: const Color(0xFF1C1C1E),
            borderRadius: BorderRadius.circular(28),
            border: Border.all(color: Colors.white.withValues(alpha: 0.10)),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 56,
                height: 56,
                decoration: const BoxDecoration(
                  color: Color(0xFF2C2C2E),
                  shape: BoxShape.circle,
                ),
                alignment: Alignment.center,
                child: const Icon(
                  Icons.delete_outline_rounded,
                  color: Colors.white,
                  size: 24,
                ),
              ),
              const SizedBox(height: 16),
              Text(
                'Delete Collection?'.tr,
                textAlign: TextAlign.center,
                style: AppText.inter(
                  size: 20,
                  weight: FontWeight.w700,
                  color: Colors.white,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                'Are you sure you want to delete "${col.name}"? Saved artwork will remain in your library.',
                textAlign: TextAlign.center,
                style: AppText.inter(
                  size: 14,
                  color: Colors.white.withValues(alpha: 0.65),
                  height: 1.4,
                ),
              ),
              const SizedBox(height: 24),
              GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () => Navigator.pop(c, true),
                child: SizedBox(
                  width: double.infinity,
                  height: AppDimens.footerButtonHeight,
                  child: BrandPill(
                    child: Center(
                      child: Text(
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
              const SizedBox(height: 10),
              GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () => Navigator.pop(c, false),
                child: Container(
                  width: double.infinity,
                  height: AppDimens.footerButtonHeight,
                  decoration: BoxDecoration(
                    color: const Color(0xFF2C2C2E),
                    borderRadius: BorderRadius.circular(100),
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
    );
    if (ok == true) {
      await _collections.deleteCollection(col.id);
    }
  }

  List<Widget> _savedSlivers() {
    if (_collections.isLoading.value && _collections.collections.isEmpty) {
      return [
        SliverFillRemaining(
          hasScrollBody: false,
          child: Padding(
            padding: EdgeInsets.only(bottom: widget.bottomInset),
            child: const Center(
              child: CircularProgressIndicator(color: AppColors.brandPink),
            ),
          ),
        ),
      ];
    }
    final cols = _collections.collections;
    if (cols.isEmpty) {
      return [
        SliverFillRemaining(
          hasScrollBody: false,
          child: Padding(
            padding: EdgeInsets.only(bottom: widget.bottomInset),
            child: Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    AppStrings.noCollectionsSubtitle.tr,
                    textAlign: TextAlign.center,
                    style: AppText.inter(size: 15, color: AppColors.textMuted),
                  ),
                  const SizedBox(height: 16),
                  GestureDetector(
                    onTap: _showCreateCollectionDialog,
                    child: SizedBox(
                      height: AppDimens.designerButtonHeight,
                      width: 180,
                      child: BrandPill(
                        child: Center(
                          child: Text(
                            AppStrings.createCollection.tr,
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
          ),
        ),
      ];
    }
    return [
      SliverPadding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
        sliver: SliverToBoxAdapter(
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                '${cols.length} ${AppStrings.libraryCollectionsTab.tr}',
                style: AppText.inter(size: 13, color: AppColors.textMuted),
              ),
              GestureDetector(
                onTap: _showCreateCollectionDialog,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.brandPink.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(
                      color: AppColors.brandPink.withValues(alpha: 0.4),
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(
                        Icons.add_rounded,
                        size: 16,
                        color: AppColors.brandPink,
                      ),
                      const SizedBox(width: 4),
                      Text(
                        AppStrings.newCollection.tr,
                        style: AppText.inter(
                          size: 12.5,
                          weight: FontWeight.w600,
                          color: AppColors.brandPink,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
      SliverPadding(
        padding: EdgeInsets.fromLTRB(16, 0, 16, widget.bottomInset),
        sliver: SliverList.separated(
          itemCount: cols.length,
          separatorBuilder: (_, _) => const SizedBox(height: 12),
          itemBuilder: (context, i) {
            final col = cols[i];
            final colItems = _collections.getCollectionItems(col.id);
            final count = colItems.isNotEmpty ? colItems.length : col.itemCount;
            final thumb = colItems.isNotEmpty
                ? colItems.first['image_url']?.toString()
                : col.coverImageUrl;
            return _CollectionFolderCard(
              collection: col,
              itemCount: count,
              thumbUrl: thumb,
              onTap: () => Get.to(() => CollectionGalleryView(collection: col)),
              onDelete: () => _confirmDeleteCollection(col),
            );
          },
        ),
      ),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final headerTop = MediaQuery.paddingOf(context).top + 8;
    return Stack(
      children: [
        GlowBackground(dy: headerTop - 49),
        Positioned(left: 0, right: 0, top: headerTop, child: const AppHeader()),
        Positioned.fill(
          top: headerTop + 49,
          child: ListenableBuilder(
            listenable: Listenable.merge([
              LibraryStore.instance,
              GenerationService.instance,
            ]),
            builder: (context, _) => Obx(() {
              final items = LibraryStore.instance.items;
              final job = GenerationService.instance.current;
              final showJob =
                  job != null && (job.active || job.status == JobStatus.failed);
              final colCount = _collections.collections.length;
              return CustomScrollView(
                slivers: [
                  SliverPadding(
                    padding: const EdgeInsets.fromLTRB(20, 24, 20, 14),
                    sliver: SliverToBoxAdapter(
                      child: Text(
                        'Library'.tr,
                        style: AppText.inter(size: 24, weight: FontWeight.w600),
                      ),
                    ),
                  ),
                  SliverPadding(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                    sliver: SliverToBoxAdapter(
                      child: _Tabs(
                        index: _tab,
                        labels: [
                          AppStrings.libraryCreationsTab.tr,
                          '${AppStrings.libraryCollectionsTab.tr}${colCount == 0 ? '' : ' · $colCount'}',
                        ],
                        onChanged: (i) => setState(() => _tab = i),
                      ),
                    ),
                  ),
                  if (_tab == 1)
                    ..._savedSlivers()
                  else ...[
                    if (showJob)
                      SliverPadding(
                        padding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
                        sliver: SliverToBoxAdapter(child: _JobCard(job: job)),
                      ),
                    if (items.isEmpty && !showJob)
                      SliverFillRemaining(
                        hasScrollBody: false,
                        child: Padding(
                          padding: EdgeInsets.only(bottom: widget.bottomInset),
                          child: Center(
                            child: Text(
                              LibraryStore.instance.loaded
                                  ? 'Your creations will appear here'.tr
                                  : '',
                              style: AppText.inter(
                                size: 16,
                                color: AppColors.textMuted,
                              ),
                            ),
                          ),
                        ),
                      )
                    else
                      SliverPadding(
                        padding: EdgeInsets.fromLTRB(
                          16,
                          0,
                          16,
                          widget.bottomInset,
                        ),
                        sliver: SliverGrid.builder(
                          gridDelegate:
                              const SliverGridDelegateWithFixedCrossAxisCount(
                                crossAxisCount: 2,
                                mainAxisSpacing: 10,
                                crossAxisSpacing: 10,
                              ),
                          itemCount: items.length,
                          itemBuilder: (context, i) => _Tile(item: items[i]),
                        ),
                      ),
                  ],
                ],
              );
            }),
          ),
        ),
      ],
    );
  }
}

class _CollectionFolderCard extends StatelessWidget {
  const _CollectionFolderCard({
    required this.collection,
    required this.itemCount,
    required this.thumbUrl,
    required this.onTap,
    required this.onDelete,
  });

  final CollectionModel collection;
  final int itemCount;
  final String? thumbUrl;
  final VoidCallback onTap;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.06),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
        ),
        child: Row(
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(14),
              child: SizedBox(
                width: 60,
                height: 60,
                child: thumbUrl != null && thumbUrl!.startsWith('http')
                    ? FeedPostImage(thumbUrl!, fit: BoxFit.cover)
                    : Container(
                        color: AppColors.brandPink.withValues(alpha: 0.14),
                        child: const Icon(
                          Icons.folder_open_rounded,
                          color: AppColors.brandPink,
                          size: 26,
                        ),
                      ),
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    collection.name == 'All Saved'
                        ? 'All Saved'.tr
                        : collection.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppText.inter(size: 15, weight: FontWeight.w600),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    '$itemCount ${(itemCount == 1 ? 'item' : 'items').tr}',
                    style: AppText.inter(
                      size: 12.5,
                      color: AppColors.textMuted,
                    ),
                  ),
                ],
              ),
            ),
            IconButton(
              tooltip: 'Delete collection'.tr,
              onPressed: onDelete,
              icon: const Icon(
                Icons.delete_outline_rounded,
                size: 20,
                color: AppColors.textMuted,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Creations | Saved: a frosted pill with the chosen side lit.
class _Tabs extends StatelessWidget {
  const _Tabs({
    required this.index,
    required this.labels,
    required this.onChanged,
  });

  final int index;
  final List<String> labels;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) => Container(
    height: 44,
    padding: const EdgeInsets.all(4),
    decoration: BoxDecoration(
      color: Colors.white.withValues(alpha: 0.06),
      borderRadius: BorderRadius.circular(22),
      border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
    ),
    child: LayoutBuilder(
      builder: (context, box) {
        final w = box.maxWidth / labels.length;
        return Stack(
          children: [
            AnimatedPositioned(
              duration: const Duration(milliseconds: 320),
              curve: Curves.easeInOutCubic,
              left: w * index,
              top: 0,
              bottom: 0,
              width: w,
              child: const BrandPill(child: SizedBox.expand()),
            ),
            Row(
              children: [
                for (var i = 0; i < labels.length; i++)
                  Expanded(
                    child: Semantics(
                      button: true,
                      selected: i == index,
                      child: GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTap: () {
                          if (i == index) return;
                          HapticFeedback.selectionClick();
                          onChanged(i);
                        },
                        child: Center(
                          child: AnimatedDefaultTextStyle(
                            duration: const Duration(milliseconds: 220),
                            style: AppText.inter(
                              size: 14,
                              weight: FontWeight.w600,
                              color: i == index
                                  ? Colors.black
                                  : AppColors.textMuted,
                            ),
                            child: Text(labels[i]),
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ],
        );
      },
    ),
  );
}

// Removed local _SavedTile; collections use _CollectionFolderCard + CollectionGalleryView.

class _JobCard extends StatelessWidget {
  const _JobCard({required this.job});
  final GenJob job;

  @override
  Widget build(BuildContext context) {
    final failed = job.status == JobStatus.failed;
    return GestureDetector(
      onTap: () => Navigator.of(
        context,
      ).push(MaterialPageRoute<void>(builder: (_) => ResultScreen(job: job))),
      child: Container(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.06),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(
                  failed
                      ? Icons.error_outline_rounded
                      : Icons.auto_awesome_rounded,
                  size: 18,
                  color: failed ? const Color(0xFFFF8A80) : AppColors.brandPink,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    job.statusText,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: AppText.inter(size: 14, weight: FontWeight.w600),
                  ),
                ),
                if (job.active)
                  Text(
                    '${job.elapsed.inSeconds} s',
                    style: AppText.inter(size: 13, color: AppColors.textLabel),
                  ),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              job.request.prompt,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppText.inter(size: 12.5, color: AppColors.textMuted),
            ),
            if (job.active) ...[
              const SizedBox(height: 10),
              ClipRRect(
                borderRadius: BorderRadius.circular(2),
                child: LinearProgressIndicator(
                  value: job.fraction,
                  minHeight: 3,
                  backgroundColor: Colors.white12,
                  valueColor: const AlwaysStoppedAnimation(AppColors.brandPink),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _Tile extends StatelessWidget {
  const _Tile({required this.item});
  final LibraryItem item;

  @override
  Widget build(BuildContext context) {
    final px = (220 * MediaQuery.devicePixelRatioOf(context)).round();
    return Semantics(
      button: true,
      label: item.prompt,
      child: GestureDetector(
        onTap: () => Navigator.of(context).push(
          MaterialPageRoute<void>(
            builder: (_) => LibraryDetailScreen(item: item),
          ),
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(18),
          child: Hero(
            tag: 'lib-${item.id}',
            child: Stack(
              fit: StackFit.expand,
              children: [
                item.thumbPath.startsWith('http')
                    ? FeedPostImage(item.thumbPath, fit: BoxFit.cover)
                    : Image.file(
                        File(item.thumbPath),
                        fit: BoxFit.cover,
                        cacheWidth: px,
                        gaplessPlayback: true,
                        errorBuilder: (_, _, _) =>
                            const ColoredBox(color: AppColors.surface),
                      ),
                if (item.isVideo)
                  Positioned(
                    left: 8,
                    bottom: 8,
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        color: Colors.black54,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(6, 3, 9, 3),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(
                              Icons.play_arrow_rounded,
                              color: Colors.white,
                              size: 16,
                            ),
                            Text(
                              '${(item.videoMs / 1000).round()} s',
                              style: AppText.inter(size: 12),
                            ),
                          ],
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
  }
}

class LibraryDetailScreen extends StatefulWidget {
  const LibraryDetailScreen({super.key, required this.item});
  final LibraryItem item;

  @override
  State<LibraryDetailScreen> createState() => _LibraryDetailScreenState();
}

class _LibraryDetailScreenState extends State<LibraryDetailScreen> {
  bool _saved = false;
  bool _saving = false;
  bool _deleting = false;

  Future<void> _save() async {
    if (_saving || _saved) return;
    _saving = true;
    try {
      if (!await AppPermissionHelper.ensureGallerySavePermission(
        context: context,
      )) {
        return;
      }
      final localPath = widget.item.imagePath.startsWith('http')
          ? await ToolEngine.downloadToTemp(
              widget.item.imagePath,
              ext: widget.item.isVideo ? 'mp4' : 'png',
            )
          : widget.item.imagePath;
      if (widget.item.isVideo) {
        await Gal.putVideo(localPath);
      } else {
        await Gal.putImage(localPath);
      }
      if (!mounted) return;
      setState(() => _saved = true);
      TopNotification.success(context, AppStrings.savedToGallerySuccess.tr);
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
      _saving = false;
    }
  }

  JobModel _resolveJob(LibraryItem item) {
    if (Get.isRegistered<LibraryController>()) {
      final found = Get.find<LibraryController>().myCreations.firstWhereOrNull(
        (j) => j.jobId == item.id,
      );
      if (found != null) return found;
    }
    return JobModel(
      jobId: item.id,
      type: item.isVideo ? 'video' : 'image',
      status: 'completed',
      prompt: item.prompt,
      previewUrl: item.thumbPath,
      masterUrl: item.imagePath,
      creditsDeducted: 2.0,
      toolApplied: item.model,
      aspectRatio: item.aspect,
      dimensions: '${item.width}x${item.height}',
      seed: item.seed,
      createdAt: item.createdAt,
    );
  }

  Future<void> _delete() async {
    if (_deleting) return;
    _deleting = true;
    try {
      final ok = await showAppConfirmDialog(
        context: context,
        title: 'Delete this image?'.tr,
        message:
            'It will be removed from your Library. Copies saved to the gallery stay.',
        confirmLabel: 'Delete'.tr,
        cancelLabel: 'Cancel'.tr,
        icon: Icons.delete_outline_rounded,
      );
      if (ok != true) return;
      await LibraryStore.instance.delete(widget.item);
      if (mounted) Navigator.of(context).pop();
    } finally {
      _deleting = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final item = widget.item;
    final pad = MediaQuery.paddingOf(context);
    final cloud = item.sampler == 'Pollinations';
    final tool = item.tool;
    final rows = tool != null
        ? <(String, String)>[
            ('Tool', tool),
            ('Size', '${item.width} × ${item.height}'),
            if (item.resolution.isNotEmpty) ('Output', item.resolution),
            ('Time', '${(item.durationMs / 1000).toStringAsFixed(0)} s'),
          ]
        : <(String, String)>[
            ('Model', item.model),
            ('Size', '${item.width} × ${item.height} (${item.resolution})'),
            ('Aspect ratio', item.aspect),
            if (item.isVideo)
              ('Length', '${(item.videoMs / 1000).toStringAsFixed(1)} s'),
            ('Style', item.style),
            if (!item.isVideo && !cloud)
              ('Steps · CFG', '${item.steps} · ${item.cfg.toStringAsFixed(1)}'),
            if (cloud)
              ('Provider', 'Pollinations · ${item.scheduler}')
            else
              ('Sampler', '${item.sampler} · ${item.scheduler}'),
            ('Seed', '${item.seed}'),
            if (item.hasReference)
              (
                'Reference',
                'Yes · strength ${(item.strength ?? 0).toStringAsFixed(2)}',
              ),
            (
              'Time',
              '${(item.durationMs / 1000).toStringAsFixed(0)} s '
                  '${cloud ? 'in the cloud' : 'on-device'}',
            ),
          ];
    return Scaffold(
      backgroundColor: AppColors.background,
      body: CustomScrollView(
        slivers: [
          SliverPadding(
            padding: EdgeInsets.fromLTRB(8, pad.top + 8, 8, 0),
            sliver: SliverToBoxAdapter(
              child: Row(
                children: [
                  const Padding(
                    padding: EdgeInsets.only(left: 8),
                    child: AppBackButton(tooltip: 'Back'),
                  ),
                  const Spacer(),
                  IconButton(
                    tooltip: AppStrings.publishToExplore.tr,
                    onPressed: () {
                      final job = _resolveJob(item);
                      PublishCreationSheet.show(context, job);
                    },
                    icon: const Icon(Icons.publish_rounded),
                  ),
                  IconButton(
                    tooltip: 'Delete',
                    onPressed: _delete,
                    icon: const Icon(Icons.delete_outline_rounded),
                  ),
                ],
              ),
            ),
          ),
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
            sliver: SliverToBoxAdapter(
              child: AspectRatio(
                aspectRatio: item.width > 0 && item.height > 0
                    ? item.width / item.height
                    : 16 / 9,
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(24),
                  child: Hero(
                    tag: 'lib-${item.id}',
                    child: item.isVideo
                        ? VideoView(
                            path: item.imagePath,
                            poster: item.thumbPath,
                          )
                        : hasBeforeAfter(item)
                        ? BeforeAfterView(
                            beforePath: item.beforePath!,
                            afterPath: item.imagePath,
                            beforeLabel: 'Original',
                            afterLabel: 'Upscaled 4K',
                          )
                        : InteractiveViewer(
                            maxScale: 6,
                            child: CustomPaint(
                              painter: item.tool == 'Remove Background'
                                  ? const CheckerboardPainter()
                                  : null,
                              child: item.imagePath.startsWith('http')
                                  ? FeedPostImage(
                                      item.imagePath,
                                      fit: BoxFit.cover,
                                    )
                                  : Image.file(
                                      File(item.imagePath),
                                      fit: BoxFit.cover,
                                      cacheWidth: math.min(item.width, 2048),
                                      gaplessPlayback: true,
                                    ),
                            ),
                          ),
                  ),
                ),
              ),
            ),
          ),
          SliverPadding(
            padding: EdgeInsets.fromLTRB(20, 20, 20, pad.bottom + 32),
            sliver: SliverList.list(
              children: [
                GestureDetector(
                  onLongPress: () {
                    Clipboard.setData(ClipboardData(text: item.prompt));
                    TopNotification.success(context, 'Prompt copied');
                  },
                  child: Text(
                    item.prompt,
                    style: AppText.inter(size: 14.5, height: 1.45),
                  ),
                ),
                const SizedBox(height: 18),
                for (final (k, v) in rows)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 5),
                    child: Row(
                      children: [
                        SizedBox(
                          width: 120,
                          child: Text(
                            k,
                            style: AppText.inter(
                              size: 13,
                              color: AppColors.textLabel,
                            ),
                          ),
                        ),
                        Expanded(
                          child: Text(v, style: AppText.inter(size: 13.5)),
                        ),
                      ],
                    ),
                  ),
                const SizedBox(height: 22),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: () {
                          Clipboard.setData(ClipboardData(text: item.prompt));
                          TopNotification.success(context, 'Prompt copied');
                        },
                        icon: const Icon(Icons.copy_rounded, size: 18),
                        label: const Text('Copy prompt'),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: Colors.white,
                          minimumSize: const Size.fromHeight(52),
                          side: const BorderSide(color: Colors.white24),
                          shape: const StadiumBorder(),
                          splashFactory: NoSplash.splashFactory,
                          overlayColor: Colors.white.withValues(alpha: 0.08),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: () {
                          final job = _resolveJob(item);
                          Get.bottomSheet(
                            DownloadPaywallSheet(job: job),
                            isScrollControlled: true,
                          ).then((_) {
                            if (mounted) setState(() {});
                          });
                        },
                        icon: const Icon(Icons.hd_outlined, size: 18),
                        label: Text(AppStrings.unlock4kLabel.tr),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: Colors.white,
                          minimumSize: const Size.fromHeight(AppDimens.designerActionHeight),
                          side: const BorderSide(color: Colors.white24),
                          shape: const StadiumBorder(),
                          splashFactory: NoSplash.splashFactory,
                          overlayColor: Colors.white.withValues(alpha: 0.08),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: GestureDetector(
                        onTap: _saved ? null : _save,
                        child: SizedBox(
                          height: AppDimens.designerActionHeight,
                          child: BrandPill(
                            child: Center(
                              child: Text(
                                _saved ? 'In gallery'.tr : 'Save'.tr,
                                style: AppText.inter(
                                  size: 15,
                                  weight: FontWeight.w600,
                                  color: Colors.black,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
