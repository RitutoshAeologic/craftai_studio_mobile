import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../../../core/design/craft_theme.dart';
import '../../../../core/routes/app_routes.dart';
import '../../../../shared/widgets/designer/common.dart';
import '../controllers/auth_controller.dart';
import '../widgets/craft_auth_chrome.dart';

class LoginView extends StatelessWidget {
  const LoginView({super.key});

  @override
  Widget build(BuildContext context) {
    final ctrl = Get.find<AuthController>();

    return CraftAuthScaffold(
      child: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(horizontal: 26),
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const SizedBox(height: 52),
            const CraftAuthBrandHeader(
              title: 'Welcome back',
              subtitle: 'Sign in to create, remix, and manage your library.',
            ),
            const SizedBox(height: 36),
            GlassBox(
              radius: 30,
              gradient: AppGradients.glass(angleDeg: 155, from: 0.14, to: 0.05),
              border: Border.all(color: Colors.white.withValues(alpha: 0.12)),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 24, 20, 24),
                child: Obx(
                  () => KeyedSubtree(
                    key: ValueKey('login_form_${ctrl.formResetTick.value}'),
                    child: Form(
                      key: ctrl.loginFormKey,
                      autovalidateMode: AutovalidateMode.disabled,
                      child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Obx(
                        () => CraftAuthErrorBanner(
                          message: ctrl.errorMessage.value,
                        ),
                      ),
                      Obx(
                        () => CraftAuthField(
                          formFieldKey: ctrl.emailFieldKey,
                          controller: ctrl.emailCtrl,
                          label: 'Email',
                          hintText: 'you@example.com',
                          prefixIcon: Icons.email_outlined,
                          keyboardType: TextInputType.emailAddress,
                          textInputAction: TextInputAction.next,
                          autovalidateMode: AutovalidateMode.onUserInteraction,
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
                      const SizedBox(height: 18),
                      Obx(
                        () => CraftAuthField(
                          formFieldKey: ctrl.passwordFieldKey,
                          controller: ctrl.passwordCtrl,
                          label: 'Password',
                          hintText: '••••••••',
                          prefixIcon: Icons.lock_outline_rounded,
                          obscureText: !ctrl.isPasswordVisible.value,
                          textInputAction: TextInputAction.done,
                          autovalidateMode: AutovalidateMode.onUserInteraction,
                          onSubmitted: (_) =>
                              FocusManager.instance.primaryFocus?.unfocus(),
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
                      const SizedBox(height: 12),
                      Align(
                        alignment: Alignment.centerRight,
                        child: GestureDetector(
                          onTap: () {
                            ctrl.clearError();
                            Get.toNamed(AppRoutes.forgotPassword);
                          },
                          child: Text(
                            'Forgot password?',
                            style: AppText.inter(
                              size: 13,
                              weight: FontWeight.w500,
                              color: AppColors.brandPink,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 24),
                      Obx(
                        () => CraftBrandButton(
                          label: 'Sign In'.tr,
                          isLoading: ctrl.isLoading.value,
                          onTap: () {
                            FocusManager.instance.primaryFocus?.unfocus();
                            ctrl.signIn();
                          },
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
            const SizedBox(height: 26),
            Wrap(
              alignment: WrapAlignment.center,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Text(
                  'New to CraftAI? ',
                  style: AppText.inter(size: 14, color: AppColors.textMuted),
                ),
                GestureDetector(
                  onTap: () {
                    ctrl.clearFormFields();
                    Get.toNamed(AppRoutes.signup);
                  },
                  child: Text(
                    'Create account'.tr,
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
    );
  }
}
