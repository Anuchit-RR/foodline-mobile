import 'package:flutter/material.dart';

import 'api_client.dart';
import 'push.dart';
import 'widgets.dart';

/// "Send me a test notification" row for the settings screens.
class PushTestTile extends StatefulWidget {
  const PushTestTile({super.key, required this.push});
  final PushService push;

  @override
  State<PushTestTile> createState() => _PushTestTileState();
}

class _PushTestTileState extends State<PushTestTile> {
  bool _busy = false;

  Future<void> _send() async {
    setState(() => _busy = true);
    showMessage(context, 'จะส่งในอีก 8 วินาที ปิดแอปได้เลย');
    String result;
    try {
      result = await widget.push.sendTest();
    } on ApiException catch (e) {
      result = e.message;
    }
    if (!mounted) return;
    setState(() => _busy = false);
    showMessage(context, result);
  }

  @override
  Widget build(BuildContext context) => ListTile(
        leading: const Icon(Icons.notifications_active),
        title: const Text('ส่งแจ้งเตือนทดสอบ'),
        subtitle: const Text('กดแล้วปิดแอป จะมีแจ้งเตือนเด้งใน 8 วินาที'),
        enabled: !_busy,
        onTap: _busy ? null : _send,
      );
}
