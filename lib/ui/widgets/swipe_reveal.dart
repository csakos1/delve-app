import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/physics.dart';

import '../../haptics/haptics.dart';
import '../../theme/delve_theme.dart';
import 'chat_row.dart' show SwipeBackground;

/// The phone's swipe on a chat in the Chats list (Ákos, 12-05). A swipe
/// never archives (or restores) by itself: however far it goes, the row
/// springs back – a little past and back – to where its action shows, the
/// action's icon as far from the row's edge as its word from the other
/// edge (24). From there a tap on the action, or a second swipe the same
/// way, does it: the row slides out and its place folds. A swipe back or a
/// tap on the row closes it.
///
/// One row is open at a time ([open] holds the open one's [id]; the list
/// clears it when it scrolls). [start]: the action is at the start and the
/// swipe goes to the right (restore, in the archive). [enabled] false: no
/// swipe (a row leaving Now).
///
/// Haptics (H2a): on the way to the open place a `detent` every 12 dp,
/// stronger as it nears; `thresholdIn` where the action shows whole
/// (`thresholdOut` 6 dp back). The second swipe's line is [further] past
/// it. A `snap` as strong as the spring came when the row lands open; a
/// `confirm` (0.6) as it slides out.
class SwipeReveal extends StatefulWidget {
  const SwipeReveal({
    super.key,
    required this.id,
    required this.open,
    required this.icon,
    required this.label,
    required this.onAction,
    required this.child,
    this.start = false,
    this.radius = 0,
    this.enabled = true,
  });

  /// The spring to the open place and back: ζ ≈ 0.58, a little past it.
  static const SpringDescription spring = SpringDescription(
    mass: 1,
    stiffness: 500,
    damping: 26,
  );

  /// The second swipe does it past the open place by this much, or with a
  /// fling of [fling] dp/s.
  static const double further = 48;
  static const double fling = 800;

  /// A `detent` every this much on the way to a line…
  static const double tooth = 12;

  /// …and back under it by this much before it lets go (no chatter).
  static const double hysteresis = 6;

  /// The row slides out, then its place folds.
  static const Duration slideOut = Duration(milliseconds: 180);
  static const Duration fold = Duration(milliseconds: 200);

  final String id;
  final ValueNotifier<String?> open;
  final IconData icon;
  final String label;

  /// Archive or restore; true when it was done (the list then drops the
  /// row), false: the row comes back.
  final Future<bool> Function() onAction;
  final Widget child;
  final bool start;
  final double radius;
  final bool enabled;

  @override
  State<SwipeReveal> createState() => _SwipeRevealState();
}

class _SwipeRevealState extends State<SwipeReveal>
    with TickerProviderStateMixin {
  /// How far the row has moved towards the action, in dp (≥ 0). Made in
  /// initState, not lazily: a row without a swipe never touches them, and
  /// a controller first made in dispose looks up the ticker mode of a
  /// deactivated element.
  late final AnimationController _pull;
  late final AnimationController _size;

  /// The row's width, read as a swipe starts (H5a-4: no LayoutBuilder – a
  /// rebuild of the list no longer lays every row out again).
  double _width = 0;
  bool _startedOpen = false;
  bool _busy = false;

  /// This drag's line and where its teeth start (H2a).
  double _line = 0;
  double _base = 0;
  int _tooth = 0;
  bool _armed = false;

  /// The spring to the open place lands with a `snap`.
  final _landing = SpringLanding();
  int _run = 0;
  double _target = 0;
  bool _springing = false;

  /// The row's speed on a plain spring to a usual open place: a full `snap`.
  static final double _snapRef = DelveMotion.peakSpeed(SwipeReveal.spring, 120);

  @override
  void initState() {
    super.initState();
    _pull = AnimationController.unbounded(vsync: this)..addListener(_tick);
    _size = AnimationController(
      vsync: this,
      duration: SwipeReveal.fold,
      value: 1,
    );
    widget.open.addListener(_openChanged);
  }

  @override
  void didUpdateWidget(SwipeReveal oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.open != widget.open) {
      oldWidget.open.removeListener(_openChanged);
      widget.open.addListener(_openChanged);
    }
  }

  @override
  void dispose() {
    widget.open.removeListener(_openChanged);
    _pull.dispose();
    _size.dispose();
    super.dispose();
  }

  bool get _reduced => MediaQuery.disableAnimationsOf(context);

  /// Where the row rests open: the icon (24), 12, the word, with 24 on each
  /// side – measured from the text itself, so a quick swipe that never let
  /// the action be laid out lands in the same place.
  double get _openAt {
    final painter = TextPainter(
      text: TextSpan(text: widget.label, style: context.text.labelLarge),
      textDirection: Directionality.of(context),
      textScaler: MediaQuery.textScalerOf(context),
      maxLines: 1,
    )..layout();
    final word = painter.width;
    painter.dispose();
    return DelveTokens.space6 +
        DelveTokens.iconLg +
        DelveTokens.space3 +
        word +
        DelveTokens.space6;
  }

  bool get _isOpen => _pull.value > 0;

  /// Another row opened, or the list scrolled: this one closes.
  void _openChanged() {
    if (widget.open.value != widget.id && _isOpen && !_busy) _settle(0, 0);
  }

  void _settle(double to, double velocity) {
    if (to == 0 && widget.open.value == widget.id) widget.open.value = null;
    // landing open is worth a snap; closing is not
    final feel = to > 0 && (_pull.value - to).abs() > 0.5;
    if (_reduced) {
      _springing = false;
      _pull.value = to;
      if (feel) context.haptic(HapticRecipe.snap, strength: 0.5);
      return;
    }
    _run++;
    _target = to;
    _springing = feel;
    unawaited(
      _pull.animateWith(
        SpringSimulation(
          SwipeReveal.spring,
          _pull.value,
          to,
          velocity,
          snapToEnd: true,
          tolerance: const Tolerance(distance: 0.1, velocity: 2),
        ),
      ),
    );
  }

  /// A frame of the spring to the open place: a `snap` when it lands.
  void _tick() {
    if (!_springing) return;
    final peak = _landing.sample(
      run: _run,
      value: _pull.value,
      velocity: _pull.velocity,
      target: _target,
      swings: DelveMotion.swings(SwipeReveal.spring),
      done: !_pull.isAnimating,
    );
    if (!_pull.isAnimating) _springing = false;
    if (peak != null && mounted) {
      _springing = false;
      context.haptic(
        HapticRecipe.snap,
        strength: (peak / _snapRef).clamp(0.0, 1.0),
      );
    }
  }

  void _measure() => _width = context.size?.width ?? _width;

  void _dragStart(DragStartDetails d) {
    if (_busy) return;
    _measure();
    _springing = false;
    _pull.stop();
    _startedOpen = _isOpen;
    widget.open.value = widget.id;
    // the first swipe's line is the open place, the second's further on
    final open = _openAt;
    _base = _startedOpen ? open : 0;
    _line = _startedOpen ? open + SwipeReveal.further : open;
    _armed = _pull.value >= _line;
    _tooth = ((_pull.value - _base) / SwipeReveal.tooth).floor();
  }

  void _dragUpdate(DragUpdateDetails d) {
    if (_busy) return;
    final delta = d.primaryDelta ?? 0;
    _pull.value = (_pull.value + (widget.start ? delta : -delta)).clamp(
      0.0,
      _width,
    );
    _feel(_pull.value);
  }

  /// The teeth on the way to the line, the line itself.
  void _feel(double pull) {
    final tooth = ((pull - _base) / SwipeReveal.tooth).floor();
    if (tooth != _tooth && tooth > 0 && !_armed && pull < _line) {
      context.haptic(
        HapticRecipe.detent,
        strength: ((pull - _base) / (_line - _base)).clamp(0.0, 1.0),
      );
    }
    _tooth = tooth;
    if (!_armed && pull >= _line) {
      _armed = true;
      context.haptic(HapticRecipe.thresholdIn);
    } else if (_armed && pull < _line - SwipeReveal.hysteresis) {
      _armed = false;
      context.haptic(HapticRecipe.thresholdOut);
    }
  }

  void _dragEnd(DragEndDetails d) {
    if (_busy) return;
    final raw = d.primaryVelocity ?? 0;
    final velocity = widget.start ? raw : -raw;
    final open = _openAt;
    final pull = _pull.value;
    if (_startedOpen) {
      // the second swipe: further on does it, back closes
      if (pull > open + SwipeReveal.further ||
          (velocity > SwipeReveal.fling && pull > open)) {
        unawaited(_act());
      } else if (pull < open / 2 || velocity < -SwipeReveal.fling) {
        _settle(0, velocity);
      } else {
        _settle(open, velocity);
      }
      return;
    }
    // the first swipe opens, however far it went
    if (pull <= 0) {
      if (widget.open.value == widget.id) widget.open.value = null;
      return;
    }
    _settle(open, velocity);
  }

  Future<void> _act() async {
    if (_busy) return;
    _measure();
    _busy = true;
    _springing = false;
    if (widget.open.value == widget.id) widget.open.value = null;
    if (_reduced) {
      _pull.value = _width;
    } else {
      await _pull.animateTo(
        _width,
        duration: SwipeReveal.slideOut,
        curve: Curves.easeIn,
      );
    }
    if (!mounted) return;
    // out of the list: done (a refusal brings it back with its own word)
    context.haptic(HapticRecipe.confirm, strength: 0.6);
    final folding = _reduced
        ? Future<void>.value()
        : _size.animateTo(0).orCancel.catchError((Object _) {});
    if (_reduced) _size.value = 0;
    final done = await widget.onAction();
    if (!mounted) return;
    if (done) {
      await folding;
      return;
    }
    // it failed: the row comes back where it was
    _busy = false;
    if (_reduced) {
      _size.value = 1;
    } else {
      unawaited(_size.animateTo(1));
    }
    _settle(0, 0);
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.enabled) return widget.child;
    return SizeTransition(
      sizeFactor: _size,
      axisAlignment: -1,
      child: GestureDetector(
        behavior: HitTestBehavior.translucent,
        onHorizontalDragStart: _dragStart,
        onHorizontalDragUpdate: _dragUpdate,
        onHorizontalDragEnd: _dragEnd,
        child: AnimatedBuilder(
          animation: _pull,
          builder: (context, row) {
            final pull = _pull.value.clamp(
              0.0,
              _width > 0 ? _width : double.infinity,
            );
            final open = pull > 0;
            return Stack(
              children: [
                if (open)
                  Positioned.fill(
                    child: Semantics(
                      button: true,
                      label: widget.label,
                      child: GestureDetector(
                        key: const Key('swipe.action'),
                        onTap: () => unawaited(_act()),
                        child: SwipeBackground(
                          icon: widget.icon,
                          label: widget.label,
                          start: widget.start,
                          radius: widget.radius,
                        ),
                      ),
                    ),
                  ),
                Transform.translate(
                  key: const ValueKey('swipe.row'),
                  offset: Offset(widget.start ? pull : -pull, 0),
                  // open: a tap on the row closes it
                  child: GestureDetector(
                    onTap: open ? () => _settle(0, 0) : null,
                    child: AbsorbPointer(absorbing: open, child: row),
                  ),
                ),
              ],
            );
          },
          child: widget.child,
        ),
      ),
    );
  }
}
