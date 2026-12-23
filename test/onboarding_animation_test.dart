import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rdx_app/screens/onboarding/onboarding_screen.dart';
import 'package:rdx_app/widgets/custom_button.dart';

const _firstSlideImage = 'assets/images/onboarding/onboard-1.png';
const _secondSlideImage = 'assets/images/onboarding/onboard-2.png';

double _firstSlideTextOpacity(WidgetTester tester) {
  final title = find.text('Find your next\nRDX favourite');
  final opacity =
      find.ancestor(of: title, matching: find.byType(Opacity)).first;
  return tester.widget<Opacity>(opacity).opacity;
}

double _controlsOpacity(WidgetTester tester, Finder control) {
  final fade =
      find.ancestor(of: control, matching: find.byType(FadeTransition)).first;
  return tester.widget<FadeTransition>(fade).opacity.value;
}

bool _controlsAreIgnoringInput(WidgetTester tester, Finder control) {
  final ignorePointer =
      find.ancestor(of: control, matching: find.byType(IgnorePointer)).first;
  return tester.widget<IgnorePointer>(ignorePointer).ignoring;
}

double _imageOpacity(WidgetTester tester, String asset) {
  final image = find.byWidgetPredicate(
    (widget) =>
        widget is Image &&
        widget.image is AssetImage &&
        (widget.image as AssetImage).assetName == asset,
  );
  final opacity =
      find.ancestor(of: image, matching: find.byType(Opacity)).first;
  return tester.widget<Opacity>(opacity).opacity;
}

void main() {
  testWidgets(
    'delays first-slide text and swipe hint, then reveals them together',
    (tester) async {
      await tester.pumpWidget(
        const MaterialApp(home: OnboardingScreen()),
      );
      await tester.pump();

      final swipeHint = find.text('Swipe →');
      expect(_firstSlideTextOpacity(tester), 0);
      expect(_controlsOpacity(tester, swipeHint), 0);
      expect(_imageOpacity(tester, _firstSlideImage), 0);

      await tester.pump(const Duration(milliseconds: 1700));
      expect(_firstSlideTextOpacity(tester), 0);
      expect(_controlsOpacity(tester, swipeHint), 0);
      expect(_imageOpacity(tester, _firstSlideImage), greaterThan(0));

      await tester.pump(const Duration(milliseconds: 100));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 1200));
      expect(
        _firstSlideTextOpacity(tester),
        closeTo(_controlsOpacity(tester, swipeHint), 0.01),
      );
      expect(
        _controlsOpacity(tester, swipeHint),
        allOf(greaterThan(0.0), lessThan(1.0)),
      );

      await tester.pumpAndSettle();
      expect(_firstSlideTextOpacity(tester), 1);
      expect(_controlsOpacity(tester, swipeHint), 1);
      expect(_controlsAreIgnoringInput(tester, swipeHint), isFalse);
      expect(find.text('Continue'), findsNothing);
      expect(find.byType(CustomButton), findsNothing);
    },
  );

  testWidgets('fades slide images out and in during page transitions',
      (tester) async {
    await tester.pumpWidget(
      const MaterialApp(home: OnboardingScreen()),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 1800));
    await tester.pumpAndSettle();

    final firstSwipeHint = find.text('Swipe →');
    expect(_controlsOpacity(tester, firstSwipeHint), 1);
    expect(_controlsAreIgnoringInput(tester, firstSwipeHint), isFalse);
    final gesture = await tester.startGesture(
      tester.getCenter(find.byType(PageView)),
    );
    await gesture.moveBy(const Offset(-300, 0));
    await tester.pump();

    expect(
      _imageOpacity(tester, _firstSlideImage),
      allOf(greaterThan(0.0), lessThan(1.0)),
    );
    expect(
      _imageOpacity(tester, _secondSlideImage),
      allOf(greaterThan(0.0), lessThan(1.0)),
    );

    await gesture.moveBy(const Offset(-250, 0));
    await tester.pump();
    await gesture.up();
    await tester.pumpAndSettle();
    expect(find.text('← Swipe →'), findsOneWidget);
  });

  testWidgets('keeps the third page Get Started button unchanged',
      (tester) async {
    await tester.pumpWidget(
      const MaterialApp(home: OnboardingScreen()),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 1800));
    await tester.pumpAndSettle();

    await tester.drag(find.byType(PageView), const Offset(-500, 0));
    await tester.pumpAndSettle();
    expect(find.text('← Swipe →'), findsOneWidget);

    await tester.drag(find.byType(PageView), const Offset(-500, 0));
    await tester.pumpAndSettle();
    expect(find.text('Get Started'), findsOneWidget);
    expect(find.byType(CustomButton), findsOneWidget);
  });
}
