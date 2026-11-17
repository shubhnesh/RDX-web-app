import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rdx_app/widgets/rdx_search_bar.dart';

void main() {
  testWidgets('search submits on action and clear resets the query',
      (tester) async {
    final controller = TextEditingController();
    final submittedQueries = <String>[];
    var cleared = false;

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: StatefulBuilder(
            builder: (context, setState) => RdxSearchBar(
              controller: controller,
              showClearButton: true,
              onChanged: (_) => setState(() {}),
              onSubmitted: submittedQueries.add,
              onSearch: () => submittedQueries.add(controller.text),
              onClear: () => cleared = true,
            ),
          ),
        ),
      ),
    );

    await tester.enterText(find.byType(TextField), 'pizza');
    await tester.pump();
    expect(submittedQueries, isEmpty);

    await tester.tap(find.byIcon(Icons.search));
    expect(submittedQueries, ['pizza']);

    await tester.tap(find.byIcon(Icons.close_rounded));
    await tester.pump();
    expect(controller.text, isEmpty);
    expect(cleared, isTrue);
    expect(submittedQueries, ['pizza']);

    await tester.enterText(find.byType(TextField), 'burger');
    await tester.testTextInput.receiveAction(TextInputAction.search);
    await tester.pump();
    expect(submittedQueries, ['pizza', 'burger']);

    controller.dispose();
  });
}
