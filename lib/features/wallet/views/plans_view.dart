import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';

import '../../../core/design/craft_theme.dart';
import '../../../shared/widgets/designer/common.dart';
import '../../../shared/widgets/designer/top_notification.dart';

class _PlanOption {
  const _PlanOption({
    required this.name,
    required this.price,
    required this.period,
    required this.features,
    this.badge,
    this.isCurrent = false,
  });

  final String name;
  final String price;
  final String period;
  final List<String> features;
  final String? badge;
  final bool isCurrent;
}

/// UI screen for **Profile — Plans** (`Choose a Plan`), styled with the app's
/// dark glass theme, brand gradient selection border, and `BrandPill` CTA.
class PlansView extends StatefulWidget {
  const PlansView({super.key});

  @override
  State<PlansView> createState() => _PlansViewState();
}

class _PlansViewState extends State<PlansView> {
  static const List<_PlanOption> _plans = [
    _PlanOption(
      name: 'Basic',
      price: 'Free',
      period: '/ month',
      badge: 'Current',
      isCurrent: true,
      features: [
        '240 credits / month',
        'Images up to 2K',
        'Standard queue',
      ],
    ),
    _PlanOption(
      name: 'Pro',
      price: '\$12',
      period: '/ month',
      badge: 'Popular',
      features: [
        '1,500 credits / month',
        '4K images and HD video',
        'Priority queue',
      ],
    ),
    _PlanOption(
      name: 'Studio',
      price: '\$29',
      period: '/ month',
      features: [
        '5,000 credits / month',
        'Commercial usage licence',
        'Early access to new models',
      ],
    ),
  ];

  int _selectedPlanIndex = 1;

  String get _ctaLabel {
    final plan = _plans[_selectedPlanIndex];
    if (plan.isCurrent) return 'Current Plan';
    return 'Upgrade to ${plan.name}';
  }

  void _onActionTap() {
    final plan = _plans[_selectedPlanIndex];
    TopNotification.show(
      context,
      plan.isCurrent
          ? 'You are already on the ${plan.name} plan'
          : 'Selected ${plan.name} (${plan.price} ${plan.period})',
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
                          'Choose a Plan',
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
                    padding: const EdgeInsets.fromLTRB(20, 6, 20, 20),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(
                          'Pick the plan that fits how you create. Upgrade or cancel anytime.',
                          style: AppText.inter(
                            size: 14,
                            color: AppColors.textMuted,
                            height: 1.4,
                          ),
                        ),
                        const SizedBox(height: 18),
                        for (var i = 0; i < _plans.length; i++) ...[
                          if (i > 0) const SizedBox(height: 14),
                          _PlanCard(
                            plan: _plans[i],
                            selected: _selectedPlanIndex == i,
                            onTap: () => setState(() => _selectedPlanIndex = i),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
                  child: Semantics(
                    button: true,
                    label: _ctaLabel,
                    child: GestureDetector(
                      onTap: _onActionTap,
                      child: SizedBox(
                        height: 56,
                        child: BrandPill(
                          radius: 100,
                          child: Center(
                            child: Text(
                              _ctaLabel,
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
}

class _PlanCard extends StatelessWidget {
  const _PlanCard({
    required this.plan,
    required this.selected,
    required this.onTap,
  });

  final _PlanOption plan;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final inner = Container(
      padding: const EdgeInsets.fromLTRB(20, 18, 20, 18),
      decoration: BoxDecoration(
        color: const Color(0xFF1E1E20),
        borderRadius: BorderRadius.circular(22.5),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(
                plan.name,
                style: AppText.inter(
                  size: 16,
                  weight: FontWeight.w600,
                  color: Colors.white,
                ),
              ),
              const Spacer(),
              if (plan.badge != null)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.10),
                    borderRadius: BorderRadius.circular(100),
                    border: Border.all(
                      color: Colors.white.withValues(alpha: 0.08),
                    ),
                  ),
                  child: Text(
                    plan.badge!,
                    style: AppText.inter(
                      size: 11.5,
                      weight: FontWeight.w500,
                      color: Colors.white.withValues(alpha: 0.85),
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              Text(
                plan.price,
                style: AppText.inter(
                  size: 28,
                  weight: FontWeight.w700,
                  color: Colors.white,
                  height: 1.1,
                ),
              ),
              const SizedBox(width: 6),
              Text(
                plan.period,
                style: AppText.inter(
                  size: 14,
                  color: AppColors.textMuted,
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          for (var i = 0; i < plan.features.length; i++) ...[
            if (i > 0) const SizedBox(height: 8),
            Row(
              children: [
                const Icon(
                  Icons.check_rounded,
                  size: 16,
                  color: AppColors.brandPink,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    plan.features[i],
                    style: AppText.inter(
                      size: 13.5,
                      color: Colors.white.withValues(alpha: 0.78),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Container(
        padding: EdgeInsets.all(selected ? 1.5 : 1.0),
        decoration: BoxDecoration(
          gradient: selected ? AppGradients.brand : null,
          border: selected
              ? null
              : Border.all(color: Colors.white.withValues(alpha: 0.10)),
          borderRadius: BorderRadius.circular(24),
        ),
        child: inner,
      ),
    );
  }
}
