import 'package:flutter/material.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text_styles.dart';
import '../../core/widgets/section_card.dart';

class SupportHelpScreen extends StatelessWidget {
  const SupportHelpScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Support & Help Center')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          SectionCard(
            padding: EdgeInsets.zero,
            child: Material(
              type: MaterialType.transparency,
              borderRadius: BorderRadius.circular(16),
              clipBehavior: Clip.antiAlias,
              child: Column(
                children: [
                  ListTile(
                    leading: const Icon(
                      Icons.call_outlined,
                      color: AppColors.primary,
                    ),
                    title: const Text(
                      'Call Support',
                      style: AppTextStyles.body,
                    ),
                    subtitle: const Text(
                      '+234 800 000 0000',
                      style: AppTextStyles.bodyMuted,
                    ),
                    onTap: () {},
                  ),
                  const Divider(height: 1),
                  ListTile(
                    leading: const Icon(
                      Icons.email_outlined,
                      color: AppColors.primary,
                    ),
                    title: const Text(
                      'Email Support',
                      style: AppTextStyles.body,
                    ),
                    subtitle: const Text(
                      'support@mymorexpress.com',
                      style: AppTextStyles.bodyMuted,
                    ),
                    onTap: () {},
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 20),
          const Text('Frequently Asked Questions', style: AppTextStyles.h3),
          const SizedBox(height: 10),
          SectionCard(
            padding: EdgeInsets.zero,
            child: Material(
              type: MaterialType.transparency,
              borderRadius: BorderRadius.circular(16),
              clipBehavior: Clip.antiAlias,
              child: const Column(
                children: [
                  _FaqTile(
                    question: 'How do I get paid?',
                    answer:
                        'Cash you collect on delivery goes straight into your Cash at Hand balance. Bonuses and reconciled transfers are added to your wallet after admin confirmation.',
                  ),
                  Divider(height: 1),
                  _FaqTile(
                    question: 'What if a customer pays by transfer?',
                    answer:
                        'Transfers are confirmed by the payment provider or admin. Wait for the order to show payment received.',
                  ),
                  Divider(height: 1),
                  _FaqTile(
                    question: 'How do I report an issue with an order?',
                    answer:
                        'Use Call Support or Support tickets above and reference the order number shown on the order screen.',
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _FaqTile extends StatelessWidget {
  const _FaqTile({required this.question, required this.answer});

  final String question;
  final String answer;

  @override
  Widget build(BuildContext context) {
    return ExpansionTile(
      title: Text(
        question,
        style: AppTextStyles.body.copyWith(fontWeight: FontWeight.w600),
      ),
      childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
      expandedCrossAxisAlignment: CrossAxisAlignment.start,
      children: [Text(answer, style: AppTextStyles.bodyMuted)],
    );
  }
}
