import 'package:flutter/material.dart';

enum AppThemePreset {
  deepObsidian,
}

/// Centralized dynamic color palette and design tokens for CraftAI Studio.
/// Supports live switching between Luminous Aurora, Warm Cashmere, Cool Platinum, and Deep Obsidian.
class AppColors {
  AppColors._();

  static AppThemePreset currentPreset = AppThemePreset.deepObsidian;

  // ===========================================================================
  // DYNAMIC STUDIO CANVAS & SURFACES
  // ===========================================================================
  static Color get background => _background;
  static Color get backgroundElevated => _backgroundElevated;
  static Color get surface => _surface;
  static Color get surfaceLight => _surfaceLight;
  static Color get card => _card;
  static Color get border => _border;
  static Color get borderSubtle => _borderSubtle;

  // ===========================================================================
  // DYNAMIC GLASSMORPHIC TOKENS
  // ===========================================================================
  static Color get glassSurface => _glassSurface;
  static Color get glassSurfaceElevated => _glassSurfaceElevated;
  static Color get glassDarkSurface => _glassDarkSurface;
  static Color get glassBorder => _glassBorder;
  static Color get glassBorderSubtle => _glassBorderSubtle;

  // ===========================================================================
  // DYNAMIC TYPOGRAPHY TOKENS
  // ===========================================================================
  static Color get textPrimary => _textPrimary;
  static Color get textSecondary => _textSecondary;
  static Color get textMuted => _textMuted;
  static Color get textTertiary => _textTertiary;

  static bool get showAuroraOrbs => _showAuroraOrbs;

  // Private mutable backing fields (Default: CraftAI Pure Black)
  static Color _background = const Color(0xFF000000);
  static Color _backgroundElevated = const Color(0xFF0E0E0E);
  static Color _surface = const Color(0xFF0E0E0E);
  static Color _surfaceLight = const Color(0xFF161616);
  static Color _card = const Color(0xFF0E0E0E);
  static Color _border = const Color(0xFF1C1C1C);
  static Color _borderSubtle = const Color(0xFF1C1C1C);

  static Color _glassSurface = const Color(0xCC0E0E0E);
  static Color _glassSurfaceElevated = const Color(0x26FFFFFF);
  static Color _glassDarkSurface = const Color(0xB3000000);
  static Color _glassBorder = const Color(0x2EFFFFFF);
  static Color _glassBorderSubtle = const Color(0x14FFFFFF);

  static Color _textPrimary = const Color(0xFFFFFFFF);
  static Color _textSecondary = const Color(0xFFDDDDDD);
  static Color _textMuted = const Color(0xFFAAAAAA);
  static Color _textTertiary = const Color(0xFF777777);
  static bool _showAuroraOrbs = true;

  // ===========================================================================
  // CONSTANT BRAND ACCENTS (Shared across themes)
  // ===========================================================================
  static const Color primary = Color(0xFFE87DB3); // Brand Pink
  static const Color secondary = Color(0xFF946DF0); // Brand Violet
  static const Color vip = Color(0xFFF3B178); // Brand Peach
  static const Color copilotPurple = Color(0xFF946DF0);
  static const Color copilotAccent = Color(0xFFE87DB3);
  static const Color orangeAccent = Color(0xFFF3B178);
  static const Color purpleAccent = Color(0xFF946DF0);
  static const Color cyanAccent = Color(0xFFF3B178);
  static const Color emeraldAccent = Color(0xFF10B981);

  // ===========================================================================
  // SEMANTIC STATUS ACCENTS
  // ===========================================================================
  static const Color accentSuccess = Color(0xFF10B981); // Emerald
  static const Color accentWarning = Color(0xFFF59E0B); // Amber
  static const Color accentError = Color(0xFFEF4444); // Crimson

  // ===========================================================================
  // CORE NEUTRALS
  // ===========================================================================
  static const Color white = Colors.white;
  static const Color white70 = Colors.white70;
  static const Color white10 = Colors.white10;
  static const Color black = Colors.black;

  // ===========================================================================
  // AI GRADIENT RAMPS
  // ===========================================================================
  static const LinearGradient aiCosmicGradient = LinearGradient(
    begin: Alignment.centerLeft,
    end: Alignment.centerRight,
    colors: [
      Color(0xFF946DF0),
      Color(0xFFE87DB3),
      Color(0xFFF3B178),
    ],
  );

  static const LinearGradient glassSpecularGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [
      Color(0x33FFFFFF),
      Color(0x1AE87DB3),
    ],
  );

  static const LinearGradient glassCardGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [
      Color(0xFAFFFFFF),
      Color(0xF0FFFFFF),
    ],
  );

  /// Apply the active Obsidian Dark theme preset
  static void applyPreset(AppThemePreset preset) {
    currentPreset = AppThemePreset.deepObsidian;
    _background = const Color(0xFF000000);
    _backgroundElevated = const Color(0xFF0E0E0E);
    _surface = const Color(0xFF0E0E0E);
    _surfaceLight = const Color(0xFF161616);
    _card = const Color(0xFF0E0E0E);
    _border = const Color(0xFF1C1C1C);
    _borderSubtle = const Color(0xFF1C1C1C);
    _glassSurface = const Color(0xCC0E0E0E);
    _glassSurfaceElevated = const Color(0x26FFFFFF);
    _glassDarkSurface = const Color(0xB3000000);
    _glassBorder = const Color(0x2EFFFFFF);
    _glassBorderSubtle = const Color(0x14FFFFFF);
    _textPrimary = const Color(0xFFFFFFFF);
    _textSecondary = const Color(0xFFDDDDDD);
    _textMuted = const Color(0xFFAAAAAA);
    _textTertiary = const Color(0xFF777777);
    _showAuroraOrbs = true;
  }
}
