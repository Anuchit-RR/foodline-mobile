import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:foodline_core/foodline_core.dart';

import 'kit.dart';

/// Campaign ideas from the shop's own numbers. Saving makes a draft; sending stays a separate step.
class AiIdeasPage extends StatefulWidget {
  const AiIdeasPage({super.key, required this.shopId});
  final int shopId;

  @override
  State<AiIdeasPage> createState() => _AiIdeasPageState();
}

class _AiIdeasPageState extends State<AiIdeasPage> {
  final _goal = TextEditingController();
  Json? _status;
  Json? _result;
  String? _error;
  bool _busy = false;
  final _saved = <int>{};

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _goal.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() => _error = null);
    try {
      final s = asJson(await apiOf(context).get('/api/admin/marketing-ai', query: {'storeId': widget.shopId}));
      if (mounted) setState(() => _status = s);
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    }
  }

  Future<void> _ask() async {
    setState(() => _busy = true);
    try {
      final r = asJson(await apiOf(context).post('/api/admin/marketing-ai', {'storeId': widget.shopId, 'goal': _goal.text.trim()}));
      if (!mounted) return;
      setState(() {
        _result = r;
        _saved.clear();
      });
      await _load();
    } on ApiException catch (e) {
      if (mounted) showMessage(context, e.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _save(Json idea, int index) async {
    final coupon = idea['coupon'] == null ? null : asJson(idea['coupon']);
    final template = coupon != null ? 'coupon' : (idea['template'] == 'coupon' ? 'promotion' : idea['template']);
    try {
      await apiOf(context).post('/api/broadcasts', {
        'storeId': widget.shopId,
        'name': idea['name'],
        'template': template,
        'content': {'title': idea['title'], 'body': idea['body'], 'ctaLabel': idea['ctaLabel'], 'coupon': coupon},
        'audience': {'segments': idea['segments'], 'inactiveDaysMin': idea['inactiveDaysMin']},
        'action': 'draft',
      });
      if (!mounted) return;
      setState(() => _saved.add(index));
      showMessage(context, 'เก็บเป็นร่างแล้ว เปิดดูและกดส่งจากหน้า Broadcast');
    } on ApiException catch (e) {
      if (mounted) showMessage(context, e.message);
    }
  }

  Widget _idea(Json idea, int index) {
    final theme = Theme.of(context);
    final coupon = idea['coupon'] == null ? null : asJson(idea['coupon']);
    final segments = (idea['segments'] as List?) ?? const [];
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(asString(idea['name']), style: theme.textTheme.titleMedium),
            Text(asString(idea['why']), style: theme.textTheme.bodySmall),
            const Divider(),
            Text(asString(idea['title']), style: theme.textTheme.titleSmall),
            Text(asString(idea['body'])),
            const SizedBox(height: 8),
            Text(
              [
                'ส่งถึง: ${segments.isEmpty ? 'ทุกคน' : segments.join(', ')}',
                if (idea['inactiveDaysMin'] != null) 'ไม่สั่งเกิน ${idea['inactiveDaysMin']} วัน',
                if (coupon != null) 'คูปองลด ${coupon['value']}${coupon['discountType'] == 'percent' ? '%' : ' บาท'} ขั้นต่ำ ${coupon['minSpend']} ใช้ได้ ${coupon['validDays']} วัน',
              ].join(' · '),
              style: theme.textTheme.bodySmall,
            ),
            const SizedBox(height: 8),
            FilledButton.tonal(onPressed: _saved.contains(index) ? null : () => _save(idea, index), child: Text(_saved.contains(index) ? 'เก็บแล้ว' : 'เก็บเป็นร่าง')),
            TextButton.icon(
              icon: const Icon(Icons.copy),
              label: const Text('คัดลอกโพสต์โซเชียล'),
              onPressed: () async {
                await Clipboard.setData(ClipboardData(text: asString(idea['socialPost'])));
                if (mounted) showMessage(context, 'คัดลอกแล้ว');
              },
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final status = _status;
    final result = _result;
    return Scaffold(
      appBar: AppBar(title: const Text('ช่วยคิดแคมเปญ')),
      body: status == null
          ? (_error != null ? MessageView(icon: Icons.cloud_off, message: _error!, onRetry: _load) : const Center(child: CircularProgressIndicator()))
          : !asBool(status['enabled'])
          ? const MessageView(icon: Icons.auto_awesome, message: 'ยังไม่ได้เปิดใช้ AI บนเซิร์ฟเวอร์')
          : ListView(
              padding: const EdgeInsets.only(bottom: 24),
              children: [
                Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (!asBool(status['free']))
                        TextField(
                          controller: _goal,
                          maxLength: 500,
                          maxLines: 2,
                          decoration: const InputDecoration(labelText: 'อยากได้อะไร (ไม่ใส่ก็ได้)', hintText: 'เช่น เพิ่มยอดวันธรรมดา ดันเมนูใหม่'),
                        ),
                      FilledButton.icon(onPressed: _busy || asInt(status['remaining']) <= 0 ? null : _ask, icon: const Icon(Icons.auto_awesome), label: Text(_busy ? 'กำลังคิด…' : 'คิดให้หน่อย')),
                      const SizedBox(height: 6),
                      Text(
                        asBool(status['free'])
                            ? 'คิดจากยอดขายของร้านด้วยสูตรในระบบ ไม่มีค่าใช้จ่าย'
                            : 'ส่งให้ AI เฉพาะยอดรวมของร้าน ไม่มีชื่อหรือเบอร์ลูกค้า · เหลือ ${status['remaining']} ครั้งใน 24 ชั่วโมง',
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ],
                  ),
                ),
                if (result != null) ...[
                  Padding(padding: const EdgeInsets.symmetric(horizontal: 16), child: Text(asString(result['summary']))),
                  for (final (i, idea) in asJsonList(result['ideas']).indexed) _idea(idea, i),
                ],
              ],
            ),
    );
  }
}
