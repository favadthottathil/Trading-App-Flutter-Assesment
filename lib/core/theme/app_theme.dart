import 'package:material_ui/material_ui.dart';

@immutable
class TradingColors extends ThemeExtension<TradingColors> {
  const TradingColors({
    required this.gain,
    required this.loss,
    required this.gainFlash,
    required this.lossFlash,
    required this.neutral,
    required this.surfaceElevated,
    required this.border,
  });

  static const TradingColors light = TradingColors(
    gain: Color(0xFF00875A),
    loss: Color(0xFFD92D20),
    gainFlash: Color(0x3300875A),
    lossFlash: Color(0x33D92D20),
    neutral: Color(0xFF64748B),
    surfaceElevated: Color(0xFFFFFFFF),
    border: Color(0xFFE2E8F0),
  );

  static const TradingColors dark = TradingColors(
    gain: Color(0xFF22C55E),
    loss: Color(0xFFEF4444),
    gainFlash: Color(0x3D22C55E),
    lossFlash: Color(0x3DEF4444),
    neutral: Color(0xFF94A3B8),
    surfaceElevated: Color(0xFF161D29),
    border: Color(0xFF273244),
  );

  final Color gain;
  final Color loss;
  final Color gainFlash;
  final Color lossFlash;
  final Color neutral;
  final Color surfaceElevated;
  final Color border;

  @override
  TradingColors copyWith({
    Color? gain,
    Color? loss,
    Color? gainFlash,
    Color? lossFlash,
    Color? neutral,
    Color? surfaceElevated,
    Color? border,
  }) {
    return TradingColors(
      gain: gain ?? this.gain,
      loss: loss ?? this.loss,
      gainFlash: gainFlash ?? this.gainFlash,
      lossFlash: lossFlash ?? this.lossFlash,
      neutral: neutral ?? this.neutral,
      surfaceElevated: surfaceElevated ?? this.surfaceElevated,
      border: border ?? this.border,
    );
  }

  @override
  TradingColors lerp(covariant ThemeExtension<TradingColors>? other, double t) {
    if (other is! TradingColors) {
      return this;
    }
    return TradingColors(
      gain: Color.lerp(gain, other.gain, t) ?? gain,
      loss: Color.lerp(loss, other.loss, t) ?? loss,
      gainFlash: Color.lerp(gainFlash, other.gainFlash, t) ?? gainFlash,
      lossFlash: Color.lerp(lossFlash, other.lossFlash, t) ?? lossFlash,
      neutral: Color.lerp(neutral, other.neutral, t) ?? neutral,
      surfaceElevated:
          Color.lerp(surfaceElevated, other.surfaceElevated, t) ??
              surfaceElevated,
      border: Color.lerp(border, other.border, t) ?? border,
    );
  }
}

abstract final class AppTheme {
  static const List<FontFeature> tabularFontFeatures = <FontFeature>[
    FontFeature.tabularFigures(),
  ];

  static const TextStyle tabularNumberStyle = TextStyle(
    fontFeatures: tabularFontFeatures,
  );

  static TradingColors colorsOf(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    return theme.extension<TradingColors>() ??
        (theme.brightness == Brightness.dark
            ? TradingColors.dark
            : TradingColors.light);
  }

  static ThemeData light() {
    const Color seed = Color(0xFF0F4C81);
    const Color scaffoldBg = Color(0xFFF6F8FB);
    final ColorScheme colorScheme = ColorScheme.fromSeed(
      seedColor: seed,
      brightness: Brightness.light,
      surface: Colors.white,
    );

    final TextTheme textTheme = _buildTextTheme(
      base: ThemeData(brightness: Brightness.light, useMaterial3: true)
          .textTheme,
      primaryText: const Color(0xFF0F172A),
      secondaryText: const Color(0xFF475569),
    );

    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.light,
      colorScheme: colorScheme,
      scaffoldBackgroundColor: scaffoldBg,
      textTheme: textTheme,
      appBarTheme: AppBarTheme(
        backgroundColor: scaffoldBg,
        foregroundColor: const Color(0xFF0F172A),
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        titleTextStyle: textTheme.titleLarge,
      ),
      cardTheme: CardThemeData(
        color: TradingColors.light.surfaceElevated,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: BorderSide(color: TradingColors.light.border),
        ),
      ),
      dividerTheme: DividerThemeData(
        color: TradingColors.light.border,
        thickness: 1,
        space: 1,
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: const Color(0xFFF8FAFC),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: TradingColors.light.border),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: TradingColors.light.border),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: colorScheme.primary, width: 1.5),
        ),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 14,
          vertical: 12,
        ),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: Colors.white,
        indicatorColor: colorScheme.primary.withValues(alpha: 0.12),
        elevation: 0,
      ),
      extensions: const <ThemeExtension<dynamic>>[
        TradingColors.light,
      ],
    );
  }

  static ThemeData dark() {
    const Color seed = Color(0xFF38BDF8);
    const Color scaffoldBg = Color(0xFF0B111A);
    final ColorScheme colorScheme = ColorScheme.fromSeed(
      seedColor: seed,
      brightness: Brightness.dark,
      surface: TradingColors.dark.surfaceElevated,
    );

    final TextTheme textTheme = _buildTextTheme(
      base: ThemeData(brightness: Brightness.dark, useMaterial3: true)
          .textTheme,
      primaryText: const Color(0xFFF1F5F9),
      secondaryText: const Color(0xFF94A3B8),
    );

    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
      colorScheme: colorScheme,
      scaffoldBackgroundColor: scaffoldBg,
      textTheme: textTheme,
      appBarTheme: AppBarTheme(
        backgroundColor: scaffoldBg,
        foregroundColor: const Color(0xFFF1F5F9),
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        titleTextStyle: textTheme.titleLarge,
      ),
      cardTheme: CardThemeData(
        color: TradingColors.dark.surfaceElevated,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: BorderSide(color: TradingColors.dark.border),
        ),
      ),
      dividerTheme: DividerThemeData(
        color: TradingColors.dark.border,
        thickness: 1,
        space: 1,
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: const Color(0xFF0F1724),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: TradingColors.dark.border),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: TradingColors.dark.border),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: colorScheme.primary, width: 1.5),
        ),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 14,
          vertical: 12,
        ),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: const Color(0xFF101722),
        indicatorColor: colorScheme.primary.withValues(alpha: 0.18),
        elevation: 0,
      ),
      extensions: const <ThemeExtension<dynamic>>[
        TradingColors.dark,
      ],
    );
  }

  static TextTheme _buildTextTheme({
    required TextTheme base,
    required Color primaryText,
    required Color secondaryText,
  }) {
    return base.copyWith(
      headlineMedium: base.headlineMedium?.copyWith(
        color: primaryText,
        fontWeight: FontWeight.w700,
        letterSpacing: -0.5,
        fontFeatures: tabularFontFeatures,
      ),
      headlineSmall: base.headlineSmall?.copyWith(
        color: primaryText,
        fontWeight: FontWeight.w700,
        letterSpacing: -0.3,
        fontFeatures: tabularFontFeatures,
      ),
      titleLarge: base.titleLarge?.copyWith(
        color: primaryText,
        fontWeight: FontWeight.w700,
        letterSpacing: -0.2,
        fontFeatures: tabularFontFeatures,
      ),
      titleMedium: base.titleMedium?.copyWith(
        color: primaryText,
        fontWeight: FontWeight.w600,
        fontFeatures: tabularFontFeatures,
      ),
      titleSmall: base.titleSmall?.copyWith(
        color: primaryText,
        fontWeight: FontWeight.w600,
        fontFeatures: tabularFontFeatures,
      ),
      bodyLarge: base.bodyLarge?.copyWith(
        color: primaryText,
        fontFeatures: tabularFontFeatures,
      ),
      bodyMedium: base.bodyMedium?.copyWith(
        color: primaryText,
        fontFeatures: tabularFontFeatures,
      ),
      bodySmall: base.bodySmall?.copyWith(
        color: secondaryText,
        fontFeatures: tabularFontFeatures,
      ),
      labelLarge: base.labelLarge?.copyWith(
        color: primaryText,
        fontWeight: FontWeight.w600,
        fontFeatures: tabularFontFeatures,
      ),
      labelMedium: base.labelMedium?.copyWith(
        color: secondaryText,
        fontWeight: FontWeight.w500,
        fontFeatures: tabularFontFeatures,
      ),
      labelSmall: base.labelSmall?.copyWith(
        color: secondaryText,
        fontFeatures: tabularFontFeatures,
      ),
    );
  }
}
