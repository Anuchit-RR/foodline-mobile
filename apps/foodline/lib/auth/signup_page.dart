/// Sign-up for a new store or rider: who they are, their ID card and a selfie holding it. A super admin checks it
/// before anything can be used.
library;

import 'dart:convert';
import 'dart:typed_data';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:foodline_core/foodline_core.dart';
import 'package:image_picker/image_picker.dart';

import 'social.dart';

/// Thirteen digits with the official check digit.
bool isThaiNationalId(String input) {
  final d = input.replaceAll(RegExp(r'\D'), '');
  if (d.length != 13) return false;
  var sum = 0;
  for (var i = 0; i < 12; i++) {
    sum += int.parse(d[i]) * (13 - i);
  }
  return (11 - sum % 11) % 10 == int.parse(d[12]);
}

class SignupPage extends StatefulWidget {
  const SignupPage({super.key, required this.kind, required this.api, this.social, this.onToken, this.onApplicant, this.pickImage});

  /// "store" or "rider".
  final String kind;
  final ApiClient api;
  final SocialSignup? social;

  /// A rider is signed in straight away, and waits for approval inside the app.
  final void Function(String token)? onToken;

  /// A store gets no account until approved, only a way to see how the application is doing.
  final void Function(String applicantToken)? onApplicant;

  /// Replaces the camera in tests.
  final Future<List<int>?> Function()? pickImage;

  @override
  State<SignupPage> createState() => _SignupPageState();
}

class _SignupPageState extends State<SignupPage> {
  final _form = GlobalKey<FormState>();
  late final _name = TextEditingController(text: widget.social?.name);
  late final _email = TextEditingController(text: widget.social?.email);
  final _phone = TextEditingController();
  final _password = TextEditingController();
  final _idNumber = TextEditingController();
  final _storeName = TextEditingController();
  final _storeAddress = TextEditingController();
  final _vehicle = TextEditingController();
  final _zones = <int>{};
  List<Json> _allZones = const [];
  List<int>? _idImage;
  List<int>? _selfie;
  bool _agreed = false;
  bool _busy = false;
  bool _needsOtp = false;

  bool get _rider => widget.kind == 'rider';

  @override
  void initState() {
    super.initState();
    signInOptions(widget.api).then((o) {
      if (mounted) setState(() => _needsOtp = asBool(o['phoneOtp']));
    });
    if (_rider) _loadZones();
  }

  Future<void> _loadZones() async {
    try {
      final zones = asJsonList(await widget.api.get('/api/rider-app/zones'));
      if (mounted) setState(() => _allZones = zones);
    } on ApiException catch (e) {
      if (mounted) showMessage(context, e.message);
    }
  }

  @override
  void dispose() {
    for (final c in [_name, _email, _phone, _password, _idNumber, _storeName, _storeAddress, _vehicle]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<List<int>?> _take(CameraDevice camera) async {
    if (widget.pickImage != null) return widget.pickImage!();
    try {
      // Camera only: a saved picture of somebody else's card is not proof of anything.
      final photo = await ImagePicker().pickImage(source: ImageSource.camera, preferredCameraDevice: camera, maxWidth: 1400, maxHeight: 1400, imageQuality: 80);
      return await photo?.readAsBytes();
    } catch (_) {
      if (mounted) showMessage(context, 'เปิดกล้องไม่ได้ ตรวจสอบสิทธิ์กล้องในการตั้งค่า');
      return null;
    }
  }

  /// Sends an SMS code and returns Firebase's proof that this phone is in the person's hand.
  Future<String?> _verifyPhone() async {
    final digits = _phone.text.replaceAll(RegExp(r'\D'), '');
    final auth = FirebaseAuth.instance;
    String? verification;
    String? failure;
    var sent = false;
    await auth.verifyPhoneNumber(
      phoneNumber: '+66${digits.substring(1)}',
      verificationCompleted: (_) {},
      verificationFailed: (e) {
        failure = e.message ?? 'ส่ง OTP ไม่สำเร็จ';
        sent = true;
      },
      codeSent: (id, _) {
        verification = id;
        sent = true;
      },
      codeAutoRetrievalTimeout: (_) {},
    );
    for (var i = 0; i < 120 && !sent; i++) {
      await Future<void>.delayed(const Duration(milliseconds: 500));
    }
    if (!mounted) return null;
    if (verification == null) {
      showMessage(context, failure ?? 'ส่ง OTP ไม่สำเร็จ ลองใหม่อีกครั้ง');
      return null;
    }
    final code = await askText(context, title: 'ใส่รหัส OTP จาก SMS', ok: 'ยืนยัน');
    if (code == null) return null;
    try {
      final result = await auth.signInWithCredential(PhoneAuthProvider.credential(verificationId: verification!, smsCode: code.trim()));
      final token = await result.user?.getIdToken(true);
      await auth.signOut();
      return token;
    } on FirebaseAuthException {
      if (mounted) showMessage(context, 'รหัส OTP ไม่ถูกต้อง');
      return null;
    }
  }

  Future<void> _submit() async {
    if (!_form.currentState!.validate()) return showMessage(context, 'กรุณาตรวจช่องที่กรอกไม่ครบ');
    if (_idImage == null || _selfie == null) return showMessage(context, 'กรุณาถ่ายรูปบัตรและรูปคู่บัตร');
    if (_rider && _zones.isEmpty) return showMessage(context, 'กรุณาเลือกโซนอย่างน้อย 1 โซน');
    if (!_agreed) return showMessage(context, 'กรุณายินยอมให้เก็บข้อมูลยืนยันตัวตน');
    setState(() => _busy = true);
    final navigator = Navigator.of(context);
    try {
      String? phoneToken;
      if (_needsOtp) {
        phoneToken = await _verifyPhone();
        if (phoneToken == null) return;
      }
      String? optional(TextEditingController c) => c.text.trim().isEmpty ? null : c.text.trim();
      final data = asJson(
        await widget.api.post('/api/mobile/signup', {
          'kind': widget.kind,
          'fullName': _name.text.trim(),
          'phone': _phone.text.trim(),
          'email': ?optional(_email),
          'password': ?(_password.text.isEmpty ? null : _password.text),
          'idCardNumber': _idNumber.text,
          'idImage': base64Encode(_idImage!),
          'selfieImage': base64Encode(_selfie!),
          'consent': true,
          if (_rider) 'vehicleInfo': ?optional(_vehicle),
          if (_rider) 'zoneIds': _zones.toList(),
          if (!_rider) 'storeName': _storeName.text.trim(),
          if (!_rider) 'storeAddress': ?optional(_storeAddress),
          'socialTicket': ?widget.social?.ticket,
          'phoneToken': ?phoneToken,
        }),
      );
      navigator.popUntil((r) => r.isFirst);
      final token = asStringOrNull(data['token']);
      if (token != null) widget.onToken?.call(token);
      final applicant = asStringOrNull(data['applicantToken']);
      if (applicant != null) widget.onApplicant?.call(applicant);
    } on ApiException catch (e) {
      if (mounted) showMessage(context, e.message);
    } catch (e) {
      debugPrint('sign-up failed: $e');
      if (mounted) showMessage(context, 'สมัครไม่สำเร็จ ลองใหม่อีกครั้ง');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Widget _field(String key, TextEditingController c, String label, {TextInputType? type, bool obscure = false, String? Function(String)? check}) => Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: TextFormField(
      key: Key(key),
      controller: c,
      keyboardType: type,
      obscureText: obscure,
      decoration: InputDecoration(labelText: label),
      validator: check == null ? null : (v) => check((v ?? '').trim()),
    ),
  );

  Widget _photo(String key, String title, String help, List<int>? bytes, CameraDevice camera, void Function(List<int>) keep) => Card(
    clipBehavior: Clip.antiAlias,
    child: InkWell(
      key: Key(key),
      onTap: _busy
          ? null
          : () async {
              final taken = await _take(camera);
              if (taken != null && mounted) setState(() => keep(taken));
            },
      child: Column(
        children: [
          if (bytes != null) Image.memory(Uint8List.fromList(bytes), height: 180, width: double.infinity, fit: BoxFit.cover, errorBuilder: (_, _, _) => const SizedBox(height: 60)),
          ListTile(leading: IconBadge(bytes == null ? Icons.photo_camera : Icons.check_circle), title: Text(title), subtitle: Text(bytes == null ? help : 'แตะเพื่อถ่ายใหม่')),
        ],
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final social = widget.social;
    return Scaffold(
      appBar: AppBar(title: Text(_rider ? 'สมัครเป็นไรเดอร์' : 'สมัครเปิดร้านใหม่')),
      body: Form(
        key: _form,
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (!_rider) ...[
                const SectionTitle('ร้านของคุณ'),
                _field('storeName', _storeName, 'ชื่อร้าน', check: (v) => v.isEmpty ? 'กรุณากรอกชื่อร้าน' : null),
                _field('storeAddress', _storeAddress, 'ที่อยู่ร้าน'),
              ],
              const SectionTitle('ข้อมูลผู้สมัคร'),
              _field('fullName', _name, 'ชื่อ-นามสกุล (ตามบัตร)', check: (v) => v.length < 4 ? 'กรุณากรอกชื่อ-นามสกุล' : null),
              _field('signupPhone', _phone, 'เบอร์โทร', type: TextInputType.phone, check: (v) => RegExp(r'^0\d{8,9}$').hasMatch(v.replaceAll(RegExp(r'[\s-]'), '')) ? null : 'เบอร์โทรไม่ถูกต้อง'),
              if (!_rider) _field('signupEmail', _email, 'อีเมล (ใช้เข้าสู่ระบบ)', type: TextInputType.emailAddress, check: (v) => v.contains('@') ? null : 'กรุณากรอกอีเมล'),
              if (social == null) _field('signupPassword', _password, 'ตั้งรหัสผ่าน (8 ตัวขึ้นไป)', obscure: true, check: (v) => v.length < 8 ? 'อย่างน้อย 8 ตัวอักษร' : null),
              if (_rider) ...[
                _field('vehicle', _vehicle, 'ยานพาหนะ / ทะเบียน'),
                const SectionTitle('โซนที่รับงาน'),
                Wrap(
                  spacing: 8,
                  children: [
                    for (final z in _allZones)
                      FilterChip(
                        label: Text(asString(z['name'])),
                        selected: _zones.contains(asInt(z['id'])),
                        onSelected: (on) => setState(() => on ? _zones.add(asInt(z['id'])) : _zones.remove(asInt(z['id']))),
                      ),
                  ],
                ),
              ],
              const SectionTitle('ยืนยันตัวตน'),
              _field('idNumber', _idNumber, 'เลขบัตรประชาชน 13 หลัก', type: TextInputType.number, check: (v) => isThaiNationalId(v) ? null : 'เลขบัตรไม่ถูกต้อง'),
              _photo('idPhoto', 'รูปบัตรประชาชน', 'ถ่ายด้านหน้าให้เห็นชัดทั้งใบ', _idImage, CameraDevice.rear, (b) => _idImage = b),
              _photo('selfiePhoto', 'รูปคู่บัตร', 'ถือบัตรไว้ข้างใบหน้า เห็นทั้งหน้าและบัตร', _selfie, CameraDevice.front, (b) => _selfie = b),
              CheckboxListTile(
                key: const Key('consent'),
                value: _agreed,
                onChanged: (v) => setState(() => _agreed = v ?? false),
                controlAffinity: ListTileControlAffinity.leading,
                title: const Text('ยินยอมให้เก็บรูปบัตรและรูปถ่าย เพื่อยืนยันตัวตนตามนโยบายความเป็นส่วนตัว'),
              ),
              TextButton(onPressed: () => openUrl('${AppConfig.apiBaseUrl}/privacy'), child: const Text('อ่านนโยบายความเป็นส่วนตัว')),
              const SizedBox(height: 8),
              FilledButton(key: const Key('submitSignup'), onPressed: _busy ? null : _submit, child: Text(_busy ? 'กำลังส่ง...' : 'ส่งใบสมัคร')),
            ],
          ),
        ),
      ),
    );
  }
}
