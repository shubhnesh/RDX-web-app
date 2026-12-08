import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:rdx_app/screens/main/main_bottom_nav.dart';
import 'package:rdx_app/screens/main/widgets/animated_branch_container.dart';

void main() {
  testWidgets('tab change animates directly between selected branches',
      (tester) async {
    var currentIndex = 0;
    StateSetter? setShellState;

    await tester.pumpWidget(
      MaterialApp(
        home: StatefulBuilder(
          builder: (context, setState) {
            setShellState = setState;
            return AnimatedBranchContainer(
              currentIndex: currentIndex,
              onPageChanged: (_) {},
              children: const [
                ColoredBox(key: Key('branch-0'), color: Colors.red),
                ColoredBox(key: Key('branch-1'), color: Colors.blue),
                ColoredBox(key: Key('branch-2'), color: Colors.green),
                ColoredBox(key: Key('branch-3'), color: Colors.yellow),
              ],
            );
          },
        ),
      ),
    );

    setShellState!(() => currentIndex = 3);
    await tester.pump();

    expect(find.byKey(const Key('branch-0')), findsOneWidget);
    expect(find.byKey(const Key('branch-3')), findsOneWidget);
    expect(find.byKey(const Key('branch-1')), findsNothing);
    expect(find.byKey(const Key('branch-2')), findsNothing);

    await tester.pump(const Duration(milliseconds: 150));

    final outgoingLeft =
        tester.getTopLeft(find.byKey(const Key('branch-0'))).dx;
    final incomingLeft =
        tester.getTopLeft(find.byKey(const Key('branch-3'))).dx;
    expect(outgoingLeft, lessThan(0));
    expect(incomingLeft, greaterThan(0));

    await tester.pumpAndSettle();
    expect(find.byKey(const Key('branch-3')), findsOneWidget);
    expect(find.byKey(const Key('branch-0')), findsNothing);

    setShellState!(() => currentIndex = 0);
    await tester.pump();

    await tester.pump(const Duration(milliseconds: 150));

    final outgoingRight =
        tester.getTopLeft(find.byKey(const Key('branch-3'))).dx;
    final incomingHomeLeft =
        tester.getTopLeft(find.byKey(const Key('branch-0'))).dx;
    expect(outgoingRight, greaterThan(0));
    expect(incomingHomeLeft, lessThan(0));

    await tester.pumpAndSettle();
    expect(find.byKey(const Key('branch-0')), findsOneWidget);
  });

  testWidgets('branch page tracks a leftward drag and selects the next tab',
      (tester) async {
    final selectedPages = <int>[];
    const firstPageKey = Key('first-page');

    await tester.pumpWidget(
      MaterialApp(
        home: AnimatedBranchContainer(
          currentIndex: 0,
          onPageChanged: selectedPages.add,
          children: const [
            ColoredBox(key: firstPageKey, color: Colors.red),
            ColoredBox(key: Key('second-page'), color: Colors.blue),
            ColoredBox(key: Key('third-page'), color: Colors.green),
            ColoredBox(key: Key('fourth-page'), color: Colors.yellow),
          ],
        ),
      ),
    );

    final initialLeft = tester.getTopLeft(find.byKey(firstPageKey)).dx;
    final gesture = await tester.startGesture(const Offset(400, 300));
    await gesture.moveBy(const Offset(-120, 0));
    await tester.pump();
    final movedLeft = tester.getTopLeft(find.byKey(firstPageKey)).dx;
    expect(movedLeft, closeTo(initialLeft - 120, 1));

    await gesture.moveBy(const Offset(-400, 0));
    await tester.pump();
    await gesture.up();
    await tester.pumpAndSettle();

    expect(selectedPages, [1]);
  });

  testWidgets('nested horizontal pager handles its own swipe', (tester) async {
    final selectedBranches = <int>[];
    final selectedInnerPages = <int>[];

    await tester.pumpWidget(
      MaterialApp(
        home: AnimatedBranchContainer(
          currentIndex: 0,
          onPageChanged: selectedBranches.add,
          children: [
            PageView(
              onPageChanged: selectedInnerPages.add,
              children: const [
                ColoredBox(key: Key('inner-first'), color: Colors.red),
                ColoredBox(key: Key('inner-second'), color: Colors.blue),
              ],
            ),
            const ColoredBox(key: Key('other-branch'), color: Colors.green),
            const SizedBox.shrink(),
            const SizedBox.shrink(),
          ],
        ),
      ),
    );

    await tester.drag(
        find.byKey(const Key('inner-first')), const Offset(-500, 0));
    await tester.pumpAndSettle();

    expect(selectedInnerPages, [1]);
    expect(selectedBranches, isEmpty);
  });

  testWidgets('GoRouter branch navigators remain unique after a swipe',
      (tester) async {
    final router = GoRouter(
      initialLocation: '/tab0',
      routes: [
        StatefulShellRoute(
          builder: (context, state, navigationShell) =>
              Scaffold(body: navigationShell),
          navigatorContainerBuilder: (context, navigationShell, children) =>
              AnimatedBranchContainer(
            currentIndex: navigationShell.currentIndex,
            children: children,
            onPageChanged: (index) => navigationShell.goBranch(index),
          ),
          branches: List.generate(
            4,
            (index) => StatefulShellBranch(
              routes: [
                GoRoute(
                  path: '/tab$index',
                  builder: (context, state) =>
                      Scaffold(body: Text('Tab $index')),
                ),
              ],
            ),
          ),
        ),
      ],
    );

    await tester.pumpWidget(MaterialApp.router(routerConfig: router));
    await tester.pumpAndSettle();
    expect(find.text('Tab 0'), findsOneWidget);

    await tester.drag(find.text('Tab 0'), const Offset(-500, 0));
    await tester.pumpAndSettle();

    expect(find.text('Tab 1'), findsOneWidget);
    expect(tester.takeException(), isNull);
    router.dispose();
  });

  testWidgets('bottom navigation reaches each matching branch', (tester) async {
    final router = GoRouter(
      initialLocation: '/tab0',
      routes: [
        StatefulShellRoute(
          builder: (context, state, navigationShell) => Scaffold(
            body: navigationShell,
            bottomNavigationBar: MainBottomNav(
              selectedIndex: navigationShell.currentIndex,
              onTap: navigationShell.goBranch,
              profileInitial: 'A',
            ),
          ),
          navigatorContainerBuilder: (context, navigationShell, children) =>
              AnimatedBranchContainer(
            currentIndex: navigationShell.currentIndex,
            onPageChanged: navigationShell.goBranch,
            children: children,
          ),
          branches: List.generate(
            5,
            (index) => StatefulShellBranch(
              routes: [
                GoRoute(
                  path: '/tab$index',
                  builder: (context, state) =>
                      Scaffold(body: Text('Route $index')),
                ),
              ],
            ),
          ),
        ),
      ],
    );

    await tester.pumpWidget(MaterialApp.router(routerConfig: router));
    await tester.pumpAndSettle();

    for (final entry in const [
      ('Menu', 1),
      ('Orders', 2),
      ('Cart', 3),
      ('Profile', 4),
      ('Home', 0),
    ]) {
      await tester.tap(find.text(entry.$1));
      await tester.pumpAndSettle();
      expect(find.text('Route ${entry.$2}'), findsOneWidget);
      expect(tester.takeException(), isNull);
    }

    router.dispose();
  });
}
