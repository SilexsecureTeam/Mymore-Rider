/// Defensive JSON parsing helpers.
///
/// Only the `login` response's `data.token` field is confirmed against the
/// live API contract — every other response shape in this app is a
/// best-effort guess. These helpers make every model's `fromJson` tolerant
/// of missing keys, wrong types, or numbers/booleans arriving as strings,
/// so an unexpected backend shape degrades to a sensible default (empty
/// string / zero / null) instead of throwing and crashing a screen.
extension JsonMapX on Map<String, dynamic> {
  String stringOrEmpty(String key) {
    final value = this[key];
    if (value == null) return '';
    return value.toString();
  }

  String? stringOrNull(String key) {
    final value = this[key];
    if (value == null) return null;
    final str = value.toString();
    return str.isEmpty ? null : str;
  }

  double doubleOrZero(String key) {
    final value = this[key];
    if (value is num) return value.toDouble();
    if (value is String) return double.tryParse(value) ?? 0;
    return 0;
  }

  double? doubleOrNull(String key) {
    final value = this[key];
    if (value is num) return value.toDouble();
    if (value is String) return double.tryParse(value);
    return null;
  }

  int? intOrNull(String key) {
    final value = this[key];
    if (value is num) return value.toInt();
    if (value is String) return int.tryParse(value);
    return null;
  }

  int intOrZero(String key) {
    final value = this[key];
    if (value is num) return value.toInt();
    if (value is String)
      return int.tryParse(value) ?? (double.tryParse(value)?.toInt() ?? 0);
    return 0;
  }

  bool boolOrFalse(String key) {
    final value = this[key];
    if (value is bool) return value;
    if (value is num) return value != 0;
    if (value is String) {
      final normalized = value.trim().toLowerCase();
      return normalized == 'true' || normalized == '1' || normalized == 'yes';
    }
    return false;
  }

  DateTime? dateTimeOrNull(String key) {
    final value = this[key];
    if (value == null) return null;
    if (value is DateTime) return value;
    return DateTime.tryParse(value.toString());
  }

  List<T> listOrEmpty<T>(String key, T Function(Map<String, dynamic>) mapper) {
    final value = this[key];
    if (value is! List) return const [];
    return value
        .whereType<Map>()
        .map((e) => mapper(Map<String, dynamic>.from(e)))
        .toList();
  }

  Map<String, dynamic> mapOrEmpty(String key) {
    final value = this[key];
    if (value is Map) return Map<String, dynamic>.from(value);
    return const {};
  }
}

/// Every documented response *except* login's token field is unconfirmed, so
/// every model's `fromJson` runs its input through this first: if the
/// payload arrived wrapped as `{ "data": { ... } }` (the common Laravel API
/// resource envelope), unwrap it; otherwise treat the payload itself as the
/// record.
Map<String, dynamic> unwrapData(Map<String, dynamic> json) {
  final data = json['data'];
  if (data is Map) return Map<String, dynamic>.from(data);
  return json;
}
