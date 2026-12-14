import '../../core/utils/json_map_extensions.dart';

class Rider {
  const Rider({
    required this.id,
    required this.name,
    required this.username,
    required this.phone,
    required this.rating,
    required this.totalDeliveries,
    required this.memberSince,
    required this.vehicleName,
    required this.vehicleEdition,
    required this.plateNumber,
    required this.insuranceVerified,
    this.approved = true,
    this.online = true,
    this.email = '',
    this.address = '',
    this.whatsappNumber = '',
    this.whatsappOptIn = false,
    this.emailOptIn = false,
    this.pushOptIn = true,
  });

  final String id;
  final String name;
  final String username;
  final String phone;
  final double rating;
  final int totalDeliveries;
  final DateTime memberSince;
  final String vehicleName;
  final String vehicleEdition;
  final String plateNumber;
  final bool insuranceVerified;
  // Riders are admin-provisioned and must be explicitly approved before
  // they can go online/see orders — confirmed via a live 403 ("Your account
  // is pending approval") on `/availability` and `/orders/available` for an
  // otherwise fully phone-verified account.
  final bool approved;
  final bool online;

  /// Fields the real `/me` and `PUT /profile` endpoints expose that the
  /// original mockup-driven model didn't need.
  final String email;
  final String address;
  final String whatsappNumber;
  final bool whatsappOptIn;
  final bool emailOptIn;
  final bool pushOptIn;

  String get initials {
    final parts = name.trim().split(RegExp(r'\s+'));
    if (parts.length == 1) return parts.first.substring(0, 1).toUpperCase();
    return (parts.first.substring(0, 1) + parts.last.substring(0, 1))
        .toUpperCase();
  }

  Rider copyWith({
    bool? online,
    bool? whatsappOptIn,
    bool? emailOptIn,
    bool? pushOptIn,
  }) {
    return Rider(
      id: id,
      name: name,
      username: username,
      phone: phone,
      rating: rating,
      totalDeliveries: totalDeliveries,
      memberSince: memberSince,
      vehicleName: vehicleName,
      vehicleEdition: vehicleEdition,
      plateNumber: plateNumber,
      insuranceVerified: insuranceVerified,
      approved: approved,
      online: online ?? this.online,
      email: email,
      address: address,
      whatsappNumber: whatsappNumber,
      whatsappOptIn: whatsappOptIn ?? this.whatsappOptIn,
      emailOptIn: emailOptIn ?? this.emailOptIn,
      pushOptIn: pushOptIn ?? this.pushOptIn,
    );
  }

  /// Best-effort parse of the `/login` and `/me` rider payload. Beyond the
  /// confirmed `data.token` field on login, the rest of the response shape
  /// is unconfirmed against the live API, so every field here falls back to
  /// a harmless default rather than throwing.
  factory Rider.fromJson(Map<String, dynamic> json) {
    final data = unwrapData(json);
    final vehicle = data.mapOrEmpty('vehicle');

    final id = data.stringOrNull('id') ?? data.stringOrNull('rider_id') ?? '';
    final name = data.stringOrEmpty('name');
    final email = data.stringOrEmpty('email');

    return Rider(
      id: id,
      name: name.isEmpty ? email : name,
      username: email.isEmpty ? data.stringOrEmpty('username') : email,
      phone:
          data.stringOrNull('phone') ?? data.stringOrEmpty('whatsapp_number'),
      rating: data.doubleOrZero('rating'),
      totalDeliveries: data.intOrZero('total_deliveries'),
      memberSince:
          data.dateTimeOrNull('member_since') ??
          data.dateTimeOrNull('created_at') ??
          DateTime.now(),
      vehicleName:
          data.stringOrNull('vehicle_type') ?? vehicle.stringOrEmpty('type'),
      vehicleEdition: vehicle.stringOrEmpty('edition'),
      plateNumber:
          data.stringOrNull('vehicle_registration') ??
          vehicle.stringOrEmpty('registration'),
      insuranceVerified: data.boolOrFalse('insurance_verified'),
      // Confirmed live against `/rider/login`, `/rider/verify-otp`, and the
      // 403 on `/rider/availability` for a pending account.
      approved: data.boolOrFalse('approved'),
      online: data.boolOrFalse('available'),
      email: email,
      address: data.stringOrEmpty('address'),
      whatsappNumber: data.stringOrEmpty('whatsapp_number'),
      whatsappOptIn: data.boolOrFalse('whatsapp_opt_in'),
      emailOptIn: data.boolOrFalse('email_opt_in'),
      pushOptIn: data.boolOrFalse('push_opt_in'),
    );
  }
}
