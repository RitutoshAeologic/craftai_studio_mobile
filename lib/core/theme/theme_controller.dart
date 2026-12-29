import 'package:flutter/services.dart';
import 'package:get/get.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../constants/app_colors.dart';
import 'app_theme.dart';

class ThemeController extends GetxController {
  static ThemeController get to => Get.find<ThemeController>();

  static const String _themePrefKey = 'craftai_theme_preset';

  final Rx<AppThemePreset> currentPreset = AppThemePreset.deepObsidian.obs;

  @override
  void onInit() {
    super.onInit();
    currentPreset.value = AppColors.currentPreset;
    loadSavedTheme();
  }

  /// Restores Obsidian Dark theme and clears any legacy removed presets.
  Future<void> loadSavedTheme() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final savedName = prefs.getString(_themePrefKey);
      if (savedName != null && savedName != AppThemePreset.deepObsidian.name) {
        await prefs.setString(_themePrefKey, AppThemePreset.deepObsidian.name);
      }
      AppColors.applyPreset(AppThemePreset.deepObsidian);
      currentPreset.value = AppThemePreset.deepObsidian;
    } catch (_) {}
  }

  void switchTheme(AppThemePreset preset) {
    if (currentPreset.value == preset) return;
    HapticFeedback.mediumImpact();
    // Apply static color tokens first so all Obx / reactive rebuilds immediately see updated colors
    AppColors.applyPreset(preset);
    currentPreset.value = preset;
    Get.changeTheme(AppTheme.getThemeForPreset(preset));
    update();
    _persistTheme(preset);
  }

  Future<void> _persistTheme(AppThemePreset preset) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_themePrefKey, preset.name);
    } catch (_) {}
  }

  String getPresetName(AppThemePreset preset) => 'Deep Obsidian Dark';

  String getPresetDescription(AppThemePreset preset) =>
      'Cosmic Obsidian • Dark Glass • Brand Accents';
}

