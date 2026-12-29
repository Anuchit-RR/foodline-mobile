import 'package:flutter/material.dart';

import 'look.dart';
import 'theme.dart';
import 'ui.dart';

/// Lets the person at the counter or on the bike choose how the app looks. Changes show at once.
class LookPage extends StatelessWidget {
  const LookPage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('หน้าตาแอพ')),
      body: LookBuilder(
        builder: (look) {
          Widget padded(Widget child) => Padding(padding: const EdgeInsets.fromLTRB(16, 4, 16, 4), child: child);
          Widget swatches(Color selected, void Function(Color) pick) => padded(
            Wrap(
              spacing: 12,
              runSpacing: 12,
              children: [
                for (final c in lookSwatches)
                  InkWell(
                    customBorder: const CircleBorder(),
                    onTap: () => pick(c),
                    child: Container(
                      width: 48,
                      height: 48,
                      decoration: BoxDecoration(
                        color: c,
                        shape: BoxShape.circle,
                        border: Border.all(color: selected == c ? Brand.of(context).gold : Colors.transparent, width: 3),
                      ),
                      child: selected == c ? const Icon(Icons.check, color: Colors.white) : null,
                    ),
                  ),
              ],
            ),
          );
          return ListView(
            padding: const EdgeInsets.only(bottom: 32),
            children: [
              const HeroCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('ตัวอย่าง'),
                    Text('฿12,480', style: TextStyle(fontSize: 34, fontWeight: FontWeight.w800)),
                    Text('ยอดขายวันนี้'),
                  ],
                ),
              ),
              const SectionTitle('ชุดสีแนะนำ'),
              GroupCard(
                children: [
                  for (final (name, primary, accent) in lookPresets)
                    ListTile(
                      leading: Container(
                        width: 40,
                        height: 40,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          gradient: LinearGradient(colors: [primary, primary, accent, accent], stops: const [0, .5, .5, 1]),
                        ),
                      ),
                      title: Text(name),
                      trailing: look.primary == primary && look.accent == accent ? const Icon(Icons.check_circle) : null,
                      onTap: () => appLook.set(look.copyWith(primary: primary, accent: accent)),
                    ),
                ],
              ),
              const SectionTitle('สีหลัก'),
              swatches(look.primary, (c) => appLook.set(look.copyWith(primary: c))),
              const SectionTitle('สีรอง'),
              swatches(look.accent, (c) => appLook.set(look.copyWith(accent: c))),
              const SectionTitle('โหมด'),
              padded(
                SegmentedButton<ThemeMode>(
                  segments: const [
                    ButtonSegment(value: ThemeMode.system, label: Text('ตามเครื่อง')),
                    ButtonSegment(value: ThemeMode.light, label: Text('สว่าง')),
                    ButtonSegment(value: ThemeMode.dark, label: Text('มืด')),
                  ],
                  selected: {look.mode},
                  onSelectionChanged: (s) => appLook.set(look.copyWith(mode: s.first)),
                ),
              ),
              const SectionTitle('ขนาดตัวอักษร'),
              padded(
                SegmentedButton<double>(
                  segments: [for (final (label, scale) in lookTextSizes) ButtonSegment(value: scale, label: Text(label))],
                  selected: {look.textScale},
                  onSelectionChanged: (s) => appLook.set(look.copyWith(textScale: s.first)),
                ),
              ),
              padded(TextButton.icon(onPressed: () => appLook.set(const AppLook()), icon: const Icon(Icons.restart_alt), label: const Text('กลับเป็นค่าเริ่มต้น'))),
            ],
          );
        },
      ),
    );
  }
}
