import 'dart:async';

import 'package:bloc/bloc.dart';
import 'package:equatable/equatable.dart';

import 'api_client.dart';
import 'json.dart';

sealed class AuthEvent {}

class AuthStarted extends AuthEvent {}

class AuthLoginRequested extends AuthEvent {
  AuthLoginRequested(this.credentials);
  final Json credentials;
}

/// Used after registration, which already returns a token.
class AuthTokenReceived extends AuthEvent {
  AuthTokenReceived(this.token);
  final String token;
}

class AuthLogoutRequested extends AuthEvent {
  AuthLogoutRequested({this.message});
  final String? message;
}

class AuthProfileRefreshed extends AuthEvent {}

sealed class AuthState<U> extends Equatable {
  const AuthState();
  @override
  List<Object?> get props => [];
}

class AuthChecking<U> extends AuthState<U> {
  const AuthChecking();
}

class SignedOut<U> extends AuthState<U> {
  const SignedOut({this.busy = false, this.error});
  final bool busy;
  final String? error;
  @override
  List<Object?> get props => [busy, error];
}

/// There is a saved session but the server cannot be reached to confirm it.
class AuthUnreachable<U> extends AuthState<U> {
  const AuthUnreachable(this.message);
  final String message;
  @override
  List<Object?> get props => [message];
}

class SignedIn<U> extends AuthState<U> {
  const SignedIn(this.user);
  final U user;
  @override
  List<Object?> get props => [user];
}

/// Sign-in for both apps; they differ only in the endpoints and the profile type.
class AuthBloc<U> extends Bloc<AuthEvent, AuthState<U>> {
  AuthBloc({
    required this.api,
    required this.app,
    required this.loginPath,
    required this.profilePath,
    required this.parseUser,
    this.onSignedIn,
    this.beforeSignOut,
  }) : super(const AuthChecking()) {
    on<AuthStarted>((_, emit) => _restore(emit));
    on<AuthLoginRequested>(_login);
    on<AuthTokenReceived>((e, emit) async {
      await api.tokens.write(e.token);
      await _restore(emit);
    });
    on<AuthProfileRefreshed>((_, emit) async {
      try {
        emit(SignedIn(parseUser(asJson(await api.get(profilePath)))));
      } on ApiException {
        // keep the current profile; the next refresh will pick it up
      }
    });
    on<AuthLogoutRequested>(_logout);
    _sub = api.sessionExpired.listen((_) {
      if (state is SignedIn<U>) add(AuthLogoutRequested(message: 'เซสชันหมดอายุ กรุณาเข้าสู่ระบบใหม่'));
    });
  }

  final ApiClient api;

  /// "store" or "rider" — which token to renew.
  final String app;
  final String loginPath;
  final String profilePath;
  final U Function(Json) parseUser;
  final Future<void> Function()? onSignedIn;
  final Future<void> Function()? beforeSignOut;
  late final StreamSubscription<void> _sub;

  Future<void> _restore(Emitter<AuthState<U>> emit) async {
    emit(const AuthChecking());
    if (await api.tokens.read() == null) {
      emit(const SignedOut());
      return;
    }
    try {
      final user = parseUser(asJson(await api.get(profilePath)));
      emit(SignedIn(user));
      await _renew();
      await onSignedIn?.call();
    } on ApiException catch (e) {
      if (e.isUnauthorized || e.status == 403) {
        await api.tokens.clear();
        emit(SignedOut(error: e.status == 403 ? e.message : null));
      } else {
        emit(AuthUnreachable(e.message));
      }
    }
  }

  /// Slide the expiry forward so people who use the app are not signed out.
  Future<void> _renew() async {
    try {
      final token = asStringOrNull(asJson(await api.post('/api/mobile/auth?app=$app'))['token']);
      if (token != null) await api.tokens.write(token);
    } on ApiException {
      // the current token still works
    }
  }

  Future<void> _login(AuthLoginRequested e, Emitter<AuthState<U>> emit) async {
    emit(const SignedOut(busy: true));
    try {
      await api.tokens.clear();
      final token = asStringOrNull(asJson(await api.post(loginPath, e.credentials))['token']);
      if (token == null) {
        emit(const SignedOut(error: 'เซิร์ฟเวอร์ยังไม่รองรับแอป กรุณาอัปเดตระบบหลังบ้าน'));
        return;
      }
      await api.tokens.write(token);
      await _restore(emit);
    } on ApiException catch (err) {
      emit(SignedOut(error: err.message));
    }
  }

  Future<void> _logout(AuthLogoutRequested e, Emitter<AuthState<U>> emit) async {
    try {
      await beforeSignOut?.call();
    } catch (_) {
      // signing out must work offline too
    }
    await api.tokens.clear();
    emit(SignedOut(error: e.message));
  }

  @override
  Future<void> close() async {
    await _sub.cancel();
    return super.close();
  }
}
