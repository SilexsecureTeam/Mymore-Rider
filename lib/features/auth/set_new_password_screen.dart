import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text_styles.dart';
import '../../core/utils/validators.dart';
import '../../core/widgets/app_text_field.dart';
import '../../core/widgets/primary_button.dart';
import '../../core/widgets/success_check_icon.dart';
import 'auth_controller.dart';

/// Step 3 of the reset-password flow (`/forgot-password/reset`): sets a new
/// password via `POST /reset-password`, carrying the email + reset token
/// forward from [VerifyResetCodeScreen].
class SetNewPasswordScreen extends ConsumerStatefulWidget {
  const SetNewPasswordScreen({
    super.key,
    required this.email,
    required this.resetToken,
  });

  final String email;
  final String resetToken;

  @override
  ConsumerState<SetNewPasswordScreen> createState() =>
      _SetNewPasswordScreenState();
}

class _SetNewPasswordScreenState extends ConsumerState<SetNewPasswordScreen> {
  final _formKey = GlobalKey<FormState>();
  final _passwordController = TextEditingController();
  final _confirmController = TextEditingController();
  bool _submitting = false;
  bool _done = false;
  String? _error;

  @override
  void dispose() {
    _passwordController.dispose();
    _confirmController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    setState(() {
      _submitting = true;
      _error = null;
    });
    final ok = await ref
        .read(authControllerProvider.notifier)
        .resetPassword(
          email: widget.email,
          resetToken: widget.resetToken,
          password: _passwordController.text,
          passwordConfirmation: _confirmController.text,
        );
    if (!mounted) return;
    setState(() => _submitting = false);
    if (!ok) {
      setState(
        () => _error =
            ref.read(authControllerProvider).error ??
            'Could not reset password',
      );
      return;
    }
    setState(() => _done = true);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 28),
          child: _done ? _buildDoneState(context) : _buildFormState(),
        ),
      ),
    );
  }

  Widget _buildFormState() {
    return Form(
      key: _formKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SizedBox(height: 12),
          const Text('Set New Password', style: AppTextStyles.h1),
          const SizedBox(height: 8),
          const Text(
            'Choose a new password to keep your account secure.',
            style: AppTextStyles.bodyMuted,
          ),
          const SizedBox(height: 32),
          AppTextField(
            label: 'New Password',
            hint: 'Create new password',
            controller: _passwordController,
            obscure: true,
            textInputAction: TextInputAction.next,
            validator: Validators.newPassword,
          ),
          const Padding(
            padding: EdgeInsets.only(top: 6),
            child: Text(
              'At least 8 characters, include a number and a symbol',
              style: TextStyle(fontSize: 12, color: AppColors.textSecondary),
            ),
          ),
          const SizedBox(height: 16),
          AppTextField(
            label: 'Confirm New Password',
            hint: 'Confirm new password',
            controller: _confirmController,
            obscure: true,
            textInputAction: TextInputAction.done,
            validator: Validators.confirmPassword(
              () => _passwordController.text,
            ),
          ),
          if (_error != null) ...[
            const SizedBox(height: 8),
            Text(
              _error!,
              style: const TextStyle(color: AppColors.error, fontSize: 13),
            ),
          ],
          const SizedBox(height: 24),
          PrimaryButton(
            label: 'Reset Password',
            loading: _submitting,
            onPressed: _submit,
          ),
        ],
      ),
    );
  }

  Widget _buildDoneState(BuildContext context) {
    return Column(
      children: [
        const Spacer(),
        const SuccessCheckIcon(),
        const SizedBox(height: 20),
        const Text(
          'Password Reset',
          style: AppTextStyles.h2,
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: 8),
        const Text(
          'Your password has been updated. Sign in with your new password.',
          style: AppTextStyles.bodyMuted,
          textAlign: TextAlign.center,
        ),
        const Spacer(),
        PrimaryButton(
          label: 'Back to Login',
          onPressed: () => context.go('/login'),
        ),
        const SizedBox(height: 24),
      ],
    );
  }
}
