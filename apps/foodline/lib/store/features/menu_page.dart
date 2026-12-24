import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:foodline_core/foodline_core.dart';

import '../data/models.dart';
import '../data/store_repository.dart';
import 'common.dart';
import 'menu_edit_page.dart';

/// The menu: sold-out switches for everyone with access, full editing for those who run the shop.
class MenuPage extends StatefulWidget {
  const MenuPage({super.key, required this.shop, required this.canEdit});
  final Shop shop;
  final bool canEdit;

  @override
  State<MenuPage> createState() => _MenuPageState();
}

class _MenuPageState extends State<MenuPage> {
  String _search = '';

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (context) {
        final repo = context.read<StoreRepository>();
        return PollBloc<List<MenuEntry>>(() => repo.menus(widget.shop.id));
      },
      child: Builder(
        builder: (context) {
          Future<void> edit(MenuEntry? menu) async {
            final bloc = context.read<PollBloc<List<MenuEntry>>>();
            await openPage<void>(context, MenuEditPage(shopId: widget.shop.id, menu: menu));
            if (!bloc.isClosed) bloc.add(PollRequested());
          }

          return Scaffold(
            appBar: AppBar(title: const Text('เมนู')),
            floatingActionButton: widget.canEdit ? FloatingActionButton.extended(onPressed: () => edit(null), icon: const Icon(Icons.add), label: const Text('เพิ่มเมนู')) : null,
            body: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
                  child: TextField(
                    decoration: const InputDecoration(prefixIcon: Icon(Icons.search), hintText: 'ค้นหาเมนู'),
                    onChanged: (v) => setState(() => _search = v.trim().toLowerCase()),
                  ),
                ),
                Expanded(
                  child: PollView<List<MenuEntry>>(
                    builder: (context, all, busy) {
                      final groups = <String, List<MenuEntry>>{};
                      for (final m in all.where((m) => m.name.toLowerCase().contains(_search))) {
                        (groups[m.category ?? 'ไม่มีหมวดหมู่'] ??= []).add(m);
                      }
                      return ListView(
                        physics: const AlwaysScrollableScrollPhysics(),
                        padding: const EdgeInsets.only(bottom: 96),
                        children: [
                          if (groups.isEmpty) const Padding(padding: EdgeInsets.all(48), child: Center(child: Text('ไม่พบเมนู'))),
                          for (final entry in groups.entries) ...[
                            SectionTitle(entry.key),
                            for (final m in entry.value) _MenuRow(menu: m, busy: busy.contains('menu-${m.id}'), onTap: widget.canEdit ? () => edit(m) : null),
                          ],
                        ],
                      );
                    },
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _MenuRow extends StatelessWidget {
  const _MenuRow({required this.menu, required this.busy, this.onTap});
  final MenuEntry menu;
  final bool busy;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final url = menu.imageUrl;
    final placeholder = Container(color: Theme.of(context).colorScheme.surfaceContainerHigh, child: const Icon(Icons.restaurant));
    return Card(
      child: ListTile(
        contentPadding: const EdgeInsets.all(10),
        leading: ClipRRect(
          borderRadius: BorderRadius.circular(14),
          child: SizedBox(
            width: 60,
            height: 60,
            child: url == null ? placeholder : Image.network(url, fit: BoxFit.cover, errorBuilder: (_, _, _) => placeholder),
          ),
        ),
        title: Text(menu.name, maxLines: 2, overflow: TextOverflow.ellipsis),
        subtitle: Text('${baht(menu.price)}${menu.available ? '' : ' · หมด'}'),
        trailing: Switch(
          value: menu.available,
          onChanged: busy
              ? null
              : (on) {
                  final repo = context.read<StoreRepository>();
                  context.read<PollBloc<List<MenuEntry>>>().add(PollActionRequested('menu-${menu.id}', () => repo.setAvailable(menu.id, on)));
                },
        ),
        onTap: onTap,
      ),
    );
  }
}
