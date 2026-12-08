import 'dart:math' as math;
import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../../core/design/craft_theme.dart';
import '../../../core/routes/app_routes.dart';
import '../../../features/auth/presentation/controllers/auth_controller.dart';
import '../../../features/wallet/controllers/wallet_controller.dart';
import 'common.dart';
import 'top_notification.dart';
import 'profile_route.dart';

/// Profile page (Figma "Profile", node 130:1426): avatar, name, email and
/// plan; the credits & billing card; the settings list; and Sign Out.
///
/// Opened from the avatar in [AppHeader] through [ProfileRoute], which flies
/// the avatar here; the rest rises in, bottom first.
class ProfileScreen extends StatelessWidget {
  const ProfileScreen({
    super.key,
    this.avatarKey,
    this.pillKey,
    this.scroll,
    this.name = 'Tony Stark',
    this.email = 'tonystark21@gmail.com',
    this.plan = 'Basic Plan',
    this.credits = 240,
  });

  final String name;
  final String email;
  final String plan;
  final int credits;

  /// Set by [ProfileRoute], to measure the big avatar and the scroll.
  final GlobalKey? avatarKey;

  /// Set when the header's credits pill morphs into this page's pill: it
  /// then stays hidden until the morph lands on it (otherwise it fades in).
  final GlobalKey? pillKey;
  final ScrollController? scroll;

  String get _resolvedName {
    if (Get.isRegistered<AuthController>()) {
      final user = Get.find<AuthController>().currentUser.value;
      if (user != null) {
        if (user.displayName != null && user.displayName!.trim().isNotEmpty) {
          return user.displayName!.trim();
        }
        if (user.email.isNotEmpty) return user.email.split('@').first;
      }
    }
    return name;
  }

  String get _resolvedEmail {
    if (Get.isRegistered<AuthController>()) {
      final email = Get.find<AuthController>().currentUser.value?.email;
      if (email != null && email.isNotEmpty) return email;
    }
    return email;
  }

  int get _resolvedCredits {
    if (Get.isRegistered<WalletController>()) {
      return Get.find<WalletController>()
          .wallet
          .value
          .totalSpendable
          .round();
    }
    return credits;
  }

  static const avatarSize = 167.0;
  static const pillWidth = 93.0;

  /// The big avatar's top: back button 10px above the header row, the
  /// 59px top bar (the credits pill sits 10px lower), then 25px.
  static double avatarTop(EdgeInsets padding) =>
      math.max(0, padding.top + 8 - 10) + 59 + 25;

  /// The settings rows, top to bottom.
  static const items = [
    'Profile',
    'General',
    'Terms of Service',
    'Privacy Policy',
    'Refund',
  ];

  // Accounts and billing are not built yet: say so instead of doing nothing.
  void _soon(BuildContext context, String what) =>
      TopNotification.info(context, '$what is coming soon');

  @override
  Widget build(BuildContext context) {
    final padding = MediaQuery.paddingOf(context);
    // Same place as every screen's header (design: header row at y 49).
    final headerTop = padding.top + 8;
    // Drives every entrance (and, backwards, every exit) on this page.
    final anim = ModalRoute.of(context)?.animation ?? kAlwaysCompleteAnimation;
    Widget reveal(int order, Widget child) =>
        ProfileReveal(animation: anim, order: order, child: child);
    return Scaffold(
      // Transparent while it animates: the black and the glow cover the
      // page below early on, so the avatar flies over a clean backdrop and
      // the two pages never show jumbled together.
      backgroundColor: Colors.transparent,
      body: Stack(
        children: [
          Positioned.fill(
            child: FadeTransition(
              opacity: anim.drive(
                CurveTween(
                  curve: const Interval(0, 0.3, curve: Curves.easeOutCubic),
                ),
              ),
              child: Stack(
                children: [
                  const Positioned.fill(
                    child: ColoredBox(color: AppColors.background),
                  ),
                  GlowBackground(dy: headerTop - 49),
                ],
              ),
            ),
          ),
          Positioned.fill(
            child: LayoutBuilder(
              builder: (context, constraints) => SingleChildScrollView(
                controller: scroll,
                child: ConstrainedBox(
                  constraints: BoxConstraints(minHeight: constraints.maxHeight),
                  child: IntrinsicHeight(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        // Back button top at y 39, 10px above the header row.
                        SizedBox(height: math.max(0, headerTop - 10)),
                        // Order: bottom first, rising up the page.
                        _topBar(context, anim),
                        const SizedBox(height: 25),
                        Center(child: _bigAvatar(anim)),
                        const SizedBox(height: 14),
                        reveal(5, _name()),
                        const SizedBox(height: 4.3),
                        reveal(4, _email()),
                        const SizedBox(height: 7.2),
                        reveal(3, _plan()),
                        const SizedBox(height: 28),
                        reveal(2, _billingCard(context)),
                        const SizedBox(height: 8),
                        reveal(1, _menuCard(context)),
                        const Spacer(),
                        const SizedBox(height: 28),
                        reveal(0, _signOut(context)),
                        SizedBox(height: 32 + padding.bottom),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// Back button (57px frosted circle) and the credits pill.
  Widget _topBar(BuildContext context, Animation<double> anim) => Padding(
    padding: const EdgeInsets.only(left: 23, right: 24),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Fades in and out where it stands (no rise).
        ProfileReveal(
          animation: anim,
          order: 6,
          rise: 0,
          child: Semantics(
            button: true,
            label: 'Back',
            child: GestureDetector(
              onTap: () => Navigator.of(context).maybePop(),
              child: SizedBox(
                width: 57,
                height: 57,
                child: Stack(
                  children: [
                    // The SVG's background blur (a foreignObject) is not drawn
                    // by flutter_svg, so it is applied here.
                    ClipOval(
                      child: BackdropFilter(
                        filter: ImageFilter.blur(sigmaX: 25, sigmaY: 25),
                        child: const AppSvg(
                          'back_circle',
                          width: 57,
                          height: 57,
                        ),
                      ),
                    ),
                    const Positioned(
                      left: 19,
                      top: 21,
                      child: AppSvg(
                        'back_arrow',
                        width: 18.5558,
                        height: 15.1823,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
        const Spacer(),
        Padding(
          padding: const EdgeInsets.only(top: 10),
          child: Semantics(
            label: '$_resolvedCredits credits',
            child: _pill(anim),
          ),
        ),
      ],
    ),
  );

  /// The compact credits pill: sparkle 12px in, count at 45.
  Widget _pill(Animation<double> anim) {
    final pill = SizedBox(
      key: pillKey,
      width: pillWidth,
      height: 49,
      child: CreditsPill(credits: _resolvedCredits, compact: 1),
    );
    if (pillKey == null) {
      return ProfileReveal(animation: anim, order: 6, child: pill);
    }
    return AnimatedBuilder(
      animation: anim,
      builder: (context, child) => Opacity(
        opacity: anim.status == AnimationStatus.completed ? 1 : 0,
        child: child,
      ),
      child: pill,
    );
  }

  /// The big avatar: hidden while [ProfileRoute] flies its copy here (or
  /// home), so the hand-over happens in place, in one frame.
  Widget _bigAvatar(Animation<double> anim) => AnimatedBuilder(
    animation: anim,
    builder: (context, child) => Opacity(
      opacity: anim.status == AnimationStatus.completed ? 1 : 0,
      child: child,
    ),
    child: SizedBox(
      key: avatarKey,
      width: avatarSize,
      height: avatarSize,
      child: const ProfileAvatar.big(),
    ),
  );

  Widget _name() => Text(
    _resolvedName,
    textAlign: TextAlign.center,
    // Figma uses Hellix Bold; Inter ExtraBold is the bundled match.
    style: AppText.inter(size: 26, weight: FontWeight.w800, height: 1.105),
  );

  Widget _email() => Text(
    _resolvedEmail,
    textAlign: TextAlign.center,
    style: AppText.inter(
      size: 16,
      color: AppColors.textHint,
      letterSpacing: AppText.track(16),
      height: 19.8 / 16,
    ),
  );

  Widget _plan() => Center(
    child: SizedBox(
      width: 113,
      height: 29,
      child: BrandPill(
        radius: 77.119,
        child: Center(
          child: Text(
            plan,
            style: AppText.inter(
              size: 14,
              weight: FontWeight.w600,
              color: Colors.black,
            ),
          ),
        ),
      ),
    ),
  );

  /// "Craft AI Credits & Billing" with the Recharge pill.
  Widget _billingCard(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 16),
    child: Container(
      height: 66,
      padding: const EdgeInsets.only(left: 28, right: 10),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(32),
      ),
      child: Row(
        children: [
          Expanded(
            child: Text(
              'Craft AI Credits & Billing',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppText.inter(size: 16),
            ),
          ),
          _Tappable(
            label: 'Recharge',
            radius: 32,
            onTap: () => Get.toNamed(AppRoutes.wallet),
            child: Container(
              width: 137,
              height: 37,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: AppColors.surface,
                borderRadius: BorderRadius.circular(32),
              ),
              child: Text('Recharge', style: AppText.inter(size: 16)),
            ),
          ),
        ],
      ),
    ),
  );

  /// The settings list: 5 rows, 1px #333 dividers between them.
  Widget _menuCard(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 16),
    child: Container(
      padding: const EdgeInsets.only(top: 15, bottom: 16),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(32),
      ),
      child: Column(
        children: [
          for (var i = 0; i < items.length; i++) ...[
            if (i > 0)
              Padding(
                padding: const EdgeInsets.only(left: 26, right: 31),
                child: AppSvg(
                  i == 1 ? 'divider_first' : 'divider',
                  width: 351,
                  height: 1,
                ),
              ),
            _MenuRow(label: items[i], onTap: () => _soon(context, items[i])),
          ],
        ],
      ),
    ),
  );

  Widget _signOut(BuildContext context) {
    final auth = Get.isRegistered<AuthController>()
        ? Get.find<AuthController>()
        : null;
    Widget buildButton(bool signingOut) => Padding(
      padding: const EdgeInsets.symmetric(horizontal: 26),
      child: _Tappable(
        label: 'Sign Out',
        radius: 100,
        onTap: signingOut ? () {} : () => auth?.signOut(),
        child: SizedBox(
          height: 66,
          child: BrandPill(
            child: Center(
              child: signingOut
                  ? const SizedBox(
                      width: 22,
                      height: 22,
                      child: CircularProgressIndicator(
                        strokeWidth: 2.2,
                        color: Colors.black,
                      ),
                    )
                  : Text(
                      'Sign Out',
                      style: AppText.inter(
                        size: 16,
                        weight: FontWeight.w600,
                        color: Colors.black,
                        letterSpacing: AppText.track(16),
                        height: 19.8 / 16,
                      ),
                    ),
            ),
          ),
        ),
      ),
    );

    if (auth == null) return buildButton(false);
    return Obx(() => buildButton(auth.isSigningOut.value));
  }
}

/// The orange circle with the emoji: 45px in the header ([ProfileAvatar.new])
/// and 167px on the profile page ([ProfileAvatar.big], emoji 84 × 111 at
/// 43, 28). Both have the same proportions, so the flying copy is the big
/// one scaled.
class ProfileAvatar extends StatelessWidget {
  const ProfileAvatar({super.key}) : big = false;
  const ProfileAvatar.big({super.key}) : big = true;

  final bool big;

  @override
  Widget build(BuildContext context) => big
      ? const SizedBox(
          width: 167,
          height: 167,
          child: Stack(
            children: [
              AppSvg('profile_avatar_circle', width: 167, height: 167),
              Positioned(
                left: 43,
                top: 28,
                child: Image(
                  image: AssetImage('assets/images/avatar_emoji.png'),
                  width: 84,
                  height: 111,
                  fit: BoxFit.cover,
                ),
              ),
            ],
          ),
        )
      : const SizedBox(
          width: 45,
          height: 45,
          child: Stack(
            children: [
              AppSvg('avatar_circle', width: 45, height: 45),
              Positioned(
                left: 11.67,
                top: 7.5,
                child: Image(
                  image: AssetImage('assets/images/avatar_emoji.png'),
                  width: 22.5,
                  height: 30,
                  fit: BoxFit.cover,
                ),
              ),
            ],
          ),
        );
}

/// A settings row: label on the left, chevron on the right.
class _MenuRow extends StatelessWidget {
  const _MenuRow({required this.label, required this.onTap});

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => _Tappable(
    label: label,
    radius: 0,
    onTap: onTap,
    child: SizedBox(
      height: 60,
      child: Padding(
        // Text at x 42, chevron ending 35px inside the card's right edge.
        padding: const EdgeInsets.only(left: 26, right: 35),
        child: Row(
          children: [
            Expanded(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppText.inter(size: 16),
              ),
            ),
            const AppSvg('chevron_right', width: 6.95, height: 12.2),
          ],
        ),
      ),
    ),
  );
}

/// Ink ripple over [child], clipped to [radius], announced as a button.
class _Tappable extends StatelessWidget {
  const _Tappable({
    required this.label,
    required this.radius,
    required this.onTap,
    required this.child,
  });

  final String label;
  final double radius;
  final VoidCallback onTap;
  final Widget child;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    label: label,
    excludeSemantics: true,
    child: Material(
      type: MaterialType.transparency,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(radius),
        splashColor: Colors.white.withValues(alpha: 0.08),
        highlightColor: Colors.white.withValues(alpha: 0.04),
        child: child,
      ),
    ),
  );
}
