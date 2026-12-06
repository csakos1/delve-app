import 'package:flutter/gestures.dart';
import 'package:flutter/physics.dart';
import 'package:flutter/widgets.dart';

import '../../theme/delve_motion.dart';

/// The press of a card or a tile (H1b, round 16 Part 1, S2): pressed it
/// gives to 0.96 on the snappy spring, let go it comes back on the bouncy
/// one and overshoots a touch. Touch it and scroll instead: it lets go as
/// soon as the finger has moved a slop. No haptic – the squish is enough.
/// With reduced motion it does not move.
class Pressable extends StatefulWidget {
  const Pressable({super.key, required this.child, this.enabled = true});

  final Widget child;
  final bool enabled;

  /// How far a press gives.
  static const double pressed = 0.96;

  @override
  State<Pressable> createState() => _PressableState();
}

class _PressableState extends State<Pressable>
    with SingleTickerProviderStateMixin {
  // made in initState: a lazy one would be made (a ticker!) in dispose
  late final AnimationController _scale;
  int? _pointer;
  Offset _down = Offset.zero;

  @override
  void initState() {
    super.initState();
    _scale = AnimationController.unbounded(vsync: this, value: 1);
  }

  @override
  void dispose() {
    _scale.dispose();
    super.dispose();
  }

  void _to(double target, SpringDescription spring) => _scale.animateWith(
    SpringSimulation(spring, _scale.value, target, _scale.velocity),
  );

  void _press(PointerDownEvent e) {
    if (!widget.enabled ||
        _pointer != null ||
        MediaQuery.disableAnimationsOf(context)) {
      return;
    }
    _pointer = e.pointer;
    _down = e.position;
    _to(Pressable.pressed, DelveMotion.snappy);
  }

  void _move(PointerMoveEvent e) {
    if (e.pointer != _pointer) return;
    // a scroll or a drag, not a press
    if ((e.position - _down).distance > kTouchSlop) _release(e.pointer);
  }

  void _release(int pointer) {
    if (pointer != _pointer) return;
    _pointer = null;
    _to(1, DelveMotion.bouncy);
  }

  @override
  Widget build(BuildContext context) => Listener(
    onPointerDown: _press,
    onPointerMove: _move,
    onPointerUp: (e) => _release(e.pointer),
    onPointerCancel: (e) => _release(e.pointer),
    child: AnimatedBuilder(
      animation: _scale,
      builder: (context, child) =>
          Transform.scale(scale: _scale.value, child: child),
      child: widget.child,
    ),
  );
}
