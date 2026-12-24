import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:foodline_core/foodline_core.dart';

import '../data/models.dart';
import '../data/store_repository.dart';
import 'common.dart';

class _Step {
  _Step([int? qty, int? price]) : qty = TextEditingController(text: qty?.toString()), price = TextEditingController(text: price?.toString());
  final TextEditingController qty;
  final TextEditingController price;
  void dispose() {
    qty.dispose();
    price.dispose();
  }
}

class MenuEditPage extends StatefulWidget {
  const MenuEditPage({super.key, required this.shopId, this.menu});
  final int shopId;
  final MenuEntry? menu;

  @override
  State<MenuEditPage> createState() => _MenuEditPageState();
}

class _MenuEditPageState extends State<MenuEditPage> {
  late final _name = TextEditingController(text: widget.menu?.name);
  late final _description = TextEditingController(text: widget.menu?.description);
  late final _price = TextEditingController(text: widget.menu?.price.toString());
  late final _order = TextEditingController(text: '${widget.menu?.sortOrder ?? 0}');
  late String _mode = widget.menu?.pricingMode ?? 'flat';
  late bool _available = widget.menu?.available ?? true;
  late int? _category = widget.menu?.categoryId;
  late String? _image = widget.menu?.imageUrl;
  late final List<int> _groups = [...?widget.menu?.optionGroupIds];
  late final List<_Step> _steps = [for (final s in widget.menu?.priceSteps ?? const <({int qty, int price})>[]) _Step(s.qty, s.price)];
  final _removed = <_Step>[];
  List<MenuCategory>? _categories;
  List<OptionGroup>? _allGroups;
  String? _error;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    for (final c in [_name, _description, _price, _order]) {
      c.dispose();
    }
    for (final s in [..._steps, ..._removed]) {
      s.dispose();
    }
    super.dispose();
  }

  Future<void> _load() async {
    final repo = context.read<StoreRepository>();
    setState(() => _error = null);
    try {
      final categories = await repo.categories(widget.shopId);
      final groups = await repo.optionGroups(widget.shopId);
      if (!mounted) return;
      setState(() {
        _categories = categories;
        _allGroups = groups;
      });
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    }
  }

  Future<void> _save() async {
    final price = int.tryParse(_price.text.trim());
    if (_name.text.trim().isEmpty) return showMessage(context, 'กรุณากรอกชื่อเมนู');
    if (price == null || price < 0) return showMessage(context, 'ราคาต้องเป็นจำนวนเต็ม');
    final steps = <Json>[];
    for (final s in _mode == 'step' ? _steps : const <_Step>[]) {
      final qty = int.tryParse(s.qty.text.trim());
      final total = int.tryParse(s.price.text.trim());
      if (qty == null || qty < 1 || total == null || total < 0) return showMessage(context, 'กรอกจำนวนและราคาของทุกขั้นให้ครบ');
      steps.add({'stepQty': qty, 'stepPrice': total});
    }
    if (_mode == 'step' && steps.isEmpty) return showMessage(context, 'ราคาแบบขั้นบันไดต้องมีอย่างน้อย 1 ขั้น');
    final data = <String, dynamic>{
      'name': _name.text.trim(),
      'description': _description.text.trim().isEmpty ? null : _description.text.trim(),
      'basePrice': price,
      'pricingMode': _mode,
      'priceSteps': steps,
      'categoryId': _category,
      'optionGroupIds': _groups,
      'isAvailable': _available,
      'sortOrder': int.tryParse(_order.text.trim()) ?? 0,
    };
    final repo = context.read<StoreRepository>();
    setState(() => _saving = true);
    try {
      final menu = widget.menu;
      if (menu == null) {
        await repo.createMenu(widget.shopId, {...data, 'imageUrl': ?_image});
      } else {
        // The photo is only sent when it changed: sending it replaces what is stored.
        await repo.updateMenu(menu.id, {...data, if (_image != menu.imageUrl) 'imageUrl': _image});
      }
      if (mounted) Navigator.pop(context);
    } on ApiException catch (e) {
      if (mounted) showMessage(context, e.message);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _delete() async {
    final repo = context.read<StoreRepository>();
    final menu = widget.menu!;
    if (!await confirm(context, title: 'ลบเมนู "${menu.name}"?', body: 'ลูกค้าจะไม่เห็นเมนูนี้อีก ประวัติการขายยังอยู่', ok: 'ลบเมนู', danger: true)) return;
    try {
      await repo.deleteMenu(menu.id);
      if (mounted) Navigator.pop(context);
    } on ApiException catch (e) {
      if (mounted) showMessage(context, e.message);
    }
  }

  @override
  Widget build(BuildContext context) {
    final categories = _categories;
    final groups = _allGroups;
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.menu == null ? 'เพิ่มเมนู' : 'แก้ไขเมนู'),
        actions: [if (widget.menu != null) IconButton(tooltip: 'ลบเมนู', icon: const Icon(Icons.delete_outline), onPressed: _delete)],
      ),
      body: categories == null || groups == null
          ? (_error != null ? MessageView(icon: Icons.cloud_off, message: _error!, onRetry: _load) : const Center(child: CircularProgressIndicator()))
          : SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  ImageField(label: 'รูปเมนู', url: _image, onChanged: (url) => setState(() => _image = url)),
                  const SizedBox(height: 8),
                  TextField(
                    key: const Key('menu-name'),
                    controller: _name,
                    decoration: const InputDecoration(labelText: 'ชื่อเมนู'),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _description,
                    maxLines: 3,
                    decoration: const InputDecoration(labelText: 'คำอธิบาย'),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          key: const Key('menu-price'),
                          controller: _price,
                          keyboardType: TextInputType.number,
                          decoration: const InputDecoration(labelText: 'ราคา (บาท)'),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: TextField(
                          controller: _order,
                          keyboardType: TextInputType.number,
                          decoration: const InputDecoration(labelText: 'ลำดับการแสดง'),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  DropdownButtonFormField<int?>(
                    initialValue: categories.any((c) => c.id == _category) ? _category : null,
                    decoration: const InputDecoration(labelText: 'หมวดหมู่'),
                    items: [
                      const DropdownMenuItem(value: null, child: Text('ไม่มีหมวดหมู่')),
                      for (final c in categories) DropdownMenuItem(value: c.id, child: Text(c.name)),
                    ],
                    onChanged: (v) => _category = v,
                  ),
                  SwitchListTile(contentPadding: EdgeInsets.zero, title: const Text('มีขาย'), value: _available, onChanged: (v) => setState(() => _available = v)),
                  const SizedBox(height: 4),
                  SegmentedButton<String>(
                    showSelectedIcon: false,
                    segments: const [
                      ButtonSegment(value: 'flat', label: Text('ราคาเดียว')),
                      ButtonSegment(value: 'step', label: Text('ราคาตามจำนวน')),
                    ],
                    selected: {_mode},
                    onSelectionChanged: (s) => setState(() {
                      _mode = s.first;
                      if (_mode == 'step' && _steps.isEmpty) _steps.add(_Step(1, int.tryParse(_price.text)));
                    }),
                  ),
                  if (_mode == 'step') ...[
                    for (final step in _steps)
                      Padding(
                        key: ObjectKey(step),
                        padding: const EdgeInsets.only(top: 10),
                        child: Row(
                          children: [
                            Expanded(
                              child: TextField(
                                controller: step.qty,
                                keyboardType: TextInputType.number,
                                decoration: const InputDecoration(labelText: 'จำนวน'),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: TextField(
                                controller: step.price,
                                keyboardType: TextInputType.number,
                                decoration: const InputDecoration(labelText: 'ราคารวม'),
                              ),
                            ),
                            IconButton(
                              tooltip: 'ลบขั้น',
                              icon: const Icon(Icons.delete_outline),
                              onPressed: () => setState(() {
                                _steps.remove(step);
                                _removed.add(step);
                              }),
                            ),
                          ],
                        ),
                      ),
                    TextButton.icon(onPressed: () => setState(() => _steps.add(_Step())), icon: const Icon(Icons.add), label: const Text('เพิ่มขั้นราคา')),
                  ],
                  const SizedBox(height: 16),
                  Text('กลุ่มตัวเลือกของเมนูนี้', style: Theme.of(context).textTheme.titleMedium),
                  if (groups.isEmpty) const Padding(padding: EdgeInsets.symmetric(vertical: 8), child: Text('ยังไม่มีกลุ่มตัวเลือก สร้างได้ที่หน้า "จัดการ"')),
                  for (final g in groups)
                    CheckboxListTile(
                      contentPadding: EdgeInsets.zero,
                      title: Text(g.name),
                      subtitle: Text(g.items.map((i) => i.name).join(', '), maxLines: 1, overflow: TextOverflow.ellipsis),
                      value: _groups.contains(g.id),
                      onChanged: (on) => setState(() => on == true ? _groups.add(g.id) : _groups.remove(g.id)),
                    ),
                ],
              ),
            ),
      bottomNavigationBar: categories == null || groups == null ? null : SaveBar(saving: _saving, onSave: _save),
    );
  }
}
