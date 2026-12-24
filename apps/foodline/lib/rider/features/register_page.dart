import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:foodline_core/foodline_core.dart';

import '../data/models.dart';
import '../data/rider_repository.dart';

class RegisterPage extends StatefulWidget {
  const RegisterPage({super.key});

  @override
  State<RegisterPage> createState() => _RegisterPageState();
}

class _RegisterPageState extends State<RegisterPage> {
  final _form = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _phone = TextEditingController();
  final _password = TextEditingController();
  final _vehicle = TextEditingController();
  final _zones = <int>{};
  late Future<List<Zone>> _load = context.read<RiderRepository>().zones();
  bool _busy = false;
  bool _agreed = false;

  @override
  void dispose() {
    for (final c in [_name, _phone, _password, _vehicle]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_form.currentState!.validate()) return;
    if (_zones.isEmpty) return showMessage(context, 'กรุณาเลือกโซนอย่างน้อย 1 โซน');
    if (!_agreed) return showMessage(context, 'กรุณายอมรับนโยบายความเป็นส่วนตัว');
    setState(() => _busy = true);
    final auth = context.read<AuthBloc<Rider>>();
    final navigator = Navigator.of(context);
    try {
      final token = await context.read<RiderRepository>().register({
        'displayName': _name.text.trim(),
        'phone': _phone.text.trim(),
        'password': _password.text,
        'vehicleInfo': _vehicle.text.trim().isEmpty ? null : _vehicle.text.trim(),
        'zoneIds': _zones.toList(),
      });
      navigator.popUntil((r) => r.isFirst);
      auth.add(AuthTokenReceived(token));
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() => _busy = false);
      showMessage(context, e.message);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('สมัครเป็นไรเดอร์')),
      body: Form(
        key: _form,
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            TextFormField(
              controller: _name,
              decoration: const InputDecoration(labelText: 'ชื่อ-นามสกุล'),
              validator: (v) => (v ?? '').trim().isEmpty ? 'กรุณากรอกชื่อ' : null,
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _phone,
              keyboardType: TextInputType.phone,
              decoration: const InputDecoration(labelText: 'เบอร์โทร'),
              validator: (v) => RegExp(r'^(0|\+66)\d{8,9}$').hasMatch((v ?? '').replaceAll(RegExp(r'[\s-]'), '')) ? null : 'เบอร์โทรไม่ถูกต้อง',
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _password,
              obscureText: true,
              decoration: const InputDecoration(labelText: 'ตั้งรหัสผ่าน (อย่างน้อย 6 ตัว)'),
              validator: (v) => (v ?? '').length < 6 ? 'อย่างน้อย 6 ตัวอักษร' : null,
            ),
            const SizedBox(height: 12),
            TextFormField(controller: _vehicle, decoration: const InputDecoration(labelText: 'รถ / ทะเบียน (ไม่บังคับ)')),
            const SizedBox(height: 16),
            Text('โซนที่รับงาน', style: Theme.of(context).textTheme.titleMedium),
            FutureBuilder<List<Zone>>(
              future: _load,
              builder: (context, snap) {
                if (snap.hasError) {
                  return TextButton(
                    onPressed: () => setState(() => _load = context.read<RiderRepository>().zones()),
                    child: Text('${snap.error} (แตะเพื่อลองใหม่)'),
                  );
                }
                if (!snap.hasData) return const LinearProgressIndicator();
                if (snap.data!.isEmpty) return const Text('ยังไม่มีโซนจัดส่ง กรุณาติดต่อร้าน');
                return Wrap(
                  spacing: 8,
                  children: [
                    for (final z in snap.data!)
                      FilterChip(
                        label: Text(z.name),
                        selected: _zones.contains(z.id),
                        onSelected: (on) => setState(() => on ? _zones.add(z.id) : _zones.remove(z.id)),
                      ),
                  ],
                );
              },
            ),
            CheckboxListTile(
              contentPadding: EdgeInsets.zero,
              value: _agreed,
              onChanged: (v) => setState(() => _agreed = v ?? false),
              controlAffinity: ListTileControlAffinity.leading,
              title: const Text('ยอมรับนโยบายความเป็นส่วนตัว'),
              secondary: TextButton(onPressed: () => openUrl('${AppConfig.apiBaseUrl}/privacy'), child: const Text('อ่าน')),
            ),
            const SizedBox(height: 12),
            FilledButton(onPressed: _busy ? null : _submit, child: Text(_busy ? 'กำลังสมัคร...' : 'สมัคร')),
          ],
        ),
      ),
    );
  }
}
