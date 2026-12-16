import 'package:flutter/material.dart';

import '../core/theme/app_colors.dart';
import '../core/theme/text_styles.dart';
import '../core/utils/responsive.dart';

class RdxSearchBar extends StatefulWidget {
  const RdxSearchBar({
    super.key,
    required this.onChanged,
    this.controller,
    this.hintText = 'Search your meal ...',
    this.onSubmitted,
    this.onSearch,
    this.onClear,
    this.showClearButton = false,
    this.isSearchActive = false,
  });

  final ValueChanged<String> onChanged;
  final TextEditingController? controller;
  final String hintText;
  final ValueChanged<String>? onSubmitted;
  final VoidCallback? onSearch;
  final VoidCallback? onClear;
  final bool showClearButton;
  final bool isSearchActive;

  @override
  State<RdxSearchBar> createState() => _RdxSearchBarState();
}

class _RdxSearchBarState extends State<RdxSearchBar>
    with WidgetsBindingObserver {
  final FocusNode _focusNode = FocusNode();
  bool _wasKeyboardVisible = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _focusNode.dispose();
    super.dispose();
  }

  @override
  void didChangeMetrics() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;

      final isKeyboardVisible = View.of(context).viewInsets.bottom > 0;
      if (_wasKeyboardVisible && !isKeyboardVisible && _focusNode.hasFocus) {
        _focusNode.unfocus();
      }
      _wasKeyboardVisible = isKeyboardVisible;
    });
  }

  @override
  Widget build(BuildContext context) {
    final hasSearchText = widget.isSearchActive ||
        (widget.controller?.text.trim().isNotEmpty ?? false);
    final searchIconColor =
        hasSearchText ? AppColors.primaryRedDark : AppColors.textPrimary;

    return Container(
      height: context.h(48),
      padding: EdgeInsets.symmetric(horizontal: context.w(16)),
      decoration: BoxDecoration(
        color: AppColors.surfaceLight,
        borderRadius: BorderRadius.circular(context.w(24)),
        border: Border.all(color: AppColors.border),
      ),
      child: Row(
        children: [
          SizedBox(width: context.w(8)),
          Expanded(
            child: TextField(
              controller: widget.controller,
              focusNode: _focusNode,
              onChanged: widget.onChanged,
              onSubmitted: widget.onSubmitted,
              textCapitalization: TextCapitalization.sentences,
              textInputAction:
                  widget.onSubmitted == null ? null : TextInputAction.done,
              style: AppTextStyles.bodyLarge(context),
              decoration: InputDecoration(
                border: InputBorder.none,
                isCollapsed: true,
                hintText: widget.hintText,
                hintStyle: AppTextStyles.bodyLarge(context)
                    .copyWith(color: AppColors.textMuted),
              ),
            ),
          ),
          if (widget.showClearButton && hasSearchText) ...[
            SizedBox(width: context.w(8)),
            IconButton(
              onPressed: () {
                widget.controller?.clear();
                widget.onChanged('');
                widget.onClear?.call();
              },
              tooltip: 'Clear search',
              visualDensity: VisualDensity.compact,
              constraints:
                  BoxConstraints.tightFor(width: context.w(36), height: 36),
              padding: EdgeInsets.zero,
              icon: Icon(
                Icons.close_rounded,
                color: AppColors.textMuted,
                size: context.w(26),
              ),
            ),
          ],
          SizedBox(
            width: context.w(
              widget.showClearButton && hasSearchText ? 0 : 8,
            ),
          ),
          if (widget.onSearch == null)
            Icon(
              Icons.search,
              color: searchIconColor,
              size: 30,
            )
          else
            IconButton(
              onPressed: widget.onSearch,
              tooltip: 'Search',
              visualDensity: VisualDensity.compact,
              constraints:
                  BoxConstraints.tightFor(width: context.w(36), height: 36),
              padding: EdgeInsets.zero,
              icon: Icon(
                Icons.search,
                color: searchIconColor,
                size: context.w(34),
              ),
            ),
        ],
      ),
    );
  }
}
