import 'dart:async';

import 'package:flutter/material.dart';
import 'package:foodline_core/foodline_core.dart';

/// The one chat thread of an order (customer, shop, rider). It asks the server only while open.
class ChatPage extends StatefulWidget {
  const ChatPage({super.key, required this.title, required this.me, required this.api, required this.path});
  final String title;

  /// `shop` or `rider` — whose messages sit on the right.
  final String me;
  final ApiClient api;
  final String path;

  @override
  State<ChatPage> createState() => _ChatPageState();
}

class _ChatPageState extends State<ChatPage> {
  static const _names = {'customer': 'ลูกค้า', 'shop': 'ร้าน', 'rider': 'ไรเดอร์'};
  final _text = TextEditingController();
  Timer? _timer;
  List<Json> _messages = const [];
  bool _open = true;
  bool _sending = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
    _timer = Timer.periodic(const Duration(seconds: 6), (_) => _load());
  }

  @override
  void dispose() {
    _timer?.cancel();
    _text.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final data = asJson(await widget.api.get(widget.path));
      if (!mounted) return;
      setState(() {
        _messages = asJsonList(data['messages']);
        _open = asBool(data['open'], true);
        _error = null;
      });
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    }
  }

  Future<void> _send() async {
    final body = _text.text.trim();
    if (body.isEmpty || _sending) return;
    setState(() => _sending = true);
    try {
      await widget.api.post(widget.path, {'body': body});
      _text.clear();
      await _load();
    } on ApiException catch (e) {
      if (mounted) showMessage(context, e.message);
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(title: Text(widget.title)),
      body: Column(
        children: [
          if (_error != null)
            Padding(
              padding: const EdgeInsets.all(8),
              child: Text(_error!, style: TextStyle(color: scheme.error)),
            ),
          Expanded(
            child: _messages.isEmpty
                ? const Center(child: Text('ยังไม่มีข้อความ'))
                : ListView.builder(
                    reverse: true,
                    padding: const EdgeInsets.all(12),
                    itemCount: _messages.length,
                    itemBuilder: (context, i) {
                      final m = _messages[_messages.length - 1 - i];
                      final mine = asString(m['sender']) == widget.me;
                      return Align(
                        alignment: mine ? Alignment.centerRight : Alignment.centerLeft,
                        child: Container(
                          margin: const EdgeInsets.symmetric(vertical: 4),
                          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                          constraints: BoxConstraints(maxWidth: MediaQuery.sizeOf(context).width * 0.8),
                          decoration: BoxDecoration(color: mine ? scheme.primaryContainer : scheme.surfaceContainerHighest, borderRadius: BorderRadius.circular(16)),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text('${_names[asString(m['sender'])] ?? ''} · ${clockOf(asDate(m['createdAt']))}', style: Theme.of(context).textTheme.labelSmall),
                              Text(asString(m['body'])),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
          ),
          SafeArea(
            top: false,
            child: _open
                ? Padding(
                    padding: const EdgeInsets.all(8),
                    child: Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: _text,
                            maxLength: 500,
                            textInputAction: TextInputAction.send,
                            onSubmitted: (_) => _send(),
                            decoration: const InputDecoration(hintText: 'พิมพ์ข้อความ', counterText: ''),
                          ),
                        ),
                        const SizedBox(width: 8),
                        IconButton.filled(tooltip: 'ส่ง', onPressed: _sending ? null : _send, icon: const Icon(Icons.send)),
                      ],
                    ),
                  )
                : const Padding(padding: EdgeInsets.all(12), child: Text('ออเดอร์จบแล้ว')),
          ),
        ],
      ),
    );
  }
}

String clockOf(DateTime? t) => t == null ? '' : '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')} น.';
