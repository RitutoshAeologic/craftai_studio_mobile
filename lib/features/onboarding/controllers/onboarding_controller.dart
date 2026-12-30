import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../basic/controllers/template_controller.dart';
import '../../shell/controllers/shell_controller.dart';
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
  static const _kRecentPrefsKey = 'onboarding_recent_prefs';
  static const _kFeedPrefKey = 'onboarding_feed_pref';

  final Rxn<AppLanguage> language = Rxn<AppLanguage>();
  final Rxn<AppMode> mode = Rxn<AppMode>();
  final RxSet<AppReligion> religions = <AppReligion>{}.obs;
  final RxBool completed = false.obs;
  final RxList<String> recentPreferences = <String>[].obs;
  final RxString selectedFeedFilter = 'all'.obs;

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
    recentPreferences.assignAll(
      prefs.getStringList(_kRecentPrefsKey) ?? const ['All', 'Festive'],
    );
    selectedFeedFilter.value = prefs.getString(_kFeedPrefKey) ?? 'all';
  }

  Future<void> setLanguage(AppLanguage lang) async {
    language.value = lang;
    Get.updateLocale(Locale(lang.code));
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_kLanguageKey, lang.code);
    if (Get.isRegistered<TemplateController>()) {
      final tc = Get.find<TemplateController>();
      tc.activeLang.value = lang.code;
      tc.refreshCatalog();
    }
    await _syncPreferencesToCloud();
  }

  Future<void> clearLanguage() async {
    language.value = null;
  }

  Future<void> setMode(AppMode chosen) async {
    if (chosen == AppMode.basic && Get.isRegistered<TemplateController>()) {
      Get.find<TemplateController>().selectedThemeSlug.value = 'ai-trending';
    } else if (chosen == AppMode.pro && Get.isRegistered<ShellController>()) {
      Get.find<ShellController>().currentIndex.value = 0;
    }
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
    final specific = chosen.where((r) => r != AppReligion.all).toList();
    if (specific.isNotEmpty) {
      final label = specific.map((r) => r.label).join(', ');
      selectedFeedFilter.value = label.toLowerCase();
      await prefs.setString(_kFeedPrefKey, selectedFeedFilter.value);
      await _addRecentPreference(label);
    } else {
      selectedFeedFilter.value = 'all';
      await prefs.setString(_kFeedPrefKey, 'all');
      await _addRecentPreference('All');
    }
    if (Get.isRegistered<TemplateController>()) {
      final tc = Get.find<TemplateController>();
      tc.activeReligion.value = specific.isEmpty
          ? null
          : specific.map((r) => r.name).join(',');
      tc.refreshCatalog();
    }
    await _syncPreferencesToCloud();
  }

  Future<void> selectFeedPreference(String label) async {
    selectedFeedFilter.value = label.toLowerCase();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_kFeedPrefKey, selectedFeedFilter.value);
    await _addRecentPreference(label);
    await _syncPreferencesToCloud();
  }

  Future<void> _addRecentPreference(String label) async {
    final trimmed = label.trim();
    if (trimmed.isEmpty) return;
    final updated = [
      trimmed,
      ...recentPreferences.where((e) => e != trimmed),
    ].take(5).toList(growable: false);
    recentPreferences.assignAll(updated);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(_kRecentPrefsKey, updated);
  }

  Future<void> _syncPreferencesToCloud() async {
    try {
      final client = Supabase.instance.client;
      if (client.auth.currentUser == null) return;
      await client.auth.updateUser(
        UserAttributes(
          data: {
            'preferred_language': language.value?.code,
            'preferred_mode': mode.value?.name,
            'preferred_religions':
                religions.map((r) => r.name).toList(growable: false),
            'preferred_feed_filter': selectedFeedFilter.value,
          },
        ),
      );
    } catch (_) {
      // Offline or uninitialized Supabase in tests; local SharedPreferences remains authoritative.
    }
  }

  /// Restores user religion & feed preferences from Supabase metadata after sign-in
  /// so users get tailored templates even on a fresh device install.
  Future<void> restorePreferencesFromCloud() async {
    try {
      final meta = Supabase.instance.client.auth.currentUser?.userMetadata;
      if (meta == null) return;
      final cloudRels = meta['preferred_religions'];
      if (cloudRels is List && cloudRels.isNotEmpty) {
        final parsed = cloudRels
            .map((e) => AppReligion.values.where((r) => r.name == '$e').firstOrNull)
            .whereType<AppReligion>()
            .toSet();
        if (parsed.isNotEmpty) {
          religions.assignAll(parsed);
          final prefs = await SharedPreferences.getInstance();
          await prefs.setStringList(
            _kReligionsKey,
            parsed.map((r) => r.name).toList(growable: false),
          );
          if (Get.isRegistered<TemplateController>()) {
            final specific = parsed.where((r) => r != AppReligion.all).toList();
            final tc = Get.find<TemplateController>();
            tc.activeReligion.value = specific.isEmpty
                ? null
                : specific.map((r) => r.name).join(',');
            tc.refreshCatalog();
          }
        }
      }
      final cloudFeed = meta['preferred_feed_filter'];
      if (cloudFeed is String && cloudFeed.isNotEmpty) {
        selectedFeedFilter.value = cloudFeed;
        final prefs = await SharedPreferences.getInstance();
        await prefs.setString(_kFeedPrefKey, cloudFeed);
      }
    } catch (_) {}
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
  /// choose Basic or Pro Mode right after signing in (while preserving saved
  /// language, religion, and feed preferences).
  void resetModeForSignIn() {
    mode.value = null;
  }

  /// Clears user-specific onboarding preferences on sign-out / account switch
  /// so a subsequent account does not inherit the previous user's filters.
  Future<void> clearUserPreferencesOnSignOut() async {
    mode.value = null;
    religions.clear();
    recentPreferences.clear();
    selectedFeedFilter.value = 'all';
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(_kReligionsKey);
      await prefs.remove(_kFeedPrefKey);
      await prefs.remove(_kRecentPrefsKey);
      await prefs.remove(_kModeKey);
    } catch (_) {}
  }

  /// Symmetric mode switch accessible from both Basic and Pro Profile screens
  /// so neither mode is ever a dead-end on iOS or Android.
  Future<void> toggleMode() async {
    final next = mode.value == AppMode.basic ? AppMode.pro : AppMode.basic;
    await setMode(next);
  }
}
