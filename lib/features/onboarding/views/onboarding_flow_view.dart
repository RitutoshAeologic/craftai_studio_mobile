import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../basic/views/basic_shell.dart';
import '../../shell/views/home_shell_view.dart';
import '../controllers/onboarding_controller.dart';
import 'get_started_screen.dart';
import 'language_screen.dart';
import 'mode_screen.dart';
import 'religion_screen.dart';

/// Orchestrates the designer onboarding flow with smooth overlapping
/// cross-fades and precached poster assets:
/// `LanguageScreen` → `ModeScreen` (Basic / Pro) → `ReligionScreen` →
/// `GetStartedScreen` → `BasicShell` or `HomeShellView`.
class OnboardingFlowView extends StatefulWidget {
  const OnboardingFlowView({super.key});

  @override
  State<OnboardingFlowView> createState() => _OnboardingFlowViewState();
}

class _OnboardingFlowViewState extends State<OnboardingFlowView> {
  bool _precached = false;
  bool _langLeaving = false;
  bool _religionLeaving = false;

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
      final hasReligions = onboarding.religions.isNotEmpty;
      final done = onboarding.completed.value;

      // 1. LanguageScreen (dissolves over ModeScreen when onLeave fires)
      if (!hasLang) {
        return Stack(
          children: [
            if (_langLeaving)
              ModeScreen(
                key: const ValueKey('mode-under-lang'),
                onBasic: () => onboarding.setMode(AppMode.basic),
                onPro: () => onboarding.setMode(AppMode.pro),
              ),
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
        );
      }

      // 2. ModeScreen (Basic / Pro)
      if (mode == null) {
        return PopScope(
          canPop: false,
          onPopInvokedWithResult: (didPop, _) {
            if (!didPop) onboarding.clearLanguage();
          },
          child: AnimatedSwitcher(
            duration: const Duration(milliseconds: 300),
            child: ModeScreen(
              key: const ValueKey('mode-screen'),
              onBasic: () => onboarding.setMode(AppMode.basic),
              onPro: () => onboarding.setMode(AppMode.pro),
            ),
          ),
        );
      }

      // 3. ReligionScreen (dissolves over GetStartedScreen when onLeave fires)
      if (!hasReligions) {
        return PopScope(
          canPop: false,
          onPopInvokedWithResult: (didPop, _) {
            if (!didPop) onboarding.clearMode();
          },
          child: Stack(
            children: [
              if (_religionLeaving)
                GetStartedScreen(
                  key: const ValueKey('get-started-under-religion'),
                  onContinue: () => onboarding.completeOnboarding(),
                ),
              ReligionScreen(
                key: const ValueKey('religion-screen'),
                onLeave: () {
                  if (mounted && !_religionLeaving) {
                    setState(() => _religionLeaving = true);
                  }
                },
                onChosen: (chosen) async {
                  await onboarding.setReligions(chosen);
                  if (mounted) setState(() => _religionLeaving = false);
                },
              ),
            ],
          ),
        );
      }

      // 4. GetStartedScreen
      if (!done) {
        return PopScope(
          canPop: false,
          onPopInvokedWithResult: (didPop, _) {
            if (!didPop) onboarding.clearReligions();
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
