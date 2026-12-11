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

double _buttonOpacity(WidgetTester tester) {
  final button = find.byType(CustomButton);
  final fade =
      find.ancestor(of: button, matching: find.byType(FadeTransition)).first;
  return tester.widget<FadeTransition>(fade).opacity.value;
}

bool _buttonIsIgnoringInput(WidgetTester tester) {
  final button = find.byType(CustomButton);
  final ignorePointer =
      find.ancestor(of: button, matching: find.byType(IgnorePointer)).first;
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
    'delays first-slide text and button, then reveals them together slowly',
    (tester) async {
      await tester.pumpWidget(
        const MaterialApp(home: OnboardingScreen()),
      );
      await tester.pump();

      expect(_firstSlideTextOpacity(tester), 0);
      expect(_buttonOpacity(tester), 0);
      expect(_imageOpacity(tester, _firstSlideImage), 0);

      await tester.pump(const Duration(milliseconds: 1700));
      expect(_firstSlideTextOpacity(tester), 0);
      expect(_buttonOpacity(tester), 0);
      expect(_imageOpacity(tester, _firstSlideImage), greaterThan(0));

      await tester.pump(const Duration(milliseconds: 100));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 1200));
      expect(
        _firstSlideTextOpacity(tester),
        closeTo(_buttonOpacity(tester), 0.01),
      );
      expect(
        _buttonOpacity(tester),
        allOf(greaterThan(0.0), lessThan(1.0)),
      );

      await tester.pumpAndSettle();
      expect(_firstSlideTextOpacity(tester), 1);
      expect(_buttonOpacity(tester), 1);
      expect(_buttonIsIgnoringInput(tester), isFalse);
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

    expect(_buttonOpacity(tester), 1);
    expect(_buttonIsIgnoringInput(tester), isFalse);
    await tester.tap(find.byType(CustomButton));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 1200));

    expect(
      _imageOpacity(tester, _firstSlideImage),
      allOf(greaterThan(0.0), lessThan(1.0)),
    );
    expect(
      _imageOpacity(tester, _secondSlideImage),
      allOf(greaterThan(0.0), lessThan(1.0)),
    );
  });

  testWidgets('fades controls out early and back in before the slide settles',
      (tester) async {
    await tester.pumpWidget(
      const MaterialApp(home: OnboardingScreen()),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 1800));
    await tester.pumpAndSettle();

    expect(_buttonIsIgnoringInput(tester), isFalse);
    await tester.tap(find.byType(CustomButton));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 600));
    expect(_buttonOpacity(tester), lessThan(1));

    await tester.pump(const Duration(milliseconds: 800));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(_buttonOpacity(tester), greaterThan(0));
    expect(_buttonOpacity(tester), lessThan(1));

    await tester.pumpAndSettle();
    expect(_buttonOpacity(tester), 1);
    expect(_buttonIsIgnoringInput(tester), isFalse);
  });
}
