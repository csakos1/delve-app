import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show PredictiveBackEvent, SwipeEdge;

/// Android's page transition (H5a-2, N1034): what Flutter's
/// [PredictiveBackPageTransitionsBuilder] shows – the page follows the back
/// gesture (Android's shared-element motion: it shrinks toward 0.9 and leans
/// toward the finger, its corners round, and on release it fades and slides
/// off to the right), and
/// a tap, a button or the router open and close it with
/// [FadeForwardsPageTransitionsBuilder]'s motion – in one shape that does
/// not change when a gesture starts or ends.
///
/// Flutter's builder swaps two widget trees above the page when the
/// navigator's gesture flag flips, on every page of that navigator at once;
/// each page sits under the route's GlobalKey, so the page on top and the
/// shell under it (every tab built so far) were moved and activated again at
/// both ends of every back gesture: 17–39 ms frames (H5-0e). Here the same
/// widgets stay; during a gesture the fade-forwards part is held still and
/// the gesture part moves, otherwise the other way round.
class DelveBackTransitionsBuilder extends PageTransitionsBuilder {
  const DelveBackTransitionsBuilder();

  @override
  Duration get transitionDuration => const Duration(
    milliseconds: FadeForwardsPageTransitionsBuilder.kTransitionMilliseconds,
  );

  @override
  Widget buildTransitions<T>(
    PageRoute<T> route,
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) => DelveBackTransition(
    route: route,
    animation: animation,
    secondaryAnimation: secondaryAnimation,
    child: child,
  );
}

/// One page's transition (see [DelveBackTransitionsBuilder]). The page on
/// top takes the back gesture's events (as Flutter's builder does) and
/// hands them to its route.
class DelveBackTransition extends StatefulWidget {
  const DelveBackTransition({
    super.key,
    required this.route,
    required this.animation,
    required this.secondaryAnimation,
    required this.child,
  });

  final PageRoute<dynamic> route;
  final Animation<double> animation;
  final Animation<double> secondaryAnimation;
  final Widget child;

  @override
  State<DelveBackTransition> createState() => _DelveBackTransitionState();
}

/// Where this page is in a back gesture it follows.
enum _Phase {
  /// No gesture on this page (another page's gesture holds it still).
  idle,

  /// The finger leads.
  follow,

  /// Released short: the page springs back.
  cancel,

  /// Released past: the page leaves.
  commit,
}

class _DelveBackTransitionState extends State<DelveBackTransition>
    with WidgetsBindingObserver {
  // Android's shared-element values, as in Flutter 3.41.9's
  // `_PredictiveBackSharedElementPageTransition`
  static const double _minScale = 0.9;
  static const double _division = 20;
  static const double _margin = 8;
  static const double _leave = 0.1;
  static const double _radius = 32;
  static const Curve _commitCurve = Interval(
    0,
    400 / FadeForwardsPageTransitionsBuilder.kTransitionMilliseconds,
    curve: Curves.easeInOutCubicEmphasized,
  );

  // what the fade-forwards part sees: the route's animations, held at rest
  // while a back gesture runs on this navigator
  final ProxyAnimation _primary = ProxyAnimation();
  final ProxyAnimation _secondary = ProxyAnimation();

  // the navigator's gesture flag (a page's popGestureInProgress)
  ValueNotifier<bool>? _gestures;

  _Phase _phase = _Phase.idle;
  SwipeEdge _edge = SwipeEdge.left;
  double? _startY;
  double? _touchY;

  // the last shrink and shift while the finger led
  double _bounce = 0;
  Offset _drag = Offset.zero;

  // the route's animation when the finger let go short
  double _cancelFrom = 1;

  bool get _gesture => _gestures?.value ?? false;

  /// Whether this page takes a back gesture now: the page on top, which
  /// would pop. Flutter's builder also waits for the page to finish
  /// opening (450 ms); a back right after a tap then was not followed and
  /// left with the button's motion instead (H5a-2b) – here the opening
  /// stops where it is and the page follows the finger.
  bool get _enabled {
    final route = widget.route;
    if (!route.isCurrent) return false;
    if (route.popGestureEnabled) return true;
    return route.animation?.status == AnimationStatus.forward &&
        !route.isFirst &&
        !route.fullscreenDialog &&
        !route.willHandlePopInternally &&
        route.popDisposition != RoutePopDisposition.doNotPop;
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _listen();
    _sync();
  }

  @override
  void didUpdateWidget(DelveBackTransition oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.route != widget.route) {
      _gestures?.removeListener(_gestureChanged);
      _listen();
    }
    _sync();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _gestures?.removeListener(_gestureChanged);
    super.dispose();
  }

  void _listen() {
    _gestures = widget.route.navigator?.userGestureInProgressNotifier;
    _gestures?.addListener(_gestureChanged);
  }

  void _gestureChanged() {
    if (!mounted) return;
    setState(() {
      if (!_gesture) _rest();
      _sync();
    });
  }

  void _rest() {
    _phase = _Phase.idle;
    _startY = _touchY = null;
    _bounce = 0;
    _drag = Offset.zero;
  }

  /// The fade-forwards part: still (at rest) while a back gesture runs.
  void _sync() {
    final still = _gesture;
    _primary.parent = still ? kAlwaysCompleteAnimation : widget.animation;
    _secondary.parent = still
        ? kAlwaysDismissedAnimation
        : widget.secondaryAnimation;
  }

  // Begin WidgetsBindingObserver (as Flutter's
  // `_PredictiveBackGestureDetectorState`, for this page only).

  @override
  bool handleStartBackGesture(PredictiveBackEvent backEvent) {
    if (backEvent.isButtonEvent || !_enabled) return false;
    _phase = _Phase.follow;
    _edge = backEvent.swipeEdge;
    _startY = _touchY = backEvent.touchOffset?.dy;
    widget.route.handleStartBackGesture(progress: 1 - backEvent.progress);
    setState(() {});
    return true;
  }

  @override
  void handleUpdateBackGestureProgress(PredictiveBackEvent backEvent) {
    _touchY = backEvent.touchOffset?.dy;
    widget.route.handleUpdateBackGestureProgress(
      progress: 1 - backEvent.progress,
    );
    if (mounted) setState(() {});
  }

  @override
  void handleCancelBackGesture() {
    _phase = _Phase.cancel;
    _cancelFrom = widget.animation.value;
    widget.route.handleCancelBackGesture();
    if (mounted) setState(() {});
  }

  @override
  void handleCommitBackGesture() {
    _phase = _Phase.commit;
    widget.route.handleCommitBackGesture();
    if (mounted) setState(() {});
  }

  // End WidgetsBindingObserver.

  /// Toward the finger's edge: +1 from the left, −1 from the right.
  double get _side => _edge == SwipeEdge.right ? -1 : 1;

  /// The vertical follow of the finger, eased and capped (Flutter's
  /// `_getYShiftPosition`, with its units).
  double _yShift(double height) {
    final max = height / _division - _margin;
    final raw = (_touchY ?? 0) - (_startY ?? 0);
    if (height <= 0 || max <= 0) return 0;
    final eased =
        Curves.easeOut.transform((raw.abs() / height).clamp(0.0, 1.0)) *
        raw.sign *
        max;
    return eased.clamp(-max, max);
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    var bounce = 0.0;
    var shift = Offset.zero;
    var opacity = 1.0;
    if (_gesture) {
      final a = widget.animation.value.clamp(0.0, 1.0);
      final xShift = size.width / _division - _margin;
      switch (_phase) {
        case _Phase.idle:
          break;
        case _Phase.follow:
          bounce = _bounce = 1 - a;
          shift = _drag = Offset(_side * xShift * bounce, _yShift(size.height));
        case _Phase.cancel:
          bounce = 1 - a;
          final left = _cancelFrom < 1 ? bounce / (1 - _cancelFrom) : 0.0;
          shift = Offset(_side * xShift * bounce, _drag.dy * left);
        case _Phase.commit:
          // the route runs 1 → 0 once more from the release
          final out = _commitCurve.transform(1 - a);
          bounce = _bounce * _commitCurve.transform(a);
          // to the right from either edge, as the button's pop leaves
          // (H5a-2b)
          shift = Offset.lerp(_drag, Offset(size.height * _leave, 0), out)!;
          opacity = 1 - out;
      }
    }
    final radius = _radius * bounce;
    return Transform.scale(
      scale: 1 - (1 - _minScale) * bounce,
      child: Transform.translate(
        offset: shift,
        child: Opacity(
          opacity: opacity.clamp(0.0, 1.0),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(radius),
            clipBehavior: radius > 0 ? Clip.antiAlias : Clip.none,
            child: const FadeForwardsPageTransitionsBuilder().buildTransitions(
              widget.route,
              context,
              _primary,
              _secondary,
              widget.child,
            ),
          ),
        ),
      ),
    );
  }
}
