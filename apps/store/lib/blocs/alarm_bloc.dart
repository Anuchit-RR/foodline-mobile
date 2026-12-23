import 'package:bloc/bloc.dart';
import 'package:equatable/equatable.dart';
import 'package:foodline_core/foodline_core.dart';

sealed class AlarmEvent {}

/// The current set of orders nobody has accepted yet.
class PendingOrdersChanged extends AlarmEvent {
  PendingOrdersChanged(this.ids);
  final Set<int> ids;
}

/// "I heard it": quiet until a different order arrives.
class AlarmSilenced extends AlarmEvent {}

class AlarmSoundToggled extends AlarmEvent {
  AlarmSoundToggled(this.on);
  final bool on;
}

class AlarmForeground extends AlarmEvent {
  AlarmForeground(this.foreground);
  final bool foreground;
}

class AlarmState extends Equatable {
  const AlarmState({this.pending = const {}, this.acknowledged = const {}, this.soundOn = true, this.foreground = true});
  final Set<int> pending;
  final Set<int> acknowledged;
  final bool soundOn;
  final bool foreground;

  /// In the background the push notification makes the noise instead.
  bool get ringing => soundOn && foreground && pending.difference(acknowledged).isNotEmpty;

  AlarmState copyWith({Set<int>? pending, Set<int>? acknowledged, bool? soundOn, bool? foreground}) => AlarmState(
        pending: pending ?? this.pending,
        acknowledged: acknowledged ?? this.acknowledged,
        soundOn: soundOn ?? this.soundOn,
        foreground: foreground ?? this.foreground,
      );

  @override
  List<Object?> get props => [pending, acknowledged, soundOn, foreground];
}

class AlarmBloc extends Bloc<AlarmEvent, AlarmState> {
  AlarmBloc(this.alarm) : super(const AlarmState()) {
    on<AlarmEvent>((e, emit) async {
      final next = switch (e) {
        PendingOrdersChanged(:final ids) => state.copyWith(pending: ids, acknowledged: state.acknowledged.intersection(ids)),
        AlarmSilenced() => state.copyWith(acknowledged: state.pending),
        AlarmSoundToggled(:final on) => state.copyWith(soundOn: on),
        AlarmForeground(:final foreground) => state.copyWith(foreground: foreground),
      };
      emit(next);
      if (next.ringing) {
        await alarm.play(loop: true);
      } else {
        await alarm.stop();
      }
    });
  }

  final Alarm alarm;

  @override
  Future<void> close() async {
    await alarm.stop();
    return super.close();
  }
}
