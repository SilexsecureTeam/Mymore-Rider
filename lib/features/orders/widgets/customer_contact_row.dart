import 'package:flutter/material.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../core/widgets/rider_avatar.dart';
import '../../../data/models/order.dart';
import 'contact_sheet.dart';

class CustomerContactRow extends StatelessWidget {
  const CustomerContactRow({
    super.key,
    required this.name,
    required this.roleLabel,
    required this.phone,
    required this.order,
  });

  final String name;
  final String phone;
  final String roleLabel;

  /// The order this contact belongs to — calls/messages go through the one
  /// DefComm room shared by this order's customer and rider, regardless of
  /// which stage (pickup/delivery) the contact card is shown on.
  final DeliveryOrder order;

  @override
  Widget build(BuildContext context) {
    final initials = name.trim().isEmpty
        ? '?'
        : name
              .trim()
              .split(RegExp(r'\s+'))
              .map((e) => e[0])
              .take(2)
              .join()
              .toUpperCase();

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () => _openSheet(context),
      child: Row(
        children: [
          RiderAvatar(initials: initials, size: 40),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(name, style: AppTextStyles.h3),
                Text(roleLabel, style: AppTextStyles.bodyMuted),
                Text(phone.isEmpty ? "Phone unavailable" : phone),
              ],
            ),
          ),
          _IconCircleButton(
            icon: Icons.call_outlined,
            onTap: () => _openSheet(context),
          ),
        ],
      ),
    );
  }

  void _openSheet(BuildContext context) => showContactSheet(
    context,
    order: order,
    name: name,
    phone: phone,
    roleLabel: roleLabel,
  );
}

class _IconCircleButton extends StatelessWidget {
  const _IconCircleButton({required this.icon, required this.onTap});

  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(20),
      child: Container(
        width: 38,
        height: 38,
        decoration: const BoxDecoration(
          color: AppColors.background,
          shape: BoxShape.circle,
        ),
        child: Icon(icon, size: 18, color: AppColors.primary),
      ),
    );
  }
}
