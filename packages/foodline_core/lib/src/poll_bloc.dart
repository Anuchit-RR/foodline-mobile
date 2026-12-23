import 'dart:async';

import 'package:bloc/bloc.dart';
import 'package:equatable/equatable.dart';

import 'api_client.dart';

sealed class PollEvent {}

/// Fetch now (first load, pull-to-refresh, a push arrived, the timer).
class PollRequested extends PollEvent {}

/// The app went to the background: stop the timer (push notifications take over and the server stays idle).
class PollPaused extends PollEvent {}

class PollResumed extends PollEvent {}

/// Do something on the server, then refetch. `key` marks which row is busy.
class PollActionRequested extends PollEvent {
  PollActionRequested(this.key, this.action, {this.success});
  final String key;
  final Future<void> Function() action;
  final String? success;
}

class PollState<T> extends Equatable {
  const PollState({this.data, this.error, this.loading = false, this.busy = const {}, this.notice, this.noticeId = 0});

  final T? data;

  /// Why the last fetch failed; old data stays on screen.
  final String? error;
  final bool loading;
  final Set<String> busy;

  /// One-off message from an action (success or failure). `noticeId` changes each time.
  final String? notice;
  final int noticeId;

  PollState<T> copyWith({T? data, String? error, bool clearError = false, bool? loading, Set<String>? busy, String? notice}) =>
      PollState<T>(
        data: data ?? this.data,
        error: clearError ? null : error ?? this.error,
        loading: loading ?? this.loading,
        busy: busy ?? this.busy,
        notice: notice ?? this.notice,
        noticeId: notice == null ? noticeId : noticeId + 1,
      );

  @override
  List<Object?> get props => [data, error, loading, busy, notice, noticeId];
}

class PollBloc<T> extends Bloc<PollEvent, PollState<T>> {
  PollBloc(this.fetch, {this.interval}) : super(PollState<T>()) {
    on<PollRequested>((_, emit) => _fetch(emit));
    on<PollPaused>((_, _) => _stop());
    on<PollResumed>((_, emit) async {
      _start();
      await _fetch(emit);
    });
    on<PollActionRequested>(_act);
    _start();
  }

  final Future<T> Function() fetch;
  final Duration? interval;
  Timer? _timer;
  int _seq = 0;
  bool _fetching = false;

  void _start() {
    _stop();
    final every = interval;
    if (every != null) {
      _timer = Timer.periodic(every, (_) {
        if (!_fetching && !isClosed) add(PollRequested());
      });
    }
  }

  void _stop() {
    _timer?.cancel();
    _timer = null;
  }

  Future<void> _fetch(Emitter<PollState<T>> emit) async {
    final seq = ++_seq;
    _fetching = true;
    if (state.data == null) emit(state.copyWith(loading: true, clearError: true));
    try {
      final data = await fetch();
      // A newer fetch (e.g. after an action) wins over a slow older one.
      if (seq == _seq) emit(state.copyWith(data: data, loading: false, clearError: true));
    } on ApiException catch (e) {
      if (seq == _seq) emit(state.copyWith(error: e.message, loading: false));
    } finally {
      if (seq == _seq) _fetching = false;
    }
  }

  Future<void> _act(PollActionRequested e, Emitter<PollState<T>> emit) async {
    if (state.busy.contains(e.key)) return; // double tap
    emit(state.copyWith(busy: {...state.busy, e.key}));
    String? notice;
    try {
      await e.action();
      notice = e.success;
    } on ApiException catch (err) {
      notice = err.message;
    }
    await _fetch(emit);
    emit(state.copyWith(busy: {...state.busy}..remove(e.key), notice: notice));
  }

  @override
  Future<void> close() {
    _stop();
    return super.close();
  }
}
