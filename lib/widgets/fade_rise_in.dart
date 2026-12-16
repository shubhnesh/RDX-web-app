import 'dart:async';

import 'package:flutter/material.dart';

class FadeRiseIn extends StatefulWidget {
  const FadeRiseIn({
    super.key,
    required this.child,
    this.delay = Duration.zero,
    this.duration = const Duration(milliseconds: 420),
    this.verticalOffset = 0.04,
  });

  final Widget child;
  final Duration delay;
  final Duration duration;
  final double verticalOffset;

  @override
  State<FadeRiseIn> createState() => _FadeRiseInState();
}

class _FadeRiseInState extends State<FadeRiseIn>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final CurvedAnimation _entry;
  Timer? _delayTimer;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: widget.duration,
    );
    _entry = CurvedAnimation(
      parent: _controller,
      curve: Curves.easeOutCubic,
    );

    if (widget.delay == Duration.zero) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _controller.forward();
      });
    } else {
      _delayTimer = Timer(widget.delay, () {
        if (mounted) _controller.forward();
      });
    }
  }

  @override
  void dispose() {
    _delayTimer?.cancel();
    _entry.dispose();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return FadeTransition(
      opacity: _entry,
      child: SlideTransition(
        position: Tween<Offset>(
          begin: Offset(0, widget.verticalOffset),
          end: Offset.zero,
        ).animate(_entry),
        child: widget.child,
      ),
    );
  }
}

Widget fadeRiseTransitionBuilder(
  Widget child,
  Animation<double> animation,
) {
  final curved = animation.drive(
    CurveTween(curve: Curves.easeOutCubic),
  );
  return FadeTransition(
    opacity: curved,
    child: SlideTransition(
      position: Tween<Offset>(
        begin: const Offset(0, 0.04),
        end: Offset.zero,
      ).animate(curved),
      child: child,
    ),
  );
}

class FadeRiseSwitcher extends StatelessWidget {
  const FadeRiseSwitcher({
    super.key,
    required this.child,
    this.duration = const Duration(milliseconds: 520),
  });

  final Widget child;
  final Duration duration;

  @override
  Widget build(BuildContext context) {
    return AnimatedSwitcher(
      duration: duration,
      reverseDuration: duration,
      transitionBuilder: fadeRiseTransitionBuilder,
      child: child,
    );
  }
}
