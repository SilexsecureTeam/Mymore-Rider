import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../core/theme/app_text_styles.dart';
import '../../core/widgets/primary_button.dart';
import '../../core/widgets/success_check_icon.dart';
import 'auth_controller.dart';

class IdentityVerifiedScreen extends ConsumerWidget {
  const IdentityVerifiedScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final rider = ref.watch(authControllerProvider).session?.rider;
    final firstName = (rider?.name ?? 'Rider').split(' ').first;

    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 28),
          child: Column(
            children: [
              const Spacer(),
              const SuccessCheckIcon(),
              const SizedBox(height: 18),
              const Text('Identity Verified', style: AppTextStyles.label),
              const SizedBox(height: 6),
              Text('Welcome $firstName!', style: AppTextStyles.h1),
              const Spacer(),
              PrimaryButton(
                label: 'Continue',
                onPressed: () => context.go('/home'),
              ),
              const SizedBox(height: 24),
            ],
          ),
        ),
      ),
    );
  }
}
