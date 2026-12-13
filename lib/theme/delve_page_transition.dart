import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show PredictiveBackEvent, SwipeEdge;

import 'delve_container.dart';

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
///
/// A page opened from a More tile ([DelvePageRoute.container], H5a-6; H5a-8:
/// a file's icon tile, a Now card, New watch) opens and closes as a
/// container instead of fading forwards – by values in the same chain
/// ([ContainerFrame]).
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

/// Per navigator: the pages that are leaving.
class _Navigation {
  /// How many pages a back gesture let go of are still leaving (H5a-5).
  /// The navigator's own gesture flag is cleared as the finger lets go –
  /// the page under takes touches at once – and the page under holds
  /// still by this until the leaving page is gone.
  final ValueNotifier<int> leaving = ValueNotifier<int>(0);

  /// The secondary animation of the page that started leaving last (after
  /// a gesture or by a button), while it leaves: a page opened over the
  /// leave makes it its animation (H5a-5d).
  Animation<double>? left;
}

final Expando<_Navigation> _navigations = Expando('delve.navigation');

_Navigation _navigationOf(NavigatorState navigator) =>
    _navigations[navigator] ??= _Navigation();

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

  // H5a-6: how far a page goes back under a container (DS M6 A: 0.97)
  static const double _backScale = 0.03;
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

  // the navigator's leaving pages (H5a-5); [_counted]: this page is one
  // a gesture let go of; [_seen]: their number as this page last saw it;
  // [_under]: this page was left on top by one and holds still until it
  // is gone
  _Navigation? _navigation;
  Animation<double>? _animation;
  bool _counted = false;
  int _seen = 0;
  bool _under = false;

  // H5a-5d: what this page's secondary follows while a page opens over it
  // as the page above still leaves (see [_coverOf])
  Animation<double>? _cover;

  // H5a-6: the container this page last went back under ([_goneBack]),
  // where it was when another took over, and how far it was
  DelvePageRoute<dynamic>? _coverer;
  double _coverFrom = 0;
  double _covered = 0;

  // the screen, as last built (where a container's source must be seen)
  Size _screen = Size.zero;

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

  /// This page's route when it opens and closes as a container (H5a-6).
  DelvePageRoute<dynamic>? get _container {
    final route = widget.route;
    return route is DelvePageRoute && route.container ? route : null;
  }

  /// Whether [container]'s source (H5a-8: the one it goes back into now) is
  /// no longer on screen: it then leaves as any page (2313). Null when that
  /// cannot be told yet: the page under has been covered, and lays out
  /// again in the first frame of the way back ([ContainerSource.seen]).
  bool? _gone(DelvePageRoute<dynamic> container) {
    final seen = ContainerSource.seen(container.target!, _screen);
    return seen == null ? null : !seen;
  }

  /// H5a-8: whether [container]'s source is on screen is told after the
  /// first frame of its way back, the page under laid out by then (2313,
  /// 2334). Meanwhile it goes back as a container – in that frame the
  /// spring is still at its start, the page whole, so nothing jumps when
  /// it then leaves as any page instead.
  void _tellWayBack(DelvePageRoute<dynamic> container) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted ||
          container.followed ||
          widget.animation.status != AnimationStatus.reverse) {
        return;
      }
      final gone = _gone(container) ?? true;
      if (gone == container.fades) return;
      setState(() {
        container.fades = gone;
        _sync();
      });
    });
  }

  /// The gesture's motion on this page: while the finger leads, and while
  /// this page leaves after it let go.
  bool get _moving => _gesture || _phase == _Phase.commit;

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
    if (oldWidget.route != widget.route ||
        oldWidget.animation != widget.animation) {
      _unlisten();
      _listen();
    }
    _sync();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    final navigation = _navigation;
    _unlisten();
    // gone before its animation ended (taken off the navigator): not
    // leaving any more – after the frame, the tree is locked now
    if (_counted && navigation != null) {
      _counted = false;
      WidgetsBinding.instance.addPostFrameCallback(
        (_) => navigation.leaving.value--,
      );
    }
    super.dispose();
  }

  void _listen() {
    final navigator = widget.route.navigator;
    _gestures = navigator?.userGestureInProgressNotifier;
    _gestures?.addListener(_gestureChanged);
    _navigation = navigator == null ? null : _navigationOf(navigator);
    _seen = _navigation?.leaving.value ?? 0;
    _navigation?.leaving.addListener(_leavingChanged);
    _animation = widget.animation..addStatusListener(_statusChanged);
    if (_counted) _animation?.addStatusListener(_leftStatus);
  }

  void _unlisten() {
    _gestures?.removeListener(_gestureChanged);
    _navigation?.leaving.removeListener(_leavingChanged);
    _animation
      ?..removeStatusListener(_statusChanged)
      ..removeStatusListener(_leftStatus);
    if (_navigation?.left == widget.secondaryAnimation) {
      _navigation?.left = null;
    }
  }

  void _gestureChanged() {
    if (!mounted) return;
    setState(() {
      if (!_gesture && _phase != _Phase.commit) _rest();
      _sync();
    });
  }

  /// A page let go of started or ended leaving: the page it left on top
  /// holds still while it leaves. Only a start makes a page hold – a page
  /// opened during a leave does not stop when another leave ends.
  void _leavingChanged() {
    if (!mounted) return;
    final count = _navigation?.leaving.value ?? 0;
    final grew = count > _seen;
    _seen = count;
    setState(() {
      if (count == 0) {
        _under = false;
      } else if (grew) {
        _under = _phase != _Phase.commit && widget.route.isCurrent;
      }
      _sync();
    });
  }

  /// This page started leaving (popped: after a gesture or by a button), or
  /// stopped: a page opened over the leave takes this page's secondary
  /// animation (H5a-5d, [_coverOf]).
  void _statusChanged(AnimationStatus status) {
    // H5a-6: a container going back by a button or the router goes into its
    // source if that is on screen; opened again (a gesture let go short),
    // it is a container as before – not while the finger leads (dragged
    // back to the start, the route completes for a moment)
    final container = _container;
    if (container != null) {
      if (status == AnimationStatus.reverse && !container.followed) {
        final gone = _gone(container);
        container.fades = gone ?? false;
        if (gone == null) _tellWayBack(container);
      } else if (status == AnimationStatus.completed &&
          _phase != _Phase.follow) {
        container
          ..followed = false
          ..fades = false;
      }
    }
    final navigation = _navigation;
    if (navigation == null) return;
    if (status == AnimationStatus.reverse) {
      navigation.left = widget.secondaryAnimation;
    } else if (navigation.left == widget.secondaryAnimation) {
      navigation.left = null;
    }
  }

  /// This leaving page's animation ended: it is gone.
  void _leftStatus(AnimationStatus status) {
    if (status != AnimationStatus.dismissed || !_counted) return;
    _counted = false;
    _animation?.removeStatusListener(_leftStatus);
    _navigation?.leaving.value--;
  }

  void _rest() {
    _phase = _Phase.idle;
    _startY = _touchY = null;
    _bounce = 0;
    _drag = Offset.zero;
  }

  /// The fade-forwards part: still (at rest) while a back gesture runs, on
  /// the page that leaves after it, and on the page it left on top – until
  /// another page opens over that one.
  ///
  /// A container (H5a-6) opens and closes by its own part, so its
  /// fade-forwards part rests then too – unless it leaves as any page; and
  /// a container growing over this page moves this page by its own (0.97,
  /// [_goneBack]), not by the fade-forwards part.
  void _sync() {
    if (_under && !widget.route.isCurrent) _under = false;
    final still = _moving || _under;
    final container = _container;
    final grows = container != null && !container.fades;
    _primary.parent = still || grows
        ? kAlwaysCompleteAnimation
        : widget.animation;
    if (still) _cover = null;
    final over = _containerOver();
    final secondary = still || (over != null && over.covers)
        ? kAlwaysDismissedAnimation
        : _coverOf();
    if (_secondary.parent != secondary) _secondary.parent = secondary;
  }

  /// The container opening over this page (or going back off it), H5a-6:
  /// at the bottom of this page's secondary animation – or, while it opens
  /// as the page above still leaves (a [TrainHoppingAnimation] there,
  /// H5a-5d), the leaving page's secondary.
  DelvePageRoute<dynamic>? _containerOver() {
    final own = _trainOf(widget.secondaryAnimation);
    final over = DelvePageRoute.ofTrain(own);
    if (over != null || own is! TrainHoppingAnimation) return over;
    return DelvePageRoute.ofTrain(_trainOf(_navigation?.left));
  }

  /// How far this page has gone back under a container (H5a-6; 1: 0.97 –
  /// the container darkens it): the one over it, as it grows or goes back.
  /// When one opens as another still goes back off this page, from where
  /// this page is (as 2306); when another page opens as a container goes
  /// back, the container's way back.
  double _goneBack() {
    final over = _containerOver();
    if (over != _coverer) {
      _coverFrom = over == null ? 0 : _covered;
      _coverer = over;
    }
    var gone = 0.0;
    final own = _trainOf(widget.secondaryAnimation);
    if (over != null) {
      if (over.grown.status == AnimationStatus.completed) _coverFrom = 0;
      if (over.covers) gone = _coverFrom + (1 - _coverFrom) * over.cover;
    } else if (own is TrainHoppingAnimation) {
      gone = DelvePageRoute.ofTrain(own.currentTrain)?.cover ?? 0;
    }
    return _covered = gone.clamp(0.0, 1.0);
  }

  /// This page's secondary animation: the route's – except while a page
  /// opens over this one as the page above still leaves (H5a-5d). The
  /// route then follows the leaving page down until the two animations
  /// cross ([TrainHoppingAnimation]), and the fade-forwards part, having
  /// started that way, kept the direction to the end: this page came back
  /// and faded out slowly under the opening page, which looked hazy. Here
  /// it follows the opening page from the start: from rest (after a
  /// gesture, the page held still) it fades out as under any page that
  /// opens; coming back (the page above left by a button) it fades out
  /// from where it is, in the same first quarter.
  Animation<double> _coverOf() {
    final own = widget.secondaryAnimation;
    final cover = _cover;
    if (cover != null) {
      if (cover.status == AnimationStatus.forward) return cover;
      // opened, or the page over it went back: the route's again
      _cover = null;
      return own;
    }
    final left = _navigation?.left;
    if (left == null ||
        left == own ||
        left.status != AnimationStatus.forward ||
        _trainOf(own) is! TrainHoppingAnimation) {
      return own;
    }
    // the leaving page's secondary: the opening page's animation
    final from = _secondary.parent == kAlwaysDismissedAnimation
        ? 0.0
        : _secondary.value;
    return _cover = from <= 0
        ? left
        : Tween<double>(
            begin: from,
            end: 1,
          ).chain(CurveTween(curve: _coverFade)).animate(left);
  }

  /// What [animation] follows under its proxies: a modal route's secondary
  /// animation is a proxy (for offstage) of the transition route's, which
  /// holds the [TrainHoppingAnimation].
  static Animation<double>? _trainOf(Animation<double>? animation) {
    Animation<double>? train = animation;
    while (train is ProxyAnimation) {
      train = train.parent;
    }
    return train;
  }

  /// The fade-forwards fade of a page that another opens over (its first
  /// quarter).
  static const Curve _coverFade = Interval(0, 0.25);

  // Begin WidgetsBindingObserver (as Flutter's
  // `_PredictiveBackGestureDetectorState`, for this page only).

  @override
  bool handleStartBackGesture(PredictiveBackEvent backEvent) {
    if (backEvent.isButtonEvent || !_enabled) return false;
    // a container's page under it waits whole, as under any page (2311)
    _container?.followed = true;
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

  /// Released past: the page leaves – as Flutter's route does it (pop, the
  /// animation once more from 1), but the navigator's gesture flag is
  /// cleared now, not as the page has left (H5a-5): the flag makes every
  /// page of the navigator ignore touches, so a tap on the page under (a
  /// More tile) was lost for 450 ms. The page under holds still by
  /// [_Navigation.leaving] instead.
  @override
  void handleCommitBackGesture() {
    final route = widget.route;
    final navigator = route.navigator;
    _phase = _Phase.commit;
    if (navigator != null && route.isCurrent) {
      // the leave runs from the start, 450 ms (Flutter: reverse from 1)
      route.handleUpdateBackGestureProgress(progress: 1);
      // H5a-6: a container goes into its source from where the finger let
      // go, if that is on screen (2311, 2313) – set after the line above,
      // which completes the route (and so clears these)
      final container = _container;
      if (container != null) {
        container
          ..followed = true
          // the page under is laid out (it showed under the finger): a
          // source not to be told is gone
          ..fades = _gone(container) ?? true;
      }
      navigator.pop();
      if (route.animation?.isAnimating ?? false) {
        _counted = true;
        _animation?.addStatusListener(_leftStatus);
        _navigationOf(navigator).leaving.value++;
      }
    }
    navigator?.didStopUserGesture();
    if (mounted) setState(_sync);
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
    final size = _screen = MediaQuery.sizeOf(context);
    final container = _container;
    var bounce = 0.0;
    var shift = Offset.zero;
    var opacity = 1.0;
    // H5a-6: this page's container part – whole, unless it grows out of its
    // source or goes back into it
    var grown = 1.0;
    if (_moving) {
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
          // a page opened over the leave: this one fades out with the page
          // under, as under any opening page (H5a-5d)
          final covered = widget.secondaryAnimation.value.clamp(0.0, 1.0);
          final shown = 1 - _coverFade.transform(covered);
          if (container != null && !container.fades) {
            // H5a-6: into its source (2311) – the page stays as it was let
            // go, and the window closes onto the source on the gentle
            // spring (the route runs 1 → 0 once more)
            bounce = _bounce;
            shift = _drag;
            grown = 1 - DelvePageRoute.curve.transform(1 - a);
            opacity = shown;
            break;
          }
          // the route runs 1 → 0 once more from the release
          final out = _commitCurve.transform(1 - a);
          bounce = _bounce * _commitCurve.transform(a);
          // to the right from either edge, as the button's pop leaves
          // (H5a-2b)
          shift = Offset.lerp(_drag, Offset(size.height * _leave, 0), out)!;
          opacity = (1 - out) * shown;
      }
    } else if (container != null && !container.fades) {
      grown = container.grown.value;
    }
    // H5a-6: a container over this page: it goes back (0.97)
    final back = _goneBack();
    final radius = _radius * bounce;
    // H5a-5: a page that leaves (after a gesture, or by a button) lets
    // touches through to the page under. Its route makes the page itself
    // ignore them, but the fade-forwards part's ColoredBox (transparent at
    // rest) is opaque to hits – it took a tap on a More tile for 450 ms.
    final leaving =
        _phase == _Phase.commit ||
        widget.animation.status == AnimationStatus.reverse;
    return IgnorePointer(
      ignoring: leaving,
      child: Transform.scale(
        scale: (1 - (1 - _minScale) * bounce) * (1 - _backScale * back),
        child: Transform.translate(
          offset: shift,
          child: Opacity(
            opacity: opacity.clamp(0.0, 1.0),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(radius),
              clipBehavior: radius > 0 ? Clip.antiAlias : Clip.none,
              child: ContainerFrame(
                grown: grown,
                source: container?.target,
                page: Theme.of(context).colorScheme.surface,
                dim: container != null && container.covers ? 1 : 0,
                // H5a-7: not in the push's first frame (the heroes measure
                // the page offstage; nothing of it is drawn)
                title: !widget.route.offstage,
                // N1141: going back into its source (a button, a released
                // gesture) – a source that lands gives as the window closes
                landing: leaving && container != null && !container.fades,
                child: const FadeForwardsPageTransitionsBuilder()
                    .buildTransitions(
                      widget.route,
                      context,
                      _primary,
                      _secondary,
                      widget.child,
                    ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
