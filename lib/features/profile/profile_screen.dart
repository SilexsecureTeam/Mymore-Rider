import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text_styles.dart';
import '../../core/widgets/rider_avatar.dart';
import '../../core/widgets/section_card.dart';
import '../../core/widgets/status_pill.dart';
import '../auth/auth_controller.dart';
import '../home/availability_controller.dart';
import '../shell/app_shell.dart';

const _cardPadding = EdgeInsets.all(14);

class ProfileScreen extends ConsumerWidget {
  const ProfileScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final rider = ref.watch(authControllerProvider).session?.rider;
    final available = ref.watch(availabilityControllerProvider);

    return Scaffold(
      appBar: AppBar(
        automaticallyImplyLeading: false,
        titleSpacing: 4,
        title: InkWell(
          onTap: () => context.goNamed('home'),
          borderRadius: BorderRadius.circular(8),
          child: const Padding(
            padding: EdgeInsets.symmetric(horizontal: 4, vertical: 6),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.chevron_left, color: AppColors.textPrimary),
                Text('Back', style: AppTextStyles.h3),
              ],
            ),
          ),
        ),
      ),
      body: rider == null
          ? const SizedBox.shrink()
          : ListView(
              padding: const EdgeInsets.fromLTRB(
                16,
                4,
                16,
                kFloatingNavClearance,
              ),
              children: [
                SectionCard(
                  padding: const EdgeInsets.symmetric(
                    vertical: 20,
                    horizontal: 16,
                  ),
                  child: Column(
                    children: [
                      Stack(
                        clipBehavior: Clip.none,
                        children: [
                          RiderAvatar(initials: rider.initials, size: 84),
                          Positioned(
                            right: -2,
                            bottom: -2,
                            child: Container(
                              width: 24,
                              height: 24,
                              alignment: Alignment.center,
                              decoration: BoxDecoration(
                                color: AppColors.primary,
                                shape: BoxShape.circle,
                                border: Border.all(
                                  color: AppColors.surface,
                                  width: 2,
                                ),
                              ),
                              child: const Icon(
                                Icons.check,
                                size: 14,
                                color: Colors.white,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 14),
                      Text(
                        rider.name,
                        style: AppTextStyles.h1.copyWith(fontSize: 22),
                      ),
                      const SizedBox(height: 8),
                      StatusPill(
                        label: available ? 'Active' : 'Offline',
                        tone: available
                            ? StatusTone.success
                            : StatusTone.neutral,
                        icon: Icons.circle,
                      ),
                      const SizedBox(height: 10),
                      Text('ID: #${rider.id}', style: AppTextStyles.bodyMuted),
                      const SizedBox(height: 4),
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(
                            Icons.calendar_today_outlined,
                            size: 13,
                            color: AppColors.textSecondary,
                          ),
                          const SizedBox(width: 6),
                          Text(
                            'Member Since: ${DateFormat('MMM d, y').format(rider.memberSince)}',
                            style: AppTextStyles.bodyMuted,
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                const Text('Performance Overview', style: AppTextStyles.h3),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: _StatCard(
                        icon: Icons.local_shipping_outlined,
                        iconBg: AppColors.errorBg,
                        iconColor: AppColors.primary,
                        value: NumberFormat.decimalPattern().format(
                          rider.totalDeliveries,
                        ),
                        label: 'TOTAL DELIVERIES',
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: _StatCard(
                        icon: Icons.star,
                        iconBg: AppColors.warningBg,
                        iconColor: AppColors.warning,
                        value: '${rider.rating}/5',
                        label: 'AVG RATING',
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                const Text('Vehicle Details', style: AppTextStyles.h3),
                const SizedBox(height: 8),
                SectionCard(
                  padding: _cardPadding,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          _IconChip(
                            icon: Icons.two_wheeler,
                            bg: AppColors.errorBg,
                            color: AppColors.primary,
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Text(
                                  'ACTIVE VEHICLE',
                                  style: AppTextStyles.label,
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  rider.vehicleName,
                                  style: AppTextStyles.h3,
                                ),
                                Text(
                                  '(${rider.vehicleEdition})',
                                  style: AppTextStyles.bodyMuted,
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Text(
                            'Plate Number',
                            style: AppTextStyles.bodyMuted,
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 5,
                            ),
                            decoration: BoxDecoration(
                              color: AppColors.background,
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Text(
                              rider.plateNumber,
                              style: AppTextStyles.body.copyWith(
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Text(
                            'Insurance Status',
                            style: AppTextStyles.bodyMuted,
                          ),
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                rider.insuranceVerified
                                    ? Icons.check_circle
                                    : Icons.error_outline,
                                size: 16,
                                color: rider.insuranceVerified
                                    ? AppColors.success
                                    : AppColors.warning,
                              ),
                              const SizedBox(width: 4),
                              Text(
                                rider.insuranceVerified
                                    ? 'Verified'
                                    : 'Pending',
                                style: TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w600,
                                  color: rider.insuranceVerified
                                      ? AppColors.success
                                      : AppColors.warning,
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                const Text('Manage Profile', style: AppTextStyles.h3),
                const SizedBox(height: 8),
                SectionCard(
                  padding: EdgeInsets.zero,
                  child: Material(
                    type: MaterialType.transparency,
                    borderRadius: BorderRadius.circular(16),
                    clipBehavior: Clip.antiAlias,
                    child: Column(
                      children: [
                        _MenuRow(
                          icon: Icons.person_outline,
                          label: 'Personal Details',
                          onTap: () =>
                              context.push('/profile/personal-details'),
                        ),
                        const Divider(height: 1),
                        _MenuRow(
                          icon: Icons.trending_up,
                          label: 'Performance Insights',
                          onTap: () =>
                              context.push('/profile/performance-insights'),
                        ),
                        const Divider(height: 1),
                        _MenuRow(
                          icon: Icons.help_outline,
                          label: 'Support & Help Center',
                          onTap: () => context.push('/profile/support'),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton.icon(
                    onPressed: () =>
                        ref.read(authControllerProvider.notifier).logout(),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.primaryDark,
                      minimumSize: const Size.fromHeight(50),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                    icon: const Icon(Icons.logout, size: 18),
                    label: const Text('Logout'),
                  ),
                ),
                const SizedBox(height: 8),
                SizedBox(
                  width: double.infinity,
                  child: TextButton.icon(
                    onPressed: () => _deleteAccount(context),
                    style: TextButton.styleFrom(
                      foregroundColor: AppColors.error,
                      minimumSize: const Size.fromHeight(48),
                    ),
                    icon: const Icon(Icons.delete_outline, size: 18),
                    label: const Text('Delete Account'),
                  ),
                ),
              ],
            ),
    );
  }
}

/// Account deletion happens on the web page, where the rider confirms with a
/// code sent to their email or phone. Nothing is deleted until then.
Future<void> _deleteAccount(BuildContext context) async {
  final go = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: const Text('Delete account?'),
      content: const Text(
        'This opens our account deletion page. You will confirm with a code '
        'sent to your email or phone, and nothing is deleted until you do.',
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(ctx).pop(false),
          child: const Text('Cancel'),
        ),
        TextButton(
          onPressed: () => Navigator.of(ctx).pop(true),
          child: const Text('Continue', style: TextStyle(color: Colors.red)),
        ),
      ],
    ),
  );
  if (go != true || !context.mounted) return;
  final opened = await launchUrl(
    Uri.parse('https://api.mymoreexpress.com/delete-account'),
    mode: LaunchMode.externalApplication,
  );
  if (!opened && context.mounted) {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Could not open the deletion page. Please try again.'),
      ),
    );
  }
}

class _StatCard extends StatelessWidget {
  const _StatCard({
    required this.icon,
    required this.iconBg,
    required this.iconColor,
    required this.value,
    required this.label,
  });

  final IconData icon;
  final Color iconBg;
  final Color iconColor;
  final String value;
  final String label;

  @override
  Widget build(BuildContext context) {
    return SectionCard(
      padding: _cardPadding,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _IconChip(icon: icon, bg: iconBg, color: iconColor),
          const SizedBox(height: 10),
          Text(value, style: AppTextStyles.h2),
          const SizedBox(height: 2),
          Text(label, style: AppTextStyles.label),
        ],
      ),
    );
  }
}

class _IconChip extends StatelessWidget {
  const _IconChip({required this.icon, required this.bg, required this.color});

  final IconData icon;
  final Color bg;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 38,
      height: 38,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Icon(icon, size: 19, color: color),
    );
  }
}

class _MenuRow extends StatelessWidget {
  const _MenuRow({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return ListTile(
      dense: true,
      visualDensity: const VisualDensity(vertical: -1),
      leading: Container(
        width: 34,
        height: 34,
        alignment: Alignment.center,
        decoration: const BoxDecoration(
          color: AppColors.background,
          shape: BoxShape.circle,
        ),
        child: Icon(icon, color: AppColors.textPrimary, size: 17),
      ),
      title: Text(label, style: AppTextStyles.body),
      trailing: const Icon(
        Icons.chevron_right,
        size: 18,
        color: AppColors.textSecondary,
      ),
      onTap: onTap,
    );
  }
}
