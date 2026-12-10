import 'package:intl/intl.dart';

final _format = NumberFormat('#,##0.00', 'en_US');

/// 123456 -> "1,234.56 KGS"
String formatMoney(int amountMinor, [String currency = 'KGS']) =>
    '${_format.format(amountMinor / 100)} $currency';

/// "1234.5" / "1 234,50" -> 123450. Returns null when not a valid positive amount.
int? parseMoneyToMinor(String input) {
  final cleaned = input.replaceAll(RegExp(r'[\s_]'), '').replaceAll(',', '.');
  final value = double.tryParse(cleaned);
  if (value == null || value <= 0) return null;
  return (value * 100).round();
}
