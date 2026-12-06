import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' show lerpDouble;

import 'package:flutter/material.dart';
import 'package:flutter/physics.dart';
import 'package:flutter/scheduler.dart';

import '../../haptics/haptics.dart';
import '../../l10n/app_localizations.dart';
import '../../theme/delve_theme.dart';

/// The app's pull to refresh (H2a; round 16, M1 · A "Level"), in place of
/// the Material spinner on every list that had one (Ákos 12-06: all 17).
///
/// Pulled down at its top, the list itself follows the finger at 0.55 (past
/// 120 dp of its travel, a quarter of that), and the gap above it shows the
/// context level, 4 × 40, filling with the pull: a `detent` every 12 dp of
/// the list's travel, `thresholdIn` at 72 dp, `thresholdOut` 6 dp back
/// under. Let go past the line, the list springs to a 56 dp hold (gentle)
/// and [onRefresh] runs while a 14 dp run travels up the level, 900 ms a
/// pass; after 4 s the run stops ("still checking · N s"). Done: "N new"
/// for 350 ms ([items] tells what is new) or "up to date" for 700 ms, then
/// the gap closes (gentle) – with a `snap` as it lands, only when something
/// new came. Let go short of the line: back on the snappy spring, no haptic.
///
/// The list moves by its own scroll position, which may go above its top
/// here ([_PullPhysics] under the scroll view's own physics): a finger
/// going back up closes the gap before the list scrolls, as on any list.
/// Reduced motion: the list still follows the finger; the hold and the
/// closing are instant, the level does not run. The haptics stay.
class DelveRefresh extends StatefulWidget {
  const DelveRefresh({
    super.key,
    required this.onRefresh,
    required this.child,
    this.items,
  });

  /// The refresh. `false` from it, or a throw, says it failed ("couldn't
  /// check"); anything else that it went through.
  final Future<Object?> Function() onRefresh;

  /// What the list shows (ids), read before and after the refresh: the
  /// ones that were not there before are new ("2 new"). Null: the page
  /// counts nothing ("up to date").
  final Iterable<Object?> Function()? items;

  final Widget child;

  /// The list follows the finger at this ratio…
  static const double follow = 0.55;

  /// …and past this much of its travel only at [stiff] of that.
  static const double soft = 120;
  static const double stiff = 0.25;

  /// The list's travel (dp) at which a release refreshes.
  static const double threshold = 72;

  /// Back under the line by this much before it disarms (no chatter).
  static const double hysteresis = 6;

  /// A `detent` every this much of the list's travel.
  static const double tooth = 12;

  /// Where the list waits while it loads.
  static const double hold = 56;

  /// The level: [levelWidth] × [levelHeight], [levelGap] above the list.
  static const double levelWidth = 4;
  static const double levelHeight = 40;
  static const double levelGap = 8;

  /// The run that travels up the level while it loads.
  static const double runLength = 14;
  static const Duration run = Duration(milliseconds: 900);

  /// After this the run stops: "still checking · N s".
  static const Duration long = Duration(seconds: 4);

  /// How long the outcome stays before the gap closes.
  static const Duration newShown = Duration(milliseconds: 350);
  static const Duration plainShown = Duration(milliseconds: 700);

  /// The list's travel (dp) for the finger's [travel] past the top.
  static double shown(double travel) {
    if (travel <= 0) return 0;
    final raw = travel * follow;
    return raw <= soft ? raw : soft + (raw - soft) * stiff;
  }

  /// The finger's travel for the list's [offset] (the inverse of [shown]).
  static double travelFor(double offset) {
    if (offset <= 0) return 0;
    final raw = offset <= soft ? offset : soft + (offset - soft) / stiff;
    return raw / follow;
  }

  @override
  State<DelveRefresh> createState() => _DelveRefreshState();
}

/// Where the pull stands.
enum _Phase {
  /// Nothing: the list is a plain list.
  idle,

  /// The finger pulls the list down from its top.
  pull,

  /// Let go short of the line: the list springs back.
  back,

  /// Held at [DelveRefresh.hold] while [DelveRefresh.onRefresh] runs.
  loading,

  /// The outcome shows, still held.
  done,

  /// The gap closes.
  closing,
}

/// How the refresh went.
enum _Outcome { fresh, plain, failed }

/// What the physics asks of the pull: whether a scroll position is the
/// pulled list's, how far it may go above its top, and where it settles
/// when the finger lets go ([settle], the state's).
class _Pull {
  _Pull(this.settle);

  /// The pulled list (depth 0 under [DelveRefresh]); its position may be
  /// replaced, the state stays.
  ScrollableState? scrollable;
  _Phase phase = _Phase.idle;

  /// A finger drags the list.
  bool dragging = false;
  bool reduced = false;

  /// The release (and any settling the list asks for later): where the
  /// list goes from [position], or null when it is not the pull's to say.
  final double? Function(ScrollMetrics position) settle;

  bool owns(ScrollMetrics position) {
    final s = scrollable;
    return s != null &&
        s.mounted &&
        identical(position, s.position) &&
        position.axisDirection == AxisDirection.down;
  }

  /// The finger moves the list above its top (at [DelveRefresh.follow]).
  bool pulls(ScrollMetrics position) =>
      dragging && phase != _Phase.idle && owns(position);

  /// How far above its top the list may go: null – not at all (a plain
  /// list); held while it loads, as far as a finger or a spring takes it
  /// otherwise.
  double? floor(ScrollMetrics position) {
    if (phase == _Phase.idle || !owns(position)) return null;
    if (!dragging && (phase == _Phase.loading || phase == _Phase.done)) {
      return position.minScrollExtent - DelveRefresh.hold;
    }
    return double.negativeInfinity;
  }

  /// The spring that takes the list where [settle] said.
  SpringDescription get spring =>
      phase == _Phase.back ? DelveMotion.snappy : DelveMotion.gentle;
}

/// The pulled list's physics, under the scroll view's own: a plain list
/// (the parent's) unless the pull holds it ([_Pull]).
class _PullPhysics extends ScrollPhysics {
  const _PullPhysics(this.pull, {super.parent});

  final _Pull pull;

  @override
  _PullPhysics applyTo(ScrollPhysics? ancestor) =>
      _PullPhysics(pull, parent: buildParent(ancestor));

  @override
  double applyPhysicsToUserOffset(ScrollMetrics position, double offset) {
    if (!pull.pulls(position)) {
      return super.applyPhysicsToUserOffset(position, offset);
    }
    // the gap above the list's top (negative: the list is scrolled)
    final gap = position.minScrollExtent - position.pixels;
    if (offset > 0) {
      // down: what is left of the list's own scroll goes 1 : 1, the rest
      // opens the gap
      final scrolled = math.max(0.0, -gap);
      if (offset <= scrolled) return offset;
      final open = math.max(0.0, gap);
      return scrolled +
          DelveRefresh.shown(DelveRefresh.travelFor(open) + offset - scrolled) -
          open;
    }
    if (gap <= 0) return super.applyPhysicsToUserOffset(position, offset);
    // up: the gap closes first, at the same ratio; the rest scrolls
    final travel = DelveRefresh.travelFor(gap) + offset;
    if (travel >= 0) return DelveRefresh.shown(travel) - gap;
    return -gap + travel;
  }

  @override
  double applyBoundaryConditions(ScrollMetrics position, double value) {
    final floor = pull.floor(position);
    if (floor == null) return super.applyBoundaryConditions(position, value);
    if (value < floor) {
      return position.pixels <= floor ? value - position.pixels : value - floor;
    }
    // above the top, not past the floor: the gap is the pull's
    if (value < position.minScrollExtent) return 0;
    return super.applyBoundaryConditions(position, value);
  }

  @override
  Simulation? createBallisticSimulation(
    ScrollMetrics position,
    double velocity,
  ) {
    final target = pull.settle(position);
    if (target == null) {
      return super.createBallisticSimulation(position, velocity);
    }
    final tolerance = toleranceFor(position);
    if ((position.pixels - target).abs() < tolerance.distance &&
        velocity.abs() < tolerance.velocity) {
      return null;
    }
    if (pull.reduced) return _Jump(target);
    return _Settle(
      pull.spring,
      position.pixels,
      target,
      velocity,
      tolerance: tolerance,
    );
  }
}

/// A spring that stops where it goes, never past it: past the top a short
/// list's foot is there too, and an overscroll there would stretch it (and
/// play a list end).
class _Settle extends Simulation {
  _Settle(
    SpringDescription spring,
    double start,
    this.end,
    double velocity, {
    required super.tolerance,
  }) : _spring = SpringSimulation(
         spring,
         start,
         end,
         velocity,
         snapToEnd: true,
         tolerance: tolerance,
       ),
       _up = end >= start;

  final SpringSimulation _spring;
  final double end;
  final bool _up;

  bool _past(double x) => _up ? x >= end : x <= end;

  @override
  double x(double time) {
    final x = _spring.x(time);
    return _past(x) ? end : x;
  }

  @override
  double dx(double time) => _past(_spring.x(time)) ? 0 : _spring.dx(time);

  @override
  bool isDone(double time) => _past(_spring.x(time)) || _spring.isDone(time);
}

/// Reduced motion: there at once.
class _Jump extends Simulation {
  _Jump(this.to);

  final double to;

  @override
  double x(double time) => to;

  @override
  double dx(double time) => 0;

  @override
  bool isDone(double time) => true;
}

class _DelveRefreshState extends State<DelveRefresh>
    with SingleTickerProviderStateMixin {
  late final _Pull _pull = _Pull(_settle);

  /// The outcome's time on screen (an animation, so the frames go on and a
  /// test's pumpAndSettle waits for it). Made in initState.
  late final AnimationController _shown;

  /// The gap above the list's top (dp).
  final _gap = ValueNotifier<double>(0);

  /// The phase, the arming or the outcome changed: the level repaints.
  final _look = ValueNotifier<int>(0);

  ScrollBehavior? _base;
  late ScrollBehavior _behavior;
  bool _armed = false;
  int _tooth = 0;
  _Outcome? _outcome;
  int _fresh = 0;
  bool _disposed = false;

  @override
  void initState() {
    super.initState();
    _shown = AnimationController(vsync: this);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // one physics for the list's life: a new one would give the list a new
    // scroll position
    final base = ScrollConfiguration.of(context);
    if (!identical(base, _base)) {
      _base = base;
      _behavior = base.copyWith(
        physics: _PullPhysics(_pull, parent: base.getScrollPhysics(context)),
      );
    }
  }

  @override
  void dispose() {
    _disposed = true;
    _shown.dispose();
    _gap.dispose();
    _look.dispose();
    super.dispose();
  }

  /// The level shows what changed (soon: the physics may ask mid-layout).
  void _repaint() => scheduleMicrotask(() {
    if (!_disposed) _look.value++;
  });

  bool _onScroll(ScrollNotification n) {
    if (n.depth != 0 || n.metrics.axisDirection != AxisDirection.down) {
      return false;
    }
    final scrollable = n.context?.findAncestorStateOfType<ScrollableState>();
    if (scrollable != null) _pull.scrollable = scrollable;
    switch (n) {
      case ScrollStartNotification(:final dragDetails):
        if (dragDetails != null) _dragStart(n.metrics);
      case ScrollUpdateNotification(:final dragDetails):
        _moved(n.metrics, drag: dragDetails != null);
      case ScrollEndNotification():
        _pull.dragging = false;
        _moved(n.metrics, drag: false);
      default:
        break;
    }
    return false;
  }

  /// A new list under the pull, or one that changed its size.
  bool _onMetrics(ScrollMetricsNotification n) {
    if (n.depth != 0 || n.metrics.axisDirection != AxisDirection.down) {
      return false;
    }
    final scrollable = n.context.findAncestorStateOfType<ScrollableState>();
    if (scrollable != null) _pull.scrollable = scrollable;
    _gap.value = _gapOf(n.metrics);
    return false;
  }

  static double _gapOf(ScrollMetrics m) =>
      math.max(0.0, m.minScrollExtent - m.pixels);

  void _dragStart(ScrollMetrics m) {
    _pull.dragging = true;
    final gap = m.minScrollExtent - m.pixels;
    switch (_pull.phase) {
      case _Phase.idle:
        // a pull starts at the top only (as the Material one's did)
        if (m.extentBefore < 0.5) _startPull(0);
      case _Phase.back || _Phase.closing:
        // caught on its way back: the same pull goes on
        if (gap > -0.5) _startPull(math.max(0.0, gap));
      case _Phase.pull || _Phase.loading || _Phase.done:
        break;
    }
  }

  void _startPull(double gap) {
    _pull.phase = _Phase.pull;
    _armed = gap >= DelveRefresh.threshold;
    _tooth = (gap / DelveRefresh.tooth).floor();
    _repaint();
  }

  void _moved(ScrollMetrics m, {required bool drag}) {
    final gap = _gapOf(m);
    _gap.value = gap;
    switch (_pull.phase) {
      case _Phase.pull when drag:
        _teeth(gap);
      case _Phase.closing when gap <= DelveRefresh.hold * 0.004:
        _landed();
      case _Phase.back when !drag && gap == 0:
        _pull.phase = _Phase.idle;
        _repaint();
      default:
        break;
    }
  }

  /// The teeth on the way to the line, the line itself (prototype M1).
  void _teeth(double gap) {
    const line = DelveRefresh.threshold;
    final tooth = (gap / DelveRefresh.tooth).floor();
    if (tooth != _tooth &&
        tooth > 0 &&
        !_armed &&
        gap < line + DelveRefresh.hysteresis) {
      context.haptic(
        HapticRecipe.detent,
        strength: (gap / line).clamp(0.0, 1.0),
      );
    }
    _tooth = tooth;
    if (!_armed && gap >= line) {
      _armed = true;
      context.haptic(HapticRecipe.thresholdIn);
      _repaint();
    } else if (_armed && gap < line - DelveRefresh.hysteresis) {
      _armed = false;
      context.haptic(HapticRecipe.thresholdOut);
      _repaint();
    }
  }

  /// The physics asks where the list goes from [p]: on the release, and
  /// whenever it settles afterwards (a new size, the end of a spring).
  double? _settle(ScrollMetrics p) {
    // a list inside (a row of chips) settles on its own
    if (!_pull.owns(p)) return null;
    _pull.dragging = false;
    if (_pull.phase == _Phase.idle) return null;
    final top = p.minScrollExtent;
    if (p.pixels >= top) {
      // no gap (left on the list's own way): nothing to settle
      switch (_pull.phase) {
        case _Phase.pull || _Phase.back:
          _pull.phase = _Phase.idle;
          _repaint();
        case _Phase.closing:
          _landed();
        case _Phase.idle || _Phase.loading || _Phase.done:
          break;
      }
      return null;
    }
    switch (_pull.phase) {
      case _Phase.pull:
        if (_armed) {
          _pull.phase = _Phase.loading;
          _repaint();
          scheduleMicrotask(_run);
          return top - DelveRefresh.hold;
        }
        _pull.phase = _Phase.back;
        _repaint();
        return top;
      case _Phase.loading || _Phase.done:
        return top - DelveRefresh.hold;
      case _Phase.back || _Phase.closing:
        return top;
      case _Phase.idle:
        return null;
    }
  }

  Future<void> _run() async {
    if (_disposed) return;
    final read = widget.items;
    final before = read == null ? null : {...read()};
    _outcome = null;
    var ok = true;
    try {
      ok = await widget.onRefresh() != false;
    } on Object {
      ok = false;
    }
    if (_disposed) return;
    // what came in is on the list after its next frame
    await SchedulerBinding.instance.endOfFrame;
    if (_disposed || _pull.phase != _Phase.loading) return;
    final after = widget.items;
    _fresh = !ok || before == null || after == null
        ? 0
        : {...after()}.difference(before).length;
    _outcome = !ok
        ? _Outcome.failed
        : _fresh > 0
        ? _Outcome.fresh
        : _Outcome.plain;
    _pull.phase = _Phase.done;
    _look.value++;
    _shown.duration = _outcome == _Outcome.fresh
        ? DelveRefresh.newShown
        : DelveRefresh.plainShown;
    // a stopped one (disposed) never completes: nothing closes then
    unawaited(_shown.forward(from: 0).then((_) => _close()));
  }

  /// The outcome has been seen: the gap closes (now, or when the finger
  /// that holds the list lets go).
  void _close() {
    if (_disposed || _pull.phase != _Phase.done) return;
    final s = _pull.scrollable;
    final p = s != null && s.mounted ? s.position : null;
    if (p == null || !p.hasPixels || p.pixels >= p.minScrollExtent) {
      _pull.phase = _Phase.idle;
      _look.value++;
      return;
    }
    _pull.phase = _Phase.closing;
    _look.value++;
    if (_pull.dragging) return;
    if (p is ScrollPositionWithSingleContext) {
      p.goBallistic(0);
    } else {
      unawaited(
        p.animateTo(
          p.minScrollExtent,
          duration: const Duration(milliseconds: 300),
          curve: Curves.easeOutCubic,
        ),
      );
    }
  }

  /// The list is back at its top: a `snap` if something new came.
  void _landed() {
    if (_pull.phase != _Phase.closing) return;
    _pull.phase = _Phase.idle;
    final feel = _outcome == _Outcome.fresh;
    scheduleMicrotask(() {
      if (_disposed) return;
      _look.value++;
      if (feel && mounted) context.haptic(HapticRecipe.snap, strength: 0.5);
    });
  }

  @override
  Widget build(BuildContext context) {
    _pull.reduced = MediaQuery.disableAnimationsOf(context);
    return Stack(
      fit: StackFit.passthrough,
      children: [
        NotificationListener<ScrollMetricsNotification>(
          onNotification: _onMetrics,
          child: NotificationListener<ScrollNotification>(
            onNotification: _onScroll,
            child: ScrollConfiguration(
              behavior: _behavior,
              child: widget.child,
            ),
          ),
        ),
        ValueListenableBuilder<double>(
          valueListenable: _gap,
          builder: (context, gap, _) => Positioned(
            top: 0,
            left: 0,
            right: 0,
            height: gap,
            child: gap <= 0
                ? const SizedBox.shrink()
                : ValueListenableBuilder<int>(
                    valueListenable: _look,
                    builder: (context, _, _) => _Level(
                      gap: gap,
                      phase: _pull.phase,
                      outcome: _outcome,
                      fresh: _fresh,
                      reduced: _pull.reduced,
                    ),
                  ),
          ),
        ),
      ],
    );
  }
}

/// The level in the gap (M1 · A): centred, [DelveRefresh.levelGap] above
/// the list, the outcome beside it in mono.
class _Level extends StatefulWidget {
  const _Level({
    required this.gap,
    required this.phase,
    required this.outcome,
    required this.fresh,
    required this.reduced,
  });

  final double gap;
  final _Phase phase;
  final _Outcome? outcome;
  final int fresh;
  final bool reduced;

  @override
  State<_Level> createState() => _LevelState();
}

class _LevelState extends State<_Level> with SingleTickerProviderStateMixin {
  // made in initState: a lazy one would be made (a ticker!) in dispose
  late final Ticker _ticker;

  /// Since the load started.
  Duration _elapsed = Duration.zero;

  /// The last words shown, kept while they fade out.
  String _said = '';

  @override
  void initState() {
    super.initState();
    _ticker = createTicker((elapsed) => setState(() => _elapsed = elapsed));
    _sync();
  }

  @override
  void didUpdateWidget(_Level oldWidget) {
    super.didUpdateWidget(oldWidget);
    _sync();
  }

  @override
  void dispose() {
    _ticker.dispose();
    super.dispose();
  }

  /// The clock runs while it loads.
  void _sync() {
    final loading = widget.phase == _Phase.loading;
    if (loading && !_ticker.isActive) {
      _elapsed = Duration.zero;
      unawaited(_ticker.start());
    } else if (!loading && _ticker.isActive) {
      _ticker.stop();
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final cs = context.colors;
    final d = context.delve;
    const height = DelveRefresh.levelHeight;
    final long = _elapsed >= DelveRefresh.long;
    final settled =
        widget.phase == _Phase.done || widget.phase == _Phase.closing;

    // the fill: with the pull; a run while it loads; full when done
    var bottom = 0.0;
    var fill = height * (widget.gap / DelveRefresh.threshold).clamp(0.0, 1.0);
    var color = d.signal;
    var alpha = 1.0;
    if (widget.phase == _Phase.loading) {
      fill = height;
      if (long) {
        alpha = 0.55;
      } else if (!widget.reduced) {
        final us = DelveRefresh.run.inMicroseconds;
        final t = (_elapsed.inMicroseconds % us) / us;
        fill = DelveRefresh.runLength;
        bottom = lerpDouble(-DelveRefresh.runLength, height, t)!;
      }
    } else if (settled) {
      fill = height;
      if (widget.outcome != _Outcome.fresh) color = cs.outline;
    }

    final words = switch (widget.phase) {
      _Phase.loading when long => l.refreshStillChecking(_elapsed.inSeconds),
      _Phase.done || _Phase.closing => switch (widget.outcome) {
        _Outcome.fresh => l.refreshNew(widget.fresh),
        _Outcome.plain => l.refreshUpToDate,
        _Outcome.failed => l.refreshFailed,
        null => null,
      },
      _ => null,
    };
    if (words != null) _said = words;

    final radius = BorderRadius.circular(DelveRefresh.levelWidth / 2);
    final opacity = widget.reduced
        ? (widget.gap > 4 ? 1.0 : 0.0)
        : (widget.gap / 20).clamp(0.0, 1.0);
    return IgnorePointer(
      child: ClipRect(
        child: Opacity(
          opacity: opacity,
          child: LayoutBuilder(
            builder: (context, c) {
              final mid = c.maxWidth / 2;
              return Stack(
                children: [
                  Positioned(
                    left: mid - DelveRefresh.levelWidth / 2,
                    bottom: DelveRefresh.levelGap,
                    width: DelveRefresh.levelWidth,
                    height: height,
                    child: ClipRRect(
                      key: const Key('refresh.level'),
                      borderRadius: radius,
                      child: Stack(
                        children: [
                          Positioned.fill(
                            child: ColoredBox(
                              color: cs.surfaceContainerHighest,
                            ),
                          ),
                          Positioned(
                            left: 0,
                            right: 0,
                            bottom: bottom,
                            height: fill,
                            child: DecoratedBox(
                              key: const Key('refresh.level.fill'),
                              decoration: BoxDecoration(
                                color: color.withValues(alpha: alpha),
                                borderRadius: radius,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  Positioned(
                    left:
                        mid + DelveRefresh.levelWidth / 2 + DelveTokens.space3,
                    right: DelveTokens.space2,
                    bottom: DelveRefresh.levelGap,
                    height: height,
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: AnimatedOpacity(
                        opacity: words == null ? 0 : 1,
                        duration: widget.reduced
                            ? Duration.zero
                            : const Duration(milliseconds: 120),
                        child: Text(
                          _said,
                          key: const Key('refresh.text'),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: DelveText.monoSmall.copyWith(
                            color: cs.onSurfaceVariant,
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}
