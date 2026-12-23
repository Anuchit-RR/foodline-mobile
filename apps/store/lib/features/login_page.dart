import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:foodline_core/foodline_core.dart';

import '../data/models.dart';

class LoginPage extends StatefulWidget {
  const LoginPage({super.key, required this.state});
  final SignedOut<AdminUser> state;

  @override
  State<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage> {
  final _email = TextEditingController();
  final _password = TextEditingController();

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
                    Icon(Icons.storefront, size: 72, color: theme.colorScheme.primary),
                    Text('Foodline ร้านค้า', textAlign: TextAlign.center, style: theme.textTheme.headlineSmall),
                    Text('ใช้บัญชีเดียวกับหลังบ้านบนเว็บ', textAlign: TextAlign.center, style: theme.textTheme.bodySmall),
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
                    if (widget.state.error != null) ...[
                      const SizedBox(height: 12),
                      Text(widget.state.error!, style: TextStyle(color: theme.colorScheme.error)),
                    ],
                    const SizedBox(height: 20),
                    FilledButton(
                      onPressed: widget.state.busy ? null : _submit,
                      child: Text(widget.state.busy ? 'กำลังเข้าสู่ระบบ...' : 'เข้าสู่ระบบ'),
                    ),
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
