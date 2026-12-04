import 'package:delve/assist/assist_opening.dart';
import 'package:delve/theme/delve_assistant.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  // the Pixel 9 Pro XL in portrait, as the assistant's tests
  const size = Size(448, 998);
  final button = DelveAssistant.powerButton(size, 0);
  final start = DelveAssistant.discStart(size, 0);
  const target = Offset(
    DelveAssistant.sideMargin + DelveAssistant.pillHeight / 2,
    998 - DelveAssistant.sideMargin - DelveAssistant.pillHeight / 2,
  );
  final o = AssistOpening.standard;
  OpeningFrame at(double ms) =>
      o.at(ms, button: button, start: start, target: target, size: size);

  test('the power button: 890 px of 2992 down the right edge, turned with '
      'the screen', () {
    const y = DelveAssistant.powerButtonY;
    expect(y, 890 / 2992);
    expect(button, const Offset(448, y * 998));
    const wide = Size(998, 448);
    expect(DelveAssistant.powerButton(wide, 1), const Offset(y * 998, 0));
    expect(DelveAssistant.powerButton(size, 2), const Offset(0, (1 - y) * 998));
    expect(
      DelveAssistant.powerButton(wide, 3),
      const Offset((1 - y) * 998, 448),
    );
  });

  test('a third of the disc shows at the button: its centre is off the '
      'edge, outwards whichever way the screen is turned', () {
    const off = (0.5 - 1 / 3) * DelveAssistant.pillHeight;
    expect(start, button.translate(off, 0));
    expect(
      start.dx - DelveAssistant.pillHeight / 2,
      closeTo(448 - 64 / 3, 1e-9),
    );
    const wide = Size(998, 448);
    expect(
      DelveAssistant.discStart(wide, 1),
      DelveAssistant.powerButton(wide, 1).translate(0, -off),
    );
    expect(
      DelveAssistant.discStart(size, 2),
      DelveAssistant.powerButton(size, 2).translate(-off, 0),
    );
    expect(
      DelveAssistant.discStart(wide, 3),
      DelveAssistant.powerButton(wide, 3).translate(0, off),
    );
  });

  test('the times: it grows 140 ms, lands 220 ms after the jump, the pill '
      'opens in 140 ms, the chips in 120 – 620 ms; the bounce is over by '
      'then', () {
    expect(o.appearMs, 140);
    expect(o.landMs, 220);
    expect(o.pillStartMs, 360);
    expect(o.openedMs, 500);
    expect(o.totalMs, 620);
    expect(o.totalMs, greaterThanOrEqualTo(o.appearMs + 220 + 200));
    expect(o.total.inMilliseconds, o.totalMs.round());
  });

  test('the jump can be followed: under 0.6 of the disc a frame at 120 Hz '
      '(at 66 dp, more than the disc, it looked as if it just appeared)', () {
    var last = at(o.appearMs).disc;
    var most = 0.0;
    for (var ms = o.appearMs; ms < o.totalMs; ms += 1000 / 120) {
      final d = at(ms).disc;
      if ((d - last).distance > most) most = (d - last).distance;
      last = d;
    }
    expect(most, lessThan(0.6 * DelveAssistant.pillHeight));
    expect(most, greaterThan(10));
  });

  test('at first nothing shows; the disc grows at the button, then leaves '
      'it', () {
    final first = at(0);
    expect(first.discOpacity, 0);
    expect(first.scrimAlpha, 0);
    expect(first.pillShown, isFalse);
    expect(first.disc, start);
    var last = 0.0;
    for (var ms = 0.0; ms <= o.appearMs; ms += 10) {
      final f = at(ms);
      expect(f.disc, start);
      expect(f.discScale, greaterThanOrEqualTo(last));
      expect(f.discScale, lessThanOrEqualTo(1));
      last = f.discScale;
    }
    expect(at(o.appearMs).discScale, 1);
    expect(at(o.appearMs + 20).disc.dx, lessThan(start.dx - 5));
  });

  test('the way: bent above the straight line, at the pill\'s end at the '
      'landing, past it by 14 dp, exactly there at the end', () {
    final distance = (target - start).distance;
    final mid = at(o.appearMs + 150).disc;
    final chord =
        start.dy +
        (start.dx - mid.dx) / (start.dx - target.dx) * (target.dy - start.dy);
    expect(mid.dy, lessThan(chord - 50));
    expect(distance, greaterThan(700));
    expect(at(o.pillStartMs).disc, target);
    var past = 0.0;
    for (var ms = o.pillStartMs + 1; ms < o.totalMs; ms += 1) {
      final d = at(ms).disc;
      // beyond the end: further down or further left than the pill's end
      if (d.dy > target.dy || d.dx < target.dx) {
        past = [past, (d - target).distance].reduce((a, b) => a > b ? a : b);
      }
    }
    expect(o.overshootDp, closeTo(14.2, 1e-9));
    expect(past, closeTo(o.overshootDp, 0.5));
    expect(at(o.appearMs + o.flightMs + o.settleMs).pillShift, Offset.zero);
  });

  test('the pill: from the landing, its width 0 → 1, the microphone from '
      '70 %, the contents, then the chips; all in place at the end', () {
    expect(at(o.pillStartMs - 1).pillShown, isFalse);
    expect(at(o.pillStartMs - 1).pillWidth, 0);
    final start = at(o.pillStartMs);
    expect(start.pillShown, isTrue);
    expect(start.pillShift, start.disc - target);
    var last = 0.0;
    for (var ms = o.pillStartMs; ms <= o.openedMs; ms += 5) {
      final f = at(ms);
      expect(f.pillWidth, greaterThanOrEqualTo(last));
      last = f.pillWidth;
    }
    expect(at(o.openedMs).pillWidth, closeTo(1, 1e-9));
    expect(at(o.pillStartMs + 0.69 * o.pillMs).micOpacity, 0);
    expect(
      at(o.pillStartMs + 0.7 * o.pillMs + 80).micOpacity,
      closeTo(1, 1e-6),
    );
    expect(at(o.pillStartMs + 0.8 * o.pillMs).chips, 0);
    expect(
      o.pillWidthAt(o.pillStartMs + 100),
      at(o.pillStartMs + 100).pillWidth,
    );
    expect(o.pillWidthAt(0), 0);
    expect(o.pillWidthAt(o.totalMs), 1);

    final end = at(o.totalMs);
    expect(identical(end, OpeningFrame.done), isTrue);
    expect(end.pillWidth, 1);
    expect(end.pillShift, Offset.zero);
    expect(end.contents, 1);
    expect(end.micScale, 1);
    expect(end.chips, 1);
    expect(end.scrimRadius, double.infinity);
  });

  test('the dim: its front goes with the disc and never shrinks; it covers '
      'all of the screen by the end', () {
    var last = 0.0;
    for (var ms = 0.0; ms < o.totalMs; ms += 2) {
      final f = at(ms);
      expect(f.scrimRadius, greaterThanOrEqualTo(last));
      last = f.scrimRadius;
      if (ms > 0 && !f.pillShown) {
        expect(
          f.scrimRadius - DelveAssistant.scrimFeather / 2,
          greaterThanOrEqualTo((f.disc - button).distance),
        );
      }
    }
    expect(at(o.pillStartMs + 300).scrimRadius, double.infinity);
  });

  test(
    'the landing: it comes in with speed, a quick spring catches it – '
    'past the end and back within ~45 ms, a quarter of that the other way',
    () {
      // the pace into the end: not stopped before it
      final a = at(o.pillStartMs - 8).disc;
      expect((target - a).distance, greaterThan(8));
      // the farthest past ~25 ms after the landing, back by ~60 ms
      var most = 0.0;
      var mostAt = 0.0;
      var back = double.infinity;
      var other = 0.0;
      final inward = target - DelveAssistant.discStart(size, 0);
      for (var t = 1.0; t < o.settleMs; t += 1) {
        final d = at(o.pillStartMs + t).disc - target;
        final along = d.dx * inward.dx + d.dy * inward.dy;
        if (along > 0 && d.distance > most) {
          most = d.distance;
          mostAt = t;
        }
        if (mostAt > 0 && along < 0 && back.isInfinite) back = t;
        if (along < 0 && d.distance > other) other = d.distance;
      }
      expect(mostAt, inInclusiveRange(10, 30));
      expect(back, inInclusiveRange(35, 70));
      expect(other, inInclusiveRange(0.15 * most, 0.35 * most));
    },
  );

  test('no bounce: the disc never goes past the pill\'s end', () {
    final calm = AssistOpening(bounce: 0);
    expect(calm.overshootDp, 4);
    for (var ms = calm.pillStartMs; ms < calm.totalMs; ms += 1) {
      final d = calm
          .at(ms, button: button, start: start, target: target, size: size)
          .disc;
      expect(d.dy, lessThanOrEqualTo(target.dy + 1e-6));
    }
  });
}
