import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:flutter/physics.dart';
import 'package:flutter/widgets.dart';

import '../../app/layout.dart';
import '../../haptics/haptics.dart';
import '../../theme/delve_motion.dart';
import '../links.dart';

/// H3 (round 16, M2's hold, “450 ms everywhere”): a long press that charges
/// and fires. 100 ms in, `charge` starts and the child gives, easing out,
/// toward 1 − [give] (at most [maxGive] dp on its longer side); at 450 ms it
/// fires: `fire`, [onFire], and the child springs back on the bouncy
/// spring. Let go, or moved 10 dp, before it fires: the charge stops
/// (`hapticCancel`) and it comes back on the snappy spring, nothing fires.
///
/// Its own 450 ms recogniser wins the long press over an [InkWell]'s (500)
/// and, once it fires, over the list's drag. A tap goes through untouched.
/// Reduced motion: no give; the haptics stay. Null [onFire]: just the child.
class HoldPress extends StatefulWidget {
  const HoldPress({
    super.key,
    required this.onFire,
    required this.child,
    this.give = 0.045,
    this.maxGive = 12,
    this.fire = HapticRecipe.fire,
  });

  final VoidCallback? onFire;
  final Widget child;

  /// What plays as it fires; null: [onFire] plays its own (H4: a link's
  /// `copy` – two at once, the 35 ms gap would drop the second).
  final HapticRecipe? fire;

  /// How far it gives by [fireAt] (a share of its size), and at most in dp.
  final double give;
  final double maxGive;

  /// The charge starts this long after touch-down (a tap never gives).
  static const Duration chargeAt = Duration(milliseconds: 100);

  /// It fires (the platform's long press is 500).
  static const Duration fireAt = Duration(milliseconds: 450);

  /// A finger moved this far is not holding any more.
  static const double slop = 10;

  @override
  State<HoldPress> createState() => _HoldPressState();
}

class _HoldPressState extends State<HoldPress> with TickerProviderStateMixin {
  // made in initState: a lazy one would be made (a ticker!) in dispose
  late final AnimationController _hold;
  late final AnimationController _scale;

  /// The finger holding it, and where it went down (global).
  int? _pointer;
  Offset _down = Offset.zero;

  /// The charge plays; this press fired, or was let go.
  bool _charged = false;
  bool _done = false;

  /// This press's give (smaller on a large child).
  double _give = 0;

  @override
  void initState() {
    super.initState();
    _hold = AnimationController(vsync: this, duration: HoldPress.fireAt)
      ..addListener(_holding);
    _scale = AnimationController.unbounded(vsync: this, value: 1);
  }

  @override
  void dispose() {
    _hold.dispose();
    _scale.dispose();
    super.dispose();
  }

  bool get _reduced => MediaQuery.disableAnimationsOf(context);

  void _spring(double to, SpringDescription spring) => _scale.animateWith(
    SpringSimulation(
      spring,
      _scale.value,
      to,
      _scale.velocity,
      snapToEnd: true,
    ),
  );

  void _press(PointerDownEvent e) {
    if (_pointer != null) return;
    _pointer = e.pointer;
    _down = e.position;
    _charged = false;
    _done = false;
    final side = context.size?.longestSide ?? 0;
    _give = side <= 0
        ? widget.give
        : math.min(widget.give, widget.maxGive / side);
    _hold.forward(from: 0);
  }

  /// The hold: from [HoldPress.chargeAt] the charge, and the give.
  void _holding() {
    if (_done) return;
    final ms = _hold.value * HoldPress.fireAt.inMilliseconds;
    final from = HoldPress.chargeAt.inMilliseconds;
    if (ms < from) return;
    if (!_charged) {
      _charged = true;
      context.haptic(HapticRecipe.charge);
    }
    if (_reduced) return;
    final p = ((ms - from) / (HoldPress.fireAt.inMilliseconds - from)).clamp(
      0.0,
      1.0,
    );
    _scale.value = 1 - _give * Curves.easeOut.transform(p);
  }

  void _move(PointerMoveEvent e) {
    if (e.pointer != _pointer || _done) return;
    if ((e.position - _down).distance > HoldPress.slop) _letGo();
  }

  void _up(PointerEvent e) {
    if (e.pointer != _pointer) return;
    _pointer = null;
    if (!_done) _letGo();
  }

  /// Let go (or moved) before it fired: the charge stops, it comes back.
  void _letGo() {
    _done = true;
    _hold.stop();
    if (_charged) context.hapticCancel();
    _charged = false;
    if (_scale.value != 1) _spring(1, DelveMotion.snappy);
  }

  void _fire(LongPressStartDetails _) {
    if (_done || !mounted) return;
    _done = true;
    _hold.stop();
    _charged = false;
    if (widget.fire case final recipe?) context.haptic(recipe);
    widget.onFire?.call();
    if (_scale.value != 1) _spring(1, DelveMotion.bouncy);
  }

  @override
  Widget build(BuildContext context) {
    if (widget.onFire == null) return widget.child;
    return RawGestureDetector(
      gestures: <Type, GestureRecognizerFactory>{
        LongPressGestureRecognizer:
            GestureRecognizerFactoryWithHandlers<LongPressGestureRecognizer>(
              () => LongPressGestureRecognizer(
                duration: HoldPress.fireAt,
                debugOwner: this,
              ),
              (r) => r.onLongPressStart = _fire,
            ),
      },
      child: Listener(
        onPointerDown: _press,
        onPointerMove: _move,
        onPointerUp: _up,
        onPointerCancel: _up,
        child: AnimatedBuilder(
          animation: _scale,
          builder: (context, child) =>
              Transform.scale(scale: _scale.value, child: child),
          child: widget.child,
        ),
      ),
    );
  }
}

/// H4: a link's row, held: the charge, and at 450 ms the link is copied
/// (`copy` in place of `fire`, the snack bar) – the Dashboard's and the
/// Watches' hits, a story's sources and releases. The row keeps its own
/// long press (the screen reader's, the desktop's mouse); off the phone it
/// is the row alone.
class HoldToCopy extends StatelessWidget {
  const HoldToCopy({super.key, required this.url, required this.child});

  final String url;
  final Widget child;

  @override
  Widget build(BuildContext context) => DesktopLayout.of(context)
      ? child
      : HoldPress(
          fire: null,
          onFire: () => unawaited(copyLink(context, url)),
          child: child,
        );
}
