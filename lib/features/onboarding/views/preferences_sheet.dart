import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../../core/design/craft_theme.dart';
import '../../../shared/widgets/designer/common.dart';
import '../../../shared/widgets/designer/top_notification.dart';
import '../controllers/onboarding_controller.dart';
import '../models/onboarding_options.dart';

/// In-app Content Preferences bottom sheet with Recent, Trending,
/// and a Religion sub-popup selector.
class PreferencesSheet extends StatelessWidget {
  const PreferencesSheet({super.key});

  static Future<void> show(BuildContext context) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => const PreferencesSheet(),
    );
  }

  static const List<String> _trendingTags = [
    'Festive',
    'Devotional',
    'Wedding',
    'Minimal',
    'Retro',
  ];

  @override
  Widget build(BuildContext context) {
    final onboarding = Get.isRegistered<OnboardingController>()
        ? Get.find<OnboardingController>()
        : Get.put(OnboardingController(), permanent: true);

    return Container(
      decoration: BoxDecoration(
        color: const Color(0xFF141720),
        borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
        border: Border.all(color: Colors.white.withValues(alpha: 0.12)),
      ),
      padding: EdgeInsets.fromLTRB(
        20,
        14,
        20,
        24 + MediaQuery.paddingOf(context).bottom,
      ),
      child: Obx(() {
        final recent = onboarding.recentPreferences;
        final activeFilter = onboarding.selectedFeedFilter.value;
        final rels = onboarding.religions;
        final specificRels = rels.where((r) => r != AppReligion.all).toList();
        final religionSummary = specificRels.isEmpty
            ? 'All'
            : specificRels.map((r) => r.label).join(', ');

        return Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.24),
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const SizedBox(height: 18),
            Text(
              'Preferences'.tr,
              style: AppText.inter(
                size: 20,
                weight: FontWeight.w600,
                color: Colors.white,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              'Customize templates & feed to match your taste.',
              style: AppText.inter(size: 13, color: AppColors.textMuted),
            ),
            const SizedBox(height: 18),
            if (recent.isNotEmpty) ...[
              Text(
                'Recent'.tr,
                style: AppText.inter(
                  size: 13,
                  weight: FontWeight.w600,
                  color: AppColors.textLabel,
                ),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final item in recent)
                    _PrefChip(
                      label: item,
                      selected: activeFilter == item.toLowerCase(),
                      onTap: () => onboarding.selectFeedPreference(item),
                    ),
                ],
              ),
              const SizedBox(height: 18),
            ],
            Text(
              'Trending'.tr,
              style: AppText.inter(
                size: 13,
                weight: FontWeight.w600,
                color: AppColors.textLabel,
              ),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final tag in _trendingTags)
                  _PrefChip(
                    label: tag.tr,
                    selected: activeFilter == tag.toLowerCase(),
                    onTap: () => onboarding.selectFeedPreference(tag),
                  ),
              ],
            ),
            const SizedBox(height: 20),
            Text(
              'Religion'.tr,
              style: AppText.inter(
                size: 13,
                weight: FontWeight.w600,
                color: AppColors.textLabel,
              ),
            ),
            const SizedBox(height: 8),
            GestureDetector(
              onTap: () => _openReligionPopup(context, onboarding),
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 14,
                ),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.06),
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(
                    color: Colors.white.withValues(alpha: 0.1),
                  ),
                ),
                child: Row(
                  children: [
                    const Icon(
                      Icons.auto_awesome_rounded,
                      color: Colors.white,
                      size: 18,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Religion & Cultural Templates',
                            style: AppText.inter(
                              size: 14,
                              weight: FontWeight.w500,
                              color: Colors.white,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            religionSummary,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: AppText.inter(
                              size: 12,
                              color: AppColors.textMuted,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const Icon(
                      Icons.chevron_right_rounded,
                      color: Colors.white70,
                    ),
                  ],
                ),
              ),
            ),
          ],
        );
      }),
    );
  }

  Future<void> _openReligionPopup(
    BuildContext context,
    OnboardingController onboarding,
  ) async {
    final initial = onboarding.religions.isEmpty
        ? <AppReligion>{AppReligion.all}
        : Set<AppReligion>.from(onboarding.religions);

    final chosen = await showDialog<Set<AppReligion>>(
      context: context,
      builder: (ctx) {
        final selected = Set<AppReligion>.from(initial);
        return StatefulBuilder(
          builder: (ctx, setModalState) {
            void toggle(AppReligion r) {
              setModalState(() {
                if (r == AppReligion.all) {
                  selected
                    ..clear()
                    ..add(AppReligion.all);
                } else {
                  selected.remove(AppReligion.all);
                  if (selected.contains(r)) {
                    selected.remove(r);
                    if (selected.isEmpty) selected.add(AppReligion.all);
                  } else {
                    selected.add(r);
                  }
                }
              });
            }

            return Dialog(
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
                      'Select Religion'.tr,
                      style: AppText.inter(
                        size: 18,
                        weight: FontWeight.w600,
                        color: Colors.white,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'Templates will be tailored to your selection.',
                      style: AppText.inter(
                        size: 12,
                        color: AppColors.textMuted,
                      ),
                    ),
                    const SizedBox(height: 16),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        for (final r in AppReligion.values)
                          _PrefChip(
                            label: r.label,
                            selected: selected.contains(r),
                            onTap: () => toggle(r),
                          ),
                      ],
                    ),
                    const SizedBox(height: 20),
                    GestureDetector(
                      onTap: () => Navigator.of(ctx).pop(selected),
                      child: SizedBox(
                        height: 46,
                        child: BrandPill(
                          child: Center(
                            child: Text(
                              'Apply'.tr,
                              style: AppText.inter(
                                size: 15,
                                weight: FontWeight.w600,
                                color: Colors.black,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );

    if (chosen != null) {
      await onboarding.setReligions(chosen);
      if (context.mounted) {
        TopNotification.info(context, 'Preferences updated');
      }
    }
  }
}

class _PrefChip extends StatelessWidget {
  const _PrefChip({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        decoration: BoxDecoration(
          color: selected ? Colors.white : Colors.white.withValues(alpha: 0.08),
          borderRadius: BorderRadius.circular(999),
          border: Border.all(
            color: selected
                ? Colors.white
                : Colors.white.withValues(alpha: 0.14),
          ),
        ),
        child: Text(
          label,
          style: AppText.inter(
            size: 13,
            weight: selected ? FontWeight.w600 : FontWeight.w400,
            color: selected ? Colors.black : Colors.white,
          ),
        ),
      ),
    );
  }
}
