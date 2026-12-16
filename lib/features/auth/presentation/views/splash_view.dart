import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../../../../shared/widgets/designer/splash_gate.dart';
import '../../../onboarding/views/onboarding_flow_view.dart';
import '../controllers/auth_controller.dart';
import 'login_view.dart';

/// Launch entry point: plays the designer's [SplashGate] video animation
/// (`assets/videos/logo_animation.mp4`) and smoothly hands over to
/// [OnboardingFlowView] (if authenticated) or [LoginView] (if signed out).
class SplashView extends StatelessWidget {
  const SplashView({super.key});

  @override
  Widget build(BuildContext context) {
    final auth = Get.find<AuthController>();
    if (auth.isAuthenticated) {
      return const SplashGate(child: OnboardingFlowView());
    }
    return const SplashGate(child: LoginView());
  }
}
