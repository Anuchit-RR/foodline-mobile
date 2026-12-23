import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import 'auth_bloc.dart';
import 'poll_bloc.dart';

/// Renders a PollBloc: loading, first-load error, stale-data banner, pull to refresh, action messages, and pauses
/// polling while the app is in the background.
class PollView<T> extends StatefulWidget {
  const PollView({super.key, required this.builder, this.bloc});

  final PollBloc<T>? bloc;
  final Widget Function(BuildContext context, T data, Set<String> busy) builder;

  @override
  State<PollView<T>> createState() => _PollViewState<T>();
}

class _PollViewState<T> extends State<PollView<T>> with WidgetsBindingObserver {
  late final PollBloc<T> _bloc = widget.bloc ?? context.read<PollBloc<T>>();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _bloc.add(PollResumed());
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _bloc.add(PollResumed());
    if (state == AppLifecycleState.paused) _bloc.add(PollPaused());
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  Future<void> _refresh() {
    _bloc.add(PollRequested());
    return Future<void>.delayed(const Duration(milliseconds: 600));
  }

  @override
  Widget build(BuildContext context) {
    return BlocConsumer<PollBloc<T>, PollState<T>>(
      bloc: _bloc,
      listenWhen: (a, b) => a.noticeId != b.noticeId,
      listener: (context, s) => showMessage(context, s.notice ?? ''),
      builder: (context, s) {
        final data = s.data;
        if (data == null) {
          if (s.error != null) return MessageView(icon: Icons.cloud_off, message: s.error!, onRetry: () => _bloc.add(PollRequested()));
          return const Center(child: CircularProgressIndicator());
        }
        return Column(
          children: [
            if (s.error != null)
              Container(
                width: double.infinity,
                color: Theme.of(context).colorScheme.errorContainer,
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                child: Text('ข้อมูลอาจไม่ล่าสุด · ${s.error}', style: Theme.of(context).textTheme.bodySmall),
              ),
            Expanded(child: RefreshIndicator(onRefresh: _refresh, child: widget.builder(context, data, s.busy))),
          ],
        );
      },
    );
  }
}

void showMessage(BuildContext context, String message) {
  if (message.isEmpty) return;
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(message), behavior: SnackBarBehavior.floating, duration: const Duration(milliseconds: 2500)));
}

/// Empty and error states. Scrollable so pull-to-refresh still works.
class MessageView extends StatelessWidget {
  const MessageView({super.key, required this.icon, required this.message, this.onRetry});

  final IconData icon;
  final String message;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, c) => SingleChildScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        child: ConstrainedBox(
          constraints: BoxConstraints(minHeight: c.maxHeight),
          child: Center(
            child: Padding(
              padding: const EdgeInsets.all(32),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(icon, size: 56, color: Theme.of(context).colorScheme.outline),
                  const SizedBox(height: 12),
                  Text(message, textAlign: TextAlign.center),
                  if (onRetry != null) ...[
                    const SizedBox(height: 16),
                    FilledButton(onPressed: onRetry, child: const Text('ลองใหม่')),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

Future<bool> confirm(BuildContext context, {required String title, String? body, String ok = 'ยืนยัน', bool danger = false}) async {
  final answer = await showDialog<bool>(
    context: context,
    builder: (c) => AlertDialog(
      title: Text(title),
      content: body == null ? null : Text(body),
      actions: [
        TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('ไม่')),
        FilledButton(
          style: danger ? FilledButton.styleFrom(backgroundColor: Theme.of(c).colorScheme.error) : null,
          onPressed: () => Navigator.pop(c, true),
          child: Text(ok),
        ),
      ],
    ),
  );
  return answer ?? false;
}

/// Ask for one line of text (a reason, a password). Null = cancelled.
Future<String?> askText(BuildContext context, {required String title, String? hint, bool obscure = false, String ok = 'ยืนยัน'}) {
  return showDialog<String>(
    context: context,
    builder: (c) => _TextDialog(title: title, hint: hint, obscure: obscure, ok: ok),
  );
}

class _TextDialog extends StatefulWidget {
  const _TextDialog({required this.title, this.hint, required this.obscure, required this.ok});
  final String title;
  final String? hint;
  final bool obscure;
  final String ok;

  @override
  State<_TextDialog> createState() => _TextDialogState();
}

class _TextDialogState extends State<_TextDialog> {
  final _text = TextEditingController();

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(widget.title),
      content: TextField(controller: _text, autofocus: true, obscureText: widget.obscure, decoration: InputDecoration(hintText: widget.hint)),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('ยกเลิก')),
        FilledButton(
          onPressed: () {
            final v = _text.text.trim();
            if (v.isNotEmpty) Navigator.pop(context, v);
          },
          child: Text(widget.ok),
        ),
      ],
    );
  }
}

/// Slide to confirm: a job step cannot be triggered by a bump in the pocket.
class SwipeButton extends StatefulWidget {
  const SwipeButton({super.key, required this.label, required this.onConfirmed, this.busy = false, this.color});

  final String label;
  final VoidCallback onConfirmed;
  final bool busy;
  final Color? color;

  @override
  State<SwipeButton> createState() => _SwipeButtonState();
}

class _SwipeButtonState extends State<SwipeButton> {
  static const _knob = 56.0;
  double _x = 0;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final color = widget.color ?? scheme.primary;
    // Readable on both the light and the dark theme.
    final onColor = widget.color == null ? scheme.onPrimary : scheme.surface;
    return Semantics(
      button: true,
      label: widget.label,
      // Screen readers cannot drag; a double tap does the same.
      onTap: widget.busy ? null : widget.onConfirmed,
      child: LayoutBuilder(
        builder: (context, c) {
          final max = c.maxWidth - _knob - 8;
          return Container(
            width: double.infinity,
            height: _knob + 8,
            decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(40)),
            child: Stack(
              alignment: Alignment.center,
              children: [
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: _knob + 8),
                  child: Text(
                    widget.label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(color: onColor, fontSize: 18, fontWeight: FontWeight.w600),
                  ),
                ),
                Positioned(
                  left: 4 + (widget.busy ? max : _x.clamp(0, max)),
                  child: GestureDetector(
                    onHorizontalDragUpdate: widget.busy ? null : (d) => setState(() => _x = (_x + d.delta.dx).clamp(0, max)),
                    onHorizontalDragEnd: widget.busy
                        ? null
                        : (_) {
                            if (_x >= max * 0.85) {
                              HapticFeedback.heavyImpact();
                              widget.onConfirmed();
                            }
                            setState(() => _x = 0);
                          },
                    child: Container(
                      width: _knob,
                      height: _knob,
                      decoration: BoxDecoration(color: onColor, shape: BoxShape.circle),
                      child: widget.busy
                          ? const Padding(padding: EdgeInsets.all(16), child: CircularProgressIndicator(strokeWidth: 3))
                          : Icon(Icons.keyboard_double_arrow_right, color: color),
                    ),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

/// Splash / login / unreachable / home, driven by the auth bloc.
class AuthGate<U> extends StatelessWidget {
  const AuthGate({super.key, required this.login, required this.home});

  final Widget Function(BuildContext context, SignedOut<U> state) login;
  final Widget Function(BuildContext context, U user) home;

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<AuthBloc<U>, AuthState<U>>(
      builder: (context, state) => switch (state) {
        AuthChecking<U>() => const Scaffold(body: Center(child: CircularProgressIndicator())),
        AuthUnreachable<U>(:final message) => Scaffold(
            body: MessageView(icon: Icons.cloud_off, message: message, onRetry: () => context.read<AuthBloc<U>>().add(AuthStarted())),
          ),
        SignedOut<U>() => login(context, state),
        SignedIn<U>(:final user) => home(context, user),
      },
    );
  }
}
