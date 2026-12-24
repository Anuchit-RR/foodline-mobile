import 'package:flutter/material.dart';

/// Brand palette: deep emerald with a warm gold accent on ivory (charcoal-green at night).
const brandGreen = Color(0xFF0E5C46);
const brandGold = Color(0xFFB58B2A);

/// Colours Material's scheme has no slot for.
@immutable
class Brand extends ThemeExtension<Brand> {
  const Brand({required this.gold, required this.hero, required this.onHero, required this.success, required this.warning, required this.hairline});

  final Color gold;
  final Gradient hero;
  final Color onHero;
  final Color success;
  final Color warning;
  final Color hairline;

  static Brand of(BuildContext context) => Theme.of(context).extension<Brand>() ?? _light;

  static const _light = Brand(
    gold: brandGold,
    hero: LinearGradient(colors: [Color(0xFF0B3D2F), Color(0xFF136B52)], begin: Alignment.topLeft, end: Alignment.bottomRight),
    onHero: Color(0xFFF8F3E6),
    success: Color(0xFF1B7F52),
    warning: Color(0xFFB45309),
    hairline: Color(0xFFE9E3D5),
  );
  static const _dark = Brand(
    gold: Color(0xFFD9B45B),
    hero: LinearGradient(colors: [Color(0xFF10382D), Color(0xFF1A5C48)], begin: Alignment.topLeft, end: Alignment.bottomRight),
    onHero: Color(0xFFF5EFDF),
    success: Color(0xFF5CC795),
    warning: Color(0xFFF0A65A),
    hairline: Color(0xFF29332F),
  );

  @override
  Brand copyWith() => this;
  @override
  Brand lerp(Brand? other, double t) => t < 0.5 ? this : (other ?? this);
}

ThemeData foodlineTheme(Brightness brightness) {
  final dark = brightness == Brightness.dark;
  final brand = dark ? Brand._dark : Brand._light;
  final background = dark ? const Color(0xFF0D1211) : const Color(0xFFF8F6F1);
  final surface = dark ? const Color(0xFF151C1A) : Colors.white;
  final primary = dark ? const Color(0xFF6FD1AE) : brandGreen;
  final scheme = ColorScheme.fromSeed(seedColor: brandGreen, brightness: brightness).copyWith(
    primary: primary,
    onPrimary: dark ? const Color(0xFF06241B) : Colors.white,
    primaryContainer: dark ? const Color(0xFF17372D) : const Color(0xFFE3EFE9),
    onPrimaryContainer: dark ? const Color(0xFFD9F3E8) : const Color(0xFF0B3D2F),
    secondary: brand.gold,
    secondaryContainer: dark ? const Color(0xFF3A3018) : const Color(0xFFF6EDD6),
    onSecondaryContainer: dark ? const Color(0xFFF3E3B5) : const Color(0xFF5A430D),
    surface: surface,
    onSurface: dark ? const Color(0xFFECEFEC) : const Color(0xFF17211E),
    onSurfaceVariant: dark ? const Color(0xFFA5B2AD) : const Color(0xFF66736E),
    surfaceContainerLowest: surface,
    surfaceContainerLow: surface,
    surfaceContainer: surface,
    surfaceContainerHigh: dark ? const Color(0xFF1B2421) : const Color(0xFFF3F0E8),
    surfaceContainerHighest: dark ? const Color(0xFF222C29) : const Color(0xFFEEEAE0),
    outline: dark ? const Color(0xFF4A5752) : const Color(0xFFC9C2B2),
    outlineVariant: brand.hairline,
    surfaceTint: Colors.transparent,
  );

  final base = ThemeData(colorScheme: scheme, useMaterial3: true, brightness: brightness);
  final text = base.textTheme.apply(bodyColor: scheme.onSurface, displayColor: scheme.onSurface);
  RoundedRectangleBorder rounded(double r) => RoundedRectangleBorder(borderRadius: BorderRadius.circular(r));
  OutlineInputBorder field(Color color, [double width = 1]) =>
      OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide(color: color, width: width));
  const buttonText = TextStyle(fontSize: 15, fontWeight: FontWeight.w600, letterSpacing: 0.1);

  return base.copyWith(
    scaffoldBackgroundColor: background,
    extensions: [brand],
    textTheme: text.copyWith(
      headlineMedium: text.headlineMedium?.copyWith(fontWeight: FontWeight.w700, letterSpacing: -0.5),
      headlineSmall: text.headlineSmall?.copyWith(fontWeight: FontWeight.w700, letterSpacing: -0.3),
      titleLarge: text.titleLarge?.copyWith(fontWeight: FontWeight.w700),
      titleMedium: text.titleMedium?.copyWith(fontWeight: FontWeight.w600),
    ),
    appBarTheme: AppBarTheme(
      centerTitle: false,
      elevation: 0,
      scrolledUnderElevation: 0,
      backgroundColor: background,
      foregroundColor: scheme.onSurface,
      titleTextStyle: TextStyle(color: scheme.onSurface, fontSize: 22, fontWeight: FontWeight.w700),
    ),
    // Big targets: used with wet or busy hands, or on a motorbike.
    filledButtonTheme: FilledButtonThemeData(style: FilledButton.styleFrom(minimumSize: const Size(64, 50), shape: rounded(14), textStyle: buttonText)),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(minimumSize: const Size(64, 50), shape: rounded(14), side: BorderSide(color: scheme.outline), textStyle: buttonText),
    ),
    textButtonTheme: TextButtonThemeData(style: TextButton.styleFrom(shape: rounded(12), textStyle: buttonText)),
    floatingActionButtonTheme: FloatingActionButtonThemeData(backgroundColor: scheme.primary, foregroundColor: scheme.onPrimary, shape: rounded(18)),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: surface,
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
      border: field(scheme.outline),
      enabledBorder: field(brand.hairline),
      focusedBorder: field(scheme.primary, 1.6),
      errorBorder: field(scheme.error),
    ),
    cardTheme: CardThemeData(
      elevation: dark ? 0 : 1,
      shadowColor: const Color(0x14000000),
      color: surface,
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20), side: BorderSide(color: brand.hairline)),
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: surface,
      elevation: 0,
      height: 68,
      indicatorColor: scheme.primaryContainer,
      labelTextStyle: WidgetStateProperty.resolveWith(
        (s) => TextStyle(fontSize: 12, fontWeight: s.contains(WidgetState.selected) ? FontWeight.w700 : FontWeight.w500, color: s.contains(WidgetState.selected) ? scheme.primary : scheme.onSurfaceVariant),
      ),
      iconTheme: WidgetStateProperty.resolveWith((s) => IconThemeData(color: s.contains(WidgetState.selected) ? scheme.primary : scheme.onSurfaceVariant)),
    ),
    listTileTheme: ListTileThemeData(iconColor: scheme.primary, contentPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 2)),
    dividerTheme: DividerThemeData(color: brand.hairline, thickness: 1, space: 1),
    dialogTheme: DialogThemeData(backgroundColor: surface, shape: rounded(24)),
    bottomSheetTheme: BottomSheetThemeData(backgroundColor: surface, showDragHandle: true, shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(28)))),
    snackBarTheme: SnackBarThemeData(behavior: SnackBarBehavior.floating, shape: rounded(14)),
    chipTheme: ChipThemeData(shape: rounded(12), side: BorderSide(color: brand.hairline), backgroundColor: surface),
  );
}
