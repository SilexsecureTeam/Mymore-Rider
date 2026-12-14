import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text_styles.dart';
import '../../core/utils/formatters.dart';
import '../../core/widgets/app_text_field.dart';
import '../../core/widgets/primary_button.dart';
import '../../core/widgets/section_card.dart';
import '../../core/widgets/status_pill.dart';
import '../../data/models/withdrawal.dart';
import '../../data/providers.dart';
import 'wallet_providers.dart';

class WithdrawalScreen extends ConsumerStatefulWidget {
  const WithdrawalScreen({super.key});

  @override
  ConsumerState<WithdrawalScreen> createState() => _WithdrawalScreenState();
}

class _WithdrawalScreenState extends ConsumerState<WithdrawalScreen> {
  final _formKey = GlobalKey<FormState>();
  final _amountController = TextEditingController();
  final _bankNameController = TextEditingController();
  final _accountNumberController = TextEditingController();
  bool _submitting = false;
  String? _error;

  @override
  void dispose() {
    _amountController.dispose();
    _bankNameController.dispose();
    _accountNumberController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    setState(() {
      _submitting = true;
      _error = null;
    });
    final amount = double.tryParse(_amountController.text.trim()) ?? 0;
    final accountNumber = _accountNumberController.text.trim();
    try {
      await ref
          .read(withdrawalRepositoryProvider)
          .requestWithdrawal(
            amount: amount,
            bankDetails: _bankNameController.text.trim(),
            bankAccount: accountNumber,
            bankLastFour: accountNumber.length >= 4
                ? accountNumber.substring(accountNumber.length - 4)
                : accountNumber,
          );
      if (!mounted) return;
      _amountController.clear();
      _bankNameController.clear();
      _accountNumberController.clear();
      ref.invalidate(withdrawalsProvider);
      ref.invalidate(walletSummaryProvider);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Withdrawal request submitted')),
      );
    } catch (e) {
      setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final withdrawals = ref.watch(withdrawalsProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('Withdraw')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          SectionCard(
            child: Form(
              key: _formKey,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('Request Withdrawal', style: AppTextStyles.h3),
                  const SizedBox(height: 14),
                  AppTextField(
                    label: 'AMOUNT',
                    hint: 'e.g. 5000',
                    controller: _amountController,
                    prefixIcon: Icons.payments_outlined,
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    textInputAction: TextInputAction.next,
                    validator: (v) {
                      final amount = double.tryParse((v ?? '').trim());
                      if (amount == null || amount <= 0)
                        return 'Enter a valid amount';
                      return null;
                    },
                  ),
                  const SizedBox(height: 14),
                  AppTextField(
                    label: 'BANK NAME',
                    hint: 'e.g. Wema Bank Plc',
                    controller: _bankNameController,
                    prefixIcon: Icons.account_balance_outlined,
                    textInputAction: TextInputAction.next,
                    validator: (v) => (v == null || v.trim().isEmpty)
                        ? 'Enter your bank name'
                        : null,
                  ),
                  const SizedBox(height: 14),
                  AppTextField(
                    label: 'ACCOUNT NUMBER',
                    hint: 'e.g. 0123456789',
                    controller: _accountNumberController,
                    prefixIcon: Icons.numbers_outlined,
                    keyboardType: TextInputType.number,
                    textInputAction: TextInputAction.done,
                    validator: (v) => (v == null || v.trim().length < 4)
                        ? 'Enter a valid account number'
                        : null,
                  ),
                  if (_error != null) ...[
                    const SizedBox(height: 10),
                    Text(
                      _error!,
                      style: const TextStyle(
                        color: AppColors.error,
                        fontSize: 13,
                      ),
                    ),
                  ],
                  const SizedBox(height: 18),
                  PrimaryButton(
                    label: 'Submit Request',
                    loading: _submitting,
                    onPressed: _submit,
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 20),
          const Text('Withdrawal History', style: AppTextStyles.h3),
          const SizedBox(height: 10),
          withdrawals.when(
            data: (items) {
              if (items.isEmpty) {
                return const SectionCard(
                  child: Text(
                    'No withdrawal requests yet.',
                    style: AppTextStyles.bodyMuted,
                  ),
                );
              }
              return Column(
                children: items
                    .map((w) => _WithdrawalTile(withdrawal: w))
                    .toList(),
              );
            },
            loading: () => const Padding(
              padding: EdgeInsets.symmetric(vertical: 24),
              child: Center(child: CircularProgressIndicator()),
            ),
            error: (e, st) => const SectionCard(
              child: Text(
                'Could not load withdrawal history',
                style: AppTextStyles.bodyMuted,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _WithdrawalTile extends StatelessWidget {
  const _WithdrawalTile({required this.withdrawal});

  final WithdrawalRequest withdrawal;

  @override
  Widget build(BuildContext context) {
    final status = withdrawal.status.toLowerCase();
    final tone = switch (status) {
      'approved' || 'completed' || 'success' => StatusTone.success,
      'rejected' || 'failed' => StatusTone.error,
      _ => StatusTone.warning,
    };

    return SectionCard(
      margin: const EdgeInsets.only(bottom: 10),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  AppFormatters.currency(withdrawal.amount),
                  style: AppTextStyles.h3,
                ),
                const SizedBox(height: 2),
                Text(
                  AppFormatters.time(withdrawal.createdAt),
                  style: AppTextStyles.bodyMuted,
                ),
              ],
            ),
          ),
          StatusPill(label: withdrawal.status, tone: tone),
        ],
      ),
    );
  }
}
