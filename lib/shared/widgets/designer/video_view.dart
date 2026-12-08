import 'dart:io';

import 'package:flutter/material.dart';
import 'package:video_player/video_player.dart';

import '../../../core/design/craft_theme.dart';

/// Plays a generated clip on loop; tap to pause or resume.
class VideoView extends StatefulWidget {
  const VideoView({super.key, required this.path, this.poster});

  final String path;

  /// Shown until the first frame is ready.
  final String? poster;

  @override
  State<VideoView> createState() => _VideoViewState();
}

class _VideoViewState extends State<VideoView> {
  late VideoPlayerController _c;
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    _open();
  }

  @override
  void didUpdateWidget(covariant VideoView old) {
    super.didUpdateWidget(old);
    if (old.path != widget.path) {
      _c.dispose();
      _failed = false;
      _open();
    }
  }

  void _open() {
    _c = VideoPlayerController.file(File(widget.path))
      ..setLooping(true)
      ..addListener(_changed);
    _c
        .initialize()
        .then((_) {
          if (mounted) _c.play();
        })
        .catchError((Object _) {
          if (mounted) setState(() => _failed = true);
        });
  }

  void _changed() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _c.removeListener(_changed);
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final v = _c.value;
    if (_failed) {
      return const ColoredBox(
        color: AppColors.surface,
        child: Center(
          child: Icon(
            Icons.videocam_off_outlined,
            color: Colors.white38,
            size: 40,
          ),
        ),
      );
    }
    return Semantics(
      label: v.isPlaying
          ? 'Video playing, tap to pause'
          : 'Video paused, tap to play',
      button: true,
      child: GestureDetector(
        onTap: () => v.isPlaying ? _c.pause() : _c.play(),
        child: Stack(
          fit: StackFit.expand,
          children: [
            if (!v.isInitialized && widget.poster != null)
              Image.file(
                File(widget.poster!),
                fit: BoxFit.cover,
                gaplessPlayback: true,
              )
            else if (v.isInitialized)
              FittedBox(
                fit: BoxFit.cover,
                clipBehavior: Clip.hardEdge,
                child: SizedBox(
                  width: v.size.width,
                  height: v.size.height,
                  child: VideoPlayer(_c),
                ),
              ),
            if (v.isInitialized && !v.isPlaying)
              const Center(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: Colors.black45,
                    shape: BoxShape.circle,
                  ),
                  child: Padding(
                    padding: EdgeInsets.all(12),
                    child: Icon(
                      Icons.play_arrow_rounded,
                      color: Colors.white,
                      size: 36,
                    ),
                  ),
                ),
              ),
            if (v.isInitialized)
              Positioned(
                left: 0,
                right: 0,
                bottom: 0,
                child: VideoProgressIndicator(
                  _c,
                  allowScrubbing: true,
                  padding: const EdgeInsets.only(top: 12),
                  colors: const VideoProgressColors(
                    playedColor: AppColors.brandPink,
                    bufferedColor: Colors.white24,
                    backgroundColor: Colors.white12,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
