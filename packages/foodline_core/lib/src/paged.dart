/// Loading a long list one page at a time: more arrives as the user scrolls, pulling down starts over.
library;

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import 'api_client.dart';
import 'widgets.dart';

/// One page. [next] is whatever the following call needs (a page number, a timestamp); null means this was the last.
typedef PageResult<T> = ({List<T> items, Object? next});
typedef PageLoader<T> = Future<PageResult<T>> Function(Object? cursor);

sealed class PagedEvent {}

/// Start again from the first page. [done] completes when the answer is in, for pull-to-refresh.
class PagedRefreshed extends PagedEvent {
  PagedRefreshed([this.done]);
  final void Function()? done;
}

class PagedMoreRequested extends PagedEvent {}

class PagedState<T> {
  const PagedState({this.items = const [], this.next, this.loading = false, this.loaded = false, this.error});
  final List<T> items;
  final Object? next;
  final bool loading;

  /// True once a first page has arrived.
  final bool loaded;
  final String? error;

  bool get hasMore => next != null;
}

class PagedBloc<T> extends Bloc<PagedEvent, PagedState<T>> {
  PagedBloc(this.load) : super(PagedState<T>(loading: true)) {
    on<PagedRefreshed>((event, emit) async {
      final seq = ++_seq;
      emit(PagedState<T>(items: state.items, next: state.next, loaded: state.loaded, loading: true));
      try {
        final page = await load(null);
        if (seq == _seq) emit(PagedState<T>(items: page.items, next: page.next, loaded: true));
      } on ApiException catch (e) {
        if (seq == _seq) emit(PagedState<T>(items: state.items, next: state.next, loaded: state.loaded, error: e.message));
      } finally {
        event.done?.call();
      }
    });
    on<PagedMoreRequested>((_, emit) async {
      if (state.loading || !state.hasMore) return;
      final seq = _seq;
      emit(PagedState<T>(items: state.items, next: state.next, loaded: true, loading: true));
      try {
        final page = await load(state.next);
        // A refresh that started meanwhile wins: these rows belong to the old list.
        // A server that does not know about pages answers with the same page again: stop there instead of repeating it.
        if (seq != _seq) return;
        final repeated = page.next != null && page.next == state.next;
        emit(PagedState<T>(items: repeated ? state.items : [...state.items, ...page.items], next: repeated ? null : page.next, loaded: true));
      } on ApiException catch (e) {
        if (seq == _seq) emit(PagedState<T>(items: state.items, next: state.next, loaded: true, error: e.message));
      }
    });
    add(PagedRefreshed());
  }

  final PageLoader<T> load;
  int _seq = 0;
}

/// Draws a [PagedBloc] from the context: header, rows, then a spinner or retry button at the bottom.
class PagedView<T> extends StatelessWidget {
  const PagedView({super.key, required this.itemBuilder, this.header = const [], this.empty});
  final Widget Function(BuildContext context, T item) itemBuilder;
  final List<Widget> header;
  final Widget? empty;

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<PagedBloc<T>, PagedState<T>>(
      builder: (context, state) {
        final bloc = context.read<PagedBloc<T>>();
        if (!state.loaded) {
          final error = state.error;
          return error == null
              ? const Center(child: CircularProgressIndicator())
              : MessageView(icon: Icons.cloud_off, message: error, onRetry: () => bloc.add(PagedRefreshed()));
        }
        Widget footer() {
          if (state.error != null) {
            return Padding(
              padding: const EdgeInsets.all(16),
              child: OutlinedButton.icon(
                onPressed: () => bloc.add(state.hasMore ? PagedMoreRequested() : PagedRefreshed()),
                icon: const Icon(Icons.refresh),
                label: Text('${state.error} · ลองใหม่'),
              ),
            );
          }
          if (!state.hasMore) return state.items.isEmpty ? (empty ?? const SizedBox.shrink()) : const SizedBox(height: 24);
          // Being built means the user has scrolled here, so ask for the next page.
          if (!state.loading) WidgetsBinding.instance.addPostFrameCallback((_) => bloc.isClosed ? null : bloc.add(PagedMoreRequested()));
          return const Padding(padding: EdgeInsets.all(24), child: Center(child: CircularProgressIndicator()));
        }

        return RefreshIndicator(
          onRefresh: () {
            var finished = false;
            bloc.add(PagedRefreshed(() => finished = true));
            return Future.doWhile(() => Future<bool>.delayed(const Duration(milliseconds: 100), () => !finished && !bloc.isClosed));
          },
          child: ListView.builder(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.only(bottom: 96, top: 4),
            itemCount: header.length + state.items.length + 1,
            itemBuilder: (context, i) {
              if (i < header.length) return header[i];
              final row = i - header.length;
              return row < state.items.length ? itemBuilder(context, state.items[row]) : footer();
            },
          ),
        );
      },
    );
  }
}
