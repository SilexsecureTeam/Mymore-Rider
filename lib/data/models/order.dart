import 'package:latlong2/latlong.dart';
import '../../core/utils/json_map_extensions.dart';

enum PaymentMethod { cash, transfer }

class DeliveryOrder {
  const DeliveryOrder({
    required this.id,
    required this.payoutAmount,
    required this.distanceKm,
    required this.etaMinutes,
    required this.pickupLabel,
    required this.pickupAddress,
    required this.pickupMerchant,
    required this.pickupLatLng,
    required this.dropoffLabel,
    required this.dropoffAddress,
    required this.dropoffLatLng,
    required this.dropoffNote,
    required this.senderName,
    required this.senderPhone,
    required this.customerName,
    required this.customerPhone,
    required this.amountDue,
    required this.parcelCode,
    this.paidByCustomerCash = true,
    this.paymentMethod = '',
    this.paymentStatus = '',
    this.status = '',
    this.createdAt,
    this.assignedRiderId,
  });

  final String id;
  final String? assignedRiderId;
  bool isAssignedTo(String? riderId) =>
      riderId != null &&
      assignedRiderId == riderId &&
      const {'assigned', 'accepted'}.contains(status);
  final double payoutAmount;
  final double distanceKm;
  final int etaMinutes;

  final String pickupLabel;
  final String pickupAddress;
  final String pickupMerchant;
  final LatLng pickupLatLng;

  final String dropoffLabel;
  final String dropoffAddress;
  final LatLng dropoffLatLng;
  final String dropoffNote;

  /// Contact at the pickup location (shown on the Pickup Details card).
  final String senderName;
  final String senderPhone;

  /// Contact at the drop-off location — the receiver (shown on Ongoing
  /// Delivery / Messaging).
  final String customerName;
  final String customerPhone;

  final double amountDue;
  final String parcelCode;

  /// Whether the customer is expected to pay cash on delivery (vs. prepaid).
  final bool paidByCustomerCash;

  /// Raw `payment_method` / `payment_status` from the API, lowercased.
  final String paymentMethod;
  final String paymentStatus;

  /// The customer pays before pickup now: online (ALATPAY), by transfer that
  /// an admin confirms on the dashboard, or in cash handed to the rider.
  bool get isPaid => const {
    'paid',
    'success',
    'successful',
    'completed',
    'confirmed',
  }.contains(paymentStatus);

  bool get isCashOrder => paymentMethod.isEmpty || paymentMethod == 'cash';

  /// Raw backend status (`pending`, `accepted`, `picked_up`, `in_transit`,
  /// `delivered`, `cancelled`, …) — used to resume an in-progress delivery.
  final String status;

  final DateTime? createdAt;

  /// Parses an order resource. Field names confirmed against real
  /// `/customer/orders` responses from the same backend: flat `pickup_*` /
  /// `dropoff_*` / `sender_*` / `receiver_*` keys, `price` (what the customer
  /// pays), `rider_earning` (the rider's cut), `order_number` (display code),
  /// `payment_method` + `payment_status`, and single-order endpoints nesting
  /// the record under `data.order`. The older nested/guessed keys are kept
  /// as fallbacks.
  factory DeliveryOrder.fromJson(Map<String, dynamic> json) {
    final outer = unwrapData(json);
    final data = outer.containsKey('order') ? outer.mapOrEmpty('order') : outer;
    final pickup = data.mapOrEmpty('pickup');
    final dropoff = data.mapOrEmpty('dropoff');
    final sender = data.mapOrEmpty('sender');
    final customer = data.mapOrEmpty('customer');

    final price = data.doubleOrNull('price') ?? data.doubleOrZero('amount_due');
    final paymentMethod = (data.stringOrNull('payment_method') ?? '')
        .toLowerCase();
    final paymentStatus = (data.stringOrNull('payment_status') ?? '')
        .toLowerCase();
    final distance = data.doubleOrZero('distance_km');

    double latOf(Map<String, dynamic> nested, String flatLatKey) {
      final nestedLat = nested.doubleOrZero('lat');
      return nestedLat != 0 ? nestedLat : data.doubleOrZero(flatLatKey);
    }

    double lngOf(Map<String, dynamic> nested, String flatLngKey) {
      final nestedLng = nested.doubleOrZero('lng');
      return nestedLng != 0 ? nestedLng : data.doubleOrZero(flatLngKey);
    }

    String _firstNonEmpty(List<String?> candidates) {
      for (final value in candidates) {
        if (value != null && value.trim().isNotEmpty) return value.trim();
      }
      return '';
    }

    return DeliveryOrder(
      assignedRiderId:
          data.stringOrNull('assigned_rider_id') ??
          data.stringOrNull('rider_id') ??
          data.mapOrEmpty('assigned_rider').stringOrNull('id'),
      id: data.stringOrNull('id') ?? data.stringOrNull('order_id') ?? '',
      payoutAmount:
          data.doubleOrNull('rider_earning') ??
          data.doubleOrZero('payout_amount'),
      distanceKm: distance,
      // The API sends no duration. 0 means "unknown" — screens show Google's
      // drive time (see RouteMetrics) rather than a guess from the distance.
      etaMinutes: data.intOrNull('eta_minutes') ?? 0,
      pickupLabel: pickup.stringOrNull('label') ?? 'Pickup Location',
      pickupAddress:
          pickup.stringOrNull('address') ??
          data.stringOrEmpty('pickup_address'),
      pickupMerchant:
          pickup.stringOrNull('merchant') ??
          data.stringOrEmpty('pickup_merchant'),
      pickupLatLng: LatLng(
        latOf(pickup, 'pickup_lat'),
        lngOf(pickup, 'pickup_lng'),
      ),
      dropoffLabel: dropoff.stringOrNull('label') ?? 'Drop-off Location',
      dropoffAddress:
          dropoff.stringOrNull('address') ??
          data.stringOrEmpty('dropoff_address'),
      dropoffLatLng: LatLng(
        latOf(dropoff, 'dropoff_lat'),
        lngOf(dropoff, 'dropoff_lng'),
      ),
      dropoffNote:
          dropoff.stringOrNull('note') ??
          data.stringOrNull('package_notes') ??
          data.stringOrEmpty('dropoff_note'),
      senderName: _firstNonEmpty([
        sender.stringOrNull('name'),
        data.stringOrNull('sender_name'),
        customer.stringOrNull('name'),
      ]),
      senderPhone: _firstNonEmpty([
        sender.stringOrNull('phone'),
        data.stringOrNull('sender_phone'),
        customer.stringOrNull('phone'),
      ]),
      customerName:
          data.stringOrNull('receiver_name') ??
          customer.stringOrNull('name') ??
          data.stringOrEmpty('customer_name'),
      customerPhone:
          data.stringOrNull('receiver_phone') ??
          customer.stringOrNull('phone') ??
          data.stringOrEmpty('customer_phone'),
      amountDue: price,
      parcelCode:
          data.stringOrNull('order_number') ??
          data.stringOrEmpty('parcel_code'),
      // Cash to collect only if the customer chose cash and hasn't already
      // paid through a gateway.
      paidByCustomerCash: data['paid_by_customer_cash'] != null
          ? data.boolOrFalse('paid_by_customer_cash')
          : (paymentMethod.isEmpty || paymentMethod == 'cash') &&
                paymentStatus != 'paid',
      paymentMethod: paymentMethod,
      paymentStatus: paymentStatus,
      status: (data.stringOrNull('status') ?? '').toLowerCase(),
      createdAt: data.dateTimeOrNull('created_at'),
    );
  }
}
