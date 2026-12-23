import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';
import '../../../../core/constants/app_colors.dart';
import '../../../../core/constants/app_dimens.dart';
import '../../../../core/constants/app_text_styles.dart';
import '../../../../core/network/api_config.dart';
import '../../domain/failures/studio_failure.dart';

/// [StudioErrorSheet] displays a user-friendly failure modal when generation
/// or prompt compilation fails.
///
/// Follows rules.md §6 error UX requirements:
/// 1. What happened (plain-language explanation)
/// 2. What to do next (retry / connection guidance)
/// 3. A way out (dismissible, non-blocking)
/// 4. Clear credit refund confirmation to reassure the user
class StudioErrorSheet extends StatelessWidget {
  const StudioErrorSheet({
    super.key,
    required this.failure,
    required this.refundedCredits,
    required this.onRetry,
    this.onSwitchToAuto,
  });

  final StudioFailure failure;
  final double refundedCredits;
  final VoidCallback onRetry;
  final VoidCallback? onSwitchToAuto;

  /// Convenience launcher to present the error modal.
  static void show({
    required StudioFailure failure,
    required double refundedCredits,
    required VoidCallback onRetry,
    VoidCallback? onSwitchToAuto,
  }) {
    if (Platform.environment.containsKey('FLUTTER_TEST') && Get.context == null) {
      return;
    }
    Get.bottomSheet(
      StudioErrorSheet(
        failure: failure,
        refundedCredits: refundedCredits,
        onRetry: onRetry,
        onSwitchToAuto: onSwitchToAuto,
      ),
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
    );
  }

  @override
  Widget build(BuildContext context) {
    final isConnectionError = failure is StudioNetworkFailure || failure is StudioTimeoutFailure;
    final showAdbTip = isConnectionError && ApiConfig.isLocalHost && ApiConfig.isAndroidDevice;

    return Container(
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.vertical(top: Radius.circular(AppDimens.radiusRound)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.08),
            blurRadius: 16,
            offset: const Offset(0, -4),
          ),
        ],
      ),
      padding: EdgeInsets.fromLTRB(
        AppDimens.spacingXl,
        AppDimens.spacingMd,
        AppDimens.spacingXl,
        AppDimens.spacingXxl,
      ),
      child: SafeArea(
        top: false,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
            // Handle bar
            Center(
              child: Container(
                width: 36.w,
                height: 4.h,
                decoration: BoxDecoration(
                  color: AppColors.border,
                  borderRadius: BorderRadius.circular(2.r),
                ),
              ),
            ),
            SizedBox(height: AppDimens.vSpacingLg),

            // Icon + Title Header
            Row(
              children: [
                Container(
                  width: 42.w,
                  height: 42.h,
                  decoration: BoxDecoration(
                    color: AppColors.accentWarning.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(AppDimens.radiusLg),
                  ),
                  child: Icon(
                    isConnectionError ? Icons.wifi_off_rounded : Icons.error_outline_rounded,
                    color: AppColors.accentWarning,
                    size: 22.sp,
                  ),
                ),
                SizedBox(width: AppDimens.spacingMd),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        isConnectionError ? 'Service Temporarily Unavailable' : 'Unable to Generate Image',
                        style: AppTextStyles.h3,
                      ),
                      SizedBox(height: AppDimens.vSpacingXxs),
                      Text(
                        'Your draft and selections were preserved',
                        style: AppTextStyles.caption.copyWith(color: AppColors.textMuted),
                      ),
                    ],
                  ),
                ),
              ],
            ),

            SizedBox(height: AppDimens.vSpacingLg),

            // Error Description Box
            Container(
              padding: EdgeInsets.all(AppDimens.spacingMd),
              decoration: BoxDecoration(
                color: AppColors.surfaceLight,
                borderRadius: BorderRadius.circular(AppDimens.radiusMd),
                border: Border.all(color: AppColors.border),
              ),
              child: Text(
                failure.message,
                style: AppTextStyles.bodyMedium.copyWith(color: AppColors.textPrimary),
              ),
            ),

            SizedBox(height: AppDimens.vSpacingMd),

            // Credit Refund Confirmation Badge (Rules.md §2 & §6)
            if (refundedCredits > 0)
              Container(
                padding: EdgeInsets.symmetric(
                  horizontal: AppDimens.spacingMd,
                  vertical: AppDimens.spacingSm,
                ),
                decoration: BoxDecoration(
                  color: AppColors.accentSuccess.withValues(alpha: 0.08),
                  borderRadius: BorderRadius.circular(AppDimens.radiusMd),
                  border: Border.all(color: AppColors.accentSuccess.withValues(alpha: 0.2)),
                ),
                child: Row(
                  children: [
                    Icon(
                      Icons.check_circle_outline_rounded,
                      color: AppColors.accentSuccess,
                      size: 18.sp,
                    ),
                    SizedBox(width: AppDimens.spacingSm),
                    Expanded(
                      child: Text(
                        '✨ ${refundedCredits.toInt()} Credits have been refunded to your wallet balance.',
                        style: AppTextStyles.caption.copyWith(
                          color: AppColors.accentSuccess,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ),
              ),

            // Optional Android ADB Reverse guidance
            if (showAdbTip) ...[
              SizedBox(height: AppDimens.vSpacingMd),
              Container(
                padding: EdgeInsets.all(AppDimens.spacingMd),
                decoration: BoxDecoration(
                  color: AppColors.primary.withValues(alpha: 0.04),
                  borderRadius: BorderRadius.circular(AppDimens.radiusMd),
                  border: Border.all(color: AppColors.border),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(Icons.terminal_rounded, size: 16.sp, color: AppColors.textSecondary),
                        SizedBox(width: 6.w),
                        Text(
                          'Local Device Tip',
                          style: AppTextStyles.caption.copyWith(fontWeight: FontWeight.bold),
                        ),
                      ],
                    ),
                    SizedBox(height: 4.h),
                    Text(
                      'If connecting your Android phone to a Mac server, run in terminal:\n'
                      'adb reverse tcp:8000 tcp:8000',
                      style: AppTextStyles.caption.copyWith(
                        fontFamily: 'monospace',
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
            ],

            SizedBox(height: AppDimens.vSpacingXl),

            // Action Buttons (Stacked pill convention matching app dialogs: Primary top, Dismiss bottom)
            Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () {
                    Get.back();
                    if (onSwitchToAuto != null) {
                      onSwitchToAuto!();
                    } else {
                      onRetry();
                    }
                  },
                  child: Container(
                    width: double.infinity,
                    height: 50,
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(
                        colors: [Color(0xFF946DF0), Color(0xFFE87DB3), Color(0xFFF3B178)],
                      ),
                      borderRadius: BorderRadius.circular(100),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          onSwitchToAuto != null ? Icons.auto_awesome_rounded : Icons.refresh_rounded,
                          color: Colors.black,
                          size: 18.sp,
                        ),
                        SizedBox(width: 8.w),
                        Text(
                          onSwitchToAuto != null ? 'Use Auto' : 'Retry',
                          style: AppTextStyles.titleSmall.copyWith(
                            color: Colors.black,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () => Get.back(),
                  child: Container(
                    width: double.infinity,
                    height: 50,
                    decoration: BoxDecoration(
                      color: const Color(0xFF2C2C2E),
                      borderRadius: BorderRadius.circular(100),
                    ),
                    alignment: Alignment.center,
                    child: Text(
                      'Dismiss',
                      style: AppTextStyles.titleSmall.copyWith(
                        color: Colors.white,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    ),
  );
  }
}
