import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import '../../../features/tools/views/tool_screen.dart' show CheckerboardPainter;
import '../../../shared/widgets/designer/before_after.dart';
import 'package:flutter/services.dart';
import 'package:gal/gal.dart';

import '../../../core/design/designer_ai_facade.dart';
import '../../../core/design/designer_ai_facade.dart';
import '../../../core/design/designer_catalog.dart';
import '../../../core/design/saved_posts.dart';
import '../../../shared/widgets/designer/feed_card.dart';
import '../../../features/explore/views/explore_screen.dart' show handlePostAction;
import '../../../features/explore/views/post_details_screen.dart';
import '../../../core/design/craft_theme.dart';
import '../../../shared/widgets/designer/common.dart';
import '../../../features/studio/presentation/views/result_screen.dart';
import '../../../shared/widgets/designer/top_notification.dart';
import '../../../shared/widgets/designer/video_view.dart';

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

  @override
  void initState() {
    super.initState();
    LibraryStore.instance.load();
    SavedPosts.instance.load();
  }

  void _openSaved(FeedItem item) {
    // This screen's context, not the tile's: the tile goes away if the
    // post is unsaved on its details page.
    void act(FeedItem i, PostAction a) => handlePostAction(context, i, a);
    openPostDetails(context, item, onAction: act, heroTag: _savedTag(item));
  }

  Widget _empty(String text) => SliverFillRemaining(
    hasScrollBody: false,
    child: Padding(
      padding: EdgeInsets.only(bottom: widget.bottomInset),
      child: Center(
        child: Text(
          text,
          textAlign: TextAlign.center,
          style: AppText.inter(size: 16, color: AppColors.textMuted),
        ),
      ),
    ),
  );

  List<Widget> _savedSlivers() {
    final saved = SavedPosts.instance.items;
    if (saved.isEmpty) {
      return [_empty('Posts you save from Home\nwill appear here')];
    }
    return [
      SliverPadding(
        padding: EdgeInsets.fromLTRB(16, 0, 16, widget.bottomInset),
        sliver: SliverGrid.builder(
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 2,
            mainAxisSpacing: 10,
            crossAxisSpacing: 10,
            childAspectRatio: 0.74,
          ),
          itemCount: saved.length,
          itemBuilder: (context, i) => _SavedTile(
            key: ValueKey(saved[i].id),
            item: saved[i],
            onTap: () => _openSaved(saved[i]),
          ),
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
              SavedPosts.instance,
            ]),
            builder: (context, _) {
              final items = LibraryStore.instance.items;
              final job = GenerationService.instance.current;
              final showJob =
                  job != null && (job.active || job.status == JobStatus.failed);
              return CustomScrollView(
                slivers: [
                  SliverPadding(
                    padding: const EdgeInsets.fromLTRB(20, 24, 20, 14),
                    sliver: SliverToBoxAdapter(
                      child: Text(
                        'Library',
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
                          'Creations',
                          'Saved${SavedPosts.instance.items.isEmpty ? '' : ' · ${SavedPosts.instance.items.length}'}',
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
                                  ? 'Your creations will appear here'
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
            },
          ),
        ),
      ],
    );
  }
}

String _savedTag(FeedItem item) => 'saved-${item.id}';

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

/// A post saved from Home, drawn like its feed card (image, title and
/// author); opens the post's details.
class _SavedTile extends StatelessWidget {
  const _SavedTile({super.key, required this.item, required this.onTap});
  final FeedItem item;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    label: '${item.post.title}, by ${item.post.author}',
    child: GestureDetector(
      onTap: onTap,
      child: LayoutBuilder(
        builder: (context, box) => PostHero(
          item: item,
          tag: _savedTag(item),
          child: PostImage(item: item, height: box.maxHeight),
        ),
      ),
    ),
  );
}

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

  Future<void> _save() async {
    try {
      if (!await Gal.hasPermission()) await Gal.requestPermission();
      final localPath = widget.item.imagePath.startsWith('http')
          ? await ToolEngine.downloadToTemp(widget.item.imagePath)
          : widget.item.imagePath;
      if (widget.item.isVideo) {
        await Gal.putVideo(localPath);
      } else {
        await Gal.putImage(localPath);
      }
      if (!mounted) return;
      setState(() => _saved = true);
      TopNotification.success(context, 'Saved to your gallery');
    } on GalException catch (e) {
      if (mounted) {
        TopNotification.error(
          context,
          'Couldn’t save to the gallery: ${e.type.message}',
        );
      }
    }
  }

  Future<void> _delete() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        backgroundColor: const Color(0xFF1C1C1C),
        title: Text('Delete this image?', style: AppText.inter(size: 18)),
        content: Text(
          'It will be removed from your Library. Copies saved to the gallery stay.',
          style: AppText.inter(size: 14, color: AppColors.textMuted),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(c, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(c, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    await LibraryStore.instance.delete(widget.item);
    if (mounted) Navigator.of(context).pop();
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
                  IconButton(
                    tooltip: 'Back',
                    onPressed: () => Navigator.of(context).maybePop(),
                    icon: const Icon(
                      Icons.arrow_back_ios_new_rounded,
                      size: 20,
                    ),
                  ),
                  const Spacer(),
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
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: GestureDetector(
                        onTap: _saved ? null : _save,
                        child: SizedBox(
                          height: 52,
                          child: BrandPill(
                            child: Center(
                              child: Text(
                                _saved ? 'In gallery' : 'Save to gallery',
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
