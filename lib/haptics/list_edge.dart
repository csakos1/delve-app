import 'package:flutter/widgets.dart';

import 'haptics.dart';

/// H1a: a fling that reaches the end of a list ends with a knock as strong
/// as the fling was fast – `edge(v)`, 0.2 + 0.6 · min(1, v / 3000 dp/s)
/// (round 16). Once per fling; a drag pulled past the end (no velocity: the
/// stretch, a pull to refresh) says nothing. Vertical lists only.
///
/// One listener above the router (`app.dart`) hears every list of the app.
class ListEdgeHaptics extends StatefulWidget {
  const ListEdgeHaptics({super.key, required this.child});

  final Widget child;

  /// The fling's speed (dp/s) that knocks at full strength.
  static const double fullSpeed = 3000;

  /// Slower than this, the list just stops there.
  static const double minSpeed = 50;

  /// The strength of the knock for a fling at [velocity] (dp/s).
  static double strengthFor(double velocity) =>
      (velocity.abs() / fullSpeed).clamp(0.0, 1.0);

  @override
  State<ListEdgeHaptics> createState() => _ListEdgeHapticsState();
}

class _ListEdgeHapticsState extends State<ListEdgeHaptics> {
  /// The current fling has knocked already.
  bool _knocked = false;

  bool _onScroll(ScrollNotification n) {
    if (n.metrics.axis != Axis.vertical) return false;
    if (n is ScrollStartNotification) {
      _knocked = false;
    } else if (n is OverscrollNotification &&
        !_knocked &&
        n.dragDetails == null &&
        n.velocity.abs() >= ListEdgeHaptics.minSpeed) {
      _knocked = true;
      context.haptic(
        HapticRecipe.edge,
        strength: ListEdgeHaptics.strengthFor(n.velocity),
      );
    }
    return false;
  }

  @override
  Widget build(BuildContext context) =>
      NotificationListener<ScrollNotification>(
        onNotification: _onScroll,
        child: widget.child,
      );
}
