import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rdx_app/models/cart_offer_progress.dart';
import 'package:rdx_app/models/offer_model.dart';
import 'package:rdx_app/screens/cart/widgets/cart_offer_progress_banner.dart';

void main() {
  testWidgets('compact cart offer matches cart height and shows offer details',
      (tester) async {
    const screenSize = Size(400, 800);
    final offer = OfferModel(
      id: 'offer-1',
      title: 'Flat ₹150 OFF',
      discountType: DiscountType.flat,
      discountValue: 150,
      minOrderValue: 500,
      startDate: DateTime(2026, 1, 1),
      endDate: DateTime(2027, 1, 1),
    );

    await tester.pumpWidget(
      MediaQuery(
        data: const MediaQueryData(size: screenSize),
        child: MaterialApp(
          home: Scaffold(
            body: SizedBox(
              width: 360,
              child: CartOfferProgressBanner(
                offer: offer,
                eligibleSubtotal: 378,
                isCompact: true,
              ),
            ),
          ),
        ),
      ),
    );

    expect(
      tester
          .getSize(
            find.descendant(
              of: find.byType(CartOfferProgressBanner),
              matching: find.byType(Material),
            ),
          )
          .height,
      closeTo(screenSize.height * 48 / 900, 0.1),
    );
    expect(find.text('Unlock ₹150 OFF'), findsOneWidget);
    expect(find.text('Add ₹122 more to unlock'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('shows earned savings when the cart reaches the offer minimum',
      (tester) async {
    final offer = OfferModel(
      id: 'offer-2',
      title: 'Flat ₹75 OFF',
      discountType: DiscountType.flat,
      discountValue: 75,
      minOrderValue: 200,
      startDate: DateTime(2026, 1, 1),
      endDate: DateTime(2027, 1, 1),
    );

    await tester.pumpWidget(
      MediaQuery(
        data: const MediaQueryData(size: Size(400, 800)),
        child: MaterialApp(
          home: Scaffold(
            body: CartOfferProgressBanner(
              offer: offer,
              eligibleSubtotal: 200,
              isCompact: true,
            ),
          ),
        ),
      ),
    );

    expect(find.text('You have unlocked ₹75 off'), findsOneWidget);
    expect(find.text('Your offer is ready to use'), findsOneWidget);
    expect(find.byIcon(Icons.check_rounded), findsOneWidget);
    expect(find.byIcon(Icons.percent_rounded), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('unlocked expanded offer displays a white check mark',
      (tester) async {
    final offer = OfferModel(
      id: 'offer-expanded',
      title: 'Flat ₹75 OFF',
      discountType: DiscountType.flat,
      discountValue: 75,
      minOrderValue: 200,
      startDate: DateTime(2026, 1, 1),
      endDate: DateTime(2027, 1, 1),
    );

    await tester.pumpWidget(
      MediaQuery(
        data: const MediaQueryData(size: Size(400, 800)),
        child: MaterialApp(
          home: Scaffold(
            body: CartOfferProgressBanner(
              offer: offer,
              eligibleSubtotal: 200,
              isExpanded: true,
            ),
          ),
        ),
      ),
    );

    final check = tester.widget<Icon>(find.byIcon(Icons.check_rounded));
    expect(check.color, Colors.white);
    expect(find.byIcon(Icons.percent_rounded), findsNothing);
    final unlockedHeading = tester.widget<Text>(
      find.text('You have unlocked ₹75 off'),
    );
    expect(unlockedHeading.style?.color, const Color(0xFF16834A));
    final circle = tester.widget<Container>(
      find.byWidgetPredicate(
        (widget) =>
            widget is Container &&
            widget.decoration is BoxDecoration &&
            (widget.decoration! as BoxDecoration).shape == BoxShape.circle,
      ),
    );
    expect(
        (circle.decoration! as BoxDecoration).color, const Color(0xFF16834A));
    final progress = tester.widget<LinearProgressIndicator>(
      find.byType(LinearProgressIndicator),
    );
    expect(
      (progress.valueColor as AlwaysStoppedAnimation<Color>).value,
      const Color(0xFF16834A),
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('unlocked cart offer is non-interactive and hides its arrow',
      (tester) async {
    var tapped = false;
    final offer = OfferModel(
      id: 'offer-3',
      title: 'Flat ₹75 OFF',
      discountType: DiscountType.flat,
      discountValue: 75,
      minOrderValue: 200,
      startDate: DateTime(2026, 1, 1),
      endDate: DateTime(2027, 1, 1),
    );

    await tester.pumpWidget(
      MediaQuery(
        data: const MediaQueryData(size: Size(400, 800)),
        child: MaterialApp(
          home: Scaffold(
            body: CartOfferProgressBanner(
              offer: offer,
              eligibleSubtotal: 200,
              isCompact: true,
              disableTapWhenUnlocked: true,
              onTap: () => tapped = true,
            ),
          ),
        ),
      ),
    );

    final arrow = tester.widget<Icon>(
      find.byIcon(Icons.expand_more_rounded),
    );
    expect(arrow.color, Colors.transparent);

    await tester.tap(find.byType(CartOfferProgressBanner));
    expect(tapped, isFalse);
    expect(tester.takeException(), isNull);
  });

  testWidgets('server progress uses a gray fill and blue locked border',
      (tester) async {
    const progress = CartOfferProgress(
      isUnlocked: false,
      heading: 'Unlock 10% OFF',
      subtitle: 'Add ₹50 to unlock 10% OFF',
      progress: 0.5,
    );

    await tester.pumpWidget(
      const MediaQuery(
        data: MediaQueryData(size: Size(400, 800)),
        child: MaterialApp(
          home: Scaffold(
            body: CartOfferProgressBanner(
              serverProgress: progress,
              isCompact: true,
            ),
          ),
        ),
      ),
    );

    final ink = tester.widget<Ink>(
      find.descendant(
        of: find.byType(CartOfferProgressBanner),
        matching: find.byType(Ink),
      ),
    );
    final decoration = ink.decoration! as BoxDecoration;
    final border = decoration.border! as Border;
    expect(decoration.color, const Color(0xFF579DFF));
    expect(border.top.color, const Color(0xFF579DFF));
    expect(find.text('Unlock 10% OFF'), findsOneWidget);
    expect(find.text('Add ₹50 to unlock 10% OFF'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('server progress uses green border and supplied unlocked copy',
      (tester) async {
    const progress = CartOfferProgress(
      isUnlocked: true,
      heading: 'You have unlocked ₹75 off',
      subtitle: 'Add ₹25 to unlock ₹100 OFF',
      progress: 1,
    );

    await tester.pumpWidget(
      const MediaQuery(
        data: MediaQueryData(size: Size(400, 800)),
        child: MaterialApp(
          home: Scaffold(
            body: CartOfferProgressBanner(
              serverProgress: progress,
              isCompact: true,
            ),
          ),
        ),
      ),
    );

    final ink = tester.widget<Ink>(
      find.descendant(
        of: find.byType(CartOfferProgressBanner),
        matching: find.byType(Ink),
      ),
    );
    final decoration = ink.decoration! as BoxDecoration;
    final border = decoration.border! as Border;
    expect(decoration.color, const Color(0xFF3FA879));
    expect(border.top.color, const Color(0xFF3FA879));
    expect(find.text('You have unlocked ₹75 off'), findsOneWidget);
    expect(find.text('Add ₹25 to unlock ₹100 OFF'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('server progress says offer is ready when no offers remain',
      (tester) async {
    const progress = CartOfferProgress(
      isUnlocked: true,
      heading: 'You have unlocked ₹75 off',
      subtitle: 'Your offer is ready to use',
      progress: 1,
    );

    await tester.pumpWidget(
      const MediaQuery(
        data: MediaQueryData(size: Size(400, 800)),
        child: MaterialApp(
          home: Scaffold(
            body: CartOfferProgressBanner(
              serverProgress: progress,
              isCompact: true,
            ),
          ),
        ),
      ),
    );

    expect(find.text('Your offer is ready to use'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
