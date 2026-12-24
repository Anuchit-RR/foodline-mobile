import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:foodline_core/foodline_core.dart';

import '../data/models.dart';
import '../data/store_repository.dart';

class CategoriesPage extends StatefulWidget {
  const CategoriesPage({super.key, required this.shopId});
  final int shopId;

  @override
  State<CategoriesPage> createState() => _CategoriesPageState();
}

class _CategoriesPageState extends State<CategoriesPage> {
  String _query = '';

  Future<void> _edit(BuildContext context, MenuCategory? category, int nextOrder) async {
    final bloc = context.read<PollBloc<List<MenuCategory>>>();
    final repo = context.read<StoreRepository>();
    final name = TextEditingController(text: category?.name);
    final order = TextEditingController(text: '${category?.sortOrder ?? nextOrder}');
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(category == null ? 'เพิ่มหมวดหมู่' : 'แก้ไขหมวดหมู่'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: name,
              autofocus: true,
              decoration: const InputDecoration(labelText: 'ชื่อหมวดหมู่'),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: order,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(labelText: 'ลำดับการแสดง'),
            ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('ยกเลิก')),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('บันทึก')),
        ],
      ),
    );
    if (ok != true || name.text.trim().isEmpty) return;
    bloc.add(PollActionRequested('category', () => repo.saveCategory(widget.shopId, category?.id, {'name': name.text.trim(), 'sortOrder': int.tryParse(order.text) ?? 0})));
  }

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (context) {
        final repo = context.read<StoreRepository>();
        return PollBloc<List<MenuCategory>>(() => repo.categories(widget.shopId));
      },
      child: Builder(
        builder: (context) => Scaffold(
          appBar: SearchAppBar(title: const Text('หมวดหมู่เมนู'), onSearch: (q) => setState(() => _query = q)),
          floatingActionButton: FloatingActionButton.extended(
            onPressed: () => _edit(context, null, context.read<PollBloc<List<MenuCategory>>>().state.data?.length ?? 0),
            icon: const Icon(Icons.add),
            label: const Text('เพิ่มหมวดหมู่'),
          ),
          body: PollView<List<MenuCategory>>(
            builder: (context, all, busy) => ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.only(bottom: 96),
              children: [
                if (all.isEmpty)
                  const Padding(
                    padding: EdgeInsets.all(48),
                    child: Center(child: Text('ยังไม่มีหมวดหมู่')),
                  ),
                for (final c in all.where((c) => matchesSearch(_query, [c.name])))
                  Card(
                    child: ListTile(
                      title: Text(c.name),
                      subtitle: Text('${c.menuCount} เมนู · ลำดับ ${c.sortOrder}'),
                      onTap: () => _edit(context, c, c.sortOrder),
                      trailing: IconButton(
                        tooltip: 'ลบหมวดหมู่',
                        icon: const Icon(Icons.delete_outline),
                        onPressed: () async {
                          final bloc = context.read<PollBloc<List<MenuCategory>>>();
                          final repo = context.read<StoreRepository>();
                          if (await confirm(context, title: 'ลบ "${c.name}"?', body: 'เมนูในหมวดนี้จะไม่ถูกลบ แต่จะไม่มีหมวดหมู่', ok: 'ลบ', danger: true)) {
                            bloc.add(PollActionRequested('category-${c.id}', () => repo.deleteCategory(c.id)));
                          }
                        },
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
