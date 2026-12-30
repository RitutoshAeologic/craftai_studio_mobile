import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';

import '../../../core/constants/app_dimens.dart';
import '../../../core/constants/app_strings.dart';
import '../../../core/design/craft_theme.dart';
import '../../../core/routes/app_routes.dart';
import '../../../features/auth/presentation/controllers/auth_controller.dart';
import '../../../features/auth/presentation/widgets/guest_auth_gate.dart';
import '../../../features/onboarding/controllers/onboarding_controller.dart';
import '../../../features/onboarding/models/onboarding_options.dart';
import '../../../features/onboarding/views/preferences_sheet.dart';
import '../../../features/profile/views/legal_info_screen.dart';
import '../../../features/wallet/controllers/wallet_controller.dart';
import 'common.dart';
import 'profile_route.dart';
import 'top_notification.dart';

/// Non-scrolling responsive Profile page scaled with `flutter_screenutil`
/// so all sections fit cleanly on every mobile viewport without scrolling.
class ProfileScreen extends StatelessWidget {
  const ProfileScreen({
    super.key,
    this.avatarKey,
    this.pillKey,
    this.scroll,
    this.name = 'Creator',
    this.email = '',
    this.plan = AppStrings.profileBasicPlan,
    this.credits = 240,
  });

  final String name;
  final String email;
  final String plan;
  final int credits;

  /// Set by [ProfileRoute] to measure the big avatar.
  final GlobalKey? avatarKey;

  /// Set when the header's credits pill morphs into this page's pill.
  final GlobalKey? pillKey;
  final ScrollController? scroll;

  bool get _isGuest =>
      Get.isRegistered<AuthController>() &&
      Get.find<AuthController>().isGuest.value &&
      !Get.find<AuthController>().isAuthenticated;

  String get _resolvedName {
    if (Get.isRegistered<AuthController>()) {
      final auth = Get.find<AuthController>();
      final user = auth.currentUser.value;
      if (user != null) {
        if (user.displayName != null && user.displayName!.trim().isNotEmpty) {
          return user.displayName!.trim();
        }
        if (user.email.isNotEmpty) return user.email.split('@').first;
      } else if (auth.isGuest.value) {
        return 'Guest'.tr;
      }
    }
    return name;
  }

  String get _resolvedEmail {
    if (Get.isRegistered<AuthController>()) {
      final auth = Get.find<AuthController>();
      final userEmail = auth.currentUser.value?.email;
      if (userEmail != null && userEmail.isNotEmpty) return userEmail;
      if (auth.isGuest.value && !auth.isAuthenticated) {
        return 'Sign in to sync creations & credits'.tr;
      }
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

  static double get avatarSize => AppDimens.profileAvatarLarge.r;
  static double get pillWidth => AppDimens.profilePillWidth.w;

  static double avatarTop(EdgeInsets padding) =>
      math.max(0.0, padding.top + 6.h) +
      AppDimens.profileBackButtonSize.r +
      10.h;

  static List<String> get items => [
    AppStrings.profileMenuProfile.tr,
    AppStrings.profileMenuGeneral.tr,
    AppStrings.profileMenuTerms.tr,
    AppStrings.profileMenuPrivacy.tr,
    AppStrings.profileMenuRefund.tr,
  ];

  void _openLegal(BuildContext context, String item) {
    final type = item == AppStrings.profileMenuTerms.tr
        ? LegalDocType.terms
        : item == AppStrings.profileMenuPrivacy.tr
            ? LegalDocType.privacy
            : LegalDocType.refund;
    Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => LegalInfoScreen(type: type)),
    );
  }

  Future<void> _pickLanguage(
    BuildContext context,
    OnboardingController? onboarding,
  ) async {
    if (onboarding == null) return;
    final chosen = await showDialog<AppLanguage>(
      context: context,
      builder: (ctx) => Dialog(
        backgroundColor: const Color(0xFF141720),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(24),
          side: BorderSide(color: Colors.white.withValues(alpha: 0.12)),
        ),
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Select Language'.tr,
                style: AppText.inter(
                  size: 18,
                  weight: FontWeight.w600,
                  color: Colors.white,
                ),
              ),
              const SizedBox(height: 14),
              for (final lang in AppLanguage.values) ...[
                GestureDetector(
                  onTap: () => Navigator.of(ctx).pop(lang),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 12,
                    ),
                    margin: const EdgeInsets.only(bottom: 8),
                    decoration: BoxDecoration(
                      color: onboarding.language.value == lang
                          ? Colors.white
                          : Colors.white.withValues(alpha: 0.06),
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            lang.label,
                            style: AppText.inter(
                              size: 15,
                              weight: FontWeight.w500,
                              color: onboarding.language.value == lang
                                  ? Colors.black
                                  : Colors.white,
                            ),
                          ),
                        ),
                        if (onboarding.language.value == lang)
                          const Icon(
                            Icons.check_rounded,
                            color: Colors.black,
                            size: 18,
                          ),
                      ],
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
    if (chosen != null) {
      await onboarding.setLanguage(chosen);
      if (context.mounted) {
        TopNotification.info(context, 'Language: ${chosen.label}');
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final padding = MediaQuery.paddingOf(context);
    final headerTop = padding.top + 8.h;
    final anim = ModalRoute.of(context)?.animation ?? kAlwaysCompleteAnimation;
    Widget reveal(int order, Widget child) =>
        ProfileReveal(animation: anim, order: order, child: child);

    final auth = Get.isRegistered<AuthController>()
        ? Get.find<AuthController>()
        : null;
    Widget buildBody() => SafeArea(
      child: Padding(
        padding: EdgeInsets.only(
          top: 6.h,
          bottom: AppDimens.footerBottomPadding.h,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _topBar(context, anim),
            SizedBox(height: 6.h),
            Center(child: _bigAvatar(anim)),
            SizedBox(height: 6.h),
            reveal(5, _name()),
            SizedBox(height: 3.h),
            reveal(4, _email()),
            SizedBox(height: 6.h),
            reveal(3, _plan()),
            SizedBox(height: 8.h),
            reveal(2, _billingCard(context)),
            SizedBox(height: 8.h),
            reveal(1, _menuCard(context)),
            const Spacer(),
            SizedBox(height: 4.h),
            reveal(0, _signOut(context)),
          ],
        ),
      ),
    );

    return Scaffold(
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
                  GlowBackground(dy: headerTop - 49.h),
                ],
              ),
            ),
          ),
          if (auth != null)
            Obx(() {
              final signingOut = auth.isSigningOut.value;
              return PopScope(
                canPop: !signingOut,
                child: AbsorbPointer(
                  absorbing: signingOut,
                  child: buildBody(),
                ),
              );
            })
          else
            buildBody(),
        ],
      ),
    );
  }

  Widget _topBar(BuildContext context, Animation<double> anim) {
    return Padding(
      padding: EdgeInsets.symmetric(horizontal: 20.w),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          ProfileReveal(
            animation: anim,
            order: 6,
            rise: 0,
            child: const AppBackButton(isClose: true, tooltip: 'Close'),
          ),
          const Spacer(),
          Semantics(
            label: '$_resolvedCredits credits',
            child: _pill(anim),
          ),
        ],
      ),
    );
  }

  Widget _pill(Animation<double> anim) {
    final pill = SizedBox(
      key: pillKey,
      width: pillWidth,
      height: AppDimens.profilePillHeight.h,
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
      child: const FittedBox(child: ProfileAvatar.big()),
    ),
  );

  Widget _name() => Padding(
    padding: EdgeInsets.symmetric(horizontal: 20.w),
    child: Text(
      _resolvedName,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      textAlign: TextAlign.center,
      style: AppText.inter(
        size: 22.sp,
        weight: FontWeight.w800,
        height: 1.12,
      ),
    ),
  );

  Widget _email() => Padding(
    padding: EdgeInsets.symmetric(horizontal: 20.w),
    child: Text(
      _resolvedEmail,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      textAlign: TextAlign.center,
      style: AppText.inter(
        size: 13.5.sp,
        color: AppColors.textHint,
        letterSpacing: AppText.track(13.5),
        height: 1.25,
      ),
    ),
  );

  Widget _plan() => Center(
    child: SizedBox(
      width: 108.w,
      height: 26.h,
      child: BrandPill(
        radius: 77.r,
        child: Center(
          child: Text(
            _isGuest ? 'Guest Mode'.tr : plan.tr,
            style: AppText.inter(
              size: 12.5.sp,
              weight: FontWeight.w600,
              color: Colors.black,
            ),
          ),
        ),
      ),
    ),
  );

  Widget _billingCard(BuildContext context) => Padding(
    padding: EdgeInsets.symmetric(horizontal: 16.w),
    child: Container(
      height: AppDimens.profileBillingHeight.h,
      padding: EdgeInsets.only(left: 20.w, right: 10.w),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(AppDimens.profileCardRadius.r),
      ),
      child: Row(
        children: [
          Expanded(
            child: Text(
              AppStrings.profileCreditsBilling.tr,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppText.inter(size: 14.5.sp),
            ),
          ),
          SizedBox(width: 8.w),
          _Tappable(
            label: AppStrings.profileRecharge.tr,
            radius: AppDimens.profileCardRadius.r,
            onTap: () async {
              if (!await GuestAuthGate.ensureSignedIn(
                context,
                title: 'Sign in to recharge'.tr,
                message:
                    'Sign in to manage your Craft AI credits and billing.'.tr,
              )) {
                return;
              }
              Get.toNamed(AppRoutes.creditsBilling);
            },
            child: Container(
              constraints: BoxConstraints(minWidth: 108.w),
              height: 34.h,
              padding: EdgeInsets.symmetric(horizontal: 18.w),
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: AppColors.dialogSurface,
                borderRadius: BorderRadius.circular(
                  AppDimens.profileCardRadius.r,
                ),
              ),
              child: Text(
                AppStrings.profileRecharge.tr,
                style: AppText.inter(size: 14.sp, weight: FontWeight.w500),
              ),
            ),
          ),
        ],
      ),
    ),
  );

  Widget _menuCard(BuildContext context) {
    final onboarding = Get.isRegistered<OnboardingController>()
        ? Get.find<OnboardingController>()
        : null;
    return Padding(
      padding: EdgeInsets.symmetric(horizontal: 16.w),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(AppDimens.profileCardRadius.r),
        child: Container(
          padding: EdgeInsets.symmetric(vertical: 6.h),
          decoration: BoxDecoration(
            color: AppColors.surface,
            borderRadius: BorderRadius.circular(AppDimens.profileCardRadius.r),
          ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (onboarding != null) ...[
              Obx(() {
                final isBasic = onboarding.mode.value == AppMode.basic;
                final label = isBasic
                    ? AppStrings.profileSwitchToProMode.tr
                    : AppStrings.profileSwitchToBasicMode.tr;
                return _MenuRow(
                  label: label,
                  onTap: () async {
                    await onboarding.toggleMode();
                    if (context.mounted) {
                      Navigator.of(context).popUntil((route) => route.isFirst);
                    }
                  },
                );
              }),
              Padding(
                padding: EdgeInsets.symmetric(horizontal: 22.w),
                child: AppSvg(
                  'divider_first',
                  width: 340.w,
                  height: 1,
                ),
              ),
            ],
            for (var i = 0; i < items.length; i++) ...[
              if (i > 0)
                Padding(
                  padding: EdgeInsets.symmetric(horizontal: 22.w),
                  child: AppSvg(
                    i == 1 && onboarding == null ? 'divider_first' : 'divider',
                    width: 340.w,
                    height: 1,
                  ),
                ),
              _MenuRow(
                label: items[i] == AppStrings.profileMenuGeneral.tr
                    ? 'Preferences'.tr
                    : items[i] == AppStrings.profileMenuProfile.tr
                    ? '${'Language'.tr}${onboarding?.language.value != null ? ' · ${onboarding!.language.value!.label}' : ''}'
                    : items[i].tr,
                onTap: items[i] == AppStrings.profileMenuGeneral.tr
                    ? () => PreferencesSheet.show(context)
                    : items[i] == AppStrings.profileMenuProfile.tr
                    ? () => _pickLanguage(context, onboarding)
                    : () => _openLegal(context, items[i]),
              ),
            ],
            if (!_isGuest) ...[
              Padding(
                padding: EdgeInsets.symmetric(horizontal: 22.w),
                child: AppSvg('divider', width: 340.w, height: 1),
              ),
              _MenuRow(
                label: 'Delete Account'.tr,
                color: const Color(0xFFFF6B7A),
                onTap: () => _confirmDeleteAccount(context),
              ),
            ],
          ],
        ),
        ),
      ),
    );
  }

  Widget _signOut(BuildContext context) {
    final auth = Get.isRegistered<AuthController>()
        ? Get.find<AuthController>()
        : null;
    final guest = _isGuest;
    Widget buildButton(bool signingOut) => Padding(
      padding: EdgeInsets.symmetric(
        horizontal: AppDimens.footerHorizontalPadding.w,
      ),
      child: _Tappable(
        label: guest ? 'Sign In'.tr : AppStrings.signOutLabel.tr,
        radius: 100.r,
        onTap: guest
            ? () => Get.toNamed(AppRoutes.login)
            : (signingOut ? () {} : () => _confirmSignOut(context, auth)),
        child: SizedBox(
          height: AppDimens.footerButtonHeight.h,
          child: BrandPill(
            child: Center(
              child: signingOut && !guest
                  ? SizedBox(
                      width: 20.r,
                      height: 20.r,
                      child: const CircularProgressIndicator(
                        strokeWidth: 2.2,
                        color: Colors.black,
                      ),
                    )
                  : Text(
                      guest ? 'Sign In'.tr : AppStrings.signOutLabel.tr,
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
    );

    if (auth == null) return buildButton(false);
    return Obx(() => buildButton(auth.isSigningOut.value));
  }

  Future<void> _confirmSignOut(BuildContext context, AuthController? auth) async {
    final confirmed = await showModalBottomSheet<bool>(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (ctx) => Container(
        decoration: BoxDecoration(
          color: const Color(0xFF1C1C1E),
          borderRadius: BorderRadius.vertical(top: Radius.circular(28.r)),
        ),
        padding: EdgeInsets.fromLTRB(
          20.w,
          12.h,
          20.w,
          MediaQuery.paddingOf(ctx).bottom + 20.h,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 36.w,
              height: 4.h,
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.25),
                borderRadius: BorderRadius.circular(2.r),
              ),
            ),
            SizedBox(height: 22.h),
            Container(
              width: 56.r,
              height: 56.r,
              decoration: const BoxDecoration(
                color: Color(0xFF2C2C2E),
                shape: BoxShape.circle,
              ),
              alignment: Alignment.center,
              child: AppSvg('sign_out', width: 24.r, height: 24.r),
            ),
            SizedBox(height: 16.h),
            Text(
              'Sign out?'.tr,
              style: AppText.inter(
                size: 22.sp,
                weight: FontWeight.w700,
                color: Colors.white,
              ),
            ),
            SizedBox(height: 8.h),
            Padding(
              padding: EdgeInsets.symmetric(horizontal: 12.w),
              child: Text(
                'You will need to sign in again to access your creations and credits.'
                    .tr,
                textAlign: TextAlign.center,
                style: AppText.inter(
                  size: 14.sp,
                  color: Colors.white.withValues(alpha: 0.65),
                  height: 1.4,
                ),
              ),
            ),
            SizedBox(height: 24.h),
            _Tappable(
              label: AppStrings.signOutLabel.tr,
              radius: 100.r,
              onTap: () => Navigator.of(ctx).pop(true),
              child: SizedBox(
                height: AppDimens.footerButtonHeight.h,
                child: BrandPill(
                  child: Center(
                    child: Text(
                      AppStrings.signOutLabel.tr,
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
            SizedBox(height: 12.h),
            _Tappable(
              label: AppStrings.cancel.tr,
              radius: 100.r,
              onTap: () => Navigator.of(ctx).pop(false),
              child: Container(
                height: AppDimens.footerButtonHeight.h,
                decoration: BoxDecoration(
                  color: const Color(0xFF2C2C2E),
                  borderRadius: BorderRadius.circular(100.r),
                ),
                alignment: Alignment.center,
                child: Text(
                  AppStrings.cancel.tr,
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
    );
    if (confirmed == true) {
      await auth?.signOut();
    }
  }

  Future<void> _confirmDeleteAccount(BuildContext context) async {
    final auth = Get.isRegistered<AuthController>()
        ? Get.find<AuthController>()
        : null;
    if (auth?.isSigningOut.value ?? false) return;
    final ok = await showAppConfirmDialog(
      context: context,
      title: 'Delete Account?'.tr,
      message:
          'This will permanently delete your account, creations, collections, and remaining credits (welcome credits will not be re-granted if you sign up again with this email). This action cannot be undone.'
              .tr,
      confirmLabel: 'Delete Account'.tr,
      cancelLabel: 'Cancel'.tr,
      icon: Icons.delete_forever_outlined,
    );
    if (ok == true) {
      await auth?.deleteAccount();
    }
  }
}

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

class _MenuRow extends StatelessWidget {
  const _MenuRow({required this.label, required this.onTap, this.color});

  final String label;
  final VoidCallback onTap;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final compact = MediaQuery.sizeOf(context).height < 700;
    final rowHeight = compact ? 37.0.h : 46.0.h;
    return _Tappable(
      label: label,
      radius: 0,
      onTap: onTap,
      child: SizedBox(
        height: rowHeight,
      child: Padding(
        padding: EdgeInsets.only(left: 22.w, right: 22.w),
        child: Row(
          children: [
            Expanded(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppText.inter(
                  size: 15.sp,
                  color: color ?? Colors.white,
                ),
              ),
            ),
              AppSvg('chevron_right', width: 7.5.w, height: 13.h),
            ],
          ),
        ),
      ),
    );
  }
}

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
        splashFactory: NoSplash.splashFactory,
        splashColor: Colors.transparent,
        highlightColor: Colors.transparent,
        hoverColor: Colors.transparent,
        child: child,
      ),
    ),
  );
}
