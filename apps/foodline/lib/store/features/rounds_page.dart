import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:foodline_core/foodline_core.dart';

import '../data/store_repository.dart';
import 'common.dart';
import 'settings_form_page.dart';

class _Round {
  _Round(this.id, this.time, this.label, this.active);
  final int? id;
  String time;
  final TextEditingController label;
  bool active;
}

/// Delivery rounds. Saving replaces the whole list, so it must load before it may save.
class RoundsPage extends StatefulWidget {
  const RoundsPage({super.key, required this.shopId});
  final int shopId;

  @override
  State<RoundsPage> createState() => _RoundsPageState();
}

class _RoundsPageState extends State<RoundsPage> {
  List<_Round>? _rounds;
  String? _error;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    for (final r in _rounds ?? const <_Round>[]) {
      r.label.dispose();
    }
    super.dispose();
  }

  Future<void> _load() async {
    setState(() => _error = null);
    try {
      final data = await context.read<StoreRepository>().deliveryRounds(widget.shopId);
      if (!mounted) return;
      setState(() => _rounds = [
            for (final r in data) _Round(asInt(r['id']), asString(r['time']), TextEditingController(text: asString(r['label'])), asBool(r['isActive'], true)),
          ]);
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    }
  }

  Future<void> _add() async {
    final time = await pickTime(context, '12:00');
    if (time != null) setState(() => _rounds!.add(_Round(null, time, TextEditingController(), true)));
  }

  Future<void> _save() async {
    final repo = context.read<StoreRepository>();
    setState(() => _saving = true);
    try {
      final sorted = [..._rounds!]..sort((a, b) => a.time.compareTo(b.time));
      await repo.updateShop(widget.shopId, {
        'deliveryRounds': [
          for (final (i, r) in sorted.indexed) {'id': ?r.id, 'time': r.time, 'label': r.label.text.trim().isEmpty ? null : r.label.text.trim(), 'sortOrder': i, 'isActive': r.active},
        ],
      });
      if (!mounted) return;
      showMessage(context, 'บันทึกแล้ว');
      Navigator.pop(context);
    } on ApiException catch (e) {
      if (mounted) showMessage(context, e.message);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final rounds = _rounds;
    return Scaffold(
      appBar: AppBar(title: const Text('รอบจัดส่ง'), actions: [if (rounds != null) IconButton(tooltip: 'เพิ่มรอบ', icon: const Icon(Icons.add), onPressed: _add)]),
      body: rounds == null
          ? (_error != null ? MessageView(icon: Icons.cloud_off, message: _error!, onRetry: _load) : const Center(child: CircularProgressIndicator()))
          : rounds.isEmpty
              ? const MessageView(icon: Icons.schedule, message: 'ยังไม่มีรอบจัดส่ง กด + เพื่อเพิ่ม')
              : ListView(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  children: [
                    for (final r in rounds)
                      Card(
                        key: ObjectKey(r),
                        child: Padding(
                          padding: const EdgeInsets.all(12),
                          child: Column(
                            children: [
                              Row(
                                children: [
                                  OutlinedButton.icon(
                                    onPressed: () async {
                                      final time = await pickTime(context, r.time);
                                      if (time != null) setState(() => r.time = time);
                                    },
                                    icon: const Icon(Icons.schedule),
                                    label: Text(r.time),
                                  ),
                                  const Spacer(),
                                  const Text('ใช้งาน'),
                                  Switch(value: r.active, onChanged: (on) => setState(() => r.active = on)),
                                  IconButton(
                                    tooltip: 'ลบรอบ',
                                    icon: const Icon(Icons.delete_outline),
                                    onPressed: () => setState(() => rounds.remove(r)),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 8),
                              TextField(controller: r.label, decoration: const InputDecoration(labelText: 'ชื่อรอบ (ไม่บังคับ)')),
                            ],
                          ),
                        ),
                      ),
                  ],
                ),
      bottomNavigationBar: rounds == null ? null : SaveBar(saving: _saving, onSave: _save),
    );
  }
}
