import 'package:flutter/material.dart';

import 'look.dart';

/// Brand palette: green and warm brown on cream (deep espresso-green at night). The two colours come from [AppLook].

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

  static Brand of(BuildContext context) => Theme.of(context).extension<Brand>() ?? Brand.from(const AppLook(), Brightness.light);

  factory Brand.from(AppLook look, Brightness brightness) {
    final dark = brightness == Brightness.dark;
    Color deep(Color c, double t) => Color.lerp(c, const Color(0xFF0B0A08), t)!;
    return Brand(
      gold: dark ? const Color(0xFFE0BE72) : const Color(0xFFB8924A),
      // headline cards run from the main colour into the second one
      hero: LinearGradient(
        colors: [deep(look.primary, dark ? 0.35 : 0.25), deep(look.primary, dark ? 0.15 : 0.0), deep(look.accent, dark ? 0.45 : 0.25)],
        stops: const [0, 0.55, 1],
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
      ),
      onHero: const Color(0xFFF8F1E1),
      success: dark ? const Color(0xFF7BC79A) : const Color(0xFF2E7A50),
      warning: dark ? const Color(0xFFF0A65A) : const Color(0xFFA8550D),
      hairline: dark ? const Color(0xFF38312A) : const Color(0xFFE8DCC8),
    );
  }

  @override
  Brand copyWith() => this;
  @override
  Brand lerp(Brand? other, double t) => t < 0.5 ? this : (other ?? this);
}

ThemeData foodlineTheme(Brightness brightness, [AppLook look = const AppLook()]) {
  final dark = brightness == Brightness.dark;
  final brand = Brand.from(look, brightness);
  Color tint(Color c, double t) => Color.lerp(c, Colors.white, t)!;
  Color shade(Color c, double t) => Color.lerp(c, const Color(0xFF12100D), t)!;
  final background = dark ? const Color(0xFF12100D) : const Color(0xFFF7F1E6);
  final surface = dark ? const Color(0xFF1C1915) : const Color(0xFFFFFCF6);
  // On a dark screen the colour has to be lighter, but stay a colour: mixing with white turns browns grey.
  Color bright(Color c) {
    final hsl = HSLColor.fromColor(c);
    return hsl.withLightness(0.64).withSaturation((hsl.saturation + 0.08).clamp(0.38, 0.62)).toColor();
  }

  final primary = dark ? bright(look.primary) : look.primary;
  final scheme = ColorScheme.fromSeed(seedColor: look.primary, brightness: brightness).copyWith(
    primary: primary,
    onPrimary: dark ? shade(look.primary, 0.6) : const Color(0xFFFFF9EC),
    primaryContainer: dark ? shade(look.primary, 0.35) : tint(look.primary, 0.86),
    onPrimaryContainer: dark ? tint(look.primary, 0.85) : shade(look.primary, 0.3),
    secondary: dark ? bright(look.accent) : look.accent,
    secondaryContainer: dark ? shade(look.accent, 0.55) : tint(look.accent, 0.85),
    onSecondaryContainer: dark ? tint(look.accent, 0.8) : shade(look.accent, 0.45),
    tertiaryContainer: dark ? const Color(0xFF45371A) : const Color(0xFFF5E7C6),
    onTertiaryContainer: dark ? const Color(0xFFF6E4B4) : const Color(0xFF55400C),
    surface: surface,
    onSurface: dark ? const Color(0xFFF1EBDF) : const Color(0xFF2A211A),
    onSurfaceVariant: dark ? const Color(0xFFBAAF9F) : const Color(0xFF7A6C5D),
    surfaceContainerLowest: surface,
    surfaceContainerLow: surface,
    surfaceContainer: surface,
    surfaceContainerHigh: dark ? const Color(0xFF25211C) : const Color(0xFFF3EBDC),
    surfaceContainerHighest: dark ? const Color(0xFF2E2923) : const Color(0xFFEDE3D1),
    outline: dark ? const Color(0xFF665B4C) : const Color(0xFFCBBA9C),
    outlineVariant: brand.hairline,
    surfaceTint: Colors.transparent,
  );

  final base = ThemeData(colorScheme: scheme, useMaterial3: true, brightness: brightness);
  final text = base.textTheme.apply(bodyColor: scheme.onSurface, displayColor: scheme.onSurface);
  RoundedRectangleBorder rounded(double r) => RoundedRectangleBorder(borderRadius: BorderRadius.circular(r));
  OutlineInputBorder field(Color color, [double width = 1]) => OutlineInputBorder(
    borderRadius: BorderRadius.circular(14),
    borderSide: BorderSide(color: color, width: width),
  );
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
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(minimumSize: const Size(64, 50), shape: rounded(14), textStyle: buttonText),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        minimumSize: const Size(64, 50),
        shape: rounded(14),
        side: BorderSide(color: scheme.outline),
        textStyle: buttonText,
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(shape: rounded(12), textStyle: buttonText),
    ),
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
      shadowColor: const Color(0x1F3A2A14),
      color: surface,
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: BorderSide(color: brand.hairline),
      ),
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: surface,
      elevation: 0,
      height: 68,
      indicatorColor: scheme.primaryContainer,
      labelTextStyle: WidgetStateProperty.resolveWith(
        (s) => TextStyle(
          fontSize: 12,
          fontWeight: s.contains(WidgetState.selected) ? FontWeight.w700 : FontWeight.w500,
          color: s.contains(WidgetState.selected) ? scheme.primary : scheme.onSurfaceVariant,
        ),
      ),
      iconTheme: WidgetStateProperty.resolveWith((s) => IconThemeData(color: s.contains(WidgetState.selected) ? scheme.primary : scheme.onSurfaceVariant)),
    ),
    listTileTheme: ListTileThemeData(iconColor: scheme.primary, contentPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 2)),
    dividerTheme: DividerThemeData(color: brand.hairline, thickness: 1, space: 1),
    dialogTheme: DialogThemeData(backgroundColor: surface, shape: rounded(24)),
    bottomSheetTheme: BottomSheetThemeData(
      backgroundColor: surface,
      showDragHandle: true,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(28))),
    ),
    snackBarTheme: SnackBarThemeData(behavior: SnackBarBehavior.floating, shape: rounded(14)),
    chipTheme: ChipThemeData(
      shape: rounded(12),
      side: BorderSide(color: brand.hairline),
      backgroundColor: surface,
    ),
  );
}
