import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../../../../shared/widgets/designer/splash_gate.dart';
import '../../../onboarding/controllers/onboarding_controller.dart';
import '../../../onboarding/views/language_screen.dart';
import '../../../onboarding/views/onboarding_flow_view.dart';
import '../controllers/auth_controller.dart';
import 'login_view.dart';

/// Launch entry point: plays the designer's [SplashGate] video animation
/// (`assets/videos/logo_animation.mp4`) and hands over to [LanguageScreen]
/// (if no language is saved yet), then [LoginView] or [OnboardingFlowView].
class SplashView extends StatelessWidget {
  const SplashView({super.key});

  @override
  Widget build(BuildContext context) {
    final auth = Get.find<AuthController>();
    final onboarding = Get.isRegistered<OnboardingController>()
        ? Get.find<OnboardingController>()
        : Get.put(OnboardingController(), permanent: true);

    return SplashGate(
      child: Obx(() {
        if (onboarding.language.value == null) {
          return LanguageScreen(
            onChosen: (lang) => onboarding.setLanguage(lang),
          );
        }
        if (auth.isAuthenticated) {
          return const OnboardingFlowView();
        }
        return const LoginView();
      }),
    );
  }
}
