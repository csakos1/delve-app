import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/physics.dart';

import '../../haptics/haptics.dart';
import '../../theme/delve_theme.dart';

/// The app's bottom sheet (H1b, round 16 Part 1, S2): it opens on the gentle
/// spring; pulled down it follows the finger at 0.7, and past 96 dp of
/// travel it lets go (follows 1 : 1, `thresholdIn`); back under, it holds
/// again (`thresholdOut`). Let go past the line – or flung down – it closes;
/// short of it, it springs back with a `snap` as strong as it came.
///
/// A drop-in for `showModalBottomSheet` with the arguments the app uses. The
/// sheets one types in keep the plain sheet (Ákos 12-06), and so do the two
/// built on a `DraggableScrollableSheet` (they drag themselves).
Future<T?> showDelveSheet<T>({
  required BuildContext context,
  required WidgetBuilder builder,
  bool isScrollControlled = false,
  bool useSafeArea = false,
  bool useRootNavigator = false,
  bool? showDragHandle,
  Color? backgroundColor,
  ShapeBorder? shape,
}) {
  final theme = Theme.of(context).bottomSheetTheme;
  final handle = showDragHandle ?? theme.showDragHandle ?? false;
  return showModalBottomSheet<T>(
    context: context,
    isScrollControlled: isScrollControlled,
    useSafeArea: useSafeArea,
    useRootNavigator: useRootNavigator,
    // the drag, the handle and the surface are the frame's: it moves them
    // together
    enableDrag: false,
    showDragHandle: false,
    backgroundColor: Colors.transparent,
    elevation: 0,
    sheetAnimationStyle: DelveSheetFrame.animation(context),
    builder: (ctx) => DelveSheetFrame(
      handle: handle,
      color: backgroundColor,
      shape: shape,
      child: builder(ctx),
    ),
  );
}

/// A spring as a curve over [seconds] (the sheet's opening).
class SpringCurve extends Curve {
  const SpringCurve(this.spring, this.seconds);

  final SpringDescription spring;
  final double seconds;

  @override
  double transformInternal(double t) =>
      SpringSimulation(spring, 0, 1, 0).x(t * seconds);
}

/// The sheet's surface, its handle and its drag ([showDelveSheet]).
class DelveSheetFrame extends StatefulWidget {
  const DelveSheetFrame({
    super.key,
    required this.child,
    this.handle = true,
    this.color,
    this.shape,
  });

  final Widget child;
  final bool handle;
  final Color? color;
  final ShapeBorder? shape;

  /// Sheet travel (dp) past which it lets go.
  static const double threshold = 96;

  /// Back under the line by this much before it holds again (no chatter).
  static const double hysteresis = 12;

  /// The sheet follows the finger at this ratio until the line (S2).
  static const double follow = 0.7;

  /// Pulled up it gives only this much of the finger's way.
  static const double upward = 0.15;

  /// A fling down faster than this (dp/s) closes it short of the line.
  static const double flingClose = 700;

  /// The opening: the gentle spring (~300 ms); closing a short ease-in.
  static AnimationStyle animation(BuildContext context) =>
      MediaQuery.disableAnimationsOf(context)
      ? AnimationStyle.noAnimation
      : const AnimationStyle(
          duration: Duration(milliseconds: 340),
          curve: SpringCurve(DelveMotion.gentle, 0.34),
          reverseDuration: Duration(milliseconds: 200),
          reverseCurve: Curves.easeInCubic,
        );

  /// Where the sheet stands (dp down) for the finger's [travel].
  static double shown(double travel) {
    if (travel <= 0) return travel * upward;
    const knee = threshold / follow;
    return travel <= knee ? travel * follow : threshold + (travel - knee);
  }

  /// The finger's travel for the sheet at [offset] (the inverse of [shown]).
  static double travelFor(double offset) {
    if (offset <= 0) return offset / upward;
    if (offset <= threshold) return offset / follow;
    return threshold / follow + (offset - threshold);
  }

  @override
  State<DelveSheetFrame> createState() => _DelveSheetFrameState();
}

class _DelveSheetFrameState extends State<DelveSheetFrame>
    with SingleTickerProviderStateMixin {
  // made in initState: a lazy one would be made (a ticker!) in dispose
  late final AnimationController _back;

  /// The top's speed on a plain spring back from the line: a full `snap`.
  static final double _snapRef = DelveMotion.peakSpeed(
    DelveMotion.snappy,
    DelveSheetFrame.threshold,
  );

  final _landing = SpringLanding();
  int _run = 0;
  double _travel = 0;
  double _offset = 0;
  bool _armed = false;
  bool _closing = false;

  /// The spring back under way is worth a `snap` when it lands.
  bool _feel = false;

  /// A spring back runs (setting the controller's value is not one).
  bool _springing = false;

  @override
  void initState() {
    super.initState();
    _back = AnimationController.unbounded(vsync: this)..addListener(_backTick);
  }

  @override
  void dispose() {
    _back.dispose();
    super.dispose();
  }

  void _start(DragStartDetails _) {
    if (_closing) return;
    _springing = false;
    _back.stop();
    _travel = DelveSheetFrame.travelFor(_offset);
  }

  void _update(DragUpdateDetails d) {
    if (_closing) return;
    _travel += d.delta.dy;
    setState(() => _offset = DelveSheetFrame.shown(_travel));
    if (!_armed && _offset >= DelveSheetFrame.threshold) {
      _armed = true;
      context.haptic(HapticRecipe.thresholdIn);
    } else if (_armed &&
        _offset < DelveSheetFrame.threshold - DelveSheetFrame.hysteresis) {
      _armed = false;
      context.haptic(HapticRecipe.thresholdOut);
    }
  }

  void _end(DragEndDetails d) {
    if (_closing) return;
    final v = d.primaryVelocity ?? 0;
    if (_armed || (v > DelveSheetFrame.flingClose && _offset > 0)) {
      // it closes from where it is: the route slides it the rest of the way
      _closing = true;
      Navigator.of(context).pop();
      return;
    }
    _springBack(v);
  }

  void _springBack(double velocity) {
    _armed = false;
    final from = _offset;
    if (from.abs() < 0.5) {
      setState(() => _offset = 0);
      return;
    }
    // a pull of a few dp is not a landing worth feeling
    final feel = from > 4;
    if (MediaQuery.disableAnimationsOf(context)) {
      setState(() => _offset = 0);
      if (feel) context.haptic(HapticRecipe.snap, strength: 0.5);
      return;
    }
    _back.value = from;
    _run++;
    _feel = feel;
    _springing = true;
    unawaited(
      _back.animateWith(
        SpringSimulation(DelveMotion.snappy, from, 0, velocity),
      ),
    );
  }

  void _backTick() {
    if (!_springing) return;
    setState(() => _offset = _back.value);
    final peak = _landing.sample(
      run: _run,
      value: _back.value,
      velocity: _back.velocity,
      target: 0,
      swings: DelveMotion.swings(DelveMotion.snappy),
      done: !_back.isAnimating,
    );
    if (!_back.isAnimating) _springing = false;
    if (peak != null && _feel && mounted) {
      context.haptic(
        HapticRecipe.snap,
        strength: (peak / _snapRef).clamp(0.0, 1.0),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context).bottomSheetTheme;
    final cs = context.colors;
    final color =
        widget.color ??
        theme.modalBackgroundColor ??
        theme.backgroundColor ??
        cs.surfaceContainerLow;
    final shape =
        widget.shape ??
        theme.shape ??
        const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
        );
    var body = widget.child;
    if (widget.handle) {
      // as the Material sheet lays it out: the handle centred in a 48 dp
      // band, the content under it
      body = Stack(
        alignment: Alignment.topCenter,
        children: [
          _Handle(
            color: theme.dragHandleColor ?? cs.onSurfaceVariant,
            size: theme.dragHandleSize ?? const Size(32, 4),
          ),
          Padding(
            padding: const EdgeInsets.only(top: kMinInteractiveDimension),
            child: body,
          ),
        ],
      );
    }
    return Transform.translate(
      offset: Offset(0, _offset),
      child: GestureDetector(
        key: const Key('delveSheet'),
        behavior: HitTestBehavior.opaque,
        onVerticalDragStart: _start,
        onVerticalDragUpdate: _update,
        onVerticalDragEnd: _end,
        onVerticalDragCancel: () {
          if (!_closing) _springBack(0);
        },
        child: Material(
          color: color,
          shape: shape,
          clipBehavior: Clip.antiAlias,
          child: body,
        ),
      ),
    );
  }
}

class _Handle extends StatelessWidget {
  const _Handle({required this.color, required this.size});

  final Color color;
  final Size size;

  @override
  Widget build(BuildContext context) => Semantics(
    label: MaterialLocalizations.of(context).modalBarrierDismissLabel,
    container: true,
    onTap: () => Navigator.of(context).pop(),
    child: SizedBox(
      height: kMinInteractiveDimension,
      width: kMinInteractiveDimension,
      child: Center(
        child: Container(
          key: const Key('delveSheet.handle'),
          width: size.width,
          height: size.height,
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(size.height / 2),
          ),
        ),
      ),
    ),
  );
}
