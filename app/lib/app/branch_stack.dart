import 'package:material_ui/material_ui.dart';

import '../core/widgets/motion.dart';

/// Shows one of the main screens at a time and eases between them: the screen
/// leaving fades out while the one arriving fades in and lifts into place.
///
/// Every screen opened so far stays in the tree, so its scroll position and
/// typed text survive a switch. Screens not yet opened arrive as empty boxes.
class BranchStack extends StatefulWidget {
  const BranchStack({
    super.key,
    required this.currentIndex,
    required this.children,
  });

  final int currentIndex;
  final List<Widget> children;

  @override
  State<BranchStack> createState() => _BranchStackState();
}

class _BranchStackState extends State<BranchStack>
    with SingleTickerProviderStateMixin {
  late final AnimationController controller = AnimationController(
    vsync: this,
    duration: motionMedium,
    value: 1,
  );
  late final Animation<double> curved = CurvedAnimation(
    parent: controller,
    curve: motionCurve,
  );

  /// The screen on its way out, while the animation runs.
  int? leaving;

  @override
  void didUpdateWidget(BranchStack old) {
    super.didUpdateWidget(old);
    if (old.currentIndex == widget.currentIndex) return;
    if (reducedMotion(context)) {
      leaving = null;
      controller.value = 1;
      return;
    }
    leaving = old.currentIndex;
    controller.forward(from: 0).whenComplete(() {
      if (mounted) setState(() => leaving = null);
    });
  }

  @override
  void dispose() {
    controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Stack(
    fit: StackFit.expand,
    children: [
      for (var i = 0; i < widget.children.length; i++)
        _Layer(
          // Keep each screen's own place in the tree as the others come and go.
          key: ValueKey(i),
          animation: curved,
          role: i == widget.currentIndex
              ? _Role.arriving
              : i == leaving
              ? _Role.leaving
              : _Role.hidden,
          child: widget.children[i],
        ),
    ],
  );
}

enum _Role { arriving, leaving, hidden }

class _Layer extends StatelessWidget {
  const _Layer({
    super.key,
    required this.animation,
    required this.role,
    required this.child,
  });

  final Animation<double> animation;
  final _Role role;
  final Widget child;

  @override
  Widget build(BuildContext context) => Offstage(
    offstage: role == _Role.hidden,
    // A screen that is not showing does not run its animations.
    child: TickerMode(
      enabled: role != _Role.hidden,
      child: IgnorePointer(
        ignoring: role != _Role.arriving,
        child: ExcludeSemantics(
          excluding: role != _Role.arriving,
          child: AnimatedBuilder(
            animation: animation,
            child: child,
            builder: (context, child) {
              final t = animation.value;
              // Same widgets in every role, so a screen's state is never lost.
              return Opacity(
                opacity: role == _Role.leaving ? 1 - t : t.clamp(0, 1),
                child: Transform.translate(
                  offset: Offset(0, role == _Role.arriving ? (1 - t) * 12 : 0),
                  child: child,
                ),
              );
            },
          ),
        ),
      ),
    ),
  );
}
