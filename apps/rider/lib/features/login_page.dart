import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:foodline_core/foodline_core.dart';

import '../data/models.dart';
import 'register_page.dart';

class LoginPage extends StatefulWidget {
  const LoginPage({super.key, required this.state});
  final SignedOut<Rider> state;

  @override
  State<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage> {
  final _phone = TextEditingController();
  final _password = TextEditingController();

  @override
  void dispose() {
    _phone.dispose();
    _password.dispose();
    super.dispose();
  }

  void _submit() {
    if (widget.state.busy || _phone.text.trim().isEmpty || _password.text.isEmpty) return;
    context.read<AuthBloc<Rider>>().add(AuthLoginRequested({'phone': _phone.text.trim(), 'password': _password.text}));
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: AutofillGroup(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Icon(Icons.delivery_dining, size: 72, color: theme.colorScheme.primary),
                  Text('Foodline ไรเดอร์', textAlign: TextAlign.center, style: theme.textTheme.headlineSmall),
                  const SizedBox(height: 32),
                  TextField(
                    key: const Key('phone'),
                    controller: _phone,
                    keyboardType: TextInputType.phone,
                    autofillHints: const [AutofillHints.telephoneNumber],
                    decoration: const InputDecoration(labelText: 'เบอร์โทร'),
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
                  if (widget.state.error != null) ...[
                    const SizedBox(height: 12),
                    Text(widget.state.error!, style: TextStyle(color: theme.colorScheme.error)),
                  ],
                  const SizedBox(height: 20),
                  FilledButton(
                    onPressed: widget.state.busy ? null : _submit,
                    child: Text(widget.state.busy ? 'กำลังเข้าสู่ระบบ...' : 'เข้าสู่ระบบ'),
                  ),
                  const SizedBox(height: 8),
                  TextButton(
                    onPressed: () => Navigator.push(context, MaterialPageRoute<void>(builder: (_) => const RegisterPage())),
                    child: const Text('สมัครเป็นไรเดอร์'),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
