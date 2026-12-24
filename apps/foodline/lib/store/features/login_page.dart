import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:foodline_core/foodline_core.dart';

import '../../auth/pending_page.dart';
import '../../auth/signup_page.dart';
import '../../auth/social.dart';
import '../../role.dart';
import '../data/models.dart';
import '../data/store_repository.dart';
import 'common.dart' show openPage;

class LoginPage extends StatefulWidget {
  const LoginPage({super.key, required this.state});
  final SignedOut<AdminUser> state;

  @override
  State<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage> {
  final _email = TextEditingController();
  final _password = TextEditingController();

  final _applicant = ApplicantSession();

  @override
  void initState() {
    super.initState();
    // Someone who has already applied goes straight to how it is doing.
    _applicant.read().then((token) {
      if (token != null && mounted) _showPending();
    });
  }

  void _showPending() {
    final auth = context.read<AuthBloc<AdminUser>>();
    openPage<void>(
      context,
      PendingPage(api: context.read<StoreRepository>().api, session: _applicant, onToken: (token) => auth.add(AuthTokenReceived(token))),
    );
  }

  Future<void> _applied(String applicantToken) async {
    await _applicant.write(applicantToken);
    if (mounted) _showPending();
  }

  void _signUp(SocialSignup? social) =>
      openPage<void>(context, SignupPage(kind: 'store', api: context.read<StoreRepository>().api, social: social, onApplicant: _applied));

  Future<void> _checkApplication() async {
    if (_email.text.trim().isEmpty || _password.text.isEmpty) return showMessage(context, 'กรอกอีเมลและรหัสผ่านที่ใช้สมัครก่อน');
    try {
      final data = asJson(await context.read<StoreRepository>().api.post('/api/mobile/signup/login', {'email': _email.text.trim(), 'password': _password.text}));
      await _applied(asString(data['applicantToken']));
    } on ApiException catch (e) {
      if (mounted) showMessage(context, e.message);
    }
  }

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  void _submit() {
    if (widget.state.busy || _email.text.trim().isEmpty || _password.text.isEmpty) return;
    context.read<AuthBloc<AdminUser>>().add(AuthLoginRequested({'email': _email.text.trim(), 'password': _password.text}));
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: AutofillGroup(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const BrandMark(subtitle: 'ร้านค้า · ใช้บัญชีเดียวกับหลังบ้านบนเว็บ', icon: Icons.storefront),
                    const SizedBox(height: 32),
                    TextField(
                      key: const Key('email'),
                      controller: _email,
                      keyboardType: TextInputType.emailAddress,
                      autocorrect: false,
                      autofillHints: const [AutofillHints.email],
                      decoration: const InputDecoration(labelText: 'อีเมล'),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      key: const Key('password'),
                      controller: _password,
                      obscureText: true,
                      autofillHints: const [AutofillHints.password],
                      decoration: const InputDecoration(labelText: 'รหัสผ่าน'),
                      onSubmitted: (_) => _submit(),
                    ),
                    if (widget.state.error != null) ...[const SizedBox(height: 12), Text(widget.state.error!, style: TextStyle(color: theme.colorScheme.error))],
                    const SizedBox(height: 20),
                    FilledButton(onPressed: widget.state.busy ? null : _submit, child: Text(widget.state.busy ? 'กำลังเข้าสู่ระบบ...' : 'เข้าสู่ระบบ')),
                    SocialButtons(
                      kind: 'store',
                      api: context.read<StoreRepository>().api,
                      onSignedIn: (token) => context.read<AuthBloc<AdminUser>>().add(AuthTokenReceived(token)),
                      onSignup: _signUp,
                      onApplicant: _applied,
                    ),
                    const SizedBox(height: 8),
                    TextButton(onPressed: () => _signUp(null), child: const Text('สมัครเปิดร้านใหม่')),
                    TextButton(onPressed: _checkApplication, child: const Text('ตรวจสถานะใบสมัคร')),
                    const ChangeRoleButton(),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
