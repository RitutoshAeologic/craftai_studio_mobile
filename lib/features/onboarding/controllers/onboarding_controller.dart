import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/onboarding_options.dart';

enum AppMode { basic, pro }

/// Persists onboarding choices (language, Basic/Pro mode, religion filter,
/// and completion state) and preloads them before `runApp()` so returning
/// users never see a flash of onboarding screens.
class OnboardingController extends GetxController {
  static OnboardingController get to => Get.find<OnboardingController>();

  static const _kLanguageKey = 'onboarding_language';
  static const _kModeKey = 'onboarding_mode';
  static const _kReligionsKey = 'onboarding_religions';
  static const _kCompletedKey = 'onboarding_completed';

  final Rxn<AppLanguage> language = Rxn<AppLanguage>();
  final Rxn<AppMode> mode = Rxn<AppMode>();
  final RxSet<AppReligion> religions = <AppReligion>{}.obs;
  final RxBool completed = false.obs;

  Future<void> loadSavedPreferences() async {
    final prefs = await SharedPreferences.getInstance();

    final langCode = prefs.getString(_kLanguageKey);
    if (langCode != null) {
      final matched = AppLanguage.values
          .where((l) => l.code == langCode)
          .firstOrNull;
      language.value = matched;
      if (matched != null) {
        Get.updateLocale(Locale(matched.code));
      }
    }

    final modeName = prefs.getString(_kModeKey);
    if (modeName != null) {
      mode.value = AppMode.values.where((m) => m.name == modeName).firstOrNull;
    }

    final savedReligions = prefs.getStringList(_kReligionsKey);
    if (savedReligions != null && savedReligions.isNotEmpty) {
      religions.assignAll(
        savedReligions
            .map((n) => AppReligion.values.where((r) => r.name == n).firstOrNull)
            .whereType<AppReligion>(),
      );
    }

    completed.value = prefs.getBool(_kCompletedKey) ?? false;
  }

  Future<void> setLanguage(AppLanguage lang) async {
    language.value = lang;
    Get.updateLocale(Locale(lang.code));
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_kLanguageKey, lang.code);
  }

  Future<void> clearLanguage() async {
    language.value = null;
  }

  Future<void> setMode(AppMode chosen) async {
    mode.value = chosen;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_kModeKey, chosen.name);
  }

  Future<void> clearMode() async {
    mode.value = null;
  }

  Future<void> setReligions(Set<AppReligion> chosen) async {
    religions.assignAll(chosen);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(
      _kReligionsKey,
      chosen.map((r) => r.name).toList(growable: false),
    );
  }

  Future<void> clearReligions() async {
    religions.clear();
  }

  Future<void> completeOnboarding() async {
    completed.value = true;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_kCompletedKey, true);
  }

  /// Clears the active mode after Sign In / Sign Out so the user can always
  /// choose Basic or Pro Mode right after signing in (without wiping saved
  /// language or religion preferences).
  void resetModeForSignIn() {
    mode.value = null;
  }

  /// Symmetric mode switch accessible from both Basic and Pro Profile screens
  /// so neither mode is ever a dead-end on iOS or Android.
  Future<void> toggleMode() async {
    final next = mode.value == AppMode.basic ? AppMode.pro : AppMode.basic;
    await setMode(next);
  }
}
