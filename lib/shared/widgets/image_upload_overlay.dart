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

  static bool get active => isUploading.value;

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
