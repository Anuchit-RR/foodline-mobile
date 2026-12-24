/// A store that has applied: waiting, turned down, or approved (then straight in, no password again).
library;

import 'package:flutter/material.dart';
import 'package:foodline_core/foodline_core.dart';

/// Kept on the phone so an applicant never has to sign in just to look.
class ApplicantSession implements TokenStore {
  ApplicantSession([TokenStore? store]) : _store = store ?? SecureTokenStore('applicant_token');
  final TokenStore _store;

  @override
  Future<String?> read() => _store.read();
  @override
  Future<void> write(String token) => _store.write(token);
  @override
  Future<void> clear() => _store.clear();
}

class PendingPage extends StatefulWidget {
  const PendingPage({super.key, required this.api, required this.session, required this.onToken, this.applicantApi});
  final ApiClient api;
  final ApplicantSession session;
  final void Function(String token) onToken;

  /// Replaces the client in tests.
  final ApiClient? applicantApi;

  @override
  State<PendingPage> createState() => _PendingPageState();
}

class _PendingPageState extends State<PendingPage> {
  late final _api = widget.applicantApi ?? ApiClient(baseUrl: AppConfig.apiBaseUrl, tokens: widget.session);
  Json? _status;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final data = asJson(await _api.get('/api/mobile/signup/status'));
      final token = asStringOrNull(data['token']);
      if (token != null) {
        await widget.session.clear();
        if (!mounted) return;
        Navigator.of(context).popUntil((r) => r.isFirst);
        widget.onToken(token);
        return;
      }
      if (mounted) {
        setState(() {
          _status = data;
          _error = null;
        });
      }
    } on ApiException catch (e) {
      if (e.isUnauthorized || e.status == 404) await widget.session.clear();
      if (mounted) setState(() => _error = e.message);
    }
  }

  Future<void> _close({bool forget = false}) async {
    if (forget) await widget.session.clear();
    if (mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final status = asString(_status?['status']);
    final (icon, title, detail) = switch (status) {
      'approved' => (Icons.verified, 'อนุมัติแล้ว', 'เข้าสู่ระบบด้วยอีเมลและรหัสผ่านที่สมัครได้เลย'),
      'rejected' => (Icons.cancel, 'ไม่ผ่านการตรวจสอบ', asString(_status?['reviewNote'])),
      'pending' => (Icons.hourglass_top, 'รอตรวจสอบ', 'ผู้ดูแลระบบกำลังตรวจเอกสารของ ${asString(_status?['storeName'])} ดึงลงเพื่อดูสถานะล่าสุด'),
      _ => (Icons.info_outline, _error == null ? 'กำลังโหลด...' : 'ดูสถานะไม่ได้', _error ?? ''),
    };
    return Scaffold(
      appBar: AppBar(title: const Text('ใบสมัครเปิดร้าน')),
      body: RefreshIndicator(
        onRefresh: _load,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.all(24),
          children: [
            const SizedBox(height: 40),
            Icon(icon, size: 72, color: theme.colorScheme.primary),
            const SizedBox(height: 16),
            Text(title, textAlign: TextAlign.center, style: theme.textTheme.headlineSmall),
            const SizedBox(height: 8),
            Text(detail, textAlign: TextAlign.center),
            const SizedBox(height: 32),
            if (status == 'rejected') FilledButton(onPressed: () => _close(forget: true), child: const Text('สมัครใหม่')),
            if (status == 'approved') FilledButton(onPressed: () => _close(forget: true), child: const Text('ไปหน้าเข้าสู่ระบบ')),
            if (status == 'pending' || _status == null) OutlinedButton(onPressed: _load, child: const Text('ตรวจอีกครั้ง')),
          ],
        ),
      ),
    );
  }
}
