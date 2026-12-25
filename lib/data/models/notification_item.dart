import '../../core/utils/json_map_extensions.dart';

class NotificationItem {
  const NotificationItem({
    required this.id,
    required this.title,
    required this.body,
    required this.createdAt,
    required this.read,
    this.orderId,
    this.status,
  });

  final String id;
  final String title;
  final String body;
  final DateTime createdAt;
  final bool read;

  /// The order this is about and its status at the time, used to open the
  /// right screen on tap.
  final String? orderId;
  final String? status;

  /// Laravel notifications carry their text inside `data`, not at the top
  /// level. Wallet rows have no title/message at all, so they get a label
  /// built from the amount instead of rendering as a blank row.
  factory NotificationItem.fromJson(Map<String, dynamic> json) {
    final data = json.mapOrEmpty('data');
    final amount = data.stringOrNull('amount');
    final isCredit = (data.stringOrNull('direction') ?? '') == 'in';

    return NotificationItem(
      id: json.stringOrNull('id') ?? '',
      title:
          data.stringOrNull('title') ??
          json.stringOrNull('title') ??
          (amount != null
              ? (isCredit ? 'Payment received' : 'Wallet debited')
              : 'Notification'),
      body:
          data.stringOrNull('message') ??
          json.stringOrNull('body') ??
          json.stringOrNull('message') ??
          (amount != null
              ? '₦$amount ${_reasonLabel(data.stringOrNull('reason'))}'.trim()
              : ''),
      createdAt: json.dateTimeOrNull('created_at') ?? DateTime.now(),
      read: json.boolOrFalse('read') || json.stringOrNull('read_at') != null,
      orderId: data.stringOrNull('order_id'),
      status: data.stringOrNull('status'),
    );
  }

  static String _reasonLabel(String? reason) {
    if (reason == null || reason.isEmpty) return '';
    return reason.replaceAll('_', ' ');
  }
}
