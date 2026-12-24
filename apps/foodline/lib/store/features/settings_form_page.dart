import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:foodline_core/foodline_core.dart';

import '../blocs/shop_bloc.dart';
import '../data/store_repository.dart';
import 'common.dart';

enum FieldType { text, multiline, decimal, integer, time, toggle, image, secret }

class SettingField {
  const SettingField(this.key, this.label, {this.type = FieldType.text, this.hint, this.required = false, this.setFlag});
  final String key;
  final String label;
  final FieldType type;
  final String? hint;
  final bool required;

  /// For secrets: the response flag saying a value is already stored.
  final String? setFlag;
}

/// One group of store settings. Only what was changed is sent back.
class SettingsFormPage extends StatefulWidget {
  const SettingsFormPage({super.key, required this.shopId, required this.title, required this.fields, this.intro, this.validate, this.footer});
  final int shopId;
  final String title;
  final List<SettingField> fields;
  final String? intro;

  /// Sees the stored settings with the edits applied; returns a message to refuse the save.
  final String? Function(Json merged)? validate;
  final List<Widget> Function(BuildContext context, Json settings)? footer;

  @override
  State<SettingsFormPage> createState() => _SettingsFormPageState();
}

class _SettingsFormPageState extends State<SettingsFormPage> {
  Json? _original;
  String? _error;
  bool _saving = false;
  final _text = <String, TextEditingController>{};
  final _values = <String, Object?>{};

  bool _isText(SettingField f) => const [FieldType.text, FieldType.multiline, FieldType.decimal, FieldType.integer, FieldType.secret].contains(f.type);

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    for (final c in _text.values) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _load() async {
    setState(() => _error = null);
    try {
      final data = await context.read<StoreRepository>().storeSettings(widget.shopId);
      if (!mounted) return;
      if (data.isEmpty) return setState(() => _error = 'ไม่พบข้อมูลร้าน');
      for (final f in widget.fields) {
        if (_isText(f)) {
          final value = f.type == FieldType.secret ? '' : '${data[f.key] ?? ''}';
          (_text[f.key] ??= TextEditingController()).text = value;
        } else {
          _values[f.key] = f.type == FieldType.toggle ? asBool(data[f.key]) : asStringOrNull(data[f.key]);
        }
      }
      setState(() => _original = data);
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    }
  }

  /// The changed values, or null (with a message shown) when something cannot be read.
  Json? _changes() {
    final out = <String, dynamic>{};
    for (final f in widget.fields) {
      final Object? value;
      if (_isText(f)) {
        final raw = _text[f.key]!.text.trim();
        if (f.required && raw.isEmpty) {
          showMessage(context, 'กรุณากรอก${f.label}');
          return null;
        }
        if (f.type == FieldType.secret) {
          if (raw.isNotEmpty) out[f.key] = raw;
          continue;
        }
        if (raw.isEmpty) {
          value = null;
        } else if (f.type == FieldType.decimal || f.type == FieldType.integer) {
          final number = f.type == FieldType.integer ? int.tryParse(raw) : num.tryParse(raw);
          if (number == null) {
            showMessage(context, '${f.label} ต้องเป็นตัวเลข');
            return null;
          }
          value = number;
        } else {
          value = raw;
        }
        final before = _original![f.key];
        if ('${before ?? ''}' == '${value ?? ''}') continue;
        // Whole-number settings have no "empty"; leave them as they were.
        if (value == null && f.type == FieldType.integer) continue;
      } else {
        value = _values[f.key];
        final before = f.type == FieldType.toggle ? asBool(_original![f.key]) : asStringOrNull(_original![f.key]);
        if (before == value) continue;
      }
      out[f.key] = value;
    }
    return out;
  }

  Future<void> _save([Json? explicit]) async {
    final changes = explicit ?? _changes();
    if (changes == null) return;
    if (changes.isEmpty) {
      Navigator.pop(context);
      return;
    }
    final refusal = explicit == null ? widget.validate?.call({..._original!, ...changes}) : null;
    if (refusal != null) return showMessage(context, refusal);
    final repo = context.read<StoreRepository>();
    final shops = context.read<ShopBloc>();
    setState(() => _saving = true);
    try {
      await repo.updateShop(widget.shopId, changes);
      shops.add(ShopsRequested());
      if (!mounted) return;
      showMessage(context, 'บันทึกแล้ว');
      if (explicit == null) {
        Navigator.pop(context);
      } else {
        await _load();
      }
    } on ApiException catch (e) {
      if (mounted) showMessage(context, e.message);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Widget _field(SettingField f) {
    switch (f.type) {
      case FieldType.toggle:
        return Card(
          margin: EdgeInsets.zero,
          child: SwitchListTile(
            title: Text(f.label),
            subtitle: f.hint == null ? null : Text(f.hint!),
            value: _values[f.key] == true,
            onChanged: (on) => setState(() => _values[f.key] = on),
          ),
        );
      case FieldType.image:
        return ImageField(label: f.label, url: _values[f.key] as String?, onChanged: (url) => setState(() => _values[f.key] = url));
      case FieldType.time:
        final value = _values[f.key] as String?;
        return Card(
          margin: EdgeInsets.zero,
          child: ListTile(
            leading: const Icon(Icons.schedule),
            title: Text(f.label),
            subtitle: Text(value ?? 'ไม่กำหนด'),
            trailing: value == null ? const Icon(Icons.chevron_right) : IconButton(tooltip: 'ล้างเวลา', icon: const Icon(Icons.close), onPressed: () => setState(() => _values[f.key] = null)),
            onTap: () async {
              final picked = await pickTime(context, value);
              if (picked != null) setState(() => _values[f.key] = picked);
            },
          ),
        );
      default:
        final isSet = f.setFlag != null && asBool(_original![f.setFlag]);
        final number = f.type == FieldType.decimal || f.type == FieldType.integer;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            TextField(
              key: Key(f.key),
              controller: _text[f.key],
              obscureText: f.type == FieldType.secret,
              autocorrect: f.type == FieldType.text || f.type == FieldType.multiline,
              keyboardType: number ? const TextInputType.numberWithOptions(decimal: true, signed: true) : null,
              inputFormatters: number ? [FilteringTextInputFormatter.allow(RegExp(r'[0-9.\-]'))] : null,
              maxLines: f.type == FieldType.multiline ? 3 : 1,
              decoration: InputDecoration(
                labelText: f.label,
                helperText: isSet ? 'ตั้งค่าไว้แล้ว · เว้นว่างเพื่อใช้ค่าเดิม' : f.hint,
                helperMaxLines: 3,
              ),
            ),
            if (isSet)
              TextButton(
                onPressed: () async {
                  if (await confirm(context, title: 'ล้างค่า ${f.label}?', body: 'ร้านจะส่งข้อความ LINE ด้วยค่านี้ไม่ได้อีก', ok: 'ล้างค่า', danger: true)) {
                    await _save({f.key: null});
                  }
                },
                child: const Text('ล้างค่าที่บันทึกไว้'),
              ),
          ],
        );
    }
  }

  @override
  Widget build(BuildContext context) {
    final data = _original;
    return Scaffold(
      appBar: AppBar(title: Text(widget.title)),
      body: data == null
          ? (_error != null ? MessageView(icon: Icons.cloud_off, message: _error!, onRetry: _load) : const Center(child: CircularProgressIndicator()))
          : SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (widget.intro != null) Padding(padding: const EdgeInsets.only(bottom: 16), child: Text(widget.intro!)),
                  for (final f in widget.fields) Padding(padding: const EdgeInsets.only(bottom: 14), child: _field(f)),
                  ...?widget.footer?.call(context, data),
                ],
              ),
            ),
      bottomNavigationBar: data == null ? null : SaveBar(saving: _saving, onSave: _save),
    );
  }
}

Future<String?> pickTime(BuildContext context, String? current) async {
  final parts = (current ?? '10:00').split(':');
  final picked = await showTimePicker(
    context: context,
    initialTime: TimeOfDay(hour: int.tryParse(parts.first) ?? 10, minute: int.tryParse(parts.last) ?? 0),
    builder: (context, child) => MediaQuery(data: MediaQuery.of(context).copyWith(alwaysUse24HourFormat: true), child: child!),
  );
  if (picked == null) return null;
  return '${'${picked.hour}'.padLeft(2, '0')}:${'${picked.minute}'.padLeft(2, '0')}';
}
