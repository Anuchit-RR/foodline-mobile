/// Shared building blocks for the back-office screens: a list that refreshes, and a form that saves.
library;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:foodline_core/foodline_core.dart';

import '../data/store_repository.dart';
import '../features/common.dart';
import '../features/settings_form_page.dart' show pickTime;

export '../features/common.dart' show openPage;

ApiClient apiOf(BuildContext context) => context.read<StoreRepository>().api;

Future<List<Json>> getList(ApiClient api, String path, {Map<String, dynamic>? query, String? key}) async {
  final data = await api.get(path, query: query);
  return asJsonList(key == null ? data : asJson(data)[key]);
}

/// "31/12/2026" from an ISO timestamp, in the phone's time zone.
String thaiDate(Object? iso) {
  final t = asDate(iso);
  if (t == null) return '–';
  return '${t.day.toString().padLeft(2, '0')}/${t.month.toString().padLeft(2, '0')}/${t.year}';
}

String isoDay(DateTime d) => '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

enum FType { text, multiline, integer, decimal, toggle, choice, multi, date, dateTime, time, image, password }

class F {
  const F(this.key, this.label, {this.type = FType.text, this.required = false, this.hint, this.options = const [], this.initial, this.visible});
  final String key;
  final String label;
  final FType type;
  final bool required;
  final String? hint;
  final List<(Object?, String)> options;
  final Object? initial;

  /// Hides the field (and leaves it out of the result) unless the other values call for it.
  final bool Function(Map<String, Object?> values)? visible;
}

/// Opens a form; [onSubmit] talks to the server and the form closes only if that worked.
/// Returns true when something was saved.
Future<bool> editForm(
  BuildContext context, {
  required String title,
  required List<F> fields,
  required Future<void> Function(Json values) onSubmit,
  Json? initial,
  String save = 'บันทึก',
  String? intro,
}) async => await openPage<bool>(context, _FormPage(title: title, fields: fields, onSubmit: onSubmit, initial: initial, save: save, intro: intro)) ?? false;

class _FormPage extends StatefulWidget {
  const _FormPage({required this.title, required this.fields, required this.onSubmit, this.initial, required this.save, this.intro});
  final String title;
  final List<F> fields;
  final Future<void> Function(Json) onSubmit;
  final Json? initial;
  final String save;
  final String? intro;

  @override
  State<_FormPage> createState() => _FormPageState();
}

class _FormPageState extends State<_FormPage> {
  final _text = <String, TextEditingController>{};
  final _values = <String, Object?>{};
  bool _saving = false;

  static const _typed = [FType.text, FType.multiline, FType.integer, FType.decimal, FType.password];

  @override
  void initState() {
    super.initState();
    for (final f in widget.fields) {
      final value = widget.initial?[f.key] ?? f.initial;
      if (_typed.contains(f.type)) {
        _text[f.key] = TextEditingController(text: value == null ? '' : '$value');
      } else {
        _values[f.key] = switch (f.type) {
          FType.toggle => value == true,
          FType.multi => [...(value as List? ?? const [])],
          FType.date => asDate(value) == null ? null : isoDay(asDate(value)!),
          FType.dateTime => asDate(value),
          _ => value,
        };
      }
    }
  }

  @override
  void dispose() {
    for (final c in _text.values) {
      c.dispose();
    }
    super.dispose();
  }

  Map<String, Object?> get _current => {..._values, for (final e in _text.entries) e.key: e.value.text.trim()};

  Future<void> _submit() async {
    final out = <String, dynamic>{};
    final current = _current;
    for (final f in widget.fields) {
      if (f.visible != null && !f.visible!(current)) continue;
      Object? value = current[f.key];
      if (_typed.contains(f.type)) {
        final raw = value as String;
        if (raw.isEmpty) {
          value = null;
        } else if (f.type == FType.integer || f.type == FType.decimal) {
          value = f.type == FType.integer ? int.tryParse(raw) : num.tryParse(raw);
          if (value == null) return showMessage(context, '${f.label} ต้องเป็นตัวเลข');
        }
      } else if (f.type == FType.dateTime) {
        value = (value as DateTime?)?.toUtc().toIso8601String();
      }
      if (f.required && (value == null || (value is List && value.isEmpty))) return showMessage(context, 'กรุณากรอก${f.label}');
      out[f.key] = value;
    }
    setState(() => _saving = true);
    try {
      await widget.onSubmit(out);
      if (mounted) Navigator.pop(context, true);
    } on ApiException catch (e) {
      if (mounted) showMessage(context, e.message);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<DateTime?> _pickDate(DateTime? current) => showDatePicker(context: context, initialDate: current ?? DateTime.now(), firstDate: DateTime(2020), lastDate: DateTime(2100));

  Widget _picker(F f, String? shown, Future<void> Function() pick) => Card(
    margin: EdgeInsets.zero,
    child: ListTile(
      title: Text(f.label),
      subtitle: Text(shown ?? f.hint ?? 'ไม่กำหนด'),
      trailing: shown == null ? const Icon(Icons.chevron_right) : IconButton(tooltip: 'ล้างค่า ${f.label}', icon: const Icon(Icons.close), onPressed: () => setState(() => _values[f.key] = null)),
      onTap: pick,
    ),
  );

  Widget _field(F f) {
    switch (f.type) {
      case FType.toggle:
        return Card(
          margin: EdgeInsets.zero,
          child: SwitchListTile(title: Text(f.label), subtitle: f.hint == null ? null : Text(f.hint!), value: _values[f.key] == true, onChanged: (v) => setState(() => _values[f.key] = v)),
        );
      case FType.choice:
        return DropdownButtonFormField<Object?>(
          key: Key(f.key),
          initialValue: f.options.any((o) => o.$1 == _values[f.key]) ? _values[f.key] : null,
          isExpanded: true,
          decoration: InputDecoration(labelText: f.label, helperText: f.hint),
          items: [
            for (final o in f.options)
              DropdownMenuItem(
                value: o.$1,
                child: Text(o.$2, overflow: TextOverflow.ellipsis),
              ),
          ],
          onChanged: (v) => setState(() => _values[f.key] = v),
        );
      case FType.multi:
        final picked = _values[f.key] as List;
        return InputDecorator(
          decoration: InputDecoration(labelText: f.label, helperText: f.hint),
          child: f.options.isEmpty
              ? const Text('ไม่มีรายการให้เลือก')
              : Wrap(
                  spacing: 8,
                  children: [
                    for (final o in f.options) FilterChip(label: Text(o.$2), selected: picked.contains(o.$1), onSelected: (on) => setState(() => on ? picked.add(o.$1) : picked.remove(o.$1))),
                  ],
                ),
        );
      case FType.date:
        final value = _values[f.key] as String?;
        return _picker(f, value == null ? null : thaiDate(value), () async {
          final d = await _pickDate(asDate(value));
          if (d != null) setState(() => _values[f.key] = isoDay(d));
        });
      case FType.dateTime:
        final value = _values[f.key] as DateTime?;
        return _picker(f, value == null ? null : dayAndClock(value), () async {
          final d = await _pickDate(value);
          if (d == null || !mounted) return;
          final time = await pickTime(context, value == null ? '00:00' : clock(value));
          if (time == null) return;
          final parts = time.split(':');
          setState(() => _values[f.key] = DateTime(d.year, d.month, d.day, int.parse(parts[0]), int.parse(parts[1])));
        });
      case FType.time:
        final value = _values[f.key] as String?;
        return _picker(f, value, () async {
          final t = await pickTime(context, value);
          if (t != null) setState(() => _values[f.key] = t);
        });
      case FType.image:
        return ImageField(label: f.label, url: _values[f.key] as String?, onChanged: (url) => setState(() => _values[f.key] = url));
      default:
        final number = f.type == FType.integer || f.type == FType.decimal;
        return TextField(
          key: Key(f.key),
          controller: _text[f.key],
          obscureText: f.type == FType.password,
          keyboardType: number ? const TextInputType.numberWithOptions(decimal: true, signed: true) : null,
          inputFormatters: number ? [FilteringTextInputFormatter.allow(RegExp(r'[0-9.\-]'))] : null,
          maxLines: f.type == FType.multiline ? 3 : 1,
          onChanged: widget.fields.any((x) => x.visible != null) ? (_) => setState(() {}) : null,
          decoration: InputDecoration(labelText: f.label, helperText: f.hint, helperMaxLines: 3),
        );
    }
  }

  @override
  Widget build(BuildContext context) {
    final current = _current;
    return Scaffold(
      appBar: AppBar(title: Text(widget.title)),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (widget.intro != null) Padding(padding: const EdgeInsets.only(bottom: 16), child: Text(widget.intro!)),
            for (final f in widget.fields)
              if (f.visible == null || f.visible!(current)) Padding(key: ValueKey(f.key), padding: const EdgeInsets.only(bottom: 14), child: _field(f)),
          ],
        ),
      ),
      bottomNavigationBar: SaveBar(saving: _saving, onSave: _submit, label: widget.save),
    );
  }
}

/// What a row or a button can do to the list it sits in.
class ListActions {
  ListActions({required this.reload, required this.run});

  final void Function() reload;

  /// A one-tap change; errors are shown to the user and the list is loaded again.
  final void Function(String key, Future<void> Function() change) run;

  Future<void> confirmRun(BuildContext context, String key, Future<void> Function() change, {required String title, String? body, String ok = 'ยืนยัน', bool danger = true}) async {
    if (await confirm(context, title: title, body: body, ok: ok, danger: danger)) run(key, change);
  }

  Future<void> form(BuildContext context, {required String title, required List<F> fields, required Future<void> Function(Json) onSubmit, Json? initial, String save = 'บันทึก', String? intro}) async {
    if (await editForm(context, title: title, fields: fields, onSubmit: onSubmit, initial: initial, save: save, intro: intro)) reload();
  }
}

/// A back-office screen: loads [load], draws it with [children], and offers an optional add button.
class DataPage<T extends Object> extends StatefulWidget {
  const DataPage({super.key, required this.title, required this.load, required this.children, this.addLabel, this.onAdd, this.actions});
  final String title;
  final Future<T> Function() load;
  final List<Widget> Function(BuildContext context, T data, ListActions list) children;
  final String? addLabel;
  final void Function(BuildContext context, ListActions list, T? data)? onAdd;
  final List<Widget> Function(BuildContext context, ListActions list)? actions;

  @override
  State<DataPage<T>> createState() => _DataPageState<T>();
}

class _DataPageState<T extends Object> extends State<DataPage<T>> {
  String _query = '';

  /// While searching, only the matching records are left on screen.
  List<Widget> _filtered(List<Widget> children) {
    if (_query.isEmpty) return children;
    final found = [
      for (final w in children)
        if (w is Row2 && matchesSearch(_query, [w.title, w.subtitle, w.pill])) w,
    ];
    return found.isEmpty ? const [Empty('ไม่พบที่ค้นหา')] : found;
  }

  @override
  Widget build(BuildContext context) {
    final DataPage<T>(:title, :load, :children, :addLabel, :onAdd, :actions) = widget;
    return BlocProvider(
      create: (_) => PollBloc<Object>(load),
      child: Builder(
        builder: (context) {
          final bloc = context.read<PollBloc<Object>>();
          final list = ListActions(reload: () => bloc.isClosed ? null : bloc.add(PollRequested()), run: (key, change) => bloc.add(PollActionRequested(key, change)));
          return Scaffold(
            appBar: SearchAppBar(title: Text(title), actions: actions?.call(context, list) ?? const [], onSearch: (q) => setState(() => _query = q)),
            floatingActionButton: onAdd == null
                ? null
                : FloatingActionButton.extended(onPressed: () => onAdd(context, list, bloc.state.data as T?), icon: const Icon(Icons.add), label: Text(addLabel ?? 'เพิ่ม')),
            body: PollView<Object>(
              builder: (context, data, busy) =>
                  ListView(physics: const AlwaysScrollableScrollPhysics(), padding: const EdgeInsets.only(bottom: 96, top: 4), children: _filtered(children(context, data as T, list))),
            ),
          );
        },
      ),
    );
  }
}

/// A back-office screen whose list arrives a page at a time as the user scrolls.
class PagedPage<T> extends StatefulWidget {
  const PagedPage({super.key, required this.title, required this.load, required this.itemBuilder, this.matches, this.empty, this.addLabel, this.onAdd, this.actions});
  final String title;

  /// [query] is what is in the search box; pass it to the server, or leave [matches] to filter what arrives.
  final Future<PageResult<T>> Function(Object? cursor, String query) load;
  final bool Function(T item, String query)? matches;
  final Widget Function(BuildContext context, T item, ListActions list) itemBuilder;
  final Widget? empty;
  final String? addLabel;
  final void Function(BuildContext context, ListActions list, List<T> items)? onAdd;
  final List<Widget> Function(BuildContext context, ListActions list)? actions;

  @override
  State<PagedPage<T>> createState() => _PagedPageState<T>();
}

class _PagedPageState<T> extends State<PagedPage<T>> {
  String _query = '';

  @override
  Widget build(BuildContext context) {
    final PagedPage<T>(:title, :load, :itemBuilder, :matches, :empty, :addLabel, :onAdd, :actions) = widget;
    // A server search starts a new list; a local one only hides rows of this one.
    return BlocProvider(
      key: ValueKey(matches == null ? _query : ''),
      create: (_) => PagedBloc<T>((cursor) => load(cursor, matches == null ? _query : '')),
      child: Builder(
        builder: (context) {
          final bloc = context.read<PagedBloc<T>>();
          void reload() => bloc.isClosed ? null : bloc.add(PagedRefreshed());
          final list = ListActions(
            reload: reload,
            run: (key, change) async {
              try {
                await change();
              } on ApiException catch (e) {
                if (context.mounted) showMessage(context, e.message);
              }
              reload();
            },
          );
          return Scaffold(
            appBar: SearchAppBar(
              title: Text(title),
              actions: actions?.call(context, list) ?? const [],
              delay: matches == null ? const Duration(milliseconds: 400) : Duration.zero,
              onSearch: (q) => setState(() => _query = q),
            ),
            floatingActionButton: onAdd == null
                ? null
                : FloatingActionButton.extended(onPressed: () => onAdd(context, list, bloc.state.items), icon: const Icon(Icons.add), label: Text(addLabel ?? 'เพิ่ม')),
            body: PagedView<T>(empty: empty, itemBuilder: (context, item) => matches != null && !matches(item, _query) ? const SizedBox.shrink() : itemBuilder(context, item, list)),
          );
        },
      ),
    );
  }
}

/// One record as a card.
class Row2 extends StatelessWidget {
  const Row2({super.key, required this.title, this.subtitle, this.pill, this.pillColor, this.trailing, this.onTap, this.leading});
  final String title;
  final String? subtitle;
  final String? pill;
  final Color? pillColor;
  final Widget? trailing;
  final Widget? leading;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => Card(
    clipBehavior: Clip.antiAlias,
    child: ListTile(
      leading: leading,
      title: Wrap(
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: 8,
        runSpacing: 4,
        children: [
          Text(title),
          if (pill != null) StatusPill(pill!, color: pillColor),
        ],
      ),
      subtitle: subtitle == null ? null : Text(subtitle!),
      trailing: trailing,
      onTap: onTap,
    ),
  );
}

class Empty extends StatelessWidget {
  const Empty(this.text, {super.key, this.icon = Icons.inbox_outlined});
  final String text;
  final IconData icon;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 40, vertical: 48),
    child: Column(
      children: [
        IconBadge(icon, size: 72, color: Brand.of(context).gold),
        const SizedBox(height: 16),
        Text(
          text,
          textAlign: TextAlign.center,
          style: Theme.of(context).textTheme.titleMedium?.copyWith(color: Theme.of(context).colorScheme.onSurfaceVariant),
        ),
      ],
    ),
  );
}

/// A headline number inside a list.
class Metric extends StatelessWidget {
  const Metric(this.label, this.value, {super.key, this.color});
  final String label;
  final String value;
  final Color? color;
  @override
  Widget build(BuildContext context) => Card(
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
      child: Row(
        children: [
          Expanded(child: Text(label)),
          Text(value, style: Theme.of(context).textTheme.titleLarge?.copyWith(color: color)),
        ],
      ),
    ),
  );
}
