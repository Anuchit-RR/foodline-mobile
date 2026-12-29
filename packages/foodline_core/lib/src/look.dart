/// How the app looks, as chosen on this phone: colours, light or dark, and text size.
library;

import 'dart:convert';

import 'package:flutter/material.dart';

import 'token_store.dart';

/// Colour sets offered on the appearance screen: name, main colour, second colour.
const lookPresets = <(String, Color, Color)>[
  ('มรกต น้ำตาลทอง', Color(0xFF1F4D39), Color(0xFF8C5E34)),
  ('มะกอก โกโก้', Color(0xFF55602F), Color(0xFF6B4230)),
  ('เอสเพรสโซ เขียวป่า', Color(0xFF53351F), Color(0xFF2F6148)),
  ('ไม้สักเข้ม', Color(0xFF163A2E), Color(0xFFA8763E)),
];

/// Single colours that can be mixed freely.
const lookSwatches = <Color>[
  Color(0xFF1F4D39), Color(0xFF163A2E), Color(0xFF2F6148), Color(0xFF55602F), Color(0xFF0F5E5A), //
  Color(0xFF53351F), Color(0xFF6B4230), Color(0xFF8C5E34), Color(0xFFA8763E), Color(0xFF9A7B2E),
];

const lookTextSizes = <(String, double)>[('ปกติ', 1.0), ('ใหญ่', 1.12), ('ใหญ่มาก', 1.25)];

@immutable
class AppLook {
  const AppLook({this.primary = const Color(0xFF1F4D39), this.accent = const Color(0xFF8C5E34), this.mode = ThemeMode.system, this.textScale = 1.0});

  final Color primary;
  final Color accent;
  final ThemeMode mode;
  final double textScale;

  AppLook copyWith({Color? primary, Color? accent, ThemeMode? mode, double? textScale}) =>
      AppLook(primary: primary ?? this.primary, accent: accent ?? this.accent, mode: mode ?? this.mode, textScale: textScale ?? this.textScale);

  String encode() => jsonEncode({'primary': primary.toARGB32(), 'accent': accent.toARGB32(), 'mode': mode.name, 'textScale': textScale});

  /// Anything unreadable falls back to the default look.
  static AppLook decode(String? raw) {
    if (raw == null) return const AppLook();
    try {
      final j = jsonDecode(raw) as Map<String, dynamic>;
      return AppLook(
        primary: Color(j['primary'] as int),
        accent: Color(j['accent'] as int),
        mode: ThemeMode.values.asNameMap()[j['mode']] ?? ThemeMode.system,
        textScale: (j['textScale'] as num).toDouble().clamp(1.0, 1.25),
      );
    } catch (_) {
      return const AppLook();
    }
  }
}

class LookController extends ValueNotifier<AppLook> {
  LookController() : super(const AppLook());
  TokenStore? _store;

  Future<void> load(TokenStore store) async {
    _store = store;
    value = AppLook.decode(await store.read());
  }

  Future<void> set(AppLook look) async {
    value = look;
    await _store?.write(look.encode());
  }
}

final appLook = LookController();

/// Rebuilds its app whenever the look changes.
class LookBuilder extends StatelessWidget {
  const LookBuilder({super.key, required this.builder});
  final Widget Function(AppLook look) builder;

  @override
  Widget build(BuildContext context) => ValueListenableBuilder<AppLook>(valueListenable: appLook, builder: (context, look, _) => builder(look));
}

/// Applies the chosen text size on top of the phone's own setting, and keeps every screen above
/// Android's navigation buttons, which otherwise cover the last row and take its taps.
TransitionBuilder lookTextSize(AppLook look) => (context, child) {
  final media = MediaQuery.of(context);
  return MediaQuery(
    data: media.copyWith(textScaler: TextScaler.linear(media.textScaler.scale(1) * look.textScale)),
    child: ColoredBox(
      color: Theme.of(context).scaffoldBackgroundColor,
      child: SafeArea(top: false, left: false, right: false, child: child!),
    ),
  );
};
