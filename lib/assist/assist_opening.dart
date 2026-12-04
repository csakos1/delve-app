import 'dart:math' as math;
import 'dart:ui' show Offset, Size, lerpDouble;

import 'package:flutter/animation.dart';
import 'package:flutter/foundation.dart';

import '../theme/delve_assistant.dart';

/// Where the opening stands at one moment ([AssistOpening.at]).
@immutable
class OpeningFrame {
  const OpeningFrame({
    required this.disc,
    required this.discScale,
    required this.discOpacity,
    required this.pillShown,
    required this.pillWidth,
    required this.pillShift,
    required this.contents,
    required this.micScale,
    required this.micOpacity,
    required this.chips,
    required this.scrimAlpha,
    required this.scrimRadius,
  });

  /// The end: everything in its place, the dim even.
  static const done = OpeningFrame(
    disc: Offset.zero,
    discScale: 1,
    discOpacity: 0,
    pillShown: true,
    pillWidth: 1,
    pillShift: Offset.zero,
    contents: 1,
    micScale: 1,
    micOpacity: 1,
    chips: 1,
    scrimAlpha: 1,
    scrimRadius: double.infinity,
  );

  /// The disc's centre, its scale (1: the pill's height) and opacity; it is
  /// drawn until the pill takes over ([pillShown]).
  final Offset disc;
  final double discScale;
  final double discOpacity;

  /// The pill shows from the landing on: its width 0 → 1 (64 dp → the full
  /// width) from its left end, which follows the disc while it still
  /// bounces ([pillShift] from its place).
  final bool pillShown;
  final double pillWidth;
  final Offset pillShift;

  /// The pill's contents, the microphone's disc, the chips above the pill.
  final double contents;
  final double micScale;
  final double micOpacity;
  final double chips;

  /// The dim: its opacity (× the scrim's) and the outer edge of its front
  /// around the power button (infinite: even).
  final double scrimAlpha;
  final double scrimRadius;
}

/// The assistant's opening (Ákos, 12-04) as a function of the time since
/// the window's first frame – the “Opening” values of [DelveAssistant].
class AssistOpening {
  AssistOpening({
    Duration appear = DelveAssistant.openAppear,
    Duration flight = DelveAssistant.openFlight,
    Duration settle = DelveAssistant.openSettle,
    this.arc = DelveAssistant.openArc,
    double bounce = DelveAssistant.openBounce,
    Duration pill = DelveAssistant.openPill,
    Duration chips = DelveAssistant.openChips,
  }) : appearMs = appear.inMicroseconds / 1000,
       flightMs = flight.inMicroseconds / 1000,
       settleMs = settle.inMicroseconds / 1000,
       pillMs = pill.inMicroseconds / 1000,
       chipsMs = chips.inMicroseconds / 1000,
       overshootDp = 4 + 17 * bounce.clamp(0.0, 1.0),
       _zeta = 1 - 0.55 * bounce.clamp(0.0, 1.0) {
    // the spring's stiffness from when it first reaches the end (let go at
    // rest: (π − atan(√(1−ζ²)/ζ)) / ω_d; critically damped: 97 % there)
    final seconds = flightMs / 1000;
    final z = _zeta;
    _omega = z >= 0.999
        ? 5.6 / seconds
        : (math.pi - math.atan(math.sqrt(1 - z * z) / z)) /
              seconds /
              math.sqrt(1 - z * z);
    // a little thrown: the first 10 % in ~40 ms, not ~50
    _v0 = 0.13 * _omega;
    var land = -1.0;
    var top = 1.0;
    for (var ms = 0.0; ms <= flightMs + settleMs; ms += 1) {
      final p = _spring(ms);
      if (p > top) top = p;
      if (land < 0 && p >= 0.97) land = ms;
    }
    landMs = land < 0 ? flightMs : land;
    _overshoot = top - 1;
  }

  static final standard = AssistOpening();

  final double appearMs;
  final double flightMs;
  final double settleMs;
  final double pillMs;
  final double chipsMs;
  final double arc;

  /// How far the disc goes past the pill's end at most, dp.
  final double overshootDp;

  /// From the jump: the disc is at the pill's end (97 % of the way).
  late final double landMs;

  final double _zeta;
  late final double _omega;
  late final double _v0;
  late final double _overshoot;

  /// The disc has landed: the pill starts to open.
  double get pillStartMs => appearMs + landMs;

  /// The pill has opened (Listen when opened starts listening).
  double get openedMs => pillStartMs + pillMs;
  Duration get opened => Duration(microseconds: (openedMs * 1000).round());

  /// The end: the chips are in, and the disc – the pill's left end – has
  /// stopped bouncing.
  double get totalMs =>
      math.max(openedMs + chipsMs, appearMs + flightMs + settleMs);
  Duration get total => Duration(microseconds: (totalMs * 1000).round());

  /// The pill's width alone (where a closing during the opening starts).
  double pillWidthAt(double ms) => ms >= totalMs
      ? 1
      : Curves.easeOutCubic.transform(
          ((ms - pillStartMs) / pillMs).clamp(0.0, 1.0),
        );

  /// The opening [ms] after the first frame, for a disc that grows with its
  /// centre on [start] (just off the edge at the power button, [button]),
  /// and lands with it on [target] (the pill's left end), on a screen of
  /// [size]; the dim spreads from [button].
  OpeningFrame at(
    double ms, {
    required Offset button,
    required Offset start,
    required Offset target,
    required Size size,
  }) {
    if (ms >= totalMs) return OpeningFrame.done;
    const half = DelveAssistant.pillHeight / 2;
    final fade = (ms / (0.6 * appearMs)).clamp(0.0, 1.0);
    // the front is measured from the disc's start: it never draws back
    // while the disc passes over the button's point
    final lead = (start - button).distance;
    final bend = _bend(start, target);

    // the disc: it grows out of the edge at the button, then jumps
    final u = ms - appearMs;
    var centre = start;
    var scale =
        0.2 +
        0.8 * Curves.easeOutCubic.transform((ms / appearMs).clamp(0.0, 1.0));
    if (u >= 0) {
      // past the end it goes on the way it lands, at twice the last leg
      final speed = 2 * (target - bend).distance;
      centre = _path(_travel(u, speed), start, bend, target);
      final pop = (u / (0.4 * flightMs)).clamp(0.0, 1.0);
      scale = 1 + DelveAssistant.openPop * math.sin(math.pi * pop);
    }

    // the dim: its front goes with the disc, then over the rest
    const feather = DelveAssistant.scrimFeather;
    final far = _farthest(button, size) + feather;
    var radius = (centre - start).distance + lead + half * scale + feather / 2;
    if (u >= landMs) {
      final landed = (target - start).distance + lead + half + feather / 2;
      final rest = (u - landMs) / DelveAssistant.scrimFinish.inMilliseconds;
      radius = math.max(
        radius,
        lerpDouble(
          landed,
          far,
          Curves.easeOutCubic.transform(rest.clamp(0.0, 1.0)),
        )!,
      );
    }
    if (radius >= far) radius = double.infinity;

    // the pill out of the landed disc, the microphone at its right end
    final p = ms - pillStartMs;
    final shown = p >= 0;
    final width = shown
        ? Curves.easeOutCubic.transform((p / pillMs).clamp(0.0, 1.0))
        : 0.0;
    final mic = p - 0.7 * pillMs;
    return OpeningFrame(
      disc: centre,
      discScale: scale,
      discOpacity: fade,
      pillShown: shown,
      pillWidth: width,
      pillShift: shown ? centre - target : Offset.zero,
      contents: ((width - 0.55) / 0.35).clamp(0.0, 1.0),
      micScale:
          0.6 + 0.4 * Curves.easeOutBack.transform((mic / 140).clamp(0.0, 1.0)),
      micOpacity: (mic / 80).clamp(0.0, 1.0),
      chips: ((p - 0.85 * pillMs) / chipsMs).clamp(0.0, 1.0),
      scrimAlpha: fade,
      scrimRadius: radius,
    );
  }

  /// The spring from 0 to 1, [ms] after the jump: a quick start (the disc
  /// is thrown), then it settles around 1.
  double _spring(double ms) {
    final t = ms / 1000;
    final z = _zeta;
    final w = _omega;
    if (z >= 0.999) return 1 - math.exp(-w * t) * (1 + (w - _v0) * t);
    final wd = w * math.sqrt(1 - z * z);
    return 1 -
        math.exp(-z * w * t) *
            (math.cos(wd * t) + (z * w - _v0) / wd * math.sin(wd * t));
  }

  /// How far along the way the disc is, [ms] after the jump: past the end
  /// by [overshootDp] at most ([speed]: dp per unit of the way there), and
  /// exactly there once it has settled.
  double _travel(double ms, double speed) {
    final end = flightMs + settleMs;
    if (ms >= end) return 1;
    var p = _spring(ms);
    if (p > 1 && _overshoot > 0.0005 && speed > 0) {
      p = 1 + (p - 1) / _overshoot * overshootDp / speed;
    }
    // the settling's last 40 % eases into the end
    final settle = (ms - (end - 0.4 * settleMs)) / (0.4 * settleMs);
    return lerpDouble(
      p,
      1,
      Curves.easeInOut.transform(settle.clamp(0.0, 1.0)),
    )!;
  }

  /// The way's control point: towards the corner of the button's height
  /// and the end's side ([arc] > 0: leftwards first) or of the end's height
  /// and the button's side (< 0: down first).
  Offset _bend(Offset from, Offset to) {
    final mid = (from + to) / 2;
    final corner = arc >= 0 ? Offset(to.dx, from.dy) : Offset(from.dx, to.dy);
    return mid + (corner - mid) * arc.abs();
  }

  /// The way: a quadratic curve through [bend]'s pull; past 1 it goes on
  /// the way it lands.
  static Offset _path(double p, Offset from, Offset bend, Offset to) {
    final q = 1 - p;
    return from * (q * q) + bend * (2 * q * p) + to * (p * p);
  }

  static double _farthest(Offset p, Size size) => [
    Offset.zero,
    Offset(size.width, 0),
    Offset(0, size.height),
    Offset(size.width, size.height),
  ].map((c) => (c - p).distance).reduce(math.max);
}
