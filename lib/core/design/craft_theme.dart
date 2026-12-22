import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

/// Colours taken from the AeoCraftAI Figma file.
abstract final class AppColors {
  static const background = Colors.black;
  static const surface = Color(0x338C8C8C); // rgba(140,140,140,0.2)
  static const surfaceSubtle = Color(0x1A8C8C8C); // rgba(140,140,140,0.1)
  static const promptBox = Color(0x33000000); // rgba(0,0,0,0.2)
  static const textMuted = Color(0xFF8B8B8B);
  static const textHint = Color(0xFF7E7E7E);
  static const textLabel = Color(0xFF727272);
  static const chipBorderPinned = Color(0xFFEAEAEA);
  static const chipIdleFill = Color(0xFF0E0E0E);
  static const chipIdleBorder = Color(0xFF1C1C1C);
  static const dialogSurface = Color(0xFF1C1C1C);
  static const sheetSurface = Color(0xFF161616);
  static const shareWhatsApp = Color(0xFF25D366);
  static const shareFacebook = Color(0xFF1877F2);
  static const shareMoreBg = Color(0xFF2C2C2E);

  static const brandPurple = Color(0xFF946DF0);
  static const brandPink = Color(0xFFE87DB3);
  static const brandOrange = Color(0xFFF3B178);
}

abstract final class AppGradients {
  /// Purple → pink → orange used on buttons, the FAB and the selected tab.
  static const brand = LinearGradient(
    colors: [AppColors.brandPurple, AppColors.brandPink, AppColors.brandOrange],
    stops: [0, 0.536458, 1],
  );

  /// "CraftAI" wordmark: CSS -82.46deg, purple on the right fading to peach.
  static const wordmark = LinearGradient(
    begin: Alignment.centerRight,
    end: Alignment.centerLeft,
    colors: [AppColors.brandPurple, AppColors.brandPink, Color(0xFFF0A388)],
    stops: [0.022, 0.605, 1],
  );

  /// Frosted-glass fill: white at [from] alpha fading to [to] alpha along a
  /// CSS-style angle.
  static LinearGradient glass({
    double angleDeg = 170,
    double from = 0.3,
    double to = 0.1,
    double startStop = 0.65612,
    double endStop = 0.82099,
  }) {
    return LinearGradient(
      begin: Alignment.topCenter,
      end: Alignment.bottomCenter,
      colors: [
        Colors.white.withValues(alpha: from),
        Colors.white.withValues(alpha: to),
      ],
      stops: [startStop, endStop],
      transform: CssAngle(angleDeg),
    );
  }

  /// Soft white highlight at the top-centre of brand-filled pills.
  static const topHighlight = RadialGradient(
    center: Alignment.topCenter,
    radius: 1,
    colors: [Color(0x4DFFFFFF), Color(0x00FFFFFF)],
    transform: _StretchToBox(),
  );
}

/// Makes a top→bottom [LinearGradient] behave like CSS `linear-gradient(θdeg)`:
/// the angle is kept in pixel space (not stretched by the box's aspect ratio)
/// and the gradient line spans `|w·sinθ| + |h·cosθ|`, as in CSS.
class CssAngle extends GradientTransform {
  const CssAngle(this.degrees);

  final double degrees;

  @override
  Matrix4? transform(Rect bounds, {TextDirection? textDirection}) {
    if (bounds.height == 0) return null;
    final rad = degrees * math.pi / 180;
    final length =
        (bounds.width * math.sin(rad)).abs() +
        (bounds.height * math.cos(rad)).abs();
    final c = bounds.center;
    return Matrix4.identity()
      ..translateByDouble(c.dx, c.dy, 0, 1)
      ..rotateZ(rad - math.pi) // 180° (straight down) is the unrotated case
      ..scaleByDouble(1, length / bounds.height, 1, 1)
      ..translateByDouble(-c.dx, -c.dy, 0, 1);
  }
}

/// Stretches a radial gradient so it becomes an ellipse covering the whole box
/// (Figma's radial fills are elliptical; Flutter's are circular).
class _StretchToBox extends GradientTransform {
  const _StretchToBox();

  @override
  Matrix4? transform(Rect bounds, {TextDirection? textDirection}) {
    final shortest = math.min(bounds.width, bounds.height);
    if (shortest == 0) return null;
    final sx = bounds.width / shortest;
    final sy = bounds.height / shortest;
    final cx = bounds.center.dx;
    final top = bounds.top;
    return Matrix4.identity()
      ..translateByDouble(cx, top, 0, 1)
      ..scaleByDouble(sx, sy, 1, 1)
      ..translateByDouble(-cx, -top, 0, 1);
  }
}

abstract final class AppText {
  static TextStyle inter({
    double size = 16,
    FontWeight weight = FontWeight.w400,
    Color color = Colors.white,
    double? letterSpacing,
    double? height,
  }) => GoogleFonts.inter(
    fontSize: size,
    fontWeight: weight,
    color: color,
    letterSpacing: letterSpacing,
    height: height,
  );

  /// 3% tracking, as used throughout the design.
  static double track(double size) => size * 0.03;
}

ThemeData buildAppTheme() {
  final base = ThemeData(
    brightness: Brightness.dark,
    useMaterial3: true,
    scaffoldBackgroundColor: AppColors.background,
    colorScheme: const ColorScheme.dark(
      primary: AppColors.brandPurple,
      secondary: AppColors.brandPink,
      surface: Color(0xFF1C1C1C),
    ),
  );
  return base.copyWith(
    textTheme: GoogleFonts.interTextTheme(base.textTheme),
    elevatedButtonTheme: ElevatedButtonThemeData(
      style: ElevatedButton.styleFrom(
        shape: const StadiumBorder(),
        minimumSize: const Size(0, 52),
        elevation: 0,
        textStyle: AppText.inter(
          size: 15,
          weight: FontWeight.w600,
          letterSpacing: AppText.track(15),
        ),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        shape: const StadiumBorder(),
        minimumSize: const Size(0, 52),
        side: BorderSide(color: Colors.white.withValues(alpha: 0.18)),
        textStyle: AppText.inter(
          size: 15,
          weight: FontWeight.w600,
          letterSpacing: AppText.track(15),
        ),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        shape: const StadiumBorder(),
        textStyle: AppText.inter(
          size: 15,
          weight: FontWeight.w600,
          letterSpacing: AppText.track(15),
        ),
      ),
    ),
  );
}
