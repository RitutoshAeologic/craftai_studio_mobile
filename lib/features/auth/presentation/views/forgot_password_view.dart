import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../../../core/design/craft_theme.dart';
import '../../../../shared/widgets/designer/common.dart';
import '../controllers/auth_controller.dart';
import '../widgets/craft_auth_chrome.dart';

class ForgotPasswordView extends StatefulWidget {
  const ForgotPasswordView({super.key});

  @override
  State<ForgotPasswordView> createState() => _ForgotPasswordViewState();
}

class _ForgotPasswordViewState extends State<ForgotPasswordView> {
  final _formKey = GlobalKey<FormState>();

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
                AppBackButton(
                  onTap: () {
                    ctrl.clearError();
                    Get.back();
                  },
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
                  CraftAuthBrandHeader(
                    title: 'Reset password'.tr,
                    subtitle:
                        'Enter your email and we’ll send a secure reset link.'.tr,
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
                        key: _formKey,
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
                                label: 'Email address'.tr,
                                hintText: 'you@example.com',
                                prefixIcon: Icons.email_outlined,
                                keyboardType: TextInputType.emailAddress,
                                textInputAction: TextInputAction.done,
                                autofocus: true,
                                autovalidateMode:
                                    AutovalidateMode.onUserInteraction,
                                onSubmitted: (_) =>
                                    ctrl.sendPasswordReset(formKey: _formKey),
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
                                label: 'Send Reset Link'.tr,
                                isLoading: ctrl.isLoading.value,
                                onTap: () =>
                                    ctrl.sendPasswordReset(formKey: _formKey),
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
