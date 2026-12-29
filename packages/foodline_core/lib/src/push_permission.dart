import 'package:flutter/material.dart';

import 'push.dart';

/// Shown only while the phone blocks this app's notifications, with one button to turn them on.
/// [openSettings] is for when Android will not ask again.
class PushPermissionCard extends StatefulWidget {
  const PushPermissionCard({super.key, required this.push, required this.openSettings});
  final PushService push;
  final Future<void> Function() openSettings;

  @override
  State<PushPermissionCard> createState() => _PushPermissionCardState();
}

class _PushPermissionCardState extends State<PushPermissionCard> with WidgetsBindingObserver {
  bool _blocked = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _check();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  // Coming back from the phone's settings, or closing Android's question.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _check();
  }

  Future<void> _check() async {
    final allowed = await widget.push.allowed();
    if (mounted) setState(() => _blocked = allowed == false);
  }

  Future<void> _turnOn() async {
    if (!await widget.push.askPermission()) await widget.openSettings();
    await _check();
  }

  @override
  Widget build(BuildContext context) {
    if (!_blocked) return const SizedBox.shrink();
    final scheme = Theme.of(context).colorScheme;
    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
      color: scheme.tertiaryContainer,
      child: ListTile(
        leading: Icon(Icons.notifications_off, color: scheme.onTertiaryContainer),
        title: const Text('การแจ้งเตือนปิดอยู่'),
        subtitle: const Text('ออเดอร์และงานใหม่จะไม่เด้งเตือน'),
        trailing: FilledButton(
          style: FilledButton.styleFrom(minimumSize: const Size(72, 44)),
          onPressed: _turnOn,
          child: const Text('เปิด'),
        ),
      ),
    );
  }
}
