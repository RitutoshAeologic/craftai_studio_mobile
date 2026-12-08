import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../../../core/design/craft_theme.dart';
import '../../../../shared/widgets/designer/common.dart';
import '../controllers/auth_controller.dart';
import '../widgets/craft_auth_chrome.dart';

class ForgotPasswordView extends StatelessWidget {
  const ForgotPasswordView({super.key});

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
                      ctrl.clearError();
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
                  const SizedBox(height: 24),
                  const CraftAuthBrandHeader(
                    title: 'Reset password',
                    subtitle:
                        'Enter your email and we’ll send a secure reset link.',
                  ),
                  const SizedBox(height: 32),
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
                        key: ctrl.forgotFormKey,
                        autovalidateMode: AutovalidateMode.onUserInteraction,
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
                                label: 'Email address',
                                hintText: 'you@example.com',
                                prefixIcon: Icons.email_outlined,
                                keyboardType: TextInputType.emailAddress,
                                textInputAction: TextInputAction.done,
                                autofocus: true,
                                autovalidateMode:
                                    AutovalidateMode.onUserInteraction,
                                onSubmitted: (_) => ctrl.sendPasswordReset(),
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
                            const SizedBox(height: 24),
                            Obx(
                              () => CraftBrandButton(
                                label: 'Send Reset Link',
                                isLoading: ctrl.isLoading.value,
                                onTap: ctrl.sendPasswordReset,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
