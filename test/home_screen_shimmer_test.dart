import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rdx_app/core/utils/responsive.dart';
import 'package:rdx_app/widgets/screen_loading_shimmers.dart';
import 'package:rdx_app/widgets/shimmer_skeleton.dart';

void main() {
  testWidgets('home shimmer starts with a full-width video-sized placeholder',
      (tester) async {
    await tester.pumpWidget(
      const MaterialApp(home: HomeScreenShimmer()),
    );

    final context = tester.element(find.byType(HomeScreenShimmer));
    final shimmerList = tester.widget<ListView>(find.byType(ListView));
    final placeholders =
        tester.widgetList<ShimmerBox>(find.byType(ShimmerBox)).toList();
    final videoPlaceholder = find.byType(ShimmerBox).first;

    expect(placeholders.first.height, context.h(320));
    expect(shimmerList.physics, isA<NeverScrollableScrollPhysics>());
    expect(tester.getSize(videoPlaceholder).width,
        MediaQuery.sizeOf(context).width);
    expect(
      placeholders.where((placeholder) => placeholder.height == context.h(112)),
      hasLength(8),
    );
  });

  testWidgets('quick picks shimmer provides seven compact tab placeholders',
      (tester) async {
    await tester.pumpWidget(
      const MaterialApp(home: QuickPicksLoadingShimmer()),
    );

    final context = tester.element(find.byType(QuickPicksLoadingShimmer));
    expect(
      find.descendant(
        of: find.byType(QuickPicksLoadingShimmer),
        matching: find.byType(ShimmerBox),
      ),
      findsNWidgets(14),
    );
    final tabPlaceholders = tester.widgetList<SizedBox>(
      find.descendant(
        of: find.byType(QuickPicksLoadingShimmer),
        matching: find.byType(SizedBox),
      ),
    );
    expect(
      tabPlaceholders.where((tab) => tab.height == context.h(34)),
      hasLength(7),
    );
  });
}
