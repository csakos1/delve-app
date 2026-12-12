import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/physics.dart';

import '../../theme/delve_notes.dart';
import '../../theme/delve_theme.dart';

/// Something of the Notes on its way (J5b; DS 38 (c), (d), quick-add):
/// drawn over the page in its overlay, clipped to [clip] (the list or the
/// editor – never over the bar), from [from] to where it goes ([target],
/// read again every frame, as what is under it glides). It runs on the
/// `snappy` spring, or for [duration] on [curve] (the container's).
///
/// - [into]: it goes into a row (a closed “Done · N”, “N checked”): to the
///   row's start, shrinking to [intoScale], fading from 40 % of the way;
/// - [resize]: [child] is laid out at the size of the way (a container that
///   grows from a button); otherwise at [from]'s size, scaled to the
///   target's width.
///
/// [progress] runs 0 → 1 (a spring may pass 1 a little): what makes room or
/// closes up follows it. When it lands, [onLanded] (out of the ticker's
/// call, before the frame is built – what it lands on shows as it goes).
/// Not interactive.
class NoteFlight {
  NoteFlight({
    required TickerProvider vsync,
    required OverlayState overlay,
    required Rect clip,
    required Rect from,
    required Rect? Function() target,
    required Widget Function(BuildContext context, double t) builder,
    required VoidCallback onLanded,
    bool into = false,
    bool resize = false,
    Duration? duration,
    Curve curve = Curves.linear,
  }) : _overlay = overlay,
       _clip = clip,
       _from = from,
       _target = target,
       _builder = builder,
       _onLanded = onLanded,
       _into = into,
       _resize = resize {
    _to = _target() ?? _from;
    _entry = OverlayEntry(builder: _build);
    _overlay.insert(_entry);
    _run = AnimationController.unbounded(vsync: vsync)
      ..addListener(_entry.markNeedsBuild)
      ..addStatusListener((s) {
        if (s == AnimationStatus.completed) scheduleMicrotask(_land);
      });
    unawaited(
      duration == null
          ? _run.animateWith(SpringSimulation(DelveMotion.snappy, 0, 1, 0))
          : _run.animateTo(1, duration: duration, curve: curve),
    );
  }

  /// The size of a thing gone into a row: a dot of it.
  static const double intoScale = 0.4;

  final OverlayState _overlay;
  final Rect _clip;
  final Rect _from;
  final Rect? Function() _target;
  final Widget Function(BuildContext context, double t) _builder;
  final VoidCallback _onLanded;
  final bool _into;
  final bool _resize;
  late Rect _to;
  late final OverlayEntry _entry;
  late final AnimationController _run;
  bool _over = false;

  /// The way, 0 → 1.
  Animation<double> get progress => _run;

  /// Landed or ended.
  bool get over => _over;

  Rect _local(RenderBox box, Rect r) => Rect.fromPoints(
    box.globalToLocal(r.topLeft),
    box.globalToLocal(r.bottomRight),
  );

  Widget _build(BuildContext context) {
    final box = _overlay.context.findRenderObject();
    if (box is! RenderBox || !box.hasSize) return const SizedBox.shrink();
    _to = _target() ?? _to;
    final t = _run.value;
    final w = t.clamp(0.0, 1.0);
    final Rect at;
    var scale = 1.0;
    var opacity = 1.0;
    if (_into) {
      final end = Offset(
        _to.left + DelveTokens.space4,
        _to.center.dy - _from.height * intoScale / 2,
      );
      at = Offset.lerp(_from.topLeft, end, t)! & _from.size;
      scale = 1 + (intoScale - 1) * w;
      opacity = (1 - (t - 0.4) / 0.6).clamp(0.0, 1.0);
    } else if (_resize) {
      at = Rect.lerp(_from, _to, t)!;
    } else {
      at = Offset.lerp(_from.topLeft, _to.topLeft, t)! & _from.size;
      if (_from.width > 0) scale = 1 + (_to.width / _from.width - 1) * w;
    }
    final clip = _local(box, _clip);
    final place = _local(box, at);
    return Positioned.fromRect(
      rect: clip,
      child: IgnorePointer(
        child: ClipRect(
          child: Stack(
            children: [
              Positioned(
                left: place.left - clip.left,
                top: place.top - clip.top,
                width: place.width,
                height: place.height,
                child: Opacity(
                  opacity: opacity,
                  child: Transform.scale(
                    scale: scale,
                    alignment: Alignment.topLeft,
                    child: Material(
                      type: MaterialType.transparency,
                      child: _builder(context, t),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _land() {
    if (_over) return;
    end();
    _onLanded();
  }

  /// Gone at once (it landed, or the page goes).
  void end() {
    if (_over) return;
    _over = true;
    _entry.remove();
    _entry.dispose();
    _run.dispose();
  }
}

/// Where [key]'s box is on the screen (null: not shown).
Rect? globalRectOf(GlobalKey key) {
  final box = key.currentContext?.findRenderObject();
  if (box is! RenderBox || !box.attached || !box.hasSize) return null;
  return box.localToGlobal(Offset.zero) & box.size;
}

/// A strike over a line of text that draws left → right in
/// [DelveNotes.strike] when [struck] turns on, and goes back right → left
/// when it turns off (DS 38 (c), (d)); already struck at the start, it is
/// simply there. [line] is the same text with only its strike showing
/// (transparent letters, `lineThrough`), laid over [child] in the same box.
/// With reduced motion it is there or not at once.
class StrikeReveal extends StatefulWidget {
  const StrikeReveal({
    super.key,
    required this.struck,
    required this.line,
    required this.child,
  });

  final bool struck;
  final Widget line;
  final Widget child;

  @override
  State<StrikeReveal> createState() => _StrikeRevealState();
}

class _StrikeRevealState extends State<StrikeReveal>
    with SingleTickerProviderStateMixin {
  // made in initState: a lazy one would be made (a ticker!) in dispose
  late final AnimationController _drawn;

  @override
  void initState() {
    super.initState();
    _drawn = AnimationController(
      vsync: this,
      duration: DelveNotes.strike,
      value: widget.struck ? 1 : 0,
    );
  }

  @override
  void didUpdateWidget(StrikeReveal old) {
    super.didUpdateWidget(old);
    if (old.struck == widget.struck) return;
    final to = widget.struck ? 1.0 : 0.0;
    if (MediaQuery.maybeDisableAnimationsOf(context) ?? false) {
      _drawn.value = to;
    } else {
      unawaited(_drawn.animateTo(to, curve: DelveTokens.shortCurve));
    }
  }

  @override
  void dispose() {
    _drawn.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Stack(
    children: [
      widget.child,
      Positioned.fill(
        child: IgnorePointer(
          child: AnimatedBuilder(
            animation: _drawn,
            builder: (context, line) => _drawn.value == 0
                ? const SizedBox.shrink()
                : ClipRect(clipper: _LeftPart(_drawn.value), child: line),
            child: widget.line,
          ),
        ),
      ),
    ],
  );
}

/// The left [share] of a box.
class _LeftPart extends CustomClipper<Rect> {
  const _LeftPart(this.share);

  final double share;

  @override
  Rect getClip(Size size) =>
      Rect.fromLTWH(0, 0, size.width * share, size.height);

  @override
  bool shouldReclip(_LeftPart old) => old.share != share;
}
