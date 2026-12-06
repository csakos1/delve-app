import 'dart:math' as math;

import 'package:flutter/physics.dart';
import 'package:flutter/widgets.dart';

import '../../theme/delve_motion.dart';
import '../../theme/delve_nav_bar.dart';

/// One spring of the bottom bar: a [SpringSimulation] from where it was,
/// retargeted from its current value and velocity (so every change is
/// interruptible). Time is in seconds on the bar's own clock.
///
/// It is done once its swing can no longer leave the tolerance: the
/// envelope of the (underdamped) motion, not the momentary value, which
/// passes through the target on every swing.
class NavSpring {
  NavSpring(this.spring, double value, {Tolerance? tolerance})
    : _to = value,
      _tolerance = tolerance ?? _unitTolerance;

  /// For values in dp (the bar's edges): settled within 0.1 dp.
  static const dpTolerance = Tolerance(distance: 0.1, velocity: 2);
  static const _unitTolerance = Tolerance(distance: 0.002, velocity: 0.05);

  final SpringDescription spring;
  final Tolerance _tolerance;
  double _t0 = 0;
  double _to;
  SpringSimulation? _sim;
  double? _nextAt;
  double _next = 0;

  /// The swing's envelope: amplitude · e^(decay · t); with [_omega] the
  /// velocity's.
  double _amplitude = 0;
  double _decay = 0;
  double _omega = 0;
  bool _swings = false;

  /// The current run (each start is a new one: [SpringLanding] watches it).
  int _run = 0;
  int get run => _run;

  /// Whether this spring swings past its target.
  bool get swings => DelveMotion.swings(spring);

  /// Where it is going (the delayed target, while one waits).
  double get target => _nextAt == null ? _to : _next;

  double value(double t) {
    final sim = _sim;
    if (sim == null || _isDone(t)) return _to;
    return sim.x(t - _t0);
  }

  double velocity(double t) {
    final sim = _sim;
    if (sim == null || _isDone(t)) return 0;
    return sim.dx(t - _t0);
  }

  bool _isDone(double t) {
    final sim = _sim;
    if (sim == null) return true;
    final dt = t - _t0;
    if (!_swings) return sim.isDone(dt);
    final a = _amplitude * math.exp(_decay * dt);
    return a <= _tolerance.distance && a * _omega <= _tolerance.velocity;
  }

  /// Heads for [to] at [t] (after [delay]: until then it keeps its course),
  /// [kick] added to its velocity.
  void aim(double t, double to, {double delay = 0, double kick = 0}) {
    if (delay > 0) {
      _nextAt = t + delay;
      _next = to;
      return;
    }
    _nextAt = null;
    _start(t, to, kick);
  }

  /// At [value] at once, at rest.
  void jump(double value) {
    _sim = null;
    _nextAt = null;
    _to = value;
  }

  /// Starts a delayed target whose time has come.
  void advance(double t) {
    final at = _nextAt;
    if (at == null || t < at) return;
    _nextAt = null;
    _start(at, _next, 0);
  }

  bool done(double t) => _nextAt == null && _isDone(t);

  void _start(double t, double to, double kick) {
    _run++;
    final x = value(t);
    final v = velocity(t) + kick;
    _t0 = t;
    _to = to;
    _sim = SpringSimulation(spring, x, to, v, tolerance: _tolerance);
    final m = spring.mass;
    final k = spring.stiffness;
    final c = spring.damping;
    final disc = 4 * m * k - c * c;
    _swings = disc > 0;
    if (_swings) {
      // x(t) − to = e^(rt) (c1 cos wt + c2 sin wt), as SpringSimulation
      final w = math.sqrt(disc) / (2 * m);
      final r = -c / (2 * m);
      final c1 = x - to;
      final c2 = (v - r * c1) / w;
      _amplitude = math.sqrt(c1 * c1 + c2 * c2);
      _decay = r;
      _omega = math.sqrt(k / m);
    }
  }
}

enum NavLandingKind { capsule, button }

/// Something of the bar landed: the haptic's moment ([NavMotion.landings]);
/// [strength] 0–1 from the run's speed.
@immutable
class NavLanding {
  const NavLanding(this.kind, this.strength);

  final NavLandingKind kind;
  final double strength;

  @override
  bool operator ==(Object other) =>
      other is NavLanding && other.kind == kind && other.strength == strength;

  @override
  int get hashCode => Object.hash(kind, strength);

  @override
  String toString() => 'NavLanding(${kind.name}, $strength)';
}

/// The bar's state at one moment (dp from the screen's left; [capsule] in
/// item units).
@immutable
class NavPose {
  const NavPose({
    required this.left,
    required this.right,
    required this.rightVelocity,
    required this.e,
    required this.eVelocity,
    required this.capsule,
    required this.capsuleVelocity,
    required this.beat,
    required this.iconIn,
    required this.swap,
    required this.fade,
    required this.leaving,
  });

  final double left;
  final double right;
  final double rightVelocity;

  /// The button: 0 behind the bar's right end, 1 out (it overshoots both).
  final double e;
  final double eVelocity;
  final double capsule;
  final double capsuleVelocity;

  /// The button's beat (rest 1) and the new icon's spring (0 → 1).
  final double beat;
  final double iconIn;

  /// Seconds since the button's icon swapped; null when no swap is under
  /// way.
  final double? swap;

  /// Reduced motion: the button's opacity while it fades; null otherwise.
  final double? fade;

  /// The button is on its way out (it takes no taps).
  final bool leaving;
}

/// The bottom bar's motion (N2 · Float, playful): the bar's two edges, the
/// button, the capsule and the button's beat, each a [NavSpring]. A pure
/// model: [go] and [press] change targets at a time, [at] tells where
/// everything is at a time; the widget only paints it.
class NavMotion {
  NavMotion({
    required int index,
    required bool button,
    required double left,
    required double right,
  }) : _index = index,
       _button = button,
       _left = NavSpring(
         DelveNavBar.barLeftSpring,
         left,
         tolerance: NavSpring.dpTolerance,
       ),
       _right = NavSpring(
         DelveNavBar.barRightSpring,
         right,
         tolerance: NavSpring.dpTolerance,
       ),
       _e = NavSpring(DelveNavBar.buttonSpring, button ? 1 : 0),
       _c = NavSpring(DelveNavBar.capsuleSpring, index.toDouble()),
       _beat = NavSpring(DelveNavBar.beatSpring, 1),
       _iconIn = NavSpring(DelveNavBar.beatSpring, 1);

  static double _s(Duration d) => d.inMicroseconds / 1e6;

  /// How long an icon swap shows (then the old icon is gone for good).
  static const swapTime = 0.4;

  final NavSpring _left;
  final NavSpring _right;
  final NavSpring _e;
  final NavSpring _c;
  final NavSpring _beat;
  final NavSpring _iconIn;
  int _index;
  bool _button;
  double? _swapAt;
  double? _fadeAt;
  bool _fadeIn = false;

  final _capsuleLands = SpringLanding();
  final _buttonLands = SpringLanding();

  /// Landings told by a change without motion (reduced), not yet taken.
  final _pending = <NavLanding>[];

  /// The button's highest speed on a plain run out (0 → 1): its `snap` at
  /// full strength.
  static final double _buttonRef = DelveMotion.peakSpeed(
    DelveNavBar.buttonSpring,
    1,
  );

  int get index => _index;
  bool get button => _button;
  List<NavSpring> get _all => [_left, _right, _e, _c, _beat, _iconIn];

  /// To item [index], with or without the button; [left] / [right] are the
  /// bar's edges there, [swapIcon] whether the button's icon changes (with
  /// → with). [reduced]: the end at once, the button fading in place.
  void go(
    double t,
    int index, {
    required bool button,
    required double left,
    required double right,
    bool swapIcon = false,
    bool reduced = false,
  }) {
    final was = _button;
    final moved = _index != index;
    _index = index;
    _button = button;
    if (reduced) {
      // no motion, the same events: the capsule is there, the button out
      _capsuleLands.reset();
      _buttonLands.reset();
      if (moved) _pending.add(const NavLanding(NavLandingKind.capsule, 1));
      if (!was && button) {
        _pending.add(const NavLanding(NavLandingKind.button, 1));
      }
      _left.jump(left);
      _right.jump(right);
      _e.jump(button ? 1 : 0);
      _c.jump(index.toDouble());
      _beat.jump(1);
      _iconIn.jump(1);
      _swapAt = null;
      if (was != button) {
        _fadeAt = t;
        _fadeIn = button;
      }
      return;
    }
    _c.aim(t, index.toDouble());
    if (!was && button) {
      _swapAt = null;
      _iconIn.jump(1);
      _left.aim(t, left);
      _right.aim(t, right);
      _e.aim(t, 1, delay: _s(DelveNavBar.buttonDelayOut));
    } else if (was && !button) {
      _e.aim(t, 0, kick: DelveNavBar.buttonWindUp);
      _left.aim(t, left, delay: _s(DelveNavBar.barDelayIn));
      _right.aim(t, right, delay: _s(DelveNavBar.barDelayIn));
    } else {
      _left.aim(t, left);
      _right.aim(t, right);
      if (button) {
        _e.aim(t, 1);
        if (swapIcon) {
          _swapAt = t;
          _beat.aim(t, 1, kick: DelveNavBar.beatKick);
          _iconIn.jump(0);
          _iconIn.aim(t, 1, delay: _s(DelveNavBar.iconInDelay));
        }
      }
    }
  }

  /// The bar's edges move to [left] / [right] at once (the screen's width
  /// changed).
  void place(double left, double right) {
    _left.jump(left);
    _right.jump(right);
  }

  /// The button was pressed: its beat.
  void press(double t, {bool reduced = false}) {
    if (!reduced) _beat.aim(t, 1, kick: DelveNavBar.beatKick);
  }

  /// What landed since the last call, at frame [t]: the capsule on its
  /// item (`segment`), the button out of the bar (`snap`, with the run's
  /// speed). Leaving and the beat tell nothing.
  List<NavLanding> landings(double t) {
    for (final s in _all) {
      s.advance(t);
    }
    final out = [..._pending];
    _pending.clear();
    final c = _capsuleLands.sample(
      run: _c.run,
      value: _c.value(t),
      velocity: _c.velocity(t),
      target: _c.target,
      swings: _c.swings,
      done: _c.done(t),
    );
    if (c != null) out.add(const NavLanding(NavLandingKind.capsule, 1));
    // only a run out: the button tucking in is not an arrival
    if (_e.target == 1) {
      final e = _buttonLands.sample(
        run: _e.run,
        value: _e.value(t),
        velocity: _e.velocity(t),
        target: 1,
        swings: _e.swings,
        done: _e.done(t),
      );
      if (e != null) {
        out.add(
          NavLanding(NavLandingKind.button, (e / _buttonRef).clamp(0.0, 1.0)),
        );
      }
    } else {
      _buttonLands.reset();
    }
    return out;
  }

  NavPose at(double t) {
    for (final s in _all) {
      s.advance(t);
    }
    final swap = _swapAt;
    final fade = _fadeAt;
    double? opacity;
    if (fade != null) {
      final f = ((t - fade) / _s(DelveNavBar.reducedFade)).clamp(0.0, 1.0);
      opacity = f >= 1 ? null : (_fadeIn ? f : 1 - f);
    }
    return NavPose(
      left: _left.value(t),
      right: _right.value(t),
      rightVelocity: _right.velocity(t),
      e: _e.value(t),
      eVelocity: _e.velocity(t),
      capsule: _c.value(t),
      capsuleVelocity: _c.velocity(t),
      beat: _beat.value(t),
      iconIn: _iconIn.value(t),
      swap: swap == null || t - swap >= swapTime ? null : t - swap,
      fade: opacity,
      leaving: _e.target == 0,
    );
  }

  /// Nothing moves any more after [t].
  bool settled(double t) {
    for (final s in _all) {
      s.advance(t);
    }
    final swap = _swapAt;
    final fade = _fadeAt;
    return _all.every((s) => s.done(t)) &&
        (swap == null || t - swap >= swapTime) &&
        (fade == null || t - fade >= _s(DelveNavBar.reducedFade));
  }
}

/// The capsule's left edge and width inside the bar's padding box (x from
/// the first item's left) for the spring's value [c] and velocity [vc]:
/// between the two neighbouring items, lengthened along its travel while it
/// moves, kept inside [inner].
({double left, double width}) navCapsule(
  double c,
  double vc,
  List<double> widths,
  double inner,
) {
  final n = widths.length;
  final xs = <double>[];
  var acc = 0.0;
  for (final w in widths) {
    xs.add(acc);
    acc += w;
  }
  final i0 = c.floor().clamp(0, n - 1);
  final i1 = (i0 + 1).clamp(0, n - 1);
  final f = c - i0;
  final x = i0 == i1 ? xs[i0] + widths[i0] * f : xs[i0] + (xs[i1] - xs[i0]) * f;
  final w = widths[i0] + (widths[i1] - widths[i0]) * f.clamp(0.0, 1.0);
  final mean = inner / n;
  final stretch =
      (vc.abs() * mean / DelveNavBar.capsuleStretchDivisor).clamp(
        0.0,
        DelveNavBar.capsuleStretchMax,
      ) *
      mean;
  final l = (x - stretch / 2).clamp(0.0, inner);
  final r = (x + w + stretch / 2).clamp(0.0, inner);
  final width = r - l < DelveNavBar.capsuleMinWidth
      ? DelveNavBar.capsuleMinWidth
      : r - l;
  return (left: l, width: width);
}

/// How much an item shows as the active one (0…1) for the capsule at [c].
double navItemActive(double c, int i) =>
    (1.5 - 2 * (c - i).abs()).clamp(0.0, 1.0);
