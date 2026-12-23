import 'package:flutter/material.dart';

const brandGreen = Color(0xFF16A34A);
const brandOrange = Color(0xFFEA580C);

ThemeData foodlineTheme(Brightness brightness, {Color seed = brandGreen}) {
  // "fidelity" keeps buttons close to the brand colour instead of a muted tone of it.
  final scheme = ColorScheme.fromSeed(seedColor: seed, brightness: brightness, dynamicSchemeVariant: DynamicSchemeVariant.fidelity);
  // Highlighted cards and bars carry normal text, so they get a light tint rather than a solid colour.
  final tinted = scheme.copyWith(
    primaryContainer: Color.alphaBlend(seed.withValues(alpha: 0.18), scheme.surface),
    onPrimaryContainer: scheme.onSurface,
  );
  return ThemeData(
    colorScheme: tinted,
    useMaterial3: true,
    appBarTheme: const AppBarTheme(centerTitle: false),
    // Big targets: used with wet or busy hands, or on a motorbike.
    filledButtonTheme: FilledButtonThemeData(style: FilledButton.styleFrom(minimumSize: const Size(64, 48))),
    outlinedButtonTheme: OutlinedButtonThemeData(style: OutlinedButton.styleFrom(minimumSize: const Size(64, 48))),
    inputDecorationTheme: const InputDecorationTheme(border: OutlineInputBorder()),
    cardTheme: CardThemeData(
      elevation: 0,
      margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16), side: BorderSide(color: scheme.outlineVariant)),
    ),
  );
}
