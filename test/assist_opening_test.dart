import 'package:delve/assist/assist_opening.dart';
import 'package:delve/theme/delve_assistant.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  // the Pixel 9 Pro XL in portrait, as the assistant's tests
  const size = Size(448, 998);
  final button = DelveAssistant.powerButton(size, 0);
  const target = Offset(
    DelveAssistant.sideMargin + DelveAssistant.pillHeight / 2,
    998 - DelveAssistant.sideMargin - DelveAssistant.pillHeight / 2,
  );
  final o = AssistOpening.standard;
  OpeningFrame at(double ms) =>
      o.at(ms, button: button, target: target, size: size);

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

  test('the times: it grows 200 ms, lands ~115 ms after the jump, the pill '
      'opens in 220 ms, the chips in 120 – about 655 ms', () {
    expect(o.landMs, inInclusiveRange(100, 130));
    expect(o.pillStartMs, o.appearMs + o.landMs);
    expect(o.openedMs, o.pillStartMs + 220);
    expect(o.totalMs, closeTo(655, 15));
    expect(o.total.inMilliseconds, o.totalMs.round());
  });

  test('at first nothing shows; the disc grows on the button, then leaves '
      'it', () {
    final first = at(0);
    expect(first.discOpacity, 0);
    expect(first.scrimAlpha, 0);
    expect(first.pillShown, isFalse);
    expect(first.disc, button);
    var last = 0.0;
    for (var ms = 0.0; ms <= o.appearMs; ms += 10) {
      final f = at(ms);
      expect(f.disc, button);
      expect(f.discScale, greaterThanOrEqualTo(last));
      expect(f.discScale, lessThanOrEqualTo(1));
      last = f.discScale;
    }
    expect(at(o.appearMs).discScale, 1);
    expect(at(o.appearMs + 20).disc.dx, lessThan(button.dx - 5));
  });

  test('the way: bent above the straight line, near the pill\'s end at the '
      'landing, past it by ~14 dp at most, exactly there at the end', () {
    final distance = (target - button).distance;
    final mid = at(o.appearMs + 50).disc;
    final chord =
        button.dy +
        (button.dx - mid.dx) /
            (button.dx - target.dx) *
            (target.dy - button.dy);
    expect(mid.dy, lessThan(chord - 50));
    expect(
      (at(o.pillStartMs).disc - target).distance,
      lessThanOrEqualTo(0.05 * distance),
    );
    var past = 0.0;
    for (var ms = o.pillStartMs + 1; ms < o.totalMs; ms += 1) {
      final d = at(ms).disc;
      // beyond the end: further down or further left than the pill's end
      if (d.dy > target.dy || d.dx < target.dx) {
        past = [past, (d - target).distance].reduce((a, b) => a > b ? a : b);
      }
    }
    expect(o.overshootDp, closeTo(14.2, 1e-9));
    expect(past, greaterThan(o.overshootDp / 2));
    expect(past, lessThanOrEqualTo(o.overshootDp + 0.5));
    expect(at(o.appearMs + o.flightMs).pillShift, Offset.zero);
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

  test('no bounce: the disc never goes past the pill\'s end', () {
    final calm = AssistOpening(bounce: 0);
    expect(calm.overshootDp, 4);
    for (var ms = calm.pillStartMs; ms < calm.totalMs; ms += 1) {
      final d = calm.at(ms, button: button, target: target, size: size).disc;
      expect(d.dy, lessThanOrEqualTo(target.dy + 1e-6));
    }
  });
}
