import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:foodline_core/foodline_core.dart';

void main() {
  testWidgets('scrolling down fetches the next page, pulling down starts over', (tester) async {
    final asked = <Object?>[];
    Future<PageResult<int>> load(Object? cursor) async {
      asked.add(cursor);
      final page = cursor as int? ?? 1;
      return (items: List.generate(20, (i) => (page - 1) * 20 + i), next: page < 3 ? page + 1 : null);
    }

    await tester.pumpWidget(MaterialApp(
      home: BlocProvider(
        create: (_) => PagedBloc<int>(load),
        child: Scaffold(body: PagedView<int>(itemBuilder: (_, n) => SizedBox(height: 60, child: Text('row $n')))),
      ),
    ));
    await tester.pumpAndSettle();
    expect(asked, [null]);

    await tester.scrollUntilVisible(find.text('row 59'), 400);
    await tester.pumpAndSettle();
    expect(asked, [null, 2, 3]);

    await tester.scrollUntilVisible(find.text('row 0'), -400);
    tester.state<ScrollableState>(find.byType(Scrollable)).position.jumpTo(0);
    await tester.pumpAndSettle();
    await tester.fling(find.text('row 0'), const Offset(0, 500), 1000);
    await tester.pumpAndSettle();
    expect(asked.last, isNull);
    expect(asked, hasLength(4));
  });
}
