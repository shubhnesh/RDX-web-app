import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/utils/responsive.dart';
import '../providers/bottom_sheet_provider.dart';

/// Shows a modal bottom sheet on the root navigator and keeps
/// [activeBottomSheetCountProvider] in sync while it is open.
Future<T?> showPriorityBottomSheet<T>({
  required BuildContext context,
  required WidgetRef ref,
  required WidgetBuilder builder,
  bool isScrollControlled = false,
  bool useSafeArea = false,
  bool isDismissible = true,
  bool enableDrag = true,
  Color? backgroundColor,
  Color? barrierColor,
  ShapeBorder? shape,
}) async {
  final activeSheets = ref.read(activeBottomSheetCountProvider.notifier);
  activeSheets.state++;
  try {
    return await showModalBottomSheet<T>(
      context: context,
      useRootNavigator: true,
      isScrollControlled: isScrollControlled,
      useSafeArea: useSafeArea,
      isDismissible: isDismissible,
      enableDrag: enableDrag,
      backgroundColor: backgroundColor,
      barrierColor: barrierColor,
      shape: shape,
      sheetAnimationStyle: const AnimationStyle(
        duration: Duration(milliseconds: 200),
        reverseDuration: Duration(milliseconds: 150),
      ),
      builder: builder,
    );
  } finally {
    if (activeSheets.state > 0) activeSheets.state--;
  }
}

/// Standard gap between a bottom sheet heading and its content.
class BottomSheetHeadingSpacing extends StatelessWidget {
  const BottomSheetHeadingSpacing({super.key});

  @override
  Widget build(BuildContext context) {
    return SizedBox(height: context.h(16));
  }
}