import 'package:get/get.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../core/constants/app_strings.dart';
import '../../../core/design/craft_theme.dart';
import '../../../core/design/designer_ai_facade.dart';
import '../../../core/utils/share_service.dart';
import 'top_notification.dart';

/// Opens the social share sheet for a [LibraryItem].
Future<void> showShareSheet(BuildContext context, LibraryItem item) =>
    showShareSheetFor(context, path: item.imagePath, video: item.isVideo);

/// Opens the social share sheet for any local file path or image/video URL.
Future<void> showShareSheetFor(
  BuildContext context, {
  required String path,
  required bool video,
}) {
  return showModalBottomSheet<void>(
    context: context,
    backgroundColor: Colors.transparent,
    barrierColor: Colors.black54,
    builder: (_) => _ShareSheet(path: path, video: video),
  );
}

class _ShareSheet extends StatefulWidget {
  const _ShareSheet({required this.path, required this.video});

  final String path;
  final bool video;

  @override
  State<_ShareSheet> createState() => _ShareSheetState();
}

class _ShareSheetState extends State<_ShareSheet> {
  bool _busy = false;

  Future<void> _go(ShareTarget target, String app) async {
    if (_busy) return;
    _busy = true;
    HapticFeedback.lightImpact();
    final nav = Navigator.of(context);
    try {
      final outcome = await ShareService.share(
        widget.path,
        video: widget.video,
        target: target,
      );
      if (mounted) nav.maybePop();
      switch (outcome) {
        case ShareOutcome.notInstalled:
          TopNotification.error(
            null,
            '$app${AppStrings.shareNotInstalledSuffix.tr}',
          );
        case ShareOutcome.noPermission:
          TopNotification.error(
            null,
            '${AppStrings.sharePhotoPermissionSuffix.tr}$app.',
          );
        case ShareOutcome.opened:
          break;
      }
    } on MissingPluginException {
      if (mounted) nav.maybePop();
      TopNotification.info(null, AppStrings.shareUnavailableOnDevice.tr);
    } on PlatformException catch (e) {
      if (mounted) nav.maybePop();
      TopNotification.error(
        null,
        '${AppStrings.shareFailedPrefix.tr}${e.message ?? e.code}',
      );
    } catch (e) {
      if (mounted) nav.maybePop();
      TopNotification.error(null, '${AppStrings.shareFailedPrefix.tr}$e');
    } finally {
      _busy = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final pad = MediaQuery.paddingOf(context);
    return DecoratedBox(
      decoration: const BoxDecoration(
        color: AppColors.sheetSurface,
        borderRadius: BorderRadius.vertical(top: Radius.circular(32)),
      ),
      child: Padding(
        padding: EdgeInsets.fromLTRB(20, 12, 20, 24 + pad.bottom),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: Colors.white24,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            const SizedBox(height: 18),
            Text(
              widget.video
                  ? AppStrings.shareYourVideo
                  : AppStrings.shareYourImage.tr,
              style: AppText.inter(size: 17, weight: FontWeight.w600),
            ),
            const SizedBox(height: 24),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: [
                _ShareTargetButton(
                  label: AppStrings.shareWhatsApp.tr,
                  icon: const _WhatsAppGlyph(),
                  background: AppColors.shareWhatsApp,
                  onTap: () => _go(ShareTarget.whatsapp, AppStrings.shareWhatsApp.tr),
                ),
                _ShareTargetButton(
                  label: AppStrings.shareInstagram.tr,
                  icon: const _InstagramGlyph(),
                  gradient: const LinearGradient(
                    begin: Alignment.bottomLeft,
                    end: Alignment.topRight,
                    colors: [
                      Color(0xFFFEDA75),
                      Color(0xFFFA7E1E),
                      Color(0xFFD62976),
                      Color(0xFF962FBF),
                      Color(0xFF4F5BD5),
                    ],
                  ),
                  onTap: () =>
                      _go(ShareTarget.instagram, AppStrings.shareInstagram.tr),
                ),
                _ShareTargetButton(
                  label: AppStrings.shareFacebook.tr,
                  icon: const Icon(
                    Icons.facebook,
                    color: Colors.white,
                    size: 34,
                  ),
                  background: AppColors.shareFacebook,
                  onTap: () =>
                      _go(ShareTarget.facebook, AppStrings.shareFacebook.tr),
                ),
                _ShareTargetButton(
                  label: AppStrings.shareMore.tr,
                  icon: const Icon(
                    Icons.more_horiz_rounded,
                    color: Colors.white,
                    size: 30,
                  ),
                  background: AppColors.shareMoreBg,
                  onTap: () => _go(ShareTarget.more, AppStrings.shareMore.tr),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _ShareTargetButton extends StatelessWidget {
  const _ShareTargetButton({
    required this.label,
    required this.icon,
    required this.onTap,
    this.background,
    this.gradient,
  });

  final String label;
  final Widget icon;
  final VoidCallback onTap;
  final Color? background;
  final Gradient? gradient;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: '${AppStrings.shareLabel.tr} $label',
      excludeSemantics: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: SizedBox(
          width: 76,
          child: Column(
            children: [
              Container(
                width: 60,
                height: 60,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: background,
                  gradient: gradient,
                ),
                alignment: Alignment.center,
                child: icon,
              ),
              const SizedBox(height: 8),
              Text(
                label,
                style: AppText.inter(size: 12, color: AppColors.textMuted),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _WhatsAppGlyph extends StatelessWidget {
  const _WhatsAppGlyph();

  @override
  Widget build(BuildContext context) => Stack(
    alignment: Alignment.center,
    children: [
      Container(
        width: 32,
        height: 32,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          border: Border.all(color: Colors.white, width: 2.6),
        ),
      ),
      const Icon(Icons.phone_rounded, color: Colors.white, size: 18),
    ],
  );
}

class _InstagramGlyph extends StatelessWidget {
  const _InstagramGlyph();

  @override
  Widget build(BuildContext context) => SizedBox(
    width: 30,
    height: 30,
    child: Stack(
      children: [
        Positioned.fill(
          child: DecoratedBox(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(9),
              border: Border.all(color: Colors.white, width: 2.6),
            ),
          ),
        ),
        Center(
          child: Container(
            width: 13,
            height: 13,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(color: Colors.white, width: 2.6),
            ),
          ),
        ),
        const Positioned(
          right: 5.5,
          top: 5.5,
          child: SizedBox(
            width: 3.4,
            height: 3.4,
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: Colors.white,
                shape: BoxShape.circle,
              ),
            ),
          ),
        ),
      ],
    ),
  );
}
