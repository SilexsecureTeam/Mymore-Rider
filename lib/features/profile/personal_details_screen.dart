import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text_styles.dart';
import '../../core/widgets/rider_avatar.dart';
import '../../core/widgets/section_card.dart';
import '../../core/push/push_token.dart';
import '../auth/auth_controller.dart';

class PersonalDetailsScreen extends ConsumerWidget {
  const PersonalDetailsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final rider = ref.watch(authControllerProvider).session?.rider;

    return Scaffold(
      appBar: AppBar(title: const Text('Personal Details')),
      body: rider == null
          ? const SizedBox.shrink()
          : RefreshIndicator(
              onRefresh: () =>
                  ref.read(authControllerProvider.notifier).refreshProfile(),
              child: ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  Center(
                    child: Column(
                      children: [
                        RiderAvatar(initials: rider.initials, size: 72),
                        const SizedBox(height: 12),
                        Text(rider.name, style: AppTextStyles.h2),
                      ],
                    ),
                  ),
                  const SizedBox(height: 24),
                  SectionCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _InfoRow(label: 'Rider ID', value: rider.id),
                        const Divider(height: 24),
                        _InfoRow(label: 'Username', value: rider.username),
                        const Divider(height: 24),
                        _InfoRow(label: 'Phone Number', value: rider.phone),
                        const Divider(height: 24),
                        _InfoRow(
                          label: 'Member Since',
                          value: DateFormat(
                            'MMM d, y',
                          ).format(rider.memberSince),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  SectionCard(
                    padding: EdgeInsets.zero,
                    child: Material(
                      type: MaterialType.transparency,
                      borderRadius: BorderRadius.circular(16),
                      clipBehavior: Clip.antiAlias,
                      child: ListTile(
                        leading: const Icon(
                          Icons.lock_outline,
                          color: AppColors.textPrimary,
                          size: 20,
                        ),
                        title: const Text(
                          'Change Password',
                          style: AppTextStyles.body,
                        ),
                        trailing: const Icon(
                          Icons.chevron_right,
                          color: AppColors.textSecondary,
                        ),
                        onTap: () => context.push('/change-password'),
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  const Padding(
                    padding: EdgeInsets.symmetric(horizontal: 4),
                    child: Text(
                      'Your personal details are managed by MyMore Xpress admin. Contact Support & Help Center to request a change.',
                      style: AppTextStyles.bodyMuted,
                    ),
                  ),
                  const SizedBox(height: 16),
                  const Text(
                    'Notification Preferences',
                    style: AppTextStyles.h3,
                  ),
                  const SizedBox(height: 8),
                  SectionCard(
                    padding: EdgeInsets.zero,
                    child: Column(
                      children: [
                        _PreferenceSwitch(
                          label: 'WhatsApp Updates',
                          value: rider.whatsappOptIn,
                          onChanged: (v) => ref
                              .read(authControllerProvider.notifier)
                              .updateNotificationPreferences(whatsappOptIn: v),
                        ),
                        const Divider(height: 1),
                        _PreferenceSwitch(
                          label: 'Email Updates',
                          value: rider.emailOptIn,
                          onChanged: (v) => ref
                              .read(authControllerProvider.notifier)
                              .updateNotificationPreferences(emailOptIn: v),
                        ),
                        const Divider(height: 1),
                        _PreferenceSwitch(
                          label: 'Push Notifications',
                          value: rider.pushOptIn,
                          onChanged: (v) => ref
                              .read(authControllerProvider.notifier)
                              .updateNotificationPreferences(pushOptIn: v),
                        ),
                        const _PushIdRow(),
                      ],
                    ),
                  ),
                ],
              ),
            ),
    );
  }
}

class _PreferenceSwitch extends StatelessWidget {
  const _PreferenceSwitch({
    required this.label,
    required this.value,
    required this.onChanged,
  });

  final String label;
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    return SwitchListTile(
      title: Text(label, style: AppTextStyles.body),
      value: value,
      activeThumbColor: AppColors.primary,
      onChanged: onChanged,
    );
  }
}

class _InfoRow extends StatelessWidget {
  const _InfoRow({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(label, style: AppTextStyles.bodyMuted),
        Text(
          value,
          style: AppTextStyles.body.copyWith(fontWeight: FontWeight.w600),
        ),
      ],
    );
  }
}

/// Shows this phone's FCM token so support can check it matches the one the
/// backend has stored for the rider. Tap to copy the full token.
class _PushIdRow extends ConsumerWidget {
  const _PushIdRow();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final token = ref.watch(pushTokenProvider);
    final shown = token == null || token.isEmpty
        ? 'Not registered'
        : '${token.substring(0, token.length < 12 ? token.length : 12)}…';
    return InkWell(
      onTap: token == null
          ? null
          : () {
              Clipboard.setData(ClipboardData(text: token));
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text('Push ID copied')),
              );
            },
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
        child: Text('Device push ID: $shown', style: AppTextStyles.bodyMuted),
      ),
    );
  }
}
