/// "Sign in with ...". Google, Apple and Facebook go through Firebase Authentication; LINE through the LINE SDK. The
/// server says which ones are switched on, and checks every token itself.
library;

import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_line_sdk/flutter_line_sdk.dart';
import 'package:foodline_core/foodline_core.dart';

class SocialSignup {
  const SocialSignup({required this.ticket, this.name, this.email});
  final String ticket;
  final String? name;
  final String? email;
}

const socialLabels = {'google': 'Google', 'apple': 'Apple', 'facebook': 'Facebook', 'line': 'LINE'};
const _icons = {'google': Icons.g_mobiledata, 'apple': Icons.apple, 'facebook': Icons.facebook, 'line': Icons.chat_bubble};

/// What the server offers and this build can do. Nothing when the server is older or unreachable.
Future<Json> signInOptions(ApiClient api) async {
  try {
    return asJson(await api.get('/api/mobile/auth/social'));
  } on ApiException {
    return const {};
  }
}

List<String> usableProviders(Json options, {TargetPlatform? platform}) {
  // The App Store refuses an app that offers Google or Facebook sign-in without Apple's, so on iOS they wait for it.
  if ((platform ?? defaultTargetPlatform) == TargetPlatform.iOS && !asBool(options['apple'])) return const [];
  return [
    for (final p in socialLabels.keys)
      if (asBool(options[p]) && (p == 'line' ? AppConfig.lineLoginChannelId.isNotEmpty : Firebase.apps.isNotEmpty)) p,
  ];
}

bool _lineReady = false;

/// The provider's proof of who this is, or null when the person backed out.
Future<String?> providerToken(String provider) async {
  if (provider == 'line') {
    if (!_lineReady) {
      await LineSDK.instance.setup(AppConfig.lineLoginChannelId);
      _lineReady = true;
    }
    final result = await LineSDK.instance.login(scopes: ['openid', 'profile', 'email']);
    return result.accessToken.idTokenRaw;
  }
  final AuthProvider source = switch (provider) {
    'google' => GoogleAuthProvider(),
    'apple' =>
      (AppleAuthProvider()
        ..addScope('email')
        ..addScope('name')),
    _ => FacebookAuthProvider(),
  };
  final auth = FirebaseAuth.instance;
  final credential = await auth.signInWithProvider(source);
  final token = await credential.user?.getIdToken(true);
  await auth.signOut(); // the app's own session is what counts from here on
  return token;
}

Future<String?> _askProvider(BuildContext context, String provider) async {
  try {
    return await providerToken(provider);
  } catch (e) {
    debugPrint('social sign-in failed: $e');
    if (context.mounted) showMessage(context, 'เข้าสู่ระบบด้วย ${socialLabels[provider]} ไม่สำเร็จ');
    return null;
  }
}

class SocialButtons extends StatefulWidget {
  const SocialButtons({super.key, required this.kind, required this.api, required this.onSignedIn, required this.onSignup, this.onApplicant});
  final String kind;
  final ApiClient api;
  final void Function(String token) onSignedIn;
  final void Function(SocialSignup signup) onSignup;
  final void Function(String applicantToken)? onApplicant;

  @override
  State<SocialButtons> createState() => _SocialButtonsState();
}

class _SocialButtonsState extends State<SocialButtons> {
  late final Future<Json> _options = signInOptions(widget.api);
  bool _busy = false;

  Future<void> _go(String provider) async {
    setState(() => _busy = true);
    try {
      final proof = await _askProvider(context, provider);
      if (proof == null || !mounted) return;
      final data = asJson(await widget.api.post('/api/mobile/auth/social', {'kind': widget.kind, 'provider': provider, 'token': proof}));
      if (!mounted) return;
      final token = asStringOrNull(data['token']);
      if (token != null) return widget.onSignedIn(token);
      final applicant = asStringOrNull(data['applicantToken']);
      if (applicant != null) return widget.onApplicant?.call(applicant);
      widget.onSignup(SocialSignup(ticket: asString(data['socialTicket']), name: asStringOrNull(data['name']), email: asStringOrNull(data['email'])));
    } on ApiException catch (e) {
      if (mounted) showMessage(context, e.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<Json>(
    future: _options,
    builder: (context, snapshot) {
      final providers = usableProviders(snapshot.data ?? const {});
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final p in providers)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: OutlinedButton.icon(onPressed: _busy ? null : () => _go(p), icon: Icon(_icons[p]), label: Text('เข้าสู่ระบบด้วย ${socialLabels[p]}')),
            ),
        ],
      );
    },
  );
}

/// On the account screen: add a sign-in method to the account that is signed in.
class SocialLinks extends StatefulWidget {
  const SocialLinks({super.key, required this.kind, required this.api});
  final String kind;
  final ApiClient api;

  @override
  State<SocialLinks> createState() => _SocialLinksState();
}

class _SocialLinksState extends State<SocialLinks> {
  late final Future<Json> _options = signInOptions(widget.api);

  Future<void> _link(String provider) async {
    final proof = await _askProvider(context, provider);
    if (proof == null) return;
    try {
      await widget.api.post('/api/mobile/auth/social', {'kind': widget.kind, 'provider': provider, 'token': proof, 'link': true});
      if (mounted) showMessage(context, 'ผูกบัญชี ${socialLabels[provider]} แล้ว ครั้งหน้ากดเข้าได้เลย');
    } on ApiException catch (e) {
      if (mounted) showMessage(context, e.message);
    }
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<Json>(
    future: _options,
    builder: (context, snapshot) => Column(
      children: [for (final p in usableProviders(snapshot.data ?? const {})) ListTile(leading: Icon(_icons[p]), title: Text('ผูกบัญชี ${socialLabels[p]}'), onTap: () => _link(p))],
    ),
  );
}
