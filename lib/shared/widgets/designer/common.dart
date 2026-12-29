import 'dart:math' as math;
import 'dart:ui';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:get/get.dart';

import '../../../features/wallet/controllers/wallet_controller.dart';
import '../../../features/onboarding/controllers/onboarding_controller.dart';

import 'profile_route.dart';
import '../../../core/constants/app_dimens.dart';
import '../../../core/design/craft_theme.dart';

/// Shortcut for the SVG icons exported from Figma. Width/height default to the
/// SVG's own root size when omitted.
class AppSvg extends StatelessWidget {
  const AppSvg(this.name, {super.key, this.width, this.height});

  final String name;
  final double? width;
  final double? height;

  @override
  Widget build(BuildContext context) =>
      SvgPicture.asset('assets/icons/$name.svg', width: width, height: height);
}

/// The avatar emoji decoded at an appropriate dp slot size.
ImageProvider avatarEmoji(double width) => ResizeImage(
  const AssetImage('assets/images/avatar_emoji.png'),
  width: (width * 4).ceil(),
  policy: ResizeImagePolicy.fit,
  height: (width * 8).ceil(),
);

/// Renders either a network image (via [CachedNetworkImage]) or a bundled asset.
class FeedPostImage extends StatelessWidget {
  const FeedPostImage(
    this.src, {
    super.key,
    this.fit = BoxFit.cover,
    this.memCacheWidth = 480,
  });

  final String src;
  final BoxFit fit;
  final int? memCacheWidth;

  @override
  Widget build(BuildContext context) {
    if (src.startsWith('http://') || src.startsWith('https://')) {
      return CachedNetworkImage(
        imageUrl: src,
        fit: fit,
        memCacheWidth: memCacheWidth,
        placeholder: (_, __) => const ColoredBox(color: Color(0xFF141414)),
        errorWidget: (_, __, ___) => const ColoredBox(
          color: Color(0xFF141414),
          child: Center(
            child: Icon(Icons.broken_image_outlined, color: Colors.white38),
          ),
        ),
      );
    }
    return Image.asset(src, fit: fit, cacheWidth: memCacheWidth);
  }
}

/// The blurred purple/teal/red orb in the top-left corner of every screen.
///
/// The exported SVG carries a 75px Gaussian blur filter that flutter_svg does
/// not render, so the same blur is applied here with [ImageFiltered].
class GlowBackground extends StatelessWidget {
  const GlowBackground({
    super.key,
    this.dy = 0,
    this.centre = homeCentre,
    this.opacity = 1,
    this.turn = 0,
    this.scale = 1,
  });

  /// Vertical shift so the glow follows the header on devices whose status bar
  /// differs from the 49px top inset in the design.
  final double dy;

  /// Where the orb's centre sits (it is mostly off-screen).
  final Offset centre;

  /// Fades the orb (splash screen); 1 on every other screen.
  final double opacity;

  /// Turns (radians) and scales the orb about its centre, so its colours
  /// flow (splash screen). Applied to the already-blurred layer, so the
  /// blur is not redone each frame.
  final double turn;
  final double scale;

  // Figma: 516px rotated box at (-311, -212) → centre (-52.9, 46.1), with the
  // 665px SVG centred on it and rotated -45°.
  static const _size = 665.0;
  static const homeCentre = Offset(-52.906, 46.094);

  @override
  Widget build(BuildContext context) {
    // Extra room around the SVG so the blur's tail is never cut off by the
    // filter layer's bounds.
    const pad = 300.0;
    const box = _size + pad * 2;
    final glow = RepaintBoundary(
      child: ImageFiltered(
        imageFilter: ImageFilter.blur(
          sigmaX: 75,
          sigmaY: 75,
          tileMode: TileMode.decal,
        ),
        child: const Padding(
          padding: EdgeInsets.all(pad),
          child: _RotatedGlow(),
        ),
      ),
    );
    return Positioned(
      left: centre.dx - box / 2,
      top: centre.dy - box / 2 + dy,
      width: box,
      height: box,
      child: IgnorePointer(
        child: Opacity(
          opacity: opacity.clamp(0.0, 1.0),
          child: turn == 0 && scale == 1
              ? glow
              : Transform(
                  alignment: Alignment.center,
                  transform: Matrix4.rotationZ(turn)
                    ..scaleByDouble(scale, scale, 1, 1),
                  child: glow,
                ),
        ),
      ),
    );
  }
}

class _RotatedGlow extends StatelessWidget {
  const _RotatedGlow();

  @override
  Widget build(BuildContext context) {
    return Transform.rotate(
      angle: -math.pi / 4,
      child: SvgPicture.asset(
        'assets/icons/bg_glow.svg',
        width: GlowBackground._size,
        height: GlowBackground._size,
        clipBehavior: Clip.none,
      ),
    );
  }
}

/// Text painted with a gradient (used for the wordmark and headlines).
class GradientText extends StatelessWidget {
  const GradientText(
    this.text, {
    super.key,
    required this.style,
    required this.gradient,
    this.textAlign,
  });

  final String text;
  final TextStyle style;
  final Gradient gradient;
  final TextAlign? textAlign;

  @override
  Widget build(BuildContext context) {
    return ShaderMask(
      blendMode: BlendMode.srcIn,
      shaderCallback: (bounds) => gradient.createShader(bounds),
      child: Text(text, style: style, textAlign: textAlign),
    );
  }
}

/// Frosted-glass pill: background blur plus a white gradient fill.
class GlassBox extends StatelessWidget {
  const GlassBox({
    super.key,
    required this.child,
    required this.radius,
    this.gradient,
    this.width,
    this.height,
    this.border,
    this.color,
    this.fillOpacity = 1,
    this.blur = 25,
  });

  final Widget child;
  final double radius;
  final Gradient? gradient;
  final Color? color;
  final double? width;
  final double? height;
  final BoxBorder? border;

  /// Opacity of the fill only (Figma uses 20% layer opacity on some chips
  /// while keeping their label fully opaque).
  final double fillOpacity;
  final double blur;

  @override
  Widget build(BuildContext context) {
    final shape = BorderRadius.circular(radius);
    return SizedBox(
      width: width,
      height: height,
      child: ClipRRect(
        borderRadius: shape,
        child: _maybeBlur(
          Stack(
            fit: StackFit.passthrough,
            children: [
              Positioned.fill(
                child: Opacity(
                  opacity: fillOpacity,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: color,
                      gradient: gradient,
                      borderRadius: shape,
                    ),
                  ),
                ),
              ),
              if (border != null)
                Positioned.fill(
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      border: border,
                      borderRadius: shape,
                    ),
                  ),
                ),
              child,
            ],
          ),
        ),
      ),
    );
  }

  // Animations fade glass by lowering [fillOpacity] and [blur] rather than
  // wrapping it in Opacity: a BackdropFilter inside a translucent layer is not
  // drawn reliably on every device.
  Widget _maybeBlur(Widget child) => blur <= 0.05
      ? child
      : BackdropFilter(
          filter: ImageFilter.blur(sigmaX: blur, sigmaY: blur),
          child: child,
        );
}

/// Brand gradient pill with the soft top highlight (Generate, selected tab).
class BrandPill extends StatelessWidget {
  const BrandPill({super.key, this.child, this.radius = 100});

  final Widget? child;
  final double radius;

  @override
  Widget build(BuildContext context) {
    final shape = BorderRadius.circular(radius);
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: AppGradients.brand,
        borderRadius: shape,
      ),
      child: DecoratedBox(
        decoration: BoxDecoration(
          gradient: AppGradients.topHighlight,
          borderRadius: shape,
        ),
        child: child ?? const SizedBox.expand(),
      ),
    );
  }
}

/// Chevron pointing down (the right-chevron SVG rotated 90°). While [open]
/// (its dropdown is showing) it turns smoothly to point up, and back again.
class ChevronDown extends StatelessWidget {
  const ChevronDown({super.key, this.open = false});

  final bool open;

  // Timed with the dropdown: about as long as its spring opens / closes, with
  // the same slight elastic settle as the menu's rows.
  static const _duration = Duration(milliseconds: 340);
  static const _curve = Cubic(0.3, 1.12, 0.6, 1);

  @override
  Widget build(BuildContext context) => AnimatedRotation(
    turns: open ? 0.5 : 0,
    duration: MediaQuery.disableAnimationsOf(context)
        ? Duration.zero
        : _duration,
    curve: _curve,
    child: const RotatedBox(
      quarterTurns: 1,
      child: AppSvg('chevron', width: 6.95, height: 12.2),
    ),
  );
}

/// Top bar: "CraftAI Studio" wordmark, credits pill and avatar.
class AppHeader extends StatelessWidget {
  const AppHeader({
    super.key,
    this.credits = 240,
    this.showCredits = true,
    this.wordmarkKey,
    this.leading,
  });

  final int credits;
  final bool showCredits;

  /// Optional widget replacing the left wordmark (e.g. [AppBackButton]).
  final Widget? leading;

  /// Set on Home's header only: the splash screen's "CraftAI" flies onto
  /// this wordmark, which stays hidden (and "Studio" faded) until it lands.
  final GlobalKey? wordmarkKey;

  /// Splash landing progress for the header with [wordmarkKey]: below 1
  /// the splash is still playing; "Studio" fades in with it.
  static final splashReveal = ValueNotifier<double>(1);

  /// Same, for "CraftAI" itself: it fades in as the flying wordmark lands
  /// on it (and fades out).
  static final splashMark = ValueNotifier<double>(1);

  /// On Home's header, ties [child] to the splash: "CraftAI" shows only
  /// once the flying wordmark has landed on it, "Studio" fades in.
  Widget _splashAware({required Widget child, bool hideUntilLanded = false}) {
    if (wordmarkKey == null) return child;
    return ValueListenableBuilder<double>(
      valueListenable: hideUntilLanded ? splashMark : splashReveal,
      child: child,
      builder: (context, v, child) =>
          Opacity(opacity: v.clamp(0.0, 1.0), child: child),
    );
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 49,
      child: Padding(
        padding: EdgeInsets.only(left: leading != null ? 20 : 31, right: 24),
        child: Row(
          children: [
            // Takes the free space so the credits pill and avatar sit flush
            // right, 24px from the edge (Figma: pill x 282–416 of 440).
            if (leading != null) ...[
              leading!,
              const Spacer(),
            ] else
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.only(top: 2),
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.baseline,
                      textBaseline: TextBaseline.alphabetic,
                      children: [
                        _splashAware(
                          hideUntilLanded: true,
                          child: GradientText(
                            'CraftAI',
                            key: wordmarkKey,
                            gradient: AppGradients.wordmark,
                            style: AppText.inter(
                              size: 24,
                              weight: FontWeight.w800,
                            ),
                          ),
                        ),
                        const SizedBox(width: 1),
                        _splashAware(
                          child: Text(
                            'Studio',
                            style: AppText.inter(
                              size: 16,
                              weight: FontWeight.w300,
                              letterSpacing: AppText.track(16),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            const SizedBox(width: 8),
            if (leading == null && Get.isRegistered<OnboardingController>())
              Obx(() {
                final onboarding = Get.find<OnboardingController>();
                final isBasic = onboarding.mode.value == AppMode.basic;
                return Semantics(
                  button: true,
                  label: isBasic ? 'Switch to Pro Mode' : 'Switch to Basic Mode',
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: () async {
                      await onboarding.toggleMode();
                      if (context.mounted && Navigator.of(context).canPop()) {
                        Navigator.of(context).popUntil((route) => route.isFirst);
                      }
                    },
                    child: GlassBox(
                      height: 34,
                      radius: 17,
                      gradient: AppGradients.glass(from: 0.18, to: 0.10),
                      border: Border.all(
                        color: Colors.white.withValues(alpha: 0.18),
                        width: 1,
                      ),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 10),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(
                              Icons.swap_horiz_rounded,
                              size: 14,
                              color: Colors.white,
                            ),
                            const SizedBox(width: 4),
                            Text(
                              isBasic ? 'Basic' : 'Pro',
                              style: AppText.inter(
                                size: 11.5,
                                weight: FontWeight.w600,
                                color: Colors.white,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                );
              }),
            const SizedBox(width: 8),
            // Credits pill with the avatar on its right end; tapping the
            // avatar opens Profile, the pill shrinking to the page's pill.
            if (Get.isRegistered<WalletController>())
              Obx(() {
                final live = Get.find<WalletController>()
                    .wallet
                    .value
                    .totalSpendable
                    .round();
                return HeaderAccount(
                  credits: live,
                  showCredits: showCredits,
                );
              })
            else
              HeaderAccount(credits: credits, showCredits: showCredits),
          ],
        ),
      ),
    );
  }
}

/// Standardized circular dark-glass Back button matching the AI Generation
/// (`CreateScreen`) design across the application.
class AppBackButton extends StatelessWidget {
  const AppBackButton({
    super.key,
    this.onTap,
    this.tooltip,
    this.iconColor = Colors.white,
    this.isClose = false,
  });

  final VoidCallback? onTap;
  final String? tooltip;
  final Color iconColor;
  final bool isClose;

  @override
  Widget build(BuildContext context) {
    final button = Semantics(
      button: true,
      label: tooltip ?? (isClose ? 'Close' : 'Back'),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap ?? () => Navigator.of(context).maybePop(),
        child: GlassBox(
          width: 44,
          height: 44,
          radius: 22,
          gradient: AppGradients.glass(from: 0.18, to: 0.10),
          border: Border.all(
            color: Colors.white.withValues(alpha: 0.18),
            width: 1,
          ),
          child: Center(
            child: isClose
                ? Icon(
                    Icons.close_rounded,
                    size: 20,
                    color: iconColor,
                  )
                : SvgPicture.asset(
                    'assets/icons/back_arrow_bold.svg',
                    width: 18.56,
                    height: 15.18,
                    colorFilter: ColorFilter.mode(iconColor, BlendMode.srcIn),
                  ),
          ),
        ),
      ),
    );
    if (tooltip != null) {
      return Tooltip(message: tooltip!, child: button);
    }
    return button;
  }
}

/// Shared branded confirmation modal matching the app's dark-glass pill UI.
Future<bool?> showAppConfirmDialog({
  required BuildContext context,
  required String title,
  required String message,
  required String confirmLabel,
  String? cancelLabel,
  IconData icon = Icons.info_outline_rounded,
}) {
  return showDialog<bool>(
    context: context,
    builder: (ctx) => Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: const EdgeInsets.symmetric(horizontal: 24),
      child: Container(
        padding: const EdgeInsets.fromLTRB(20, 24, 20, 20),
        decoration: BoxDecoration(
          color: const Color(0xFF1C1C1E),
          borderRadius: BorderRadius.circular(28),
          border: Border.all(color: Colors.white.withValues(alpha: 0.10)),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 56,
              height: 56,
              decoration: const BoxDecoration(
                color: Color(0xFF2C2C2E),
                shape: BoxShape.circle,
              ),
              alignment: Alignment.center,
              child: Icon(icon, color: Colors.white, size: 24),
            ),
            const SizedBox(height: 16),
            Text(
              title,
              textAlign: TextAlign.center,
              style: AppText.inter(
                size: 20,
                weight: FontWeight.w700,
                color: Colors.white,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              message,
              textAlign: TextAlign.center,
              style: AppText.inter(
                size: 14,
                color: Colors.white.withValues(alpha: 0.65),
                height: 1.4,
              ),
            ),
            const SizedBox(height: 24),
            GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () => Navigator.of(ctx).pop(true),
              child: SizedBox(
                width: double.infinity,
                height: AppDimens.footerButtonHeight,
                child: BrandPill(
                  child: Center(
                    child: Text(
                      confirmLabel,
                      style: AppText.inter(
                        size: 15.sp,
                        weight: FontWeight.w600,
                        color: Colors.black,
                        letterSpacing: AppText.track(15),
                        height: 1.2,
                      ),
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 10),
            GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () => Navigator.of(ctx).pop(false),
              child: Container(
                width: double.infinity,
                height: AppDimens.footerButtonHeight,
                decoration: BoxDecoration(
                  color: const Color(0xFF2C2C2E),
                  borderRadius: BorderRadius.circular(100),
                ),
                alignment: Alignment.center,
                child: Text(
                  cancelLabel ?? 'Cancel'.tr,
                  style: AppText.inter(
                    size: 15.sp,
                    weight: FontWeight.w600,
                    color: Colors.white,
                    letterSpacing: AppText.track(15),
                    height: 1.2,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}
