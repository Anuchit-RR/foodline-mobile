import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:foodline_core/foodline_core.dart';

/// Answers requests from a function, so no server is needed.
class FakeAdapter implements HttpClientAdapter {
  FakeAdapter(this.handle);
  final (int, Object) Function(RequestOptions) handle;

  @override
  Future<ResponseBody> fetch(RequestOptions o, Stream<Uint8List>? requestStream, Future<void>? cancelFuture) async {
    final (status, body) = handle(o);
    return ResponseBody.fromString(jsonEncode(body), status, headers: {
      Headers.contentTypeHeader: [Headers.jsonContentType],
    });
  }

  @override
  void close({bool force = false}) {}
}

ApiClient client((int, Object) Function(RequestOptions) handle, TokenStore tokens) =>
    ApiClient(baseUrl: 'https://x.test', tokens: tokens, dio: Dio()..httpClientAdapter = FakeAdapter(handle));

AuthBloc<String> auth(ApiClient api) => AuthBloc<String>(
      api: api,
      app: 'store',
      loginPath: '/api/admin/login',
      profilePath: '/api/admin/me',
      parseUser: (j) => asString(j['email']),
    );

void main() {
  test('unwraps data, sends the token and the mobile marker', () async {
    late RequestOptions seen;
    final api = client((o) {
      seen = o;
      return (200, {'success': true, 'data': 7});
    }, MemoryTokenStore('t1'));
    expect(await api.get('/a'), 7);
    expect(seen.headers['Authorization'], 'Bearer t1');
    expect(seen.headers['x-foodline-client'], 'mobile');
  });

  test('a 401 with a token reports the session as expired; on login it does not', () async {
    final api = client((o) => (401, {'success': false, 'message': 'no'}), MemoryTokenStore('t1'));
    var expired = 0;
    api.sessionExpired.listen((_) => expired++);
    await expectLater(api.post('/api/admin/login'), throwsA(isA<ApiException>()));
    await expectLater(api.get('/a'), throwsA(isA<ApiException>().having((e) => e.message, 'message', 'no')));
    await Future<void>.delayed(Duration.zero);
    expect(expired, 1);
  });

  test('login stores the token and signs in; wrong password shows the server message', () async {
    final tokens = MemoryTokenStore();
    var good = false;
    final api = client((o) {
      if (o.path == '/api/admin/login') {
        return good ? (200, {'success': true, 'data': {'token': 'abc'}}) : (401, {'success': false, 'message': 'ผิด'});
      }
      if (o.path.startsWith('/api/mobile/auth')) return (200, {'success': true, 'data': {'token': 'renewed'}});
      return (200, {'success': true, 'data': {'email': 'a@b.c'}});
    }, tokens);
    final bloc = auth(api)..add(AuthLoginRequested({'email': 'a', 'password': 'b'}));
    await expectLater(bloc.stream, emitsThrough(const SignedOut<String>(error: 'ผิด')));
    good = true;
    bloc.add(AuthLoginRequested({'email': 'a', 'password': 'b'}));
    await expectLater(bloc.stream, emitsThrough(const SignedIn<String>('a@b.c')));
    await Future<void>.delayed(const Duration(milliseconds: 20));
    expect(await tokens.read(), 'renewed');
    await bloc.close();
  });

  test('a saved session survives being offline', () async {
    final tokens = MemoryTokenStore('keep');
    final api = client((o) => (500, {'success': false, 'message': 'down'}), tokens);
    final bloc = auth(api)..add(AuthStarted());
    await expectLater(bloc.stream, emitsThrough(const AuthUnreachable<String>('down')));
    expect(await tokens.read(), 'keep');
    await bloc.close();
  });

  test('PollBloc keeps old data when a refresh fails, and ignores a double tap', () async {
    var fail = false;
    var actions = 0;
    final bloc = PollBloc<int>(() async => fail ? throw const ApiException('x', status: 500) : 1)..add(PollRequested());
    await expectLater(bloc.stream, emitsThrough(isA<PollState<int>>().having((s) => s.data, 'data', 1)));
    fail = true;
    bloc.add(PollRequested());
    await expectLater(bloc.stream, emitsThrough(isA<PollState<int>>().having((s) => s.error, 'error', 'x').having((s) => s.data, 'data', 1)));
    Future<void> slow() async {
      actions++;
      await Future<void>.delayed(const Duration(milliseconds: 20));
    }

    bloc
      ..add(PollActionRequested('k', slow, success: 'done'))
      ..add(PollActionRequested('k', slow));
    await expectLater(bloc.stream, emitsThrough(isA<PollState<int>>().having((s) => s.notice, 'notice', 'done')));
    expect(actions, 1);
    await bloc.close();
  });

  testWidgets('SwipeButton needs a near-full swipe', (tester) async {
    var fired = 0;
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(body: Center(child: SizedBox(width: 300, child: SwipeButton(label: 'go', onConfirmed: () => fired++)))),
    ));
    final knob = find.byIcon(Icons.keyboard_double_arrow_right);
    await tester.drag(knob, const Offset(80, 0));
    await tester.pump();
    expect(fired, 0);
    await tester.drag(knob, const Offset(400, 0));
    await tester.pump();
    expect(fired, 1);
  });

  test('time ago', () {
    final now = DateTime(2026, 1, 1, 12);
    expect(timeAgo(now.subtract(const Duration(minutes: 5)), now: now), '5 นาทีที่แล้ว');
    expect(baht(12345), '฿12,345');
  });
}
