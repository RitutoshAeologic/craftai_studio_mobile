import 'dart:async';
import 'package:flutter/material.dart';

import '../../core/design/craft_theme.dart';

/// Tracks active gallery/image upload operations across all menus so a loading
/// indicator is shown until completion/failure and duplicate actions are blocked.
class ImageUploadTracker {
  ImageUploadTracker._();

  static final ValueNotifier<bool> isUploading = ValueNotifier<bool>(false);
  static final ValueNotifier<String> message = ValueNotifier<String>(
    'Uploading photo...',
  );
  static bool _isPicking = false;

  static bool get active => isUploading.value || _isPicking;

  /// Guards local gallery/camera selection against duplicate taps and shows a
  /// delayed [label] loader (after 350ms) so it never flashes before the OS
  /// picker opens, yet stays visible while the OS exports/resizes the selected
  /// photo after the picker closes.
  static Future<T?> pick<T>(
    Future<T?> Function() action, {
    String label = 'Preparing photo...',
  }) async {
    if (_isPicking || isUploading.value) return null;
    _isPicking = true;
    Timer? delayTimer;
    var showedOverlay = false;
    delayTimer = Timer(const Duration(milliseconds: 350), () {
      if (_isPicking && !isUploading.value) {
        message.value = label;
        isUploading.value = true;
        showedOverlay = true;
      }
    });
    try {
      return await action();
    } finally {
      delayTimer.cancel();
      if (showedOverlay) {
        isUploading.value = false;
      }
      _isPicking = false;
    }
  }

  /// Runs [action] while displaying the upload loader and blocking duplicate
  /// upload invocations. Returns `null` immediately if an upload is already
  /// in progress.
  static Future<T?> run<T>(
    Future<T?> Function() action, {
    String label = 'Uploading photo...',
  }) async {
    if (isUploading.value) return null;
    message.value = label;
    isUploading.value = true;
    try {
      return await action();
    } finally {
      isUploading.value = false;
    }
  }
}

/// Global overlay that displays a loading indicator and blocks duplicate
/// interactions while an image upload is in progress.
class ImageUploadOverlay extends StatelessWidget {
  const ImageUploadOverlay({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        child,
        ValueListenableBuilder<bool>(
          valueListenable: ImageUploadTracker.isUploading,
          builder: (context, uploading, _) {
            if (!uploading) return const SizedBox.shrink();
            return Positioned.fill(
              child: Stack(
                children: [
                  const ModalBarrier(
                    dismissible: false,
                    color: Color(0x88000000),
                  ),
                  Center(
                    child: Material(
                      color: Colors.transparent,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 24,
                          vertical: 20,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.dialogSurface,
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(
                            color: Colors.white.withValues(alpha: 0.12),
                          ),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withValues(alpha: 0.45),
                              blurRadius: 24,
                              offset: const Offset(0, 10),
                            ),
                          ],
                        ),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const SizedBox(
                              width: 28,
                              height: 28,
                              child: CircularProgressIndicator(
                                strokeWidth: 2.6,
                                color: AppColors.brandPink,
                              ),
                            ),
                            const SizedBox(height: 14),
                            ValueListenableBuilder<String>(
                              valueListenable: ImageUploadTracker.message,
                              builder: (_, text, __) => Text(
                                text,
                                style: AppText.inter(
                                  size: 14,
                                  weight: FontWeight.w500,
                                  color: Colors.white,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            );
          },
        ),
      ],
    );
  }
}
