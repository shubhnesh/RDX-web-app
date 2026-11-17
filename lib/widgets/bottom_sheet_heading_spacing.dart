import 'package:flutter/widgets.dart';

import '../core/utils/responsive.dart';

class BottomSheetHeadingSpacing extends StatelessWidget {
  const BottomSheetHeadingSpacing({super.key});

  @override
  Widget build(BuildContext context) {
    return SizedBox(height: context.h(16));
  }
}
