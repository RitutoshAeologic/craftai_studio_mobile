import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:gal/gal.dart';
import 'package:get/get.dart';
import '../../../core/utils/permission_helper.dart';
import 'package:video_player/video_player.dart';

import '../../../core/design/designer_ai_facade.dart';
import '../../../core/design/craft_theme.dart';
import '../../../shared/widgets/designer/common.dart';
import '../../../shared/widgets/designer/share_sheet.dart';
import '../../../shared/widgets/designer/top_notification.dart';

/// Basic Mode's Library: only what was made in Basic Mode
/// ([LibraryStore.instance]), in Basic Mode's own look (the home page's glow,
/// header and rounded panel).
class BasicLibraryScreen extends StatefulWidget {
  const BasicLibraryScreen({super.key, this.bottomInset = 0});

  /// Space kept clear at the bottom for the floating nav bar.
  final double bottomInset;

  @override
  State<BasicLibraryScreen> createState() => _BasicLibraryScreenState();
}

class _BasicLibraryScreenState extends State<BasicLibraryScreen> {
  final _store = LibraryStore.instance;

  @override
  void initState() {
    super.initState();
    _store.load();
  }

  @override
  Widget build(BuildContext context) {
    final pad = MediaQuery.paddingOf(context);
    final headerTop = pad.top + 8;
    final o = headerTop - 49;
    return ColoredBox(
      color: AppColors.background,
      child: Stack(
        children: [
          GlowBackground(dy: o),
          Positioned.fill(
            child: ListenableBuilder(
              listenable: _store,
              builder: (context, _) {
                final items = _store.items;
                return ListView(
                  padding: EdgeInsets.only(top: 135 + o),
                  children: [
                    Container(
                      // Reaches the bottom of the screen, like Home's panel.
                      constraints: BoxConstraints(
                        minHeight: MediaQuery.sizeOf(context).height - 135 - o,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.surfaceSubtle,
                        borderRadius: BorderRadius.circular(32),
                      ),
                      child: Padding(
                        padding: EdgeInsets.only(
                          top: 18,
                          bottom: 44 + pad.bottom + widget.bottomInset,
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 39,
                              ),
                              child: Row(
                                children: [
                                  Text(
                                    'Library'.tr,
                                    style: AppText.inter(size: 16),
                                  ),
                                  const Spacer(),
                                  if (items.isNotEmpty)
                                    Text(
                                      '${items.length}',
                                      style: AppText.inter(
                                        size: 14,
                                        color: AppColors.textMuted,
                                      ),
                                    ),
                                ],
                              ),
                            ),
                            const SizedBox(height: 16),
                            if (items.isEmpty)
                              _empty(_store.loaded)
                            else
                              Padding(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 26,
                                ),
                                child: GridView.builder(
                                  shrinkWrap: true,
                                  physics: const NeverScrollableScrollPhysics(),
                                  padding: EdgeInsets.zero,
                                  itemCount: items.length,
                                  gridDelegate:
                                      const SliverGridDelegateWithFixedCrossAxisCount(
                                        crossAxisCount: 2,
                                        mainAxisSpacing: 12,
                                        crossAxisSpacing: 12,
                                        childAspectRatio: 0.75,
                                      ),
                                  itemBuilder: (context, i) =>
                                      _BasicLibraryTile(item: items[i]),
                                ),
                              ),
                          ],
                        ),
                      ),
                    ),
                  ],
                );
              },
            ),
          ),
          Positioned(
            left: 0,
            right: 0,
            top: headerTop,
            child: const AppHeader(),
          ),
        ],
      ),
    );
  }

  Widget _empty(bool loaded) => Padding(
    padding: const EdgeInsets.fromLTRB(39, 40, 39, 200),
    child: Column(
      children: [
        const AppSvg('nav_library', width: 40, height: 40),
        const SizedBox(height: 16),
        Text(
          loaded ? 'Nothing here yet' : 'Loading…',
          style: AppText.inter(size: 16, weight: FontWeight.w600),
        ),
        const SizedBox(height: 6),
        if (loaded)
          Text(
            'Pictures and videos you create from Home’s templates appear here.',
            textAlign: TextAlign.center,
            style: AppText.inter(size: 14, color: AppColors.textMuted),
          ),
      ],
    ),
  );
}

class _BasicLibraryTile extends StatelessWidget {
  const _BasicLibraryTile({required this.item});

  final LibraryItem item;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: item.isVideo ? 'Video: ${item.prompt}' : 'Picture: ${item.prompt}',
      excludeSemantics: true,
      child: GestureDetector(
        onTap: () => Navigator.of(context).push(
          MaterialPageRoute<void>(
            builder: (_) => BasicLibraryViewer(item: item),
          ),
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(25),
          child: Stack(
            fit: StackFit.expand,
            children: [
              FeedPostImage(
                item.thumbPath,
                fit: BoxFit.cover,
              ),
              if (item.isVideo)
                Positioned(
                  left: 10,
                  bottom: 10,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: Colors.black54,
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 4,
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(
                            Icons.play_arrow_rounded,
                            size: 16,
                            color: Colors.white,
                          ),
                          const SizedBox(width: 2),
                          Text(
                            _length(item.videoMs),
                            style: AppText.inter(
                              size: 12,
                              weight: FontWeight.w600,
                            ),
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
    );
  }
}

String _length(int ms) {
  final s = (ms / 1000).round();
  return '${s ~/ 60}:${(s % 60).toString().padLeft(2, '0')}';
}

/// One Basic creation, full screen: the picture, or the video playing with
/// its sound; save it to the gallery or delete it.
class BasicLibraryViewer extends StatefulWidget {
  const BasicLibraryViewer({super.key, required this.item});

  final LibraryItem item;

  @override
  State<BasicLibraryViewer> createState() => _BasicLibraryViewerState();
}

class _BasicLibraryViewerState extends State<BasicLibraryViewer> {
  VideoPlayerController? _video;
  bool _ready = false;
  bool _saved = false;

  @override
  void initState() {
    super.initState();
    if (widget.item.isVideo) {
      final path = widget.item.imagePath;
      final v = _video = path.startsWith('http://') || path.startsWith('https://')
          ? VideoPlayerController.networkUrl(Uri.parse(path))
          : VideoPlayerController.file(File(path));
      v.initialize().then((_) async {
        await v.setLooping(true);
        await v.play();
        if (mounted) setState(() => _ready = true);
      }, onError: (Object _) {});
    }
  }

  @override
  void dispose() {
    _video?.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    try {
      if (!await AppPermissionHelper.ensureGallerySavePermission(
        context: context,
      )) {
        return;
      }
      var localPath = widget.item.imagePath;
      if (localPath.startsWith('http://') || localPath.startsWith('https://')) {
        localPath = await ToolEngine.downloadToTemp(localPath);
      }
      if (widget.item.isVideo) {
        await Gal.putVideo(localPath);
      } else {
        await Gal.putImage(localPath);
      }
      if (!mounted) return;
      HapticFeedback.lightImpact();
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
    final kind = widget.item.isVideo ? 'video' : 'picture';
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        backgroundColor: const Color(0xFF1C1C1E),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        title: Text(
          'Delete this $kind?',
          style: AppText.inter(size: 17, weight: FontWeight.w600),
        ),
        content: Text(
          'It will be removed from your Library. Copies saved to the gallery stay.',
          style: AppText.inter(size: 14, color: AppColors.textMuted),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(c, false),
            child: Text(
              'Cancel',
              style: AppText.inter(size: 15, color: AppColors.textMuted),
            ),
          ),
          TextButton(
            onPressed: () => Navigator.pop(c, true),
            child: Text(
              'Delete',
              style: AppText.inter(
                size: 15,
                weight: FontWeight.w600,
                color: const Color(0xFFFF3F3F),
              ),
            ),
          ),
        ],
      ),
    );
    if (ok != true) return;
    await _video?.pause();
    await LibraryStore.instance.delete(widget.item);
    if (mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final item = widget.item;
    final pad = MediaQuery.paddingOf(context);
    final v = _video;
    Widget media;
    if (item.isVideo) {
      media = v != null && _ready
          ? GestureDetector(
              onTap: () =>
                  setState(() => v.value.isPlaying ? v.pause() : v.play()),
              child: AspectRatio(
                aspectRatio: v.value.aspectRatio,
                child: VideoPlayer(v),
              ),
            )
          : FeedPostImage(item.thumbPath, fit: BoxFit.contain);
    } else {
      media = FeedPostImage(item.imagePath, fit: BoxFit.contain);
    }
    return Scaffold(
      backgroundColor: AppColors.background,
      body: Stack(
        children: [
          GlowBackground(dy: pad.top - 41),
          Positioned.fill(
            top: pad.top + 70,
            bottom: pad.bottom + 110,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Center(
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(25),
                  child: media,
                ),
              ),
            ),
          ),
          // Back.
          Positioned(
            left: 16,
            top: pad.top + 12,
            child: Semantics(
              button: true,
              label: 'Back',
              child: GestureDetector(
                onTap: () => Navigator.of(context).maybePop(),
                child: const GlassBox(
                  width: 45,
                  height: 45,
                  radius: 22.5,
                  child: Center(
                    child: Icon(
                      Icons.arrow_back_ios_new_rounded,
                      size: 18,
                      color: Colors.white,
                    ),
                  ),
                ),
              ),
            ),
          ),
          Positioned(
            left: 26,
            right: 26,
            bottom: pad.bottom + 24,
            child: Row(
              children: [
                Semantics(
                  button: true,
                  label: 'Delete',
                  child: GestureDetector(
                    onTap: _delete,
                    child: const GlassBox(
                      width: 66,
                      height: 66,
                      radius: 33,
                      child: Center(
                        child: Icon(
                          Icons.delete_outline_rounded,
                          color: Colors.white,
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Semantics(
                    button: true,
                    label: _saved ? 'Saved' : 'Save to gallery',
                    excludeSemantics: true,
                    child: GestureDetector(
                      onTap: _saved ? null : _save,
                      child: SizedBox(
                        height: 66,
                        child: BrandPill(
                          child: Center(
                            child: Text(
                              _saved ? 'Saved' : 'Save to gallery',
                              style: AppText.inter(
                                size: 16,
                                weight: FontWeight.w600,
                                color: Colors.black,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Semantics(
                  button: true,
                  label: 'Share',
                  excludeSemantics: true,
                  child: GestureDetector(
                    onTap: () => showShareSheet(context, widget.item),
                    child: const GlassBox(
                      width: 66,
                      height: 66,
                      radius: 33,
                      child: Center(
                        child: Icon(
                          Icons.ios_share_rounded,
                          color: Colors.white,
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
