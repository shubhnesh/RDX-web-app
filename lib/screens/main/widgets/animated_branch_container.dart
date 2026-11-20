import 'package:flutter/material.dart';

/// Direction-aware slide container for [StatefulShellRoute] branches.
///
/// Only the previous and the current branch are visible and animated.
/// Every other branch stays hidden, so jumping Home -> Cart shows just
/// Home and Cart sliding side by side.
class AnimatedBranchContainer extends StatefulWidget {
  const AnimatedBranchContainer({
    super.key,
    required this.currentIndex,
    required this.children,
  });

  final int currentIndex;
  final List<Widget> children;

  @override
  State<AnimatedBranchContainer> createState() =>
      _AnimatedBranchContainerState();
}

class _AnimatedBranchContainerState extends State<AnimatedBranchContainer>
    with SingleTickerProviderStateMixin {
  static const Duration _duration = Duration(milliseconds: 300);
  static const Curve _curve = Curves.easeInOutCubic;

  late final AnimationController _controller;
  late final Animation<double> _animation;

  late int _previousIndex;
  late int _currentIndex;

  /// +1 when moving to a higher index (new screen enters from the right),
  /// -1 when moving to a lower index (new screen enters from the left).
  int _direction = 1;

  @override
  void initState() {
    super.initState();
    _currentIndex = widget.currentIndex;
    _previousIndex = widget.currentIndex;

    _controller = AnimationController(vsync: this, duration: _duration)
      ..value = 1.0;
    _animation = CurvedAnimation(parent: _controller, curve: _curve);
  }

  @override
  void didUpdateWidget(covariant AnimatedBranchContainer oldWidget) {
    super.didUpdateWidget(oldWidget);

    if (widget.currentIndex != _currentIndex) {
      _previousIndex = _currentIndex;
      _currentIndex = widget.currentIndex;
      _direction = _currentIndex > _previousIndex ? 1 : -1;
      _controller.forward(from: 0.0);
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _animation,
      builder: (context, _) {
        final t = _animation.value; // 0 -> 1
        final isAnimating = _controller.isAnimating && t < 1.0;

        return Stack(
          fit: StackFit.expand,
          children: [
            for (int i = 0; i < widget.children.length; i++)
              _buildBranch(i, t, isAnimating),
          ],
        );
      },
    );
  }

  Widget _buildBranch(int index, double t, bool isAnimating) {
    final bool isCurrent = index == _currentIndex;
    final bool isPrevious = isAnimating && index == _previousIndex;

    // Offset in screen widths.
    double dx;
    bool visible;

    if (isCurrent) {
      // Enters: from (+direction) to 0.
      dx = isAnimating ? _direction * (1.0 - t) : 0.0;
      visible = true;
    } else if (isPrevious) {
      // Leaves: from 0 to (-direction).
      dx = -_direction * t;
      visible = true;
    } else {
      dx = 0.0;
      visible = false;
    }

    return Offstage(
      offstage: !visible,
      child: IgnorePointer(
        ignoring: !isCurrent,
        child: TickerMode(
          enabled: visible,
          child: FractionalTranslation(
            translation: Offset(dx, 0),
            child: widget.children[index],
          ),
        ),
      ),
    );
  }
}