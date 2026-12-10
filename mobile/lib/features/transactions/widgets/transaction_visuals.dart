import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/utils/money.dart';
import '../../../data/local/app_database.dart';

/// Icons a category may use. Resolving stored code points through this table
/// (instead of `IconData(codePoint, ...)`) keeps all IconData constant, so
/// `flutter build apk --release` can still tree-shake the icon font.
final Map<int, IconData> _categoryIcons = {
  for (final icon in const [
    Icons.restaurant, Icons.local_cafe, Icons.local_grocery_store, Icons.fastfood,
    Icons.directions_bus, Icons.directions_car, Icons.local_taxi, Icons.local_gas_station,
    Icons.flight, Icons.shopping_bag, Icons.shopping_cart, Icons.checkroom,
    Icons.receipt_long, Icons.receipt, Icons.home, Icons.bolt, Icons.wifi, Icons.phone_android,
    Icons.local_hospital, Icons.medication, Icons.fitness_center, Icons.spa,
    Icons.movie, Icons.sports_esports, Icons.music_note, Icons.school, Icons.book,
    Icons.pets, Icons.child_care, Icons.swap_horiz, Icons.account_balance,
    Icons.credit_card, Icons.savings, Icons.more_horiz, Icons.work, Icons.card_giftcard,
    Icons.attach_money, Icons.payments, Icons.trending_up, Icons.business_center,
    Icons.category, Icons.label,
  ])
    icon.codePoint: icon,
};

IconData categoryIcon(int? codePoint) => _categoryIcons[codePoint] ?? Icons.label_outline;

/// Income/expense colour tuned for the current brightness.
Color amountColor(BuildContext context, TransactionType type) {
  final dark = Theme.of(context).brightness == Brightness.dark;
  return switch (type) {
    TransactionType.income => dark ? const Color(0xFF81C784) : AppTheme.incomeColor,
    TransactionType.expense => dark ? const Color(0xFFEF9A9A) : AppTheme.expenseColor,
  };
}

/// "+1,234.56 KGS" / "−1,234.56 KGS".
String formatSignedMoney(int signedMinor, String currency) {
  final sign = signedMinor > 0 ? '+' : (signedMinor < 0 ? '−' : '');
  return '$sign${formatMoney(signedMinor.abs(), currency)}';
}

String formatDayHeader(DateTime day, {DateTime? now}) {
  final today = now ?? DateTime.now();
  final t = DateTime(today.year, today.month, today.day);
  final d = DateTime(day.year, day.month, day.day);
  final diff = t.difference(d).inDays;
  if (diff == 0) return 'Today';
  if (diff == 1) return 'Yesterday';
  return DateFormat(d.year == t.year ? 'EEEE, d MMMM' : 'EEEE, d MMMM y').format(d);
}

String formatShortDate(DateTime d) => DateFormat('d MMM y').format(d);

/// Round tinted category avatar.
class CategoryAvatar extends StatelessWidget {
  const CategoryAvatar({super.key, this.category, this.radius = 20});

  final CategoryEntry? category;
  final double radius;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final c = category;
    final color = c == null ? scheme.outline : Color(c.colorValue);
    return CircleAvatar(
      radius: radius,
      backgroundColor: color.withValues(alpha: 0.18),
      child: Icon(
        c == null ? Icons.help_outline : categoryIcon(c.iconCodePoint),
        color: color,
        size: radius,
      ),
    );
  }
}
