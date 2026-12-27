import 'package:flutter/material.dart';
import 'package:foodline_core/foodline_core.dart';

import '../pos/pay_page.dart';
import '../pos/receipt.dart';
import 'kit.dart';

class _Line {
  _Line(this.menu, this.optionIds, this.optionNames, this.unit);
  final Json menu;
  final List<int> optionIds;
  final List<String> optionNames;
  final int unit;
  int qty = 1;
}

/// Selling at the counter: pay now, or send to a table and pay later. The server prices it.
class CounterOrderPage extends StatefulWidget {
  const CounterOrderPage({super.key, required this.shopId});
  final int shopId;

  @override
  State<CounterOrderPage> createState() => _CounterOrderPageState();
}

class _CounterOrderPageState extends State<CounterOrderPage> {
  List<Json>? _menus;
  List<Json> _tables = const [];
  String? _error;
  final _cart = <_Line>[];
  String _query = '';
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _error = null);
    final api = apiOf(context);
    try {
      final menus = await getList(api, '/api/menus', query: {'storeId': widget.shopId});
      final tables = await getList(api, '/api/tables', query: {'storeId': widget.shopId});
      if (mounted) {
        setState(() {
          _menus = menus.where((m) => asBool(m['isAvailable'], true)).toList();
          _tables = tables;
        });
      }
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    }
  }

  Future<void> _add(Json menu) async {
    final groups = asJsonList(menu['optionGroups']);
    var picked = <int>[];
    if (groups.isNotEmpty) {
      final result = await showModalBottomSheet<List<int>>(
        context: context,
        isScrollControlled: true,
        builder: (_) => _Options(menu: menu),
      );
      if (result == null) return;
      picked = result;
    }
    final options = [for (final g in groups) ...asJsonList(g['options']).where((o) => picked.contains(asInt(o['id'])))];
    final unit = asInt(menu['basePrice']) + options.fold<int>(0, (n, o) => n + asInt(o['priceDelta']));
    setState(() {
      final same = _cart.where((l) => l.menu['id'] == menu['id'] && l.optionIds.join(',') == picked.join(','));
      if (same.isNotEmpty) {
        same.first.qty++;
      } else {
        _cart.add(_Line(menu, picked, [for (final o in options) asString(o['name'])], unit));
      }
    });
  }

  Json _order(Map<String, Object?> extra) => {
    ...extra,
    'storeId': widget.shopId,
    'items': [
      for (final l in _cart) {'menuId': l.menu['id'], 'qty': l.qty, 'selectedOptionIds': l.optionIds},
    ],
  };

  /// Keyed-in orders are already accepted, so their ticket prints here.
  Future<void> _printTicket(int orderId, String title, {String? remark}) async {
    final lines = [for (final l in _cart) (qty: l.qty, name: asString(l.menu['name']), options: l.optionNames, remark: null as String?)];
    try {
      final setup = await PrinterSetup.load();
      if (!setup.kitchen || setup.kind == PrinterKind.none) return;
      await printPicture(
        await drawKitchenTicket(title: '#$orderId · $title', lines: lines, remark: remark, paper: setup.paper),
        setup,
        name: 'kitchen-$orderId',
      );
    } on PrintFailure catch (e) {
      if (mounted) showMessage(context, e.message);
    } catch (e) {
      if (mounted) showMessage(context, 'พิมพ์ใบครัวไม่สำเร็จ: $e');
    }
  }

  Future<void> _sendToKitchen() async {
    if (_tables.isEmpty) return showMessage(context, 'ยังไม่มีโต๊ะ เพิ่มได้ที่เมนูโต๊ะและ QR');
    var sent = const <String, dynamic>{};
    var table = '';
    String? note;
    final saved = await editForm(
      context,
      title: 'ส่งครัว · จ่ายทีหลัง',
      save: 'ส่งเข้าครัว',
      fields: [
        F('tableNumber', 'โต๊ะ', type: FType.choice, required: true, options: [for (final t in _tables) (asString(t['name']), 'โต๊ะ ${t['name']}')]),
        const F('customerName', 'ชื่อลูกค้า (ไม่บังคับ)'),
        const F('remark', 'หมายเหตุ', type: FType.multiline),
      ],
      onSubmit: (v) async {
        sent = asJson(await apiOf(context).post('/api/admin/orders', _order({...v, 'diningOption': 'eat_in'})));
        table = asString(v['tableNumber']);
        note = asStringOrNull(v['remark']);
      },
    );
    if (saved && mounted) {
      await _printTicket(asInt(sent['id']), 'โต๊ะ $table', remark: note);
      if (!mounted) return;
      setState(_cart.clear);
      showMessage(context, 'ส่งเข้าครัวแล้ว');
    }
  }

  Future<void> _payNow() async {
    setState(() => _busy = true);
    final api = apiOf(context);
    try {
      final order = asJson(await api.post('/api/admin/orders', _order({'diningOption': 'takeaway'})));
      if (!mounted) return;
      final paid = await openPage<bool>(context, PayPage(shopId: widget.shopId, orderId: asInt(order['id']), total: asInt(order['totalAmount'])));
      if (paid == true) {
        await _printTicket(asInt(order['id']), 'หน้าร้าน');
        if (mounted) setState(_cart.clear);
      } else {
        // Nothing was paid: take the order back, so the kitchen does not cook it.
        await api.patch('/api/orders/${order['id']}', {'status': 'rejected'});
      }
    } on ApiException catch (e) {
      if (mounted) showMessage(context, e.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final menus = _menus;
    final total = _cart.fold(0, (n, l) => n + l.unit * l.qty);
    return Scaffold(
      appBar: SearchAppBar(title: const Text('ขายหน้าร้าน'), onSearch: (q) => setState(() => _query = q)),
      body: menus == null
          ? (_error != null ? MessageView(icon: Icons.cloud_off, message: _error!, onRetry: _load) : const Center(child: CircularProgressIndicator()))
          : ListView(
              padding: const EdgeInsets.only(bottom: 16),
              children: [
                if (_cart.isNotEmpty) ...[
                  const SectionTitle('รายการที่สั่ง'),
                  for (final l in _cart)
                    Card(
                      child: ListTile(
                        title: Text(asString(l.menu['name'])),
                        subtitle: Text([...l.optionNames, baht(l.unit * l.qty)].join(' · ')),
                        trailing: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            IconButton(tooltip: 'ลด', icon: const Icon(Icons.remove_circle_outline), onPressed: () => setState(() => l.qty > 1 ? l.qty-- : _cart.remove(l))),
                            Text('${l.qty}', style: Theme.of(context).textTheme.titleMedium),
                            IconButton(tooltip: 'เพิ่ม', icon: const Icon(Icons.add_circle_outline), onPressed: () => setState(() => l.qty++)),
                          ],
                        ),
                      ),
                    ),
                ],
                const SectionTitle('เมนู'),
                for (final m in menus.where((m) => matchesSearch(_query, [m['name']])))
                  Row2(title: asString(m['name']), subtitle: baht(asInt(m['basePrice'])), trailing: const Icon(Icons.add), onTap: () => _add(m)),
              ],
            ),
      bottomNavigationBar: _cart.isEmpty
          ? null
          : SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
                child: Row(
                  children: [
                    Expanded(
                      child: OutlinedButton(onPressed: _busy ? null : _sendToKitchen, child: const Text('จ่ายทีหลัง')),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      flex: 2,
                      child: FilledButton(onPressed: _busy ? null : _payNow, child: Text('จ่ายเลย · ${baht(total)}')),
                    ),
                  ],
                ),
              ),
            ),
    );
  }
}

class _Options extends StatefulWidget {
  const _Options({required this.menu});
  final Json menu;

  @override
  State<_Options> createState() => _OptionsState();
}

class _OptionsState extends State<_Options> {
  final _picked = <int>{};

  void _toggle(Json group, int id, bool on) {
    final ids = [for (final o in asJsonList(group['options'])) asInt(o['id'])];
    final max = asInt(group['maxSelect'], 1);
    setState(() {
      if (!on) {
        _picked.remove(id);
      } else if (max == 1) {
        _picked
          ..removeAll(ids)
          ..add(id);
      } else if (ids.where(_picked.contains).length < max) {
        _picked.add(id);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final groups = asJsonList(widget.menu['optionGroups']);
    final missing = groups.any((g) {
      final need = asBool(g['isRequired']) ? (asInt(g['minSelect']) < 1 ? 1 : asInt(g['minSelect'])) : asInt(g['minSelect']);
      return asJsonList(g['options']).where((o) => _picked.contains(asInt(o['id']))).length < need;
    });
    return SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * 0.8),
        child: ListView(
          shrinkWrap: true,
          children: [
            for (final g in groups) ...[
              SectionTitle('${g['name']}${asBool(g['isRequired']) ? ' (ต้องเลือก)' : ''}'),
              for (final o in asJsonList(g['options']))
                if (asBool(o['isAvailable'], true))
                  CheckboxListTile(
                    title: Text(asString(o['name'])),
                    secondary: asInt(o['priceDelta']) == 0 ? null : Text('+${baht(asInt(o['priceDelta']))}'),
                    value: _picked.contains(asInt(o['id'])),
                    onChanged: (on) => _toggle(g, asInt(o['id']), on == true),
                  ),
            ],
            Padding(
              padding: const EdgeInsets.all(16),
              child: FilledButton(onPressed: missing ? null : () => Navigator.pop(context, _picked.toList()), child: const Text('ใส่ตะกร้า')),
            ),
          ],
        ),
      ),
    );
  }
}
