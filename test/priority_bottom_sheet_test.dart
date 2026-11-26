import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rdx_app/widgets/priority_bottom_sheet.dart';

void main() {
  testWidgets(
    'shared bottom sheet has a floating centered close button',
    (tester) async {
      await tester.pumpWidget(
        ProviderScope(
          child: MaterialApp(
            home: Consumer(
              builder: (context, ref, _) => Scaffold(
                body: TextButton(
                  onPressed: () {
                    showPriorityBottomSheet<void>(
                      context: context,
                      ref: ref,
                      builder: (_) => const SizedBox(
                        key: Key('sheet-container'),
                        height: 180,
                        child: Center(
                          child: Text(
                            'Sheet content',
                            key: Key('sheet-content'),
                          ),
                        ),
                      ),
                    );
                  },
                  child: const Text('Open sheet'),
                ),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Open sheet'));
      await tester.pumpAndSettle();

      final closeRect = tester.getRect(find.byTooltip('Close'));
      final sheetRect =
          tester.getRect(find.byKey(const Key('sheet-container')));
      final contentRect =
          tester.getRect(find.byKey(const Key('sheet-content')));
      final screenHeight = tester.getSize(find.byType(Scaffold)).height;
      expect(closeRect.center.dx, closeTo(contentRect.center.dx, 0.1));
      expect(sheetRect.top - closeRect.bottom, greaterThan(0));
      expect(sheetRect.top - closeRect.bottom, lessThan(20));
      expect(sheetRect.top, greaterThan(screenHeight * 0.4));

      await tester.tap(find.byTooltip('Close'));
      await tester.pumpAndSettle();
      expect(find.text('Sheet content'), findsNothing);
    },
  );

  testWidgets(
    'oversized sheet content remains scrollable below the top of the screen',
    (tester) async {
      await tester.pumpWidget(
        ProviderScope(
          child: MaterialApp(
            home: Consumer(
              builder: (context, ref, _) => Scaffold(
                body: TextButton(
                  onPressed: () {
                    showPriorityBottomSheet<void>(
                      context: context,
                      ref: ref,
                      isScrollControlled: true,
                      builder: (_) => const SingleChildScrollView(
                        child: SizedBox(
                          height: 1200,
                          child: Text('Long sheet content'),
                        ),
                      ),
                    );
                  },
                  child: const Text('Open sheet'),
                ),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Open sheet'));
      await tester.pumpAndSettle();

      final closeRect = tester.getRect(find.byTooltip('Close'));
      final screenHeight = tester.getSize(find.byType(Scaffold)).height;
      expect(closeRect.top, greaterThan(screenHeight * 0.05));
      expect(find.byType(SingleChildScrollView), findsOneWidget);

      await tester.drag(
        find.byType(SingleChildScrollView),
        const Offset(0, -180),
      );
      await tester.pumpAndSettle();
      expect(
        tester.state<ScrollableState>(find.byType(Scrollable)).position.pixels,
        greaterThan(0),
      );
    },
  );
}
