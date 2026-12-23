import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:foodline_core/foodline_core.dart';

import '../data/models.dart';
import '../data/store_repository.dart';

/// Quick "sold out" switches. Editing menus stays on the web.
class MenuPage extends StatefulWidget {
  const MenuPage({super.key, required this.shop});
  final Shop shop;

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
      child: Scaffold(
        appBar: AppBar(title: const Text('เมนู (เปิด/หมด)')),
        body: Column(
          children: [
            Padding(
              padding: const EdgeInsets.all(12),
              child: TextField(
                decoration: const InputDecoration(prefixIcon: Icon(Icons.search), hintText: 'ค้นหาเมนู'),
                onChanged: (v) => setState(() => _search = v.trim().toLowerCase()),
              ),
            ),
            Expanded(
              child: PollView<List<MenuEntry>>(
                builder: (context, all, busy) {
                  final menus = all.where((m) => m.name.toLowerCase().contains(_search)).toList();
                  return ListView.builder(
                    physics: const AlwaysScrollableScrollPhysics(),
                    itemCount: menus.length,
                    itemBuilder: (context, i) {
                      final m = menus[i];
                      return SwitchListTile(
                        title: Text(m.name),
                        subtitle: Text([?m.category, baht(m.price), if (!m.available) 'หมด'].join(' · ')),
                        value: m.available,
                        onChanged: busy.contains('menu-${m.id}')
                            ? null
                            : (on) {
                                final repo = context.read<StoreRepository>();
                                context.read<PollBloc<List<MenuEntry>>>().add(PollActionRequested('menu-${m.id}', () => repo.setAvailable(m.id, on)));
                              },
                      );
                    },
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}
