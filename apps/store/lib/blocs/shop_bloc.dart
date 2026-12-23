import 'package:bloc/bloc.dart';
import 'package:equatable/equatable.dart';
import 'package:foodline_core/foodline_core.dart';

import '../data/models.dart';
import '../data/store_repository.dart';

sealed class ShopEvent {}

class ShopsRequested extends ShopEvent {}

class ShopSelected extends ShopEvent {
  ShopSelected(this.id);
  final int id;
}

class ShopState extends Equatable {
  const ShopState({this.shops = const [], this.selectedId, this.loading = true, this.error});
  final List<Shop> shops;
  final int? selectedId;
  final bool loading;
  final String? error;

  Shop? get selected {
    for (final s in shops) {
      if (s.id == selectedId) return s;
    }
    return null;
  }

  @override
  List<Object?> get props => [shops, selectedId, loading, error];
}

/// Which shop this phone is looking at; remembered between launches.
class ShopBloc extends Bloc<ShopEvent, ShopState> {
  ShopBloc(this.repo, this.prefs) : super(const ShopState()) {
    on<ShopsRequested>((_, emit) async {
      try {
        final shops = await repo.shops();
        final saved = state.selectedId ?? int.tryParse(await prefs.read() ?? '');
        final keep = shops.any((s) => s.id == saved) ? saved : (shops.isEmpty ? null : shops.first.id);
        emit(ShopState(shops: shops, selectedId: keep, loading: false));
      } on ApiException catch (e) {
        emit(ShopState(shops: state.shops, selectedId: state.selectedId, loading: false, error: e.message));
      }
    });
    on<ShopSelected>((e, emit) async {
      emit(ShopState(shops: state.shops, selectedId: e.id, loading: false));
      await prefs.write('${e.id}');
    });
  }

  final StoreRepository repo;
  final TokenStore prefs;
}
