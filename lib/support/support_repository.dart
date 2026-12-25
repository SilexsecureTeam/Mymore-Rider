import 'package:dio/dio.dart';

Map<String, dynamic> supportData(dynamic value) {
  for (var i = 0; i < 3 && value is Map && value['data'] is Map; i++) {
    value = value['data'];
  }
  return value is Map ? Map<String, dynamic>.from(value) : {};
}

List<dynamic> supportList(dynamic value) {
  for (var i = 0; i < 4 && value is Map; i++) {
    value = value['data'] ?? value['tickets'] ?? value['messages'];
  }
  return value is List ? value : [];
}

class SupportTicket {
  SupportTicket(
    this.id,
    this.subject,
    this.status,
    this.message,
    this.messages,
  );
  final String id, subject, status, message;
  final List<SupportMessage> messages;
  factory SupportTicket.fromJson(dynamic json) {
    var data = supportData(json);
    if (data['ticket'] is Map) data = Map<String, dynamic>.from(data['ticket']);
    return SupportTicket(
      '${data['id'] ?? ''}',
      '${data['subject'] ?? 'Support ticket'}',
      '${data['status'] ?? 'Open'}',
      '${data['message'] ?? data['description'] ?? ''}',
      supportList(data['messages'] ?? data['replies'])
          .whereType<Map>()
          .map(
            (m) => SupportMessage(
              '${m['message'] ?? m['body'] ?? m['content'] ?? ''}',
              '${(m['sender'] is Map ? m['sender']['name'] : null) ?? (m['user'] is Map ? m['user']['name'] : null) ?? m['sender_type'] ?? 'Message'}',
            ),
          )
          .where((m) => m.text.isNotEmpty)
          .toList(),
    );
  }
}

class SupportMessage {
  const SupportMessage(this.text, this.sender);
  final String text, sender;
}

class SupportRepository {
  SupportRepository(this.dio, this.role);
  final Dio dio;
  final String role;
  String get path => '/$role/support/tickets';
  void _check(dynamic data) {
    if (data is! Map || data['success'] == false) {
      throw StateError('Support request was not accepted.');
    }
  }

  Future<List<SupportTicket>> list({int page = 1}) async {
    final response = await dio.get(
      path,
      queryParameters: {'page': page, 'per_page': 20},
    );
    if (response.data is Map && response.data['success'] == false) {
      _check(response.data);
    }
    return supportList(
      response.data,
    ).map(SupportTicket.fromJson).where((t) => t.id.isNotEmpty).toList();
  }

  Future<SupportTicket> get(String id) async {
    final response = await dio.get('$path/${Uri.encodeComponent(id)}');
    _check(response.data);
    final ticket = SupportTicket.fromJson(response.data);
    if (ticket.id != id) {
      throw StateError('Could not read this support ticket.');
    }
    return ticket;
  }

  Future<SupportTicket> create(
    String subject,
    String message, {
    String? bookingId,
  }) async {
    final response = await dio.post(
      path,
      data: {
        'subject': subject.trim(),
        'message': message.trim(),
        'category': 'Delivery',
        'priority': 'medium',
        if (bookingId != null && bookingId.isNotEmpty) 'booking_id': bookingId,
      },
    );
    _check(response.data);
    final ticket = SupportTicket.fromJson(response.data);
    if (ticket.id.isEmpty) {
      throw StateError(
        'The server did not return a ticket ID. Refresh your tickets before retrying.',
      );
    }
    return ticket;
  }

  Future<void> reply(String id, String message) async {
    final response = await dio.post(
      '$path/${Uri.encodeComponent(id)}/reply',
      data: {'message': message.trim()},
    );
    _check(response.data);
  }
}
