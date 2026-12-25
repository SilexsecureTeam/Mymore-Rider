import 'package:intl/intl.dart';

class AppFormatters {
  AppFormatters._();

  static final NumberFormat _naira = NumberFormat.currency(
    locale: 'en_NG',
    symbol: '₦',
    decimalDigits: 2,
  );

  static String currency(num amount) => _naira.format(amount);

  static String km(double value) => '${value.toStringAsFixed(1)} km';

  static String minutes(int value) => value <= 0 ? '--' : '$value min';

  // The API sends UTC; show the rider their own local time.
  static String date(DateTime dt) => DateFormat('d MMM y').format(dt.toLocal());

  static String time(DateTime dt) => DateFormat('h:mm a').format(dt.toLocal());
}
