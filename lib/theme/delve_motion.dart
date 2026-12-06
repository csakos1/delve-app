import 'dart:math' as math;

import 'package:flutter/physics.dart';

/// The shared motion (round 16, Part 1): S2 · Lively's three springs and
/// S1's shake (Ákos 12-06). Mass 1; stiffness / damping as in
/// [SpringDescription].
///
/// - [snappy]: switches, presses, chips (ζ 0.80, settles in ~165 ms);
/// - [bouncy]: arrivals, things landing (ζ 0.55, ~257 ms, 12 % over);
/// - [gentle]: sheets, transitions, lists (ζ 0.92, ~302 ms).
///
/// A spring's haptic fires when it lands ([SpringLanding]).
abstract final class DelveMotion {
  static const SpringDescription snappy = SpringDescription(
    mass: 1,
    stiffness: 1340,
    damping: 58.5,
  );
  static const SpringDescription bouncy = SpringDescription(
    mass: 1,
    stiffness: 1080,
    damping: 36,
  );
  static const SpringDescription gentle = SpringDescription(
    mass: 1,
    stiffness: 330,
    damping: 33.5,
  );

  /// The shake of a "no" (S1): 6 dp, two swings, 240 ms.
  static const double shakeAmplitude = 6;
  static const int shakeCycles = 2;
  static const Duration shakeDuration = Duration(milliseconds: 240);

  /// The shake's offset (dp, horizontal) at [t] (0…1 of [shakeDuration]):
  /// A · sin(2π · n · t) · (1 − t).
  static double shake(double t) {
    final p = t.clamp(0.0, 1.0);
    return shakeAmplitude * math.sin(2 * math.pi * shakeCycles * p) * (1 - p);
  }

  /// How far [spring] swings past its target, as a share of the distance
  /// (from rest): e^(−ζπ / √(1 − ζ²)); 0 when it does not swing (ζ ≥ 1).
  static double overshoot(SpringDescription spring) {
    final zeta =
        spring.damping / (2 * math.sqrt(spring.mass * spring.stiffness));
    if (zeta >= 1) return 0;
    return math.exp(-zeta * math.pi / math.sqrt(1 - zeta * zeta));
  }

  /// Whether [spring] visibly swings past its target (1 % or more): its
  /// haptic waits for the peak; otherwise it fires on arrival (gentle).
  static bool swings(SpringDescription spring) => overshoot(spring) >= 0.01;

  /// The highest speed (per s) of [spring] on a run of [distance] from rest:
  /// the reference that turns a run's speed into a haptic's strength.
  static double peakSpeed(SpringDescription spring, double distance) {
    final sim = SpringSimulation(spring, 0, distance, 0);
    var peak = 0.0;
    for (var ms = 1; ms <= 1000; ms++) {
      final v = sim.dx(ms / 1000).abs();
      if (v > peak) peak = v;
    }
    return peak;
  }
}

/// When a spring's run "lands" (round 16): at its first overshoot peak –
/// the first moment after crossing the target at which the velocity turns –
/// or, for a spring that does not swing, on arrival (within 0.4 % of the
/// distance). Fed one sample a frame; tells the landing once per run, with
/// the run's highest speed (for `snap(v)`).
class SpringLanding {
  /// The run being watched (a new value starts a new run).
  Object? _run;
  double _sign = 0;
  double _distance = 0;
  double _peak = 0;
  bool _crossed = false;
  bool _waiting = false;

  /// The highest speed of the last run that landed.
  double lastPeak = 0;

  /// One frame of [run]: the spring at [value] moving at [velocity] toward
  /// [target]; [done] when it has settled. The run's highest speed when it
  /// lands at this frame, null otherwise.
  double? sample({
    required Object run,
    required double value,
    required double velocity,
    required double target,
    required bool swings,
    bool done = false,
  }) {
    final off = value - target;
    if (run != _run) {
      _run = run;
      _distance = off.abs();
      _sign = off.sign;
      _peak = velocity.abs();
      _crossed = false;
      // a run that starts where it ends never lands
      _waiting = _distance > 1e-6;
      if (!_waiting) return null;
    }
    if (!_waiting) return null;
    if (velocity.abs() > _peak) _peak = velocity.abs();
    var landed = false;
    if (swings) {
      if (!_crossed && off.sign != _sign && off != 0) _crossed = true;
      // past the target, the velocity turns back toward it: the peak
      if (_crossed && velocity * _sign >= 0) landed = true;
    } else if (off.abs() <= 0.004 * _distance) {
      landed = true;
    }
    // it settled without a visible swing: it landed all the same
    if (done) landed = true;
    if (!landed) return null;
    _waiting = false;
    return lastPeak = _peak;
  }

  /// Forgets the run (it was replaced without a frame, or jumped).
  void reset() {
    _run = null;
    _waiting = false;
  }
}
