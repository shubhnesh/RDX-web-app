import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/text_styles.dart';
import '../../../core/utils/responsive.dart';
import '../../../widgets/custom_button.dart';

class CheckoutOrderNotesSheet extends StatefulWidget {
  const CheckoutOrderNotesSheet({
    super.key,
    required this.initialNotes,
  });

  final String initialNotes;

  @override
  State<CheckoutOrderNotesSheet> createState() =>
      _CheckoutOrderNotesSheetState();
}

class _CheckoutOrderNotesSheetState extends State<CheckoutOrderNotesSheet> {
  late final TextEditingController _notesController;

  @override
  void initState() {
    super.initState();
    _notesController = TextEditingController(text: widget.initialNotes);
  }

  @override
  void dispose() {
    _notesController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: EdgeInsets.only(
        bottom: MediaQuery.viewInsetsOf(context).bottom + context.h(8),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            widget.initialNotes.isEmpty
                ? 'Add order instructions'
                : 'Edit order instructions',
            style: AppTextStyles.h3(context),
          ),
          SizedBox(height: context.h(8)),
          Text(
            'Share any customizations or special requests for the restaurant.',
            style: AppTextStyles.body(context),
          ),
          SizedBox(height: context.h(20)),
          TextField(
            controller: _notesController,
            autofocus: true,
            maxLength: 500,
            minLines: 4,
            maxLines: 6,
            textCapitalization: TextCapitalization.sentences,
            decoration: InputDecoration(
              hintText: 'e.g. Less spicy, no onions, or pack sauces separately',
              hintStyle: AppTextStyles.body(context).copyWith(
                color: AppColors.textMuted,
              ),
              filled: true,
              fillColor: AppColors.surfaceLight,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(context.w(12)),
                borderSide: const BorderSide(color: AppColors.border),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(context.w(12)),
                borderSide: const BorderSide(color: AppColors.border),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(context.w(12)),
                borderSide: const BorderSide(color: AppColors.primaryRedDark),
              ),
            ),
          ),
          SizedBox(height: context.h(12)),
          CustomButton(
            label: 'Save instructions',
            onPressed: () =>
                Navigator.of(context).pop(_notesController.text.trim()),
          ),
          if (widget.initialNotes.isNotEmpty) ...[
            SizedBox(height: context.h(8)),
            Center(
              child: TextButton(
                onPressed: () => Navigator.of(context).pop(''),
                child: Text(
                  'Remove instructions',
                  style: AppTextStyles.bodySemi(context).copyWith(
                    color: AppColors.textSecondary,
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
