import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rdx_app/core/theme/app_colors.dart';
import 'package:rdx_app/widgets/rdx_search_bar.dart';

void main() {
  testWidgets('unfocuses the search field when the keyboard closes',
      (tester) async {
    final controller = TextEditingController();

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: RdxSearchBar(
            controller: controller,
            onChanged: (_) {},
          ),
        ),
      ),
    );

    await tester.tap(find.byType(TextField));
    await tester.pump();
    expect(tester.widget<TextField>(find.byType(TextField)).focusNode!.hasFocus,
        isTrue);

    tester.view.physicalSize = const Size(900, 600);
    await tester.pump();
    expect(tester.widget<TextField>(find.byType(TextField)).focusNode!.hasFocus,
        isTrue);

    tester.view.viewInsets = const FakeViewPadding(bottom: 300);
    await tester.pump();
    expect(tester.widget<TextField>(find.byType(TextField)).focusNode!.hasFocus,
        isTrue);
    tester.view.viewInsets = FakeViewPadding.zero;
    await tester.pump();
    await tester.pump();

    expect(tester.widget<TextField>(find.byType(TextField)).focusNode!.hasFocus,
        isFalse);

    controller.dispose();
    tester.view.resetViewInsets();
    tester.view.resetPhysicalSize();
  });

  testWidgets('search submits on action and clear resets the query',
      (tester) async {
    final controller = TextEditingController();
    final submittedQueries = <String>[];
    var cleared = false;
    var isSearchActive = false;

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: StatefulBuilder(
            builder: (context, setState) => RdxSearchBar(
              controller: controller,
              showClearButton: true,
              isSearchActive: isSearchActive,
              onChanged: (value) => setState(() {
                if (value.trim().isNotEmpty) isSearchActive = true;
              }),
              onSubmitted: submittedQueries.add,
              onSearch: () => submittedQueries.add(controller.text),
              onClear: () => setState(() {
                cleared = true;
                isSearchActive = false;
              }),
            ),
          ),
        ),
      ),
    );

    await tester.enterText(find.byType(TextField), 'pizza');
    await tester.pump();
    expect(submittedQueries, isEmpty);
    expect(
      tester.widget<Icon>(find.byIcon(Icons.search)).color,
      AppColors.primaryRedDark,
    );

    await tester.tap(find.byIcon(Icons.search));
    expect(submittedQueries, ['pizza']);

    await tester.enterText(find.byType(TextField), '');
    await tester.pump();
    expect(find.byIcon(Icons.close_rounded), findsOneWidget);
    expect(
      tester.widget<Icon>(find.byIcon(Icons.search)).color,
      AppColors.primaryRedDark,
    );

    await tester.tap(find.byIcon(Icons.close_rounded));
    await tester.pump();
    expect(controller.text, isEmpty);
    expect(cleared, isTrue);
    expect(submittedQueries, ['pizza']);
    expect(
      tester.widget<Icon>(find.byIcon(Icons.search)).color,
      AppColors.textPrimary,
    );

    await tester.enterText(find.byType(TextField), 'burger');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pump();
    expect(submittedQueries, ['pizza', 'burger']);

    controller.dispose();
  });
}
