import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';

import '../../../core/design/craft_theme.dart';
import '../../../core/routes/app_routes.dart';
import '../../../shared/widgets/designer/common.dart';
import '../../../shared/widgets/designer/top_notification.dart';
import '../../shell/controllers/shell_controller.dart';
import '../controllers/wallet_controller.dart';
import 'plans_view.dart';

class _CreditPack {
  const _CreditPack({
    required this.creditsLabel,
    required this.priceLabel,
    this.isPopular = false,
  });

  final String creditsLabel;
  final String priceLabel;
  final bool isPopular;
}

/// UI screen for **Profile — Credits & Billing**, styled with the app's dark
/// glass theme, gradient accents, and `BrandPill` actions.
class CreditsBillingView extends StatefulWidget {
  const CreditsBillingView({super.key});

  @override
  State<CreditsBillingView> createState() => _CreditsBillingViewState();
}

class _CreditsBillingViewState extends State<CreditsBillingView> {
  late final WalletController _walletCtrl;
  int _selectedPackIndex = 1;

  @override
  void initState() {
    super.initState();
    _walletCtrl = Get.isRegistered<WalletController>()
        ? Get.find<WalletController>()
        : Get.put(WalletController());
    _walletCtrl.refreshAll();
  }

  List<_CreditPack> get _packs => _walletCtrl.packages
      .map(
        (p) => _CreditPack(
          creditsLabel: p.formattedCredits,
          priceLabel: p.priceInrLabel,
          isPopular: p.isPopular,
        ),
      )
      .toList();

  void _openPlans() {
    if (Get.routeTree.routes.any((r) => r.name == AppRoutes.plans)) {
      Get.toNamed(AppRoutes.plans);
    } else {
      Navigator.of(context).push(
        MaterialPageRoute<void>(builder: (_) => const PlansView()),
      );
    }
  }

  void _onRechargeTap() {
    if (_walletCtrl.packages.isEmpty || _walletCtrl.isPurchasing.value) return;
    final idx = _selectedPackIndex.clamp(0, _walletCtrl.packages.length - 1);
    final pack = _walletCtrl.packages[idx];
    _walletCtrl.purchasePackage(
      pack,
      onSuccess: (added) {
        if (!mounted) return;
        TopNotification.show(
          context,
          'Payment successful! +$added credits added.',
          kind: NotifyKind.success,
        );
      },
      onError: (msg) {
        if (!mounted) return;
        TopNotification.show(
          context,
          msg,
          kind: NotifyKind.error,
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final pad = MediaQuery.paddingOf(context);

    return Scaffold(
      backgroundColor: AppColors.background,
      body: Stack(
        children: [
          GlowBackground(dy: pad.top - 41),
          SafeArea(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 10, 20, 8),
                  child: Row(
                    children: [
                      const AppBackButton(),
                      Expanded(
                        child: Text(
                          'Credits & Billing',
                          textAlign: TextAlign.center,
                          style: AppText.inter(
                            size: 18,
                            weight: FontWeight.w600,
                            color: Colors.white,
                          ),
                        ),
                      ),
                      const SizedBox(width: 44),
                    ],
                  ),
                ),
                Expanded(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.fromLTRB(16, 10, 16, 20),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        _buildAvailableCreditsCard(),
                        const SizedBox(height: 22),
                        Text(
                          'Buy credits',
                          style: AppText.inter(
                            size: 16,
                            weight: FontWeight.w600,
                            color: Colors.white,
                          ),
                        ),
                        const SizedBox(height: 16),
                        _buildCreditPackRow(),
                        const SizedBox(height: 20),
                        _buildBillingOptionsCard(),
                        const SizedBox(height: 22),
                        Text(
                          'Recent transactions',
                          style: AppText.inter(
                            size: 16,
                            weight: FontWeight.w600,
                            color: Colors.white,
                          ),
                        ),
                        const SizedBox(height: 12),
                        _buildTransactionsCard(),
                      ],
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
                  child: Semantics(
                    button: true,
                    label: 'Recharge Now',
                    child: GestureDetector(
                      onTap: _onRechargeTap,
                      child: SizedBox(
                        height: 56,
                        child: BrandPill(
                          radius: 100,
                          child: Center(
                            child: Text(
                              'Recharge Now',
                              style: AppText.inter(
                                size: 15.sp,
                                weight: FontWeight.w600,
                                color: Colors.black,
                                letterSpacing: AppText.track(15),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildAvailableCreditsCard() {
    return Container(
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(22, 20, 22, 20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Available credits',
              style: AppText.inter(
                size: 14,
                color: AppColors.textMuted,
              ),
            ),
            const SizedBox(height: 6),
            Row(
              crossAxisAlignment: CrossAxisAlignment.baseline,
              textBaseline: TextBaseline.alphabetic,
              children: [
                Obx(() {
                  final liveCredits = Get.isRegistered<ShellController>()
                      ? ShellController.to.walletModel.value.totalSpendable.round()
                      : _walletCtrl.wallet.value.totalSpendable.round();
                  return Text(
                    '$liveCredits',
                    style: AppText.inter(
                      size: 40,
                      weight: FontWeight.w700,
                      color: Colors.white,
                      height: 1.1,
                    ),
                  );
                }),
                const SizedBox(width: 8),
                Text(
                  'credits',
                  style: AppText.inter(
                    size: 15,
                    color: AppColors.textMuted,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            Obx(() {
              final w = _walletCtrl.wallet.value;
              return Row(
                children: [
                  BrandPill(
                    radius: 100,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 5,
                      ),
                      child: Text(
                        w.purchasedBalance > 0 ? 'Pro Credits' : 'Starter Plan',
                        style: AppText.inter(
                          size: 12,
                          weight: FontWeight.w600,
                          color: Colors.black,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      'Purchased: ${w.purchasedBalance.toInt()} · Royalty: ${w.earnedRoyaltyBalance.toInt()}',
                      style: AppText.inter(
                        size: 13,
                        color: AppColors.textMuted,
                      ),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ],
              );
            }),
          ],
        ),
      ),
    );
  }

  Widget _buildCreditPackRow() {
    return Obx(() {
      final list = _packs;
      if (list.isEmpty) return const SizedBox.shrink();
      return Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          for (var i = 0; i < list.length; i++) ...[
            if (i > 0) const SizedBox(width: 6),
            Expanded(
              child: _CreditPackCard(
                pack: list[i],
                selected: _selectedPackIndex == i,
                onTap: () => setState(() => _selectedPackIndex = i),
              ),
            ),
          ],
        ],
      );
    });
  }

  Widget _buildBillingOptionsCard() {
    return Container(
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
      ),
      child: Column(
        children: [
          _BillingRow(
            title: 'Current plan',
            trailingText: 'Basic',
            onTap: _openPlans,
          ),
          _rowDivider(),
          _BillingRow(
            title: 'Payment method',
            trailingText: 'Visa •••• 4242',
            onTap: () {},
          ),
          _rowDivider(),
          _BillingRow(
            title: 'Billing history',
            onTap: () {},
          ),
        ],
      ),
    );
  }

  Widget _buildTransactionsCard() {
    return Obx(() {
      final txList = _walletCtrl.ledgerItems;
      return Container(
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(24),
          border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
        ),
        child: txList.isEmpty
            ? Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 18),
                child: Text(
                  'No credit transactions yet',
                  style: AppText.inter(
                    size: 14,
                    color: AppColors.textMuted,
                  ),
                ),
              )
            : Column(
                children: [
                  for (var i = 0; i < txList.length; i++) ...[
                    if (i > 0) _rowDivider(),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
                      child: Row(
                        children: [
                          Expanded(
                            child: Text(
                              txList[i].description,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: AppText.inter(
                                size: 14.5,
                                color: Colors.white,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Text(
                            '${txList[i].amount >= 0 ? '+' : ''}${txList[i].amount.toStringAsFixed(0)} Cr',
                            style: AppText.inter(
                              size: 14.5,
                              color: txList[i].amount >= 0 ? const Color(0xFF10B981) : AppColors.textMuted,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ],
              ),
      );
    });
  }

  Widget _rowDivider() => Divider(
        height: 1,
        thickness: 1,
        color: Colors.white.withValues(alpha: 0.08),
      );
}

class _CreditPackCard extends StatelessWidget {
  const _CreditPackCard({
    required this.pack,
    required this.selected,
    required this.onTap,
  });

  final _CreditPack pack;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final inner = Container(
      width: double.infinity,
      padding: EdgeInsets.fromLTRB(14, pack.isPopular ? 22 : 16, 14, 16),
      decoration: BoxDecoration(
        color: const Color(0xFF1E1E20),
        borderRadius: BorderRadius.circular(18.5),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            pack.creditsLabel,
            style: AppText.inter(
              size: 22,
              weight: FontWeight.w700,
              color: Colors.white,
              height: 1.15,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            'credits',
            style: AppText.inter(
              size: 12.5,
              color: AppColors.textMuted,
            ),
          ),
          const SizedBox(height: 10),
          Text(
            pack.priceLabel,
            style: AppText.inter(
              size: 15,
              weight: FontWeight.w600,
              color: Colors.white,
            ),
          ),
        ],
      ),
    );

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Stack(
        clipBehavior: Clip.none,
        alignment: Alignment.topCenter,
        children: [
          Container(
            margin: EdgeInsets.only(top: pack.isPopular ? 10 : 0),
            padding: EdgeInsets.all(selected ? 1.5 : 1.0),
            decoration: BoxDecoration(
              gradient: selected ? AppGradients.brand : null,
              border: selected
                  ? null
                  : Border.all(color: Colors.white.withValues(alpha: 0.10)),
              borderRadius: BorderRadius.circular(20),
            ),
            child: inner,
          ),
          if (pack.isPopular)
            Positioned(
              top: 0,
              child: BrandPill(
                radius: 100,
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 3,
                  ),
                  child: Text(
                    'Popular',
                    style: AppText.inter(
                      size: 11,
                      weight: FontWeight.w600,
                      color: Colors.black,
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _BillingRow extends StatelessWidget {
  const _BillingRow({
    required this.title,
    this.trailingText,
    required this.onTap,
  });

  final String title;
  final String? trailingText;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
        child: Row(
          children: [
            Expanded(
              child: Text(
                title,
                style: AppText.inter(
                  size: 15,
                  color: Colors.white,
                ),
              ),
            ),
            if (trailingText != null) ...[
              Text(
                trailingText!,
                style: AppText.inter(
                  size: 14,
                  color: AppColors.textMuted,
                ),
              ),
              const SizedBox(width: 6),
            ],
            Icon(
              Icons.chevron_right_rounded,
              size: 20,
              color: Colors.white.withValues(alpha: 0.7),
            ),
          ],
        ),
      ),
    );
  }
}
