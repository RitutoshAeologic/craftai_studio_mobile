import 'package:flutter/material.dart';

import '../../../core/design/craft_theme.dart';
import '../../../shared/widgets/designer/common.dart';

enum LegalDocType { terms, privacy, refund }

class LegalSection {
  const LegalSection(this.heading, this.body);
  final String heading;
  final String body;
}

/// Dark-glass legal document page matching the CraftAI Studio UI theme for
/// Terms of Service, Privacy Policy, and Refund Policy.
class LegalInfoScreen extends StatelessWidget {
  const LegalInfoScreen({super.key, required this.type});

  final LegalDocType type;

  String get _title => switch (type) {
    LegalDocType.terms => 'Terms of Service',
    LegalDocType.privacy => 'Privacy Policy',
    LegalDocType.refund => 'Refund Policy',
  };

  List<LegalSection> get _sections => switch (type) {
    LegalDocType.terms => const [
      LegalSection(
        '1. Acceptance of terms',
        'By creating an account or using Craft AI Studio, you agree to these terms. If you do not agree, please do not use the app.',
      ),
      LegalSection(
        '2. Your account',
        'You are responsible for keeping your login details secure and for all activity under your account. You must be at least 13 years old to use the app.',
      ),
      LegalSection(
        '3. Credits and payments',
        'Generations use Craft AI credits. Purchased credits are non-transferable and expire 12 months after purchase. Prices may change with prior notice.',
      ),
      LegalSection(
        '4. Acceptable use',
        'Do not create content that is illegal, harmful, deceptive or that infringes the rights of others. We may suspend accounts that break these rules.',
      ),
      LegalSection(
        '5. Content ownership',
        'You own your prompts and, subject to your plan, the images and videos you generate. You give us a limited licence to process them to provide the service.',
      ),
      LegalSection(
        '6. Changes to these terms',
        'We may update these terms from time to time. Continued use after an update means you accept the revised terms.',
      ),
      LegalSection(
        '7. Contact',
        'Questions about these terms? Write to support@aeologic.com.',
      ),
    ],
    LegalDocType.privacy => const [
      LegalSection(
        '1. Information we collect',
        'Account details (name, email, phone), prompts and generated content, payment records, and basic device and usage data.',
      ),
      LegalSection(
        '2. How we use it',
        'To run and improve the app, process payments, provide support and keep the service secure.',
      ),
      LegalSection(
        '3. Your prompts and creations',
        'Your content is private to your account by default. We do not sell your data or use your creations for advertising.',
      ),
      LegalSection(
        '4. Sharing',
        'We share data only with trusted service providers, such as payment and cloud hosting partners, or when the law requires it.',
      ),
      LegalSection(
        '5. Data retention',
        'We keep your data while your account is active. You can delete your account and data anytime from Profile.',
      ),
      LegalSection(
        '6. Your rights',
        'You can access, correct, export or delete your personal data. Contact us to make a request.',
      ),
      LegalSection('7. Contact', 'support@aeologic.com'),
    ],
    LegalDocType.refund => const [
      LegalSection(
        '1. Failed generations',
        'If an AI generation fails due to a system or server error, your deducted Craft AI credits are automatically refunded to your account balance.',
      ),
      LegalSection(
        '2. Credit pack purchases',
        'Purchased credit packs are digital consumables and are generally non-refundable once credits have been used.',
      ),
      LegalSection(
        '3. Duplicate or accidental charges',
        'If you were charged twice or experienced a billing error, contact us within 7 days with your transaction ID for a full review.',
      ),
      LegalSection(
        '4. App Store & Google Play billing',
        'Purchases made through Google Play or Apple App Store are also subject to the respective store’s refund policies.',
      ),
      LegalSection(
        '5. Contact',
        'Need help with a refund or credit issue? Write to support@aeologic.com.',
      ),
    ],
  };

  @override
  Widget build(BuildContext context) {
    final padding = MediaQuery.paddingOf(context);
    final headerTop = padding.top + 8;

    return Scaffold(
      backgroundColor: AppColors.background,
      body: Stack(
        children: [
          GlowBackground(dy: headerTop - 49),
          SafeArea(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
                  child: Row(
                    children: [
                      const AppBackButton(),
                      Expanded(
                        child: Text(
                          _title,
                          textAlign: TextAlign.center,
                          style: AppText.inter(
                            size: 19,
                            weight: FontWeight.w700,
                          ),
                        ),
                      ),
                      const SizedBox(width: 44),
                    ],
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  child: Text(
                    'Last updated: 1 December 2026',
                    style: AppText.inter(
                      size: 13,
                      color: AppColors.textMuted,
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                    child: Container(
                      decoration: BoxDecoration(
                        color: AppColors.surface,
                        borderRadius: BorderRadius.circular(24),
                        border: Border.all(
                          color: Colors.white.withValues(alpha: 0.08),
                        ),
                      ),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(24),
                        child: ListView.separated(
                          padding: const EdgeInsets.all(20),
                          itemCount: _sections.length,
                          separatorBuilder: (_, __) =>
                              const SizedBox(height: 18),
                          itemBuilder: (_, i) {
                            final s = _sections[i];
                            return Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  s.heading,
                                  style: AppText.inter(
                                    size: 15,
                                    weight: FontWeight.w600,
                                  ),
                                ),
                                const SizedBox(height: 6),
                                Text(
                                  s.body,
                                  style: AppText.inter(
                                    size: 13.5,
                                    color: AppColors.textMuted,
                                    height: 1.45,
                                  ),
                                ),
                              ],
                            );
                          },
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
