import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../../../../core/routes/app_routes.dart';
import '../../../../shared/widgets/designer/splash_gate.dart';
import '../../../shell/views/home_shell_view.dart';
import '../controllers/auth_controller.dart';

/// Launch entry point: plays the designer's [SplashGate] video animation
/// (`assets/videos/logo_animation.mp4`) and smoothly hands over to
/// [HomeShellView] (if authenticated) or [AppRoutes.login] (if signed out).
class SplashView extends StatelessWidget {
  const SplashView({super.key});

  @override
  Widget build(BuildContext context) {
    final auth = Get.find<AuthController>();
    if (auth.isAuthenticated) {
      return const SplashGate(child: HomeShellView());
    }
    return SplashGate(
      onVideoEnded: () => Get.offAllNamed(AppRoutes.login),
      child: const Scaffold(backgroundColor: Colors.black),
    );
  }
}
