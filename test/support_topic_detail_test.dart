import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rdx_app/screens/support/support_topic_detail_screen.dart';

void main() {
  testWidgets('support topic detail shows topic-specific guidance', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: SupportTopicDetailScreen(topicId: 'orders'),
      ),
    );

    expect(find.text('Orders'), findsWidgets);
    expect(find.text('Place an order'), findsOneWidget);
    expect(find.text('Understand order status'), findsOneWidget);
    expect(find.text('Track and review'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('Change an address'),
      500,
    );
    expect(find.text('Change an address'), findsOneWidget);
  });

  testWidgets('support topic detail handles every quick topic', (
    WidgetTester tester,
  ) async {
    for (final topic in const [
      ('payments', 'Payments'),
      ('rewards', 'Rewards'),
      ('cancellations', 'Cancellations'),
    ]) {
      await tester.pumpWidget(
        MaterialApp(
          home: SupportTopicDetailScreen(topicId: topic.$1),
        ),
      );
      expect(find.text(topic.$2), findsWidgets);
    }
  });
}
