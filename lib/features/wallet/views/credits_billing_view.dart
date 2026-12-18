import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../../core/design/craft_theme.dart';
import '../../../core/routes/app_routes.dart';
import '../../../shared/widgets/designer/common.dart';
import '../../../shared/widgets/designer/top_notification.dart';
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

class _TransactionItem {
  const _TransactionItem({
    required this.title,
    required this.amount,
  });

  final String title;
  final String amount;
}

/// UI screen for **Profile — Credits & Billing**, styled with the app's dark
/// glass theme, gradient accents, and `BrandPill` actions.
class CreditsBillingView extends StatefulWidget {
  const CreditsBillingView({super.key});

  @override
  State<CreditsBillingView> createState() => _CreditsBillingViewState();
}

class _CreditsBillingViewState extends State<CreditsBillingView> {
  static const List<_CreditPack> _packs = [
    _CreditPack(creditsLabel: '100', priceLabel: '\$4.99'),
    _CreditPack(creditsLabel: '500', priceLabel: '\$19.99', isPopular: true),
    _CreditPack(creditsLabel: '1,500', priceLabel: '\$49.99'),
  ];

  static const List<_TransactionItem> _transactions = [
    _TransactionItem(title: '500 credits · 02 Dec', amount: '\$19.99'),
    _TransactionItem(title: '100 credits · 14 Nov', amount: '\$4.99'),
  ];

  int _selectedPackIndex = 1;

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
    final pack = _packs[_selectedPackIndex];
    TopNotification.show(
      context,
      'Selected ${pack.creditsLabel} credits (${pack.priceLabel})',
      kind: NotifyKind.info,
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
                        height: 58,
                        child: BrandPill(
                          radius: 100,
                          child: Center(
                            child: Text(
                              'Recharge Now',
                              style: AppText.inter(
                                size: 16,
                                weight: FontWeight.w600,
                                color: Colors.black,
                                letterSpacing: AppText.track(16),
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
                Text(
                  '240',
                  style: AppText.inter(
                    size: 40,
                    weight: FontWeight.w700,
                    color: Colors.white,
                    height: 1.1,
                  ),
                ),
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
            Row(
              children: [
                BrandPill(
                  radius: 100,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 5,
                    ),
                    child: Text(
                      'Basic Plan',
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
                    'Renews on 10 Jan 2027',
                    style: AppText.inter(
                      size: 13,
                      color: AppColors.textMuted,
                    ),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildCreditPackRow() {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        for (var i = 0; i < _packs.length; i++) ...[
          if (i > 0) const SizedBox(width: 6),
          Expanded(
            child: _CreditPackCard(
              pack: _packs[i],
              selected: _selectedPackIndex == i,
              onTap: () => setState(() => _selectedPackIndex = i),
            ),
          ),
        ],
      ],
    );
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
    return Container(
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
      ),
      child: Column(
        children: [
          for (var i = 0; i < _transactions.length; i++) ...[
            if (i > 0) _rowDivider(),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      _transactions[i].title,
                      style: AppText.inter(
                        size: 14.5,
                        color: Colors.white,
                      ),
                    ),
                  ),
                  Text(
                    _transactions[i].amount,
                    style: AppText.inter(
                      size: 14.5,
                      color: AppColors.textMuted,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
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
