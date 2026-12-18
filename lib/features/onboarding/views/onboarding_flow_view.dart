import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../basic/views/basic_shell.dart';
import '../../shell/views/home_shell_view.dart';
import '../controllers/onboarding_controller.dart';
import 'get_started_screen.dart';
import 'language_screen.dart';
import 'mode_screen.dart';

/// Orchestrates the designer onboarding flow with smooth overlapping
/// cross-fades and precached poster assets:
/// `LanguageScreen` → `ModeScreen` (Basic / Pro) →
/// `GetStartedScreen` → `BasicShell` or `HomeShellView`.
class OnboardingFlowView extends StatefulWidget {
  const OnboardingFlowView({super.key});

  @override
  State<OnboardingFlowView> createState() => _OnboardingFlowViewState();
}

class _OnboardingFlowViewState extends State<OnboardingFlowView> {
  bool _precached = false;
  bool _langLeaving = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_precached) {
      _precached = true;
      GetStartedScreen.precache(context);
    }
  }

  @override
  Widget build(BuildContext context) {
    final onboarding = Get.find<OnboardingController>();
    return Material(
      type: MaterialType.transparency,
      child: Obx(() {
      final hasLang = onboarding.language.value != null;
      final mode = onboarding.mode.value;
      final done = onboarding.completed.value;

      // 1 & 2. LanguageScreen → ModeScreen (single persistent ModeScreen so
      // changing language never mounts ModeScreen twice).
      if (!hasLang || mode == null) {
        return PopScope(
          canPop: false,
          onPopInvokedWithResult: (didPop, _) {
            if (!didPop && hasLang) {
              onboarding.clearLanguage();
            }
          },
          child: Stack(
            children: [
              if (hasLang || _langLeaving)
                ModeScreen(
                  key: const ValueKey('mode-screen'),
                  onBasic: () => onboarding.setMode(AppMode.basic),
                  onPro: () => onboarding.setMode(AppMode.pro),
                ),
              if (!hasLang)
                LanguageScreen(
                  key: const ValueKey('lang-screen'),
                  onLeave: () {
                    if (mounted && !_langLeaving) {
                      setState(() => _langLeaving = true);
                    }
                  },
                  onChosen: (lang) async {
                    await onboarding.setLanguage(lang);
                    if (mounted) setState(() => _langLeaving = false);
                  },
                ),
            ],
          ),
        );
      }

      // 3. GetStartedScreen (Religion selection moved to in-app Preferences)
      if (!done) {
        return PopScope(
          canPop: false,
          onPopInvokedWithResult: (didPop, _) {
            if (!didPop) onboarding.clearMode();
          },
          child: AnimatedSwitcher(
            duration: const Duration(milliseconds: 350),
            child: GetStartedScreen(
              key: const ValueKey('get-started-screen'),
              onContinue: () => onboarding.completeOnboarding(),
            ),
          ),
        );
      }

      // 5. Final App Shell (Basic or Pro)
      return AnimatedSwitcher(
        duration: const Duration(milliseconds: 350),
        child: mode == AppMode.basic
            ? const BasicShell(key: ValueKey('basic-shell'))
            : const HomeShellView(key: ValueKey('pro-shell')),
      );
    }),
    );
  }
}
