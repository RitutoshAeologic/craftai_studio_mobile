import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import '../../../../features/tools/views/tool_screen.dart' show CheckerboardPainter;
import '../../../../shared/widgets/designer/before_after.dart';
import '../../../../shared/widgets/designer/generation_orb.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:gal/gal.dart';
import 'package:get/get.dart';

import '../../../../core/constants/app_strings.dart';
import '../../../../core/utils/permission_helper.dart';
import '../../../../core/design/designer_ai_facade.dart';
import '../../../../core/design/craft_theme.dart';
import '../../../../shared/widgets/designer/common.dart';
import '../../../../shared/widgets/designer/share_sheet.dart';
import '../../../../shared/widgets/designer/top_notification.dart';
import '../../../../shared/widgets/designer/video_view.dart';

/// Live view of a generation job, then its result.
///
/// Leaving this screen does not stop the job: it keeps running in the
/// background and lands in the Library. Only the Cancel button stops it.
class ResultScreen extends StatelessWidget {
  const ResultScreen({super.key, required this.job});

  static int _openCount = 0;
  static bool get isVisible => _openCount > 0;

  final GenJob job;

  @override
  Widget build(BuildContext context) {
    final service = GenerationService.instance;
    return ListenableBuilder(
      listenable: service,
      builder: (context, _) {
        // Follow a regenerated job started from here.
        final j =
            service.current != null &&
                service.current!.id > job.id &&
                service.current!.request.prompt == job.request.prompt
            ? service.current!
            : job;
        return _JobView(job: j);
      },
    );
  }
}

class _JobView extends StatefulWidget {
  const _JobView({required this.job});
  final GenJob job;

  @override
  State<_JobView> createState() => _JobViewState();
}

class _JobViewState extends State<_JobView>
    with SingleTickerProviderStateMixin {
  /// Seconds since this job's scene started: drives the orb, its chips and
  /// the Cancel button together.
  final _clock = ValueNotifier<double>(0);
  late final Ticker _ticker = createTicker(
    (elapsed) => _clock.value = elapsed.inMicroseconds / 1e6,
  );

  /// Job whose completion animation has finished.
  int? _settledId;

  /// Job whose result image is decoded and ready to reveal.
  int? _readyId;
  int? _preparingId;

  /// The job was already finished when shown (no reveal to play).
  bool _openedDone = false;

  bool _saving = false;
  bool _saved = false;

  @override
  void initState() {
    super.initState();
    ResultScreen._openCount++;
    _openedDone = widget.job.status == JobStatus.succeeded;
    _syncTicker();
  }

  @override
  void didUpdateWidget(covariant _JobView old) {
    super.didUpdateWidget(old);
    if (old.job.id != widget.job.id) {
      _saved = false;
      _openedDone = widget.job.status == JobStatus.succeeded;
      // A new job: restart the scene's clock.
      _ticker.stop();
      _clock.value = 0;
    }
    _syncTicker();
  }

  void _syncTicker() {
    final job = widget.job;
    final reduce = WidgetsBinding
        .instance
        .platformDispatcher
        .accessibilityFeatures
        .disableAnimations;
    final run =
        !reduce &&
        (job.active ||
            (job.status == JobStatus.succeeded && _settledId != job.id));
    if (run && !_ticker.isActive) {
      _ticker.start();
    } else if (!run && _ticker.isActive) {
      _ticker.stop();
    }
  }

  /// Decodes the result before revealing it, so the reveal never opens
  /// onto an empty frame.
  Future<void> _prepare(GenJob job) async {
    _preparingId = job.id;
    final item = job.item!;
    try {
      if (!item.isVideo) {
        final file = FileImage(File(item.imagePath));
        final ImageProvider provider = hasBeforeAfter(item)
            ? file
            : ResizeImage(file, width: math.min(item.width, 2048));
        await precacheImage(
          provider,
          context,
        ).timeout(const Duration(seconds: 2));
      }
    } catch (_) {
      // Reveal anyway; the image shows as soon as it decodes.
    }
    if (mounted && widget.job.id == job.id) setState(() => _readyId = job.id);
  }

  @override
  void dispose() {
    ResultScreen._openCount = math.max(0, ResultScreen._openCount - 1);
    _ticker.dispose();
    _clock.dispose();
    super.dispose();
  }

  Future<void> _saveToGallery(LibraryItem item) async {
    if (_saving) return;
    setState(() => _saving = true);
    try {
      if (!await AppPermissionHelper.ensureGallerySavePermission(
        context: context,
      )) {
        return;
      }
      var localPath = item.imagePath;
      if (localPath.startsWith('http://') || localPath.startsWith('https://')) {
        localPath = await ToolEngine.downloadToTemp(
          localPath,
          ext: item.isVideo ? 'mp4' : 'png',
        );
      } else if (item.isVideo && localPath.startsWith('assets/')) {
        localPath = await ToolEngine.resolveLocalVideo(localPath);
      }
      if (item.isVideo) {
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
        TopNotification.error(context, AppStrings.saveToGalleryError.tr);
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final job = widget.job;
    final service = GenerationService.instance;
    final pad = MediaQuery.paddingOf(context);
    final item = job.item;
    final done = job.status == JobStatus.succeeded && item != null;
    final failed =
        job.status == JobStatus.failed || job.status == JobStatus.cancelled;
    final ratio = done && item.width > 0 && item.height > 0
        ? item.width / item.height
        : job.request.width / job.request.height;
    final secs = job.elapsed.inSeconds;
    if (done && !_openedDone && _readyId != job.id && _preparingId != job.id) {
      _prepare(job);
    }
    final reveal = done && (_openedDone || _readyId == job.id);
    // The result's actions and caption arrive once the reveal has settled.
    final settled = done && (_openedDone || _settledId == job.id);

    return Scaffold(
      backgroundColor: AppColors.background,
      body: Stack(
        children: [
          // The orb brings its own glow; the header glow returns after.
          Positioned.fill(
            child: AnimatedOpacity(
              opacity: job.active ? 0 : 1,
              duration: const Duration(milliseconds: 900),
              curve: Curves.easeInOut,
              child: Stack(
                clipBehavior: Clip.none,
                children: [GlowBackground(dy: pad.top - 41)],
              ),
            ),
          ),
          Padding(
            padding: EdgeInsets.fromLTRB(16, pad.top + 8, 16, pad.bottom + 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    AppBackButton(
                      tooltip: job.active ? 'Back (keeps generating)' : 'Back',
                    ),
                    Expanded(
                      child: Padding(
                        padding: const EdgeInsets.only(top: 11, left: 8, right: 8),
                        child: Text(
                          '${job.modelName} · ${job.settings.resolution}',
                          textAlign: TextAlign.center,
                          style: AppText.inter(
                            size: 15,
                            color: AppColors.textMuted,
                            height: 1.4,
                          ),
                        ),
                      ),
                    ),
                    if (done)
                      SizedBox(
                        width: 44,
                        height: 44,
                        child: IconButton(
                          tooltip: AppStrings.shareLabel.tr,
                          onPressed: () => showShareSheet(context, item),
                          icon: const Icon(Icons.share_rounded, size: 20),
                        ),
                      )
                    else
                      const SizedBox(width: 44, height: 44),
                  ],
                ),
                const SizedBox(height: 16),
                Expanded(
                  child: failed
                      ? Center(
                          child: AspectRatio(
                            aspectRatio: ratio,
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(28),
                              child: _placeholder(),
                            ),
                          ),
                        )
                      : GenerationOrb(
                          key: ValueKey(job.id),
                          clock: _clock,
                          done: reveal,
                          ratio: ratio,
                          prompt: job.request.prompt,
                          onSettled: () {
                            if (!mounted) return;
                            setState(() => _settledId = job.id);
                            _syncTicker();
                          },
                          child: done ? _finalView(item) : null,
                        ),
                ),
                const SizedBox(height: 18),
                AnimatedOpacity(
                  // The capsule shows the prompt while generating.
                  opacity: settled || failed ? 1 : 0,
                  duration: const Duration(milliseconds: 500),
                  curve: Curves.easeOut,
                  child: GestureDetector(
                    onLongPress: () {
                      Clipboard.setData(
                        ClipboardData(text: job.request.prompt),
                      );
                      TopNotification.success(context, 'Prompt copied');
                    },
                    child: Text(
                      job.request.prompt,
                      maxLines: 3,
                      overflow: TextOverflow.ellipsis,
                      style: AppText.inter(
                        size: 13.5,
                        color: AppColors.textMuted,
                        height: 1.4,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                Semantics(
                  liveRegion: true,
                  child: Row(
                    children: [
                      if (failed)
                        const Padding(
                          padding: EdgeInsets.only(right: 8),
                          child: Icon(
                            Icons.error_outline_rounded,
                            color: Color(0xFFFF8A80),
                            size: 18,
                          ),
                        ),
                      if (done)
                        const Padding(
                          padding: EdgeInsets.only(right: 8),
                          child: Icon(
                            Icons.check_circle_rounded,
                            color: AppColors.brandPink,
                            size: 18,
                          ),
                        ),
                      Expanded(
                        child: AnimatedSwitcher(
                          duration: const Duration(milliseconds: 450),
                          switchInCurve: Curves.easeOutCubic,
                          switchOutCurve: Curves.easeInCubic,
                          layoutBuilder: (current, previous) => Stack(
                            alignment: Alignment.centerLeft,
                            children: [...previous, ?current],
                          ),
                          transitionBuilder: (child, anim) => FadeTransition(
                            opacity: anim,
                            child: SlideTransition(
                              position: Tween(
                                begin: const Offset(0, 0.35),
                                end: Offset.zero,
                              ).animate(anim),
                              child: child,
                            ),
                          ),
                          child: Text(
                            key: ValueKey(done ? 'done' : job.statusText),
                            done
                                ? item.isVideo
                                      ? '${(item.videoMs / 1000).toStringAsFixed(0)} s video · ${item.width}×${item.height}${job.savedToLibrary ? ' · saved to Library' : ''}'
                                      : '${item.width}×${item.height} · ${(item.durationMs / 1000).toStringAsFixed(0)} s${job.savedToLibrary ? ' · saved to Library' : ''}'
                                : job.statusText,
                            style: AppText.inter(
                              size: 14,
                              color: job.status == JobStatus.failed
                                  ? const Color(0xFFFF8A80)
                                  : Colors.white,
                              height: 1.35,
                            ),
                          ),
                        ),
                      ),
                      if (job.active)
                        Text(
                          '$secs s',
                          style: AppText.inter(
                            size: 14,
                            color: AppColors.textLabel,
                          ),
                        ),
                    ],
                  ),
                ),
                if (job.active) ...[
                  const SizedBox(height: 8),
                  Text(
                    job.savedToLibrary
                        ? 'You can leave this screen — it keeps generating and saves to your Library.'
                        : 'Creating locally on your device — tap Download when ready.',
                    style: AppText.inter(size: 12, color: AppColors.textLabel),
                  ),
                ],
                const SizedBox(height: 20),
                // Same horizontal inset (16 + 4 = 20) and height (56) across all footer CTAs.
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                  child: AnimatedSwitcher(
                    duration: const Duration(milliseconds: 550),
                    switchInCurve: Curves.easeOutCubic,
                    switchOutCurve: Curves.easeInCubic,
                    transitionBuilder: (child, anim) => FadeTransition(
                      opacity: anim,
                      child: SlideTransition(
                        position: Tween(
                          begin: const Offset(0, 0.3),
                          end: Offset.zero,
                        ).animate(anim),
                        child: ScaleTransition(
                          scale: Tween(begin: 0.96, end: 1.0).animate(anim),
                          child: child,
                        ),
                      ),
                    ),
                    child: KeyedSubtree(
                      key: ValueKey(
                        job.active
                            ? 'run'
                            : settled
                            ? 'done'
                            : (done ? 'reveal' : 'failed'),
                      ),
                      child: Row(
                        children: [
                          if (done && !settled)
                            const SizedBox(height: _Button.height)
                          else if (job.active)
                            Expanded(
                              child: _Button(
                                label: job.cancelRequested
                                    ? 'Stopping…'.tr
                                    : 'Cancel'.tr,
                                icon: Icons.close_rounded,
                                onTap: job.cancelRequested
                                    ? null
                                    : () => service.cancel(job),
                              ),
                            )
                          else ...[
                            if (failed || job.canRegenerate)
                              Expanded(
                                child: _Button(
                                  label: failed ? 'Try again'.tr : 'Regenerate'.tr,
                                  icon: Icons.refresh_rounded,
                                  // Alone on a failed job, retrying is the main action.
                                  primary: !done,
                                  onTap: service.busy
                                      ? null
                                      : () => service.regenerate(job),
                                ),
                              ),
                            if (done) ...[
                              if (job.canRegenerate) const SizedBox(width: 7),
                              Expanded(
                                child: _Button(
                                  label: _saved
                                      ? 'In gallery'.tr
                                      : (_saving
                                            ? 'Saving…'.tr
                                            : 'Save to gallery'.tr),
                                  icon: _saved
                                      ? Icons.check_rounded
                                      : Icons.download_rounded,
                                  primary: true,
                                  onTap: _saved
                                      ? null
                                      : () => _saveToGallery(item),
                                ),
                              ),
                            ],
                          ],
                        ],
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

  /// The finished result: video, before/after comparison, or zoomable image.
  Widget _finalView(LibraryItem item) {
    return item.isVideo
        ? VideoView(path: item.imagePath, poster: item.thumbPath)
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
              child: Image.file(
                File(item.imagePath),
                fit: BoxFit.cover,
                gaplessPlayback: true,
                // Decode near screen size; zoom still has
                // detail (the file keeps full resolution).
                cacheWidth: math.min(item.width, 2048),
              ),
            ),
          );
  }

  Widget _placeholder() => ColoredBox(
    color: AppColors.surface,
    child: Center(
      child: Icon(
        Icons.image_not_supported_outlined,
        color: Colors.white.withValues(alpha: 0.3),
        size: 42,
      ),
    ),
  );
}

/// Result-screen action, styled like the app's other controls: the primary
/// one is the Generate pill, the secondary one the frosted glass of the
/// Create screen's settings fields — both 66 tall, fully rounded, with the
/// Generate label style.
class _Button extends StatelessWidget {
  const _Button({
    required this.label,
    required this.icon,
    required this.onTap,
    this.primary = false,
  });

  final String label;
  final IconData icon;
  final VoidCallback? onTap;
  final bool primary;

  static const height = 56.0;

  /// The settings fields' glass fill (Figma: white 30% → 10%).
  static const _glassFill = LinearGradient(
    begin: Alignment(-0.76, -3.18),
    end: Alignment(-0.58, 3.33),
    colors: [Color(0x4DFFFFFF), Color(0x1AFFFFFF)],
  );

  @override
  Widget build(BuildContext context) {
    final fg = primary ? Colors.black : Colors.white;
    final content = Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(icon, color: fg, size: 20),
          const SizedBox(width: 7),
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppText.inter(
                size: 16,
                weight: FontWeight.w600,
                color: fg,
                letterSpacing: AppText.track(16),
                height: 19.8 / 16,
              ),
            ),
          ),
        ],
      ),
    );
    return Semantics(
      button: true,
      enabled: onTap != null,
      label: label,
      excludeSemantics: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: AnimatedOpacity(
          duration: const Duration(milliseconds: 150),
          opacity: onTap == null ? 0.5 : 1,
          child: SizedBox(
            height: height,
            child: primary
                ? BrandPill(child: content)
                : GlassBox(
                    height: height,
                    radius: height / 2,
                    blur: 25,
                    gradient: _glassFill,
                    child: content,
                  ),
          ),
        ),
      ),
    );
  }
}
