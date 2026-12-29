import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';

import '../../../../core/design/craft_theme.dart';
import '../../../../core/routes/app_routes.dart';
import '../../../../shared/widgets/designer/common.dart';
import '../controllers/auth_controller.dart';

/// Centralized auth gate for Guest Mode.
///
/// Allows unauthenticated users to browse the app freely, and prompts them
/// with a themed Sign-In sheet whenever they try a protected feature
/// (generating, using AI tools, saving/liking, or accessing account actions).
class GuestAuthGate {
  GuestAuthGate._();

  static bool get isSignedIn =>
      Get.isRegistered<AuthController>() &&
      Get.find<AuthController>().isAuthenticated;

  /// Returns `true` if the user is signed in.
  /// Otherwise displays a Sign-In prompt sheet and returns `false`.
  static Future<bool> ensureSignedIn(
    BuildContext context, {
    String? title,
    String? message,
  }) async {
    if (isSignedIn) return true;
    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (ctx) => _GuestSignInSheet(
        title: title ?? 'Sign in to continue'.tr,
        message:
            message ??
            'Create an account or sign in to generate AI art, use tools, and save your creations.'
                .tr,
      ),
    );
    return false;
  }
}

class _GuestSignInSheet extends StatelessWidget {
  const _GuestSignInSheet({required this.title, required this.message});

  final String title;
  final String message;

  @override
  Widget build(BuildContext context) {
    final bottomPad = MediaQuery.paddingOf(context).bottom;
    return Container(
      decoration: BoxDecoration(
        color: AppColors.dialogSurface,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
        border: Border.all(color: Colors.white.withValues(alpha: 0.1)),
      ),
      padding: EdgeInsets.fromLTRB(20, 14, 20, bottomPad + 16),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Center(
            child: Container(
              width: 38,
              height: 4,
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.24),
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ),
          const SizedBox(height: 20),
          Center(
            child: Container(
              width: 52,
              height: 52,
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.08),
                shape: BoxShape.circle,
                border: Border.all(color: Colors.white.withValues(alpha: 0.12)),
              ),
              child: const Icon(
                Icons.lock_person_rounded,
                color: Colors.white,
                size: 24,
              ),
            ),
          ),
          const SizedBox(height: 16),
          Text(
            title,
            textAlign: TextAlign.center,
            style: AppText.inter(size: 19, weight: FontWeight.w700),
          ),
          const SizedBox(height: 8),
          Text(
            message,
            textAlign: TextAlign.center,
            style: AppText.inter(
              size: 14,
              color: AppColors.textMuted,
              height: 1.45,
            ),
          ),
          const SizedBox(height: 22),
          GestureDetector(
            onTap: () {
              Navigator.of(context).pop();
              Get.toNamed(AppRoutes.login);
            },
            child: SizedBox(
              height: 56,
              child: BrandPill(
                child: Center(
                  child: Text(
                    'Sign In'.tr,
                    style: AppText.inter(
                      size: 15.sp,
                      weight: FontWeight.w600,
                      color: Colors.black,
                      letterSpacing: AppText.track(15),
                    ),
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: 10),
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: Text(
              'Continue browsing'.tr,
              style: AppText.inter(size: 14, color: AppColors.textMuted),
            ),
          ),
        ],
      ),
    );
  }
}
