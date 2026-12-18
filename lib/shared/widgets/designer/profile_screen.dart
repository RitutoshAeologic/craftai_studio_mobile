import 'dart:math' as math;
import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';

import '../../../core/constants/app_dimens.dart';
import '../../../core/constants/app_strings.dart';
import '../../../core/design/craft_theme.dart';
import '../../../core/routes/app_routes.dart';
import '../../../features/auth/presentation/controllers/auth_controller.dart';
import '../../../features/onboarding/controllers/onboarding_controller.dart';
import '../../../features/onboarding/models/onboarding_options.dart';
import '../../../features/onboarding/views/preferences_sheet.dart';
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
      final userEmail = Get.find<AuthController>().currentUser.value?.email;
      if (userEmail != null && userEmail.isNotEmpty) return userEmail;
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

  static const List<String> items = [
    AppStrings.profileMenuProfile,
    AppStrings.profileMenuGeneral,
    AppStrings.profileMenuTerms,
    AppStrings.profileMenuPrivacy,
    AppStrings.profileMenuRefund,
  ];

  void _soon(BuildContext context, String what) => TopNotification.info(
    context,
    '${what.tr}${AppStrings.profileComingSoonSuffix.tr}',
  );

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
        padding: EdgeInsets.only(top: 6.h, bottom: 12.h),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _topBar(context, anim),
            SizedBox(height: 10.h),
            Center(child: _bigAvatar(anim)),
            SizedBox(height: 10.h),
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
            SizedBox(height: 6.h),
            reveal(0, _signOut(context)),
            SizedBox(height: 4.h),
            reveal(0, _deleteAccount(context)),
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
    final backSize = AppDimens.profileBackButtonSize.r;
    return Padding(
      padding: EdgeInsets.symmetric(horizontal: 20.w),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          ProfileReveal(
            animation: anim,
            order: 6,
            rise: 0,
            child: Semantics(
              button: true,
              label: AppStrings.backLabel,
              child: GestureDetector(
                onTap: () => Navigator.of(context).maybePop(),
                child: SizedBox(
                  width: backSize,
                  height: backSize,
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      ClipOval(
                        child: BackdropFilter(
                          filter: ImageFilter.blur(sigmaX: 25, sigmaY: 25),
                          child: AppSvg(
                            'back_circle',
                            width: backSize,
                            height: backSize,
                          ),
                        ),
                      ),
                      AppSvg(
                        'back_arrow',
                        width: 17.w,
                        height: 14.h,
                      ),
                    ],
                  ),
                ),
              ),
            ),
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
            plan.tr,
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
            label: AppStrings.profileRecharge,
            radius: AppDimens.profileCardRadius.r,
            onTap: () => Get.toNamed(AppRoutes.creditsBilling),
            child: Container(
              padding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 7.h),
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: AppColors.dialogSurface,
                borderRadius: BorderRadius.circular(
                  AppDimens.profileCardRadius.r,
                ),
              ),
              child: Text(
                AppStrings.profileRecharge.tr,
                style: AppText.inter(size: 13.5.sp, weight: FontWeight.w600),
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
                      Navigator.of(context).maybePop();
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
                label: items[i] == AppStrings.profileMenuGeneral
                    ? 'Preferences'.tr
                    : items[i] == AppStrings.profileMenuProfile
                    ? '${'Language'.tr}${onboarding?.language.value != null ? ' · ${onboarding!.language.value!.label}' : ''}'
                    : items[i].tr,
                onTap: items[i] == AppStrings.profileMenuGeneral
                    ? () => PreferencesSheet.show(context)
                    : items[i] == AppStrings.profileMenuProfile
                    ? () => _pickLanguage(context, onboarding)
                    : () => _soon(context, items[i]),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _signOut(BuildContext context) {
    final auth = Get.isRegistered<AuthController>()
        ? Get.find<AuthController>()
        : null;
    Widget buildButton(bool signingOut) => Padding(
      padding: EdgeInsets.symmetric(horizontal: 20.w),
      child: _Tappable(
        label: AppStrings.signOutLabel,
        radius: 100.r,
        onTap: signingOut ? () {} : () => auth?.signOut(),
        child: SizedBox(
          height: AppDimens.profileSignOutHeight.h,
          child: BrandPill(
            child: Center(
              child: signingOut
                  ? SizedBox(
                      width: 20.r,
                      height: 20.r,
                      child: const CircularProgressIndicator(
                        strokeWidth: 2.2,
                        color: Colors.black,
                      ),
                    )
                  : Text(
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
    );

    if (auth == null) return buildButton(false);
    return Obx(() => buildButton(auth.isSigningOut.value));
  }

  Widget _deleteAccount(BuildContext context) {
    final auth = Get.isRegistered<AuthController>()
        ? Get.find<AuthController>()
        : null;
    Future<void> confirmDelete() async {
      final ok = await showDialog<bool>(
        context: context,
        builder: (c) => AlertDialog(
          backgroundColor: AppColors.dialogSurface,
          title: Text('Delete Account?'.tr, style: AppText.inter(size: 18)),
          content: Text(
            'This will permanently delete your account, creations, collections, and remaining credits. This action cannot be undone.'.tr,
            style: AppText.inter(size: 14, color: AppColors.textMuted),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(c, false),
              child: Text('Cancel'.tr),
            ),
            TextButton(
              onPressed: () => Navigator.pop(c, true),
              child: Text(
                'Delete Account'.tr,
                style: const TextStyle(color: Colors.redAccent),
              ),
            ),
          ],
        ),
      );
      if (ok == true) {
        await auth?.deleteAccount();
      }
    }

    return Center(
      child: GestureDetector(
        onTap: () {
          if (auth?.isSigningOut.value ?? false) return;
          confirmDelete();
        },
        child: Padding(
          padding: EdgeInsets.symmetric(vertical: 4.h, horizontal: 16.w),
          child: Text(
            'Delete Account'.tr,
            style: AppText.inter(
              size: 12.5.sp,
              weight: FontWeight.w500,
              color: Colors.redAccent.withValues(alpha: 0.85),
            ),
          ),
        ),
      ),
    );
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
  const _MenuRow({required this.label, required this.onTap});

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => _Tappable(
    label: label,
    radius: 0,
    onTap: onTap,
    child: SizedBox(
      height: AppDimens.profileRowHeight.h,
      child: Padding(
        padding: EdgeInsets.only(left: 22.w, right: 26.w),
        child: Row(
          children: [
            Expanded(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppText.inter(size: 14.5.sp),
              ),
            ),
            AppSvg('chevron_right', width: 6.95.w, height: 12.2.h),
          ],
        ),
      ),
    ),
  );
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
        splashColor: Colors.white.withValues(alpha: 0.08),
        highlightColor: Colors.white.withValues(alpha: 0.04),
        child: child,
      ),
    ),
  );
}
