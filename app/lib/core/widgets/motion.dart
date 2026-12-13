import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// How long the app's small transitions take. They are short, because motion
/// should explain a change and never make anyone wait.
const motionFast = Duration(milliseconds: 180);
const motionMedium = Duration(milliseconds: 280);
const motionCurve = Curves.easeOutCubic;

/// Whether the person asked the system to cut back on animation.
bool reducedMotion(BuildContext context) =>
    MediaQuery.disableAnimationsOf(context);

/// Fades and lifts [child] into place when it first appears. Items in a list
/// pass their [index], so they arrive one after another instead of all at once.
class FadeSlideIn extends StatefulWidget {
  const FadeSlideIn({
    super.key,
    required this.child,
    this.index = 0,
    this.offset = 14,
  });

  final Widget child;

  /// Position in a list, which sets the delay. Only the first few are delayed.
  final int index;

  /// How far, in logical pixels, the child starts below its final place.
  final double offset;

  @override
  State<FadeSlideIn> createState() => _FadeSlideInState();
}

class _FadeSlideInState extends State<FadeSlideIn>
    with SingleTickerProviderStateMixin {
  late final AnimationController controller = AnimationController(
    vsync: this,
    duration: motionMedium,
  );
  late final Animation<double> curved = CurvedAnimation(
    parent: controller,
    curve: motionCurve,
  );
  Timer? delay;
  bool started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (started) return;
    started = true;
    if (reducedMotion(context)) {
      controller.value = 1;
      return;
    }
    final wait = Duration(milliseconds: 45 * widget.index.clamp(0, 6));
    if (wait == Duration.zero) {
      controller.forward();
    } else {
      delay = Timer(wait, () {
        if (mounted) controller.forward();
      });
    }
  }

  @override
  void dispose() {
    delay?.cancel();
    controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => FadeTransition(
    opacity: curved,
    child: AnimatedBuilder(
      animation: curved,
      child: widget.child,
      builder: (context, child) => Transform.translate(
        offset: Offset(0, (1 - curved.value) * widget.offset),
        child: child,
      ),
    ),
  );
}

/// Cross-fades between the states of a screen, such as loading, an error and
/// the content. Give each state its own [stateKey].
class StateSwitcher extends StatelessWidget {
  const StateSwitcher({super.key, required this.stateKey, required this.child});

  final Object stateKey;
  final Widget child;

  @override
  Widget build(BuildContext context) => AnimatedSwitcher(
    duration: reducedMotion(context) ? Duration.zero : motionMedium,
    switchInCurve: motionCurve,
    switchOutCurve: Curves.easeIn,
    layoutBuilder: (current, previous) => Stack(
      alignment: Alignment.topCenter,
      children: [...previous, ?current],
    ),
    child: KeyedSubtree(key: ValueKey(stateKey), child: child),
  );
}

/// Lets a part of the page grow and shrink smoothly as its content changes.
class SmoothSize extends StatelessWidget {
  const SmoothSize({super.key, required this.child, this.alignment});

  final Widget child;
  final AlignmentGeometry? alignment;

  @override
  Widget build(BuildContext context) => AnimatedSize(
    duration: reducedMotion(context) ? Duration.zero : motionMedium,
    curve: motionCurve,
    alignment: alignment ?? Alignment.topCenter,
    child: child,
  );
}

/// A whole number that counts up or down to its new value. On first showing it
/// simply appears, and later changes animate from the old number.
class AnimatedCount extends StatefulWidget {
  const AnimatedCount({super.key, required this.value, required this.builder});

  final int value;

  /// Turns the number shown on this frame into text.
  final Widget Function(BuildContext context, int shown) builder;

  @override
  State<AnimatedCount> createState() => _AnimatedCountState();
}

class _AnimatedCountState extends State<AnimatedCount> {
  late int from = widget.value;

  @override
  void didUpdateWidget(AnimatedCount old) {
    super.didUpdateWidget(old);
    if (old.value != widget.value) from = old.value;
  }

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<int>(
    key: ValueKey(widget.value),
    tween: IntTween(begin: from, end: widget.value),
    duration: reducedMotion(context)
        ? Duration.zero
        : const Duration(milliseconds: 600),
    curve: motionCurve,
    builder: (context, shown, _) => widget.builder(context, shown),
  );
}

/// `when`, with a cross-fade between loading, error and data, so a screen does
/// not jump when its content arrives. While a screen refreshes it keeps showing
/// what it has, so a refresh never flashes a spinner over content.
extension AnimatedAsync<T> on AsyncValue<T> {
  Widget whenAnimated({
    required Widget Function(T data) data,
    required Widget Function(Object error, StackTrace stack) error,
    required Widget Function() loading,
  }) {
    // Ask `when` which branch it will use, so the key always matches it.
    final kind = when(
      skipLoadingOnReload: true,
      data: (_) => 'data',
      error: (_, _) => 'error',
      loading: () => 'loading',
    );
    return StateSwitcher(
      stateKey: kind,
      child: when(
        skipLoadingOnReload: true,
        data: data,
        error: error,
        loading: loading,
      ),
    );
  }
}
