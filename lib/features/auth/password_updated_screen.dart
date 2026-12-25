import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../core/theme/app_text_styles.dart';
import '../../core/widgets/primary_button.dart';
import '../../core/widgets/success_check_icon.dart';

class PasswordUpdatedScreen extends StatelessWidget {
  const PasswordUpdatedScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 28),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const SuccessCheckIcon(),
              const SizedBox(height: 20),
              const Text('Password Updated', style: AppTextStyles.h2),
              const Spacer(),
              PrimaryButton(label: 'Done', onPressed: () => context.pop()),
              const SizedBox(height: 24),
            ],
          ),
        ),
      ),
    );
  }
}
