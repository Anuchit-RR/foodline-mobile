import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:foodline_core/foodline_core.dart';

import '../data/models.dart';
import '../data/store_repository.dart';
import 'common.dart';

class OptionGroupsPage extends StatefulWidget {
  const OptionGroupsPage({super.key, required this.shopId});
  final int shopId;

  @override
  State<OptionGroupsPage> createState() => _OptionGroupsPageState();
}

class _OptionGroupsPageState extends State<OptionGroupsPage> {
  String _query = '';

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (context) {
        final repo = context.read<StoreRepository>();
        return PollBloc<List<OptionGroup>>(() => repo.optionGroups(widget.shopId));
      },
      child: Builder(
        builder: (context) {
          Future<void> edit(OptionGroup? group) async {
            final bloc = context.read<PollBloc<List<OptionGroup>>>();
            await openPage<void>(context, OptionGroupEditPage(shopId: widget.shopId, group: group));
            if (!bloc.isClosed) bloc.add(PollRequested());
          }

          return Scaffold(
            appBar: SearchAppBar(title: const Text('กลุ่มตัวเลือก'), onSearch: (q) => setState(() => _query = q)),
            floatingActionButton: FloatingActionButton.extended(onPressed: () => edit(null), icon: const Icon(Icons.add), label: const Text('เพิ่มกลุ่ม')),
            body: PollView<List<OptionGroup>>(
              builder: (context, all, busy) => ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.only(bottom: 96),
                children: [
                  if (all.isEmpty)
                    const Padding(
                      padding: EdgeInsets.all(48),
                      child: Center(child: Text('ยังไม่มีกลุ่มตัวเลือก')),
                    ),
                  for (final g in all.where((g) => matchesSearch(_query, [g.name, for (final i in g.items) i.name])))
                    Card(
                      child: ListTile(
                        title: Text(g.name),
                        subtitle: Text(
                          '${g.required ? 'บังคับเลือก' : 'ไม่บังคับ'} · เลือกได้ ${g.max} · ใช้กับ ${g.usedByMenus} เมนู\n${g.items.map((i) => i.name).join(', ')}',
                          maxLines: 3,
                          overflow: TextOverflow.ellipsis,
                        ),
                        isThreeLine: true,
                        trailing: const Icon(Icons.chevron_right),
                        onTap: () => edit(g),
                      ),
                    ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

class _ItemDraft {
  _ItemDraft([OptionItem? item]) : id = item?.id, name = TextEditingController(text: item?.name), price = TextEditingController(text: '${item?.priceDelta ?? 0}'), available = item?.available ?? true;
  final int? id;
  final TextEditingController name;
  final TextEditingController price;
  bool available;
  void dispose() {
    name.dispose();
    price.dispose();
  }
}

class OptionGroupEditPage extends StatefulWidget {
  const OptionGroupEditPage({super.key, required this.shopId, this.group});
  final int shopId;
  final OptionGroup? group;

  @override
  State<OptionGroupEditPage> createState() => _OptionGroupEditPageState();
}

class _OptionGroupEditPageState extends State<OptionGroupEditPage> {
  late final _name = TextEditingController(text: widget.group?.name);
  late final _min = TextEditingController(text: '${widget.group?.min ?? 0}');
  late final _max = TextEditingController(text: '${widget.group?.max ?? 1}');
  late bool _required = widget.group?.required ?? false;
  late final List<_ItemDraft> _items = widget.group == null ? [_ItemDraft()] : [for (final i in widget.group!.items) _ItemDraft(i)];
  final _removed = <_ItemDraft>[];
  bool _saving = false;

  @override
  void dispose() {
    for (final c in [_name, _min, _max]) {
      c.dispose();
    }
    for (final i in [..._items, ..._removed]) {
      i.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    final items = [
      for (final i in _items)
        if (i.name.text.trim().isNotEmpty) OptionItem(id: i.id, name: i.name.text.trim(), priceDelta: int.tryParse(i.price.text) ?? 0, available: i.available),
    ];
    var min = int.tryParse(_min.text) ?? 0;
    final max = int.tryParse(_max.text) ?? 1;
    if (_required && min < 1) min = 1;
    if (_name.text.trim().isEmpty) return showMessage(context, 'กรุณากรอกชื่อกลุ่ม');
    if (items.isEmpty) return showMessage(context, 'ต้องมีตัวเลือกอย่างน้อย 1 รายการ');
    if (max < 1 || max < min) return showMessage(context, 'จำนวนสูงสุดต้องไม่น้อยกว่าขั้นต่ำ และอย่างน้อย 1');
    if (items.length < max) return showMessage(context, 'จำนวนตัวเลือกต้องไม่น้อยกว่าจำนวนที่เลือกได้สูงสุด');
    final repo = context.read<StoreRepository>();
    setState(() => _saving = true);
    try {
      await repo.saveOptionGroup(widget.shopId, widget.group?.id, {
        'name': _name.text.trim(),
        'isRequired': _required,
        'minSelect': min,
        'maxSelect': max,
        'items': [for (final (i, item) in items.indexed) item.toJson(i)],
      });
      if (mounted) Navigator.pop(context);
    } on ApiException catch (e) {
      if (mounted) showMessage(context, e.message);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _delete() async {
    final repo = context.read<StoreRepository>();
    final group = widget.group!;
    if (!await confirm(context, title: 'ลบกลุ่ม "${group.name}"?', body: 'เมนูที่ใช้กลุ่มนี้ ${group.usedByMenus} รายการจะไม่มีตัวเลือกนี้อีก', ok: 'ลบ', danger: true)) return;
    try {
      await repo.deleteOptionGroup(group.id);
      if (mounted) Navigator.pop(context);
    } on ApiException catch (e) {
      if (mounted) showMessage(context, e.message);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.group == null ? 'เพิ่มกลุ่มตัวเลือก' : 'แก้ไขกลุ่มตัวเลือก'),
        actions: [if (widget.group != null) IconButton(tooltip: 'ลบกลุ่ม', icon: const Icon(Icons.delete_outline), onPressed: _delete)],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            TextField(
              controller: _name,
              decoration: const InputDecoration(labelText: 'ชื่อกลุ่ม เช่น ระดับความเผ็ด'),
            ),
            SwitchListTile(contentPadding: EdgeInsets.zero, title: const Text('บังคับให้ลูกค้าเลือก'), value: _required, onChanged: (v) => setState(() => _required = v)),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _min,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(labelText: 'เลือกอย่างน้อย'),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: TextField(
                    controller: _max,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(labelText: 'เลือกได้สูงสุด'),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            Text('ตัวเลือก', style: Theme.of(context).textTheme.titleMedium),
            for (final item in _items)
              Card(
                key: ObjectKey(item),
                margin: const EdgeInsets.only(top: 10),
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Column(
                    children: [
                      Row(
                        children: [
                          Expanded(
                            flex: 3,
                            child: TextField(
                              controller: item.name,
                              decoration: const InputDecoration(labelText: 'ชื่อ'),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            flex: 2,
                            child: TextField(
                              controller: item.price,
                              keyboardType: TextInputType.number,
                              decoration: const InputDecoration(labelText: 'ราคาเพิ่ม'),
                            ),
                          ),
                        ],
                      ),
                      Row(
                        children: [
                          const Text('มีขาย'),
                          Switch(value: item.available, onChanged: (v) => setState(() => item.available = v)),
                          const Spacer(),
                          IconButton(
                            tooltip: 'ลบตัวเลือก',
                            icon: const Icon(Icons.delete_outline),
                            onPressed: () => setState(() {
                              _items.remove(item);
                              _removed.add(item);
                            }),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            const SizedBox(height: 8),
            OutlinedButton.icon(onPressed: () => setState(() => _items.add(_ItemDraft())), icon: const Icon(Icons.add), label: const Text('เพิ่มตัวเลือก')),
          ],
        ),
      ),
      bottomNavigationBar: SaveBar(saving: _saving, onSave: _save),
    );
  }
}
