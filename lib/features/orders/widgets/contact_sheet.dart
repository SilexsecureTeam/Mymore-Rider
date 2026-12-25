import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../../core/config/app_config.dart';
import '../../../core/theme/app_colors.dart';
import '../../../data/models/order.dart';

const _sheetGrey = Color(0xFFEFF0EF);
const _actionGrey = Color(0xFFEFEFEF);

/// Bolt-style contact sheet for the order's sender or receiver: chat,
/// in-app call and phone call (sender only: the in-app room is shared by
/// the sender and rider, so the receiver is reached by phone), then the address and order number.
Future<void> showContactSheet(
  BuildContext context, {
  required DeliveryOrder order,
  required String name,
  required String phone,
  required String roleLabel,
}) {
  final router = GoRouter.of(context);
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: _sheetGrey,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
    ),
    clipBehavior: Clip.antiAlias,
    builder: (_) => _ContactSheet(
      order: order,
      name: name,
      phone: phone,
      roleLabel: roleLabel,
      router: router,
    ),
  );
}

class _ContactSheet extends StatelessWidget {
  const _ContactSheet({
    required this.order,
    required this.name,
    required this.phone,
    required this.roleLabel,
    required this.router,
  });

  final DeliveryOrder order;
  final String name;
  final String phone;
  final String roleLabel;
  final GoRouter router;

  String get _displayName => name.trim().isEmpty ? roleLabel : name.trim();
  String get _role => roleLabel.toLowerCase();
  bool get _isSender => _role == 'sender';

  String get _initials {
    final parts = name.trim().split(RegExp(r'\s+')).where((p) => p.isNotEmpty);
    if (parts.isEmpty) return '?';
    return parts.map((p) => p[0]).take(2).join().toUpperCase();
  }

  /// International format so the dialer never guesses the country.
  String get _dialable {
    final cleaned = phone.replaceAll(RegExp(r'[^\d+]'), '');
    if (cleaned.startsWith('0') && cleaned.length == 11) {
      return '+234${cleaned.substring(1)}';
    }
    if (cleaned.startsWith('234')) return '+$cleaned';
    return cleaned;
  }

  void _open(BuildContext context, String route) {
    Navigator.pop(context);
    router.push(route, extra: order);
  }

  Future<void> _callPhone(BuildContext context) async {
    final number = _dialable;
    var opened = false;
    try {
      opened = await launchUrl(Uri(scheme: 'tel', path: number));
    } catch (_) {}
    if (!context.mounted) return;
    if (opened) {
      Navigator.pop(context);
      return;
    }
    await showDialog<void>(
      context: context,
      builder: (dialog) => AlertDialog(
        title: const Text('Calling unavailable'),
        content: Text(number),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialog),
            child: const Text('Close'),
          ),
          TextButton(
            onPressed: () {
              Clipboard.setData(ClipboardData(text: number));
              Navigator.pop(dialog);
            },
            child: const Text('Copy number'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final hasPhone = phone.trim().isNotEmpty;
    return ConstrainedBox(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.sizeOf(context).height * 0.9,
      ),
      child: SingleChildScrollView(
        padding: EdgeInsets.only(
          bottom: 16 + MediaQuery.paddingOf(context).bottom,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            _WhiteCard(
              topFlat: true,
              child: Column(
                children: [
                  const SizedBox(height: 10),
                  Container(
                    width: 44,
                    height: 5,
                    decoration: BoxDecoration(
                      color: const Color(0xFFD6D6D6),
                      borderRadius: BorderRadius.circular(3),
                    ),
                  ),
                  Align(
                    alignment: Alignment.centerRight,
                    child: Padding(
                      padding: const EdgeInsets.only(right: 16),
                      child: _CloseButton(onTap: () => Navigator.pop(context)),
                    ),
                  ),
                  Container(
                    width: 140,
                    height: 140,
                    padding: const EdgeInsets.all(5),
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: const Color(0xFFE2E2E2),
                        width: 3,
                      ),
                    ),
                    child: CircleAvatar(
                      backgroundColor: AppColors.primary,
                      child: Text(
                        _initials,
                        style: const TextStyle(
                          fontSize: 44,
                          fontWeight: FontWeight.w700,
                          color: Colors.white,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 22),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 24),
                    child: Text(
                      _displayName,
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        fontSize: 28,
                        fontWeight: FontWeight.w700,
                        color: AppColors.textPrimary,
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    hasPhone ? '$roleLabel  •  ${phone.trim()}' : roleLabel,
                    style: const TextStyle(
                      fontSize: 17,
                      color: AppColors.textSecondary,
                    ),
                  ),
                  const SizedBox(height: 28),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        if (_isSender) ...[
                          _ContactAction(
                            icon: Icons.chat_bubble,
                            dots: true,
                            label: 'Chat with\n$_role',
                            onTap: AppConfig.inAppCallsEnabled
                                ? () => _open(context, '/order/chat')
                                : null,
                          ),
                          _ContactAction(
                            icon: Icons.wifi_calling_3,
                            label: 'Call $_role\nin-app',
                            onTap: AppConfig.inAppCallsEnabled
                                ? () => _open(context, '/order/call')
                                : null,
                          ),
                        ],
                        _ContactAction(
                          icon: Icons.call,
                          label: 'Call $_role\nby phone',
                          onTap: hasPhone ? () => _callPhone(context) : null,
                          disabledNote: 'No number',
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 28),
                ],
              ),
            ),
            const SizedBox(height: 12),
            _WhiteCard(
              child: Column(
                children: [
                  _DetailRow(
                    icon: _isSender
                        ? Icons.storefront_outlined
                        : Icons.location_on_outlined,
                    iconColor: _isSender ? AppColors.primary : AppColors.error,
                    title: _isSender ? 'Pickup address' : 'Drop-off address',
                    body: _isSender
                        ? order.pickupAddress
                        : order.dropoffAddress,
                  ),
                  const Divider(height: 1, indent: 24, endIndent: 24),
                  _DetailRow(
                    icon: Icons.receipt_long_outlined,
                    iconColor: AppColors.textPrimary,
                    title: 'Order number',
                    body: order.parcelCode,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _WhiteCard extends StatelessWidget {
  const _WhiteCard({required this.child, this.topFlat = false});

  final Widget child;
  final bool topFlat;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: topFlat
            ? const BorderRadius.vertical(bottom: Radius.circular(28))
            : BorderRadius.circular(28),
      ),
      child: child,
    );
  }
}

class _CloseButton extends StatelessWidget {
  const _CloseButton({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: 'Close',
      child: Material(
        color: const Color(0xFFE3E3E3),
        shape: const CircleBorder(),
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: onTap,
          child: const SizedBox(
            width: 48,
            height: 48,
            child: Icon(Icons.close, size: 26, color: AppColors.textPrimary),
          ),
        ),
      ),
    );
  }
}

class _ContactAction extends StatelessWidget {
  const _ContactAction({
    required this.icon,
    required this.label,
    required this.onTap,
    this.dots = false,
    this.disabledNote = 'Coming soon',
  });

  final IconData icon;
  final String label;
  final VoidCallback? onTap;
  final bool dots;
  final String disabledNote;

  @override
  Widget build(BuildContext context) {
    final enabled = onTap != null;
    return Expanded(
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Opacity(
          opacity: enabled ? 1 : 0.4,
          child: Column(
            children: [
              Container(
                width: 88,
                height: 88,
                decoration: const BoxDecoration(
                  color: _actionGrey,
                  shape: BoxShape.circle,
                ),
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    Icon(icon, size: 30, color: AppColors.textPrimary),
                    if (dots)
                      const Padding(
                        padding: EdgeInsets.only(bottom: 3),
                        child: Icon(
                          Icons.more_horiz,
                          size: 20,
                          color: Colors.white,
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              Text(
                label,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 16,
                  height: 1.3,
                  color: AppColors.textPrimary,
                ),
              ),
              if (!enabled) ...[
                const SizedBox(height: 2),
                Text(
                  disabledNote,
                  style: const TextStyle(
                    fontSize: 12,
                    color: AppColors.textSecondary,
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _DetailRow extends StatelessWidget {
  const _DetailRow({
    required this.icon,
    required this.iconColor,
    required this.title,
    required this.body,
  });

  final IconData icon;
  final Color iconColor;
  final String title;
  final String body;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 20, 24, 20),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 52,
            height: 52,
            decoration: const BoxDecoration(
              color: _sheetGrey,
              shape: BoxShape.circle,
            ),
            child: Icon(icon, size: 26, color: iconColor),
          ),
          const SizedBox(width: 18),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    fontSize: 19,
                    fontWeight: FontWeight.w700,
                    color: AppColors.textPrimary,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  body.trim().isEmpty ? '—' : body,
                  style: const TextStyle(
                    fontSize: 16,
                    height: 1.4,
                    color: AppColors.textSecondary,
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
