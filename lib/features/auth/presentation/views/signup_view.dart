import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../../../core/design/craft_theme.dart';
import '../../../../shared/widgets/designer/common.dart';
import '../controllers/auth_controller.dart';
import '../widgets/craft_auth_chrome.dart';

class SignupView extends StatelessWidget {
  const SignupView({super.key});

  @override
  Widget build(BuildContext context) {
    final ctrl = Get.find<AuthController>();

    return CraftAuthScaffold(
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
            child: Row(
              children: [
                GlassBox(
                  width: 48,
                  height: 48,
                  radius: 24,
                  gradient: AppGradients.glass(from: 0.16, to: 0.06),
                  child: IconButton(
                    onPressed: () {
                      ctrl.clearFormFields();
                      Get.back();
                    },
                    icon: const Icon(
                      Icons.arrow_back_ios_new_rounded,
                      color: Colors.white,
                      size: 18,
                    ),
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: 26),
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const SizedBox(height: 18),
                  CraftAuthBrandHeader(
                    title: 'Create account'.tr,
                    subtitle: 'Start generating studio-grade visuals in seconds.',
                  ),
                  const SizedBox(height: 28),
                  GlassBox(
                    radius: 30,
                    gradient: AppGradients.glass(
                      angleDeg: 155,
                      from: 0.14,
                      to: 0.05,
                    ),
                    border: Border.all(
                      color: Colors.white.withValues(alpha: 0.12),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(20, 24, 20, 24),
                      child: Form(
                        key: ctrl.signupFormKey,
                        autovalidateMode: AutovalidateMode.disabled,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Obx(
                              () => CraftAuthErrorBanner(
                                message: ctrl.errorMessage.value,
                              ),
                            ),
                            CraftAuthField(
                              controller: ctrl.displayNameCtrl,
                              label: 'Display Name (optional)',
                              hintText: 'Your creator name',
                              prefixIcon: Icons.person_outline_rounded,
                              textInputAction: TextInputAction.next,
                            ),
                            const SizedBox(height: 16),
                            Obx(
                              () => CraftAuthField(
                                controller: ctrl.emailCtrl,
                                label: 'Email',
                                hintText: 'you@example.com',
                                prefixIcon: Icons.email_outlined,
                                keyboardType: TextInputType.emailAddress,
                                textInputAction: TextInputAction.next,
                                autovalidateMode:
                                    AutovalidateMode.onUserInteraction,
                                validator: AuthController.validateEmail,
                                suffixIcon: ctrl.isEmailValid.value
                                    ? const Icon(
                                        Icons.check_circle_rounded,
                                        color: Color(0xFF4ADE80),
                                        size: 20,
                                      )
                                    : null,
                              ),
                            ),
                            const SizedBox(height: 16),
                            Obx(
                              () => CraftAuthField(
                                controller: ctrl.passwordCtrl,
                                label: 'Password',
                                hintText: 'Password should be at least 6 characters.',
                                prefixIcon: Icons.lock_outline_rounded,
                                obscureText: !ctrl.isPasswordVisible.value,
                                textInputAction: TextInputAction.next,
                                autovalidateMode:
                                    AutovalidateMode.onUserInteraction,
                                validator: AuthController.validatePassword,
                                suffixIcon: IconButton(
                                  style: IconButton.styleFrom(
                                    splashFactory: NoSplash.splashFactory,
                                    overlayColor: Colors.transparent,
                                  ),
                                  splashColor: Colors.transparent,
                                  highlightColor: Colors.transparent,
                                  icon: Icon(
                                    ctrl.isPasswordVisible.value
                                        ? Icons.visibility_off_outlined
                                        : Icons.visibility_outlined,
                                    color: AppColors.textMuted,
                                    size: 20,
                                  ),
                                  onPressed: ctrl.togglePasswordVisibility,
                                ),
                              ),
                            ),
                            const SizedBox(height: 16),
                            Obx(
                              () => CraftAuthField(
                                controller: ctrl.confirmPasswordCtrl,
                                label: 'Confirm Password',
                                hintText: 'Re-enter password',
                                prefixIcon: Icons.lock_outline_rounded,
                                obscureText:
                                    !ctrl.isConfirmPasswordVisible.value,
                                textInputAction: TextInputAction.done,
                                autovalidateMode:
                                    AutovalidateMode.onUserInteraction,
                                onSubmitted: (_) => ctrl.signUp(),
                                validator: (v) => AuthController.validateConfirm(
                                  v,
                                  ctrl.passwordCtrl.text,
                                ),
                                suffixIcon: IconButton(
                                  style: IconButton.styleFrom(
                                    splashFactory: NoSplash.splashFactory,
                                    overlayColor: Colors.transparent,
                                  ),
                                  splashColor: Colors.transparent,
                                  highlightColor: Colors.transparent,
                                  icon: Icon(
                                    ctrl.isConfirmPasswordVisible.value
                                        ? Icons.visibility_off_outlined
                                        : Icons.visibility_outlined,
                                    color: AppColors.textMuted,
                                    size: 20,
                                  ),
                                  onPressed:
                                      ctrl.toggleConfirmPasswordVisibility,
                                ),
                              ),
                            ),
                            const SizedBox(height: 24),
                            Obx(
                              () => CraftBrandButton(
                                label: 'Create Account'.tr,
                                isLoading: ctrl.isLoading.value,
                                onTap: ctrl.signUp,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 22),
                  Wrap(
                    alignment: WrapAlignment.center,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Text(
                        'Already have an account? ',
                        style: AppText.inter(
                          size: 14,
                          color: AppColors.textMuted,
                        ),
                      ),
                      GestureDetector(
                        onTap: () {
                          ctrl.clearFormFields();
                          Get.back();
                        },
                        child: Text(
                          'Sign in',
                          style: AppText.inter(
                            size: 14,
                            weight: FontWeight.w600,
                            color: Colors.white,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 32),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
