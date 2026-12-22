import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../../../core/design/craft_theme.dart';
import '../../../../core/routes/app_routes.dart';
import '../../../../shared/widgets/designer/common.dart';
import '../../../onboarding/controllers/onboarding_controller.dart';
import '../../../onboarding/models/onboarding_options.dart';
import '../controllers/auth_controller.dart';
import '../widgets/craft_auth_chrome.dart';

class LoginView extends StatefulWidget {
  const LoginView({super.key});

  @override
  State<LoginView> createState() => _LoginViewState();
}

class _LoginViewState extends State<LoginView> {
  final _formKey = GlobalKey<FormState>();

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
            const SizedBox(height: 16),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                if (Navigator.of(context).canPop())
                  const AppBackButton()
                else
                  const SizedBox.shrink(),
                if (Get.isRegistered<OnboardingController>())
                  Obx(() {
                    final ob = Get.find<OnboardingController>();
                    final current = ob.language.value ?? AppLanguage.english;
                    return GestureDetector(
                      onTap: () => _pickLanguage(context, ob),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 7,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.08),
                          borderRadius: BorderRadius.circular(999),
                          border: Border.all(
                            color: Colors.white.withValues(alpha: 0.14),
                          ),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(
                              Icons.language_rounded,
                              size: 16,
                              color: Colors.white,
                            ),
                            const SizedBox(width: 6),
                            Text(
                              current.label,
                              style: AppText.inter(
                                size: 13,
                                weight: FontWeight.w500,
                                color: Colors.white,
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  }),
              ],
            ),
            const SizedBox(height: 24),
            CraftAuthBrandHeader(
              title: 'Welcome back'.tr,
              subtitle: 'Sign in to create, remix, and manage your library.'.tr,
            ),
            const SizedBox(height: 36),
            GlassBox(
              radius: 30,
              gradient: AppGradients.glass(angleDeg: 155, from: 0.14, to: 0.05),
              border: Border.all(color: Colors.white.withValues(alpha: 0.12)),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 24, 20, 24),
                child: Form(
                  key: _formKey,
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
                          controller: ctrl.emailCtrl,
                          label: 'Email'.tr,
                          hintText: 'you@example.com',
                          prefixIcon: Icons.email_outlined,
                          keyboardType: TextInputType.emailAddress,
                          textInputAction: TextInputAction.next,
                          autovalidateMode: AutovalidateMode.disabled,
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
                          controller: ctrl.passwordCtrl,
                          label: 'Password'.tr,
                          hintText: '••••••••',
                          prefixIcon: Icons.lock_outline_rounded,
                          obscureText: !ctrl.isPasswordVisible.value,
                          textInputAction: TextInputAction.done,
                          autovalidateMode: AutovalidateMode.disabled,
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
                            'Forgot password?'.tr,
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
                            ctrl.signIn(formKey: _formKey);
                          },
                        ),
                      ),
                    ],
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
                  'New to CraftAI? '.tr,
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
            const SizedBox(height: 18),
            Center(
              child: GestureDetector(
                onTap: ctrl.enterGuestMode,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 20,
                    vertical: 10,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.06),
                    borderRadius: BorderRadius.circular(999),
                    border: Border.all(
                      color: Colors.white.withValues(alpha: 0.12),
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        'Skip'.tr,
                        style: AppText.inter(
                          size: 14,
                          weight: FontWeight.w500,
                          color: AppColors.textMuted,
                        ),
                      ),
                      const SizedBox(width: 5),
                      const Icon(
                        Icons.arrow_forward_ios_rounded,
                        size: 12,
                        color: AppColors.textMuted,
                      ),
                    ],
                  ),
                ),
              ),
            ),
            const SizedBox(height: 32),
          ],
        ),
      ),
    );
  }

  Future<void> _pickLanguage(
    BuildContext context,
    OnboardingController onboarding,
  ) async {
    final chosen = await showDialog<AppLanguage>(
      context: context,
      builder: (ctx) => Dialog(
        backgroundColor: const Color(0xFF141720),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(24),
          side: BorderSide(color: Colors.white.withValues(alpha: 0.12)),
        ),
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Select Language'.tr,
                style: AppText.inter(
                  size: 18,
                  weight: FontWeight.w600,
                  color: Colors.white,
                ),
              ),
              const SizedBox(height: 14),
              for (final lang in AppLanguage.values)
                GestureDetector(
                  onTap: () => Navigator.of(ctx).pop(lang),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 12,
                    ),
                    margin: const EdgeInsets.only(bottom: 8),
                    decoration: BoxDecoration(
                      color: onboarding.language.value == lang
                          ? Colors.white
                          : Colors.white.withValues(alpha: 0.06),
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            lang.label,
                            style: AppText.inter(
                              size: 15,
                              weight: FontWeight.w500,
                              color: onboarding.language.value == lang
                                  ? Colors.black
                                  : Colors.white,
                            ),
                          ),
                        ),
                        if (onboarding.language.value == lang)
                          const Icon(
                            Icons.check_rounded,
                            color: Colors.black,
                            size: 18,
                          ),
                      ],
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
    if (chosen != null) {
      await onboarding.setLanguage(chosen);
    }
  }
}
