import 'dart:convert';

/// A one-time ticket to join the DefComm Meet room for an order's customer↔
/// rider call, returned by the main API's `/{role}/orders/{id}/call`.
class CallTicket {
  const CallTicket({
    required this.roomCode,
    required this.participantId,
    required this.name,
    required this.token,
  });

  factory CallTicket.fromJson(Map<String, dynamic> json) {
    // Accept a bare body or a `{data: {...}}` envelope, camel or snake case.
    final body = json['data'] is Map
        ? Map<String, dynamic>.from(json['data'] as Map)
        : json;
    String read(List<String> keys, [Map<dynamic, dynamic>? from]) {
      for (final key in keys) {
        final value = (from ?? body)[key];
        if (value is String || value is num) return value.toString();
      }
      return '';
    }

    final token = read(['token', 'sfu_token', 'access_token', 'sfuToken']);
    var claims = <dynamic, dynamic>{};
    try {
      claims =
          jsonDecode(
                utf8.decode(
                  base64Url.decode(base64Url.normalize(token.split('.')[1])),
                ),
              )
              as Map;
    } catch (_) {
      // Not a JWT; rely on the response fields.
    }
    var roomCode = read(['roomCode', 'room_code']);
    if (roomCode.isEmpty && body['room'] is Map) {
      roomCode = read(['code', 'room_code'], body['room'] as Map);
    }
    var participantId = read(['participantId', 'participant_id', 'identity']);
    if (participantId.isEmpty) participantId = read(['sub'], claims);
    var name = read(['name', 'display_name', 'participant_name']);
    if (name.isEmpty) name = read(['name'], claims);
    if (token.isEmpty || roomCode.isEmpty) {
      throw const FormatException('Call response has no token or room code');
    }
    return CallTicket(
      roomCode: roomCode,
      participantId: participantId,
      name: name,
      token: token,
    );
  }

  final String roomCode;
  final String participantId;
  final String name;

  /// Short-lived (5 minute) SFU JWT — fetch a fresh ticket rather than
  /// reusing this across a reconnect that happens later than that.
  final String token;
}
