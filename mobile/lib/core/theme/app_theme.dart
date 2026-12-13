import 'package:flutter/material.dart';

/// Finco design tokens ("Financial Dashboard" style: trust blue, flat cards,
/// green/red reserved for money direction). Mirrors the design canvas.
@immutable
class FincoColors extends ThemeExtension<FincoColors> {
  const FincoColors({
    required this.income,
    required this.expense,
    required this.chartIncome,
    required this.chartExpense,
    required this.border,
    required this.track,
    required this.segmentBg,
    required this.balanceCard,
    required this.onBalanceCard,
    required this.onBalanceCardMuted,
    required this.successBg,
    required this.successFg,
    required this.warningBg,
    required this.warningFg,
    required this.neutralBg,
    required this.neutralFg,
  });

  final Color income;
  final Color expense;
  final Color chartIncome;
  final Color chartExpense;
  final Color border;
  final Color track;
  final Color segmentBg;
  final Color balanceCard;
  final Color onBalanceCard;
  final Color onBalanceCardMuted;
  final Color successBg;
  final Color successFg;
  final Color warningBg;
  final Color warningFg;
  final Color neutralBg;
  final Color neutralFg;

  static const light = FincoColors(
    income: Color(0xFF047857),
    expense: Color(0xFFB91C1C),
    chartIncome: Color(0xFF1E40AF),
    chartExpense: Color(0xFFF59E0B),
    border: Color(0xFFE3E8EF),
    track: Color(0xFFEEF2F7),
    segmentBg: Color(0xFFE9EEF5),
    balanceCard: Color(0xFF1E40AF),
    onBalanceCard: Color(0xFFFFFFFF),
    onBalanceCardMuted: Color(0xFFDBE4FF),
    successBg: Color(0xFFDCFCE7),
    successFg: Color(0xFF065F46),
    warningBg: Color(0xFFFEF3C7),
    warningFg: Color(0xFF92400E),
    neutralBg: Color(0xFFE9EEF5),
    neutralFg: Color(0xFF334155),
  );

  static const dark = FincoColors(
    income: Color(0xFF6EE7B7),
    expense: Color(0xFFFCA5A5),
    chartIncome: Color(0xFF93B4FF),
    chartExpense: Color(0xFFFBBF24),
    border: Color(0xFF22304A),
    track: Color(0xFF1B263B),
    segmentBg: Color(0xFF1B263B),
    balanceCard: Color(0xFF1E3A8A),
    onBalanceCard: Color(0xFFFFFFFF),
    onBalanceCardMuted: Color(0xFFC7D5FF),
    successBg: Color(0xFF064E3B),
    successFg: Color(0xFFA7F3D0),
    warningBg: Color(0xFF78350F),
    warningFg: Color(0xFFFDE68A),
    neutralBg: Color(0xFF1B263B),
    neutralFg: Color(0xFFCBD5E1),
  );

  static FincoColors of(BuildContext context) =>
      Theme.of(context).extension<FincoColors>() ??
      (Theme.of(context).brightness == Brightness.dark ? dark : light);

  @override
  FincoColors copyWith() => this;

  @override
  FincoColors lerp(FincoColors? other, double t) {
    if (other == null) return this;
    Color l(Color a, Color b) => Color.lerp(a, b, t)!;
    return FincoColors(
      income: l(income, other.income),
      expense: l(expense, other.expense),
      chartIncome: l(chartIncome, other.chartIncome),
      chartExpense: l(chartExpense, other.chartExpense),
      border: l(border, other.border),
      track: l(track, other.track),
      segmentBg: l(segmentBg, other.segmentBg),
      balanceCard: l(balanceCard, other.balanceCard),
      onBalanceCard: l(onBalanceCard, other.onBalanceCard),
      onBalanceCardMuted: l(onBalanceCardMuted, other.onBalanceCardMuted),
      successBg: l(successBg, other.successBg),
      successFg: l(successFg, other.successFg),
      warningBg: l(warningBg, other.warningBg),
      warningFg: l(warningFg, other.warningFg),
      neutralBg: l(neutralBg, other.neutralBg),
      neutralFg: l(neutralFg, other.neutralFg),
    );
  }
}

class AppTheme {
  static const fontFamily = 'Inter';
  static const tabular = [FontFeature.tabularFigures()];

  static const incomeColor = Color(0xFF047857);
  static const expenseColor = Color(0xFFB91C1C);

  /// Brand blue. Both schemes start from `ColorScheme.fromSeed` and then pin the
  /// design-system colours, so any role we do not set still fits the palette.
  static const seedColor = Color(0xFF1E40AF);

  static ColorScheme _seeded(Brightness brightness) =>
      ColorScheme.fromSeed(seedColor: seedColor, brightness: brightness);

  static ThemeData light() => _build(
    Brightness.light,
    _seeded(Brightness.light).copyWith(
      primary: Color(0xFF1E40AF),
      onPrimary: Color(0xFFFFFFFF),
      primaryContainer: Color(0xFFE0E7FF),
      onPrimaryContainer: Color(0xFF1E3A8A),
      secondary: Color(0xFF334155),
      onSecondary: Color(0xFFFFFFFF),
      secondaryContainer: Color(0xFFE0E7FF),
      onSecondaryContainer: Color(0xFF1E3A8A),
      tertiary: Color(0xFFB45309),
      onTertiary: Color(0xFFFFFFFF),
      error: Color(0xFFB91C1C),
      onError: Color(0xFFFFFFFF),
      errorContainer: Color(0xFFFEE2E2),
      onErrorContainer: Color(0xFF7F1D1D),
      surface: Color(0xFFF5F7FB),
      onSurface: Color(0xFF0F172A),
      onSurfaceVariant: Color(0xFF475569),
      surfaceContainerLowest: Color(0xFFFFFFFF),
      surfaceContainerLow: Color(0xFFFFFFFF),
      surfaceContainer: Color(0xFFFFFFFF),
      surfaceContainerHigh: Color(0xFFF1F4F9),
      surfaceContainerHighest: Color(0xFFE9EEF5),
      outline: Color(0xFF64748B),
      outlineVariant: Color(0xFFE3E8EF),
      inverseSurface: Color(0xFF0F172A),
      onInverseSurface: Color(0xFFF1F5F9),
      inversePrimary: Color(0xFF93B4FF),
      shadow: Color(0xFF0F172A),
      scrim: Color(0xFF000000),
      surfaceTint: Colors.transparent,
    ),
    FincoColors.light,
    cardColor: const Color(0xFFFFFFFF),
  );

  static ThemeData dark() => _build(
    Brightness.dark,
    _seeded(Brightness.dark).copyWith(
      primary: Color(0xFF93B4FF),
      onPrimary: Color(0xFF0B1220),
      primaryContainer: Color(0xFF1E3A8A),
      onPrimaryContainer: Color(0xFFDBE4FF),
      secondary: Color(0xFFCBD5E1),
      onSecondary: Color(0xFF0B1220),
      secondaryContainer: Color(0xFF1E3A8A),
      onSecondaryContainer: Color(0xFFDBE4FF),
      tertiary: Color(0xFFFBBF24),
      onTertiary: Color(0xFF0B1220),
      error: Color(0xFFFCA5A5),
      onError: Color(0xFF450A0A),
      errorContainer: Color(0xFF7F1D1D),
      onErrorContainer: Color(0xFFFEE2E2),
      surface: Color(0xFF0B1220),
      onSurface: Color(0xFFF1F5F9),
      onSurfaceVariant: Color(0xFFA3B1C6),
      surfaceContainerLowest: Color(0xFF0B1220),
      surfaceContainerLow: Color(0xFF131C2E),
      surfaceContainer: Color(0xFF131C2E),
      surfaceContainerHigh: Color(0xFF1B263B),
      surfaceContainerHighest: Color(0xFF22304A),
      outline: Color(0xFF7C8BA3),
      outlineVariant: Color(0xFF22304A),
      inverseSurface: Color(0xFFF1F5F9),
      onInverseSurface: Color(0xFF0F172A),
      inversePrimary: Color(0xFF1E40AF),
      shadow: Color(0xFF000000),
      scrim: Color(0xFF000000),
      surfaceTint: Colors.transparent,
    ),
    FincoColors.dark,
    cardColor: const Color(0xFF131C2E),
  );

  static ThemeData _build(
    Brightness brightness,
    ColorScheme scheme,
    FincoColors tokens, {
    required Color cardColor,
  }) {
    final base = ThemeData(
      useMaterial3: true,
      brightness: brightness,
      colorScheme: scheme,
      fontFamily: fontFamily,
    );
    final text = base.textTheme.copyWith(
      headlineMedium: base.textTheme.headlineMedium?.copyWith(
        fontWeight: FontWeight.w700,
        letterSpacing: -0.6,
      ),
      headlineSmall: base.textTheme.headlineSmall?.copyWith(
        fontWeight: FontWeight.w700,
        letterSpacing: -0.4,
      ),
      titleLarge: base.textTheme.titleLarge?.copyWith(
        fontWeight: FontWeight.w700,
        letterSpacing: -0.3,
      ),
      titleMedium: base.textTheme.titleMedium?.copyWith(
        fontWeight: FontWeight.w600,
      ),
      titleSmall: base.textTheme.titleSmall?.copyWith(
        fontWeight: FontWeight.w600,
      ),
    );
    final buttonShape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(14),
    );
    const buttonSize = Size(64, 48);
    OutlineInputBorder field(Color c, [double w = 1]) => OutlineInputBorder(
      borderRadius: BorderRadius.circular(12),
      borderSide: BorderSide(color: c, width: w),
    );

    return base.copyWith(
      textTheme: text,
      scaffoldBackgroundColor: scheme.surface,
      extensions: [tokens],
      appBarTheme: AppBarTheme(
        backgroundColor: scheme.surface,
        foregroundColor: scheme.onSurface,
        surfaceTintColor: Colors.transparent,
        scrolledUnderElevation: 0,
        elevation: 0,
        centerTitle: false,
        titleTextStyle: text.titleLarge?.copyWith(
          color: scheme.onSurface,
          fontSize: 22,
        ),
      ),
      cardTheme: CardThemeData(
        color: cardColor,
        elevation: 0,
        margin: EdgeInsets.zero,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(color: tokens.border),
        ),
      ),
      dividerTheme: DividerThemeData(
        color: tokens.border,
        thickness: 1,
        space: 1,
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          minimumSize: buttonSize,
          shape: buttonShape,
          textStyle: text.labelLarge?.copyWith(
            fontSize: 15,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          minimumSize: buttonSize,
          shape: buttonShape,
          side: BorderSide(color: tokens.border),
          backgroundColor: cardColor,
          textStyle: text.labelLarge?.copyWith(
            fontSize: 15,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          minimumSize: const Size(48, 44),
          textStyle: text.labelLarge?.copyWith(
            fontSize: 14,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
      floatingActionButtonTheme: FloatingActionButtonThemeData(
        backgroundColor: scheme.primary,
        foregroundColor: scheme.onPrimary,
        elevation: 2,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      ),
      segmentedButtonTheme: SegmentedButtonThemeData(
        style: ButtonStyle(
          minimumSize: const WidgetStatePropertyAll(Size(0, 44)),
          shape: WidgetStatePropertyAll(
            RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          ),
          side: WidgetStatePropertyAll(BorderSide(color: tokens.border)),
          backgroundColor: WidgetStateProperty.resolveWith(
            (s) =>
                s.contains(WidgetState.selected) ? cardColor : tokens.segmentBg,
          ),
          foregroundColor: WidgetStateProperty.resolveWith(
            (s) => s.contains(WidgetState.selected)
                ? scheme.onSurface
                : scheme.onSurfaceVariant,
          ),
          textStyle: WidgetStatePropertyAll(
            text.labelLarge?.copyWith(fontWeight: FontWeight.w600),
          ),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: cardColor,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 14,
          vertical: 14,
        ),
        border: field(tokens.border),
        enabledBorder: field(tokens.border),
        focusedBorder: field(scheme.primary, 2),
        errorBorder: field(scheme.error),
        focusedErrorBorder: field(scheme.error, 2),
      ),
      chipTheme: ChipThemeData(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        side: BorderSide(color: tokens.border),
        backgroundColor: cardColor,
        selectedColor: scheme.primaryContainer,
        labelStyle: text.labelLarge?.copyWith(fontWeight: FontWeight.w500),
      ),
      listTileTheme: ListTileThemeData(
        iconColor: scheme.onSurfaceVariant,
        titleTextStyle: text.bodyLarge?.copyWith(
          fontWeight: FontWeight.w500,
          color: scheme.onSurface,
        ),
        subtitleTextStyle: text.bodyMedium?.copyWith(
          color: scheme.onSurfaceVariant,
        ),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: cardColor,
        surfaceTintColor: Colors.transparent,
        indicatorColor: scheme.primaryContainer,
        elevation: 0,
        height: 72,
        iconTheme: WidgetStateProperty.resolveWith(
          (s) => IconThemeData(
            color: s.contains(WidgetState.selected)
                ? scheme.primary
                : scheme.onSurfaceVariant,
          ),
        ),
        labelTextStyle: WidgetStateProperty.resolveWith(
          (s) => text.labelMedium?.copyWith(
            fontWeight: s.contains(WidgetState.selected)
                ? FontWeight.w600
                : FontWeight.w500,
            color: s.contains(WidgetState.selected)
                ? scheme.primary
                : scheme.onSurfaceVariant,
          ),
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: cardColor,
        surfaceTintColor: Colors.transparent,
        showDragHandle: true,
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: cardColor,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      ),
    );
  }
}
