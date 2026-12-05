import 'dart:convert';
import 'dart:io';

import 'package:delve/theme/delve_nav_bar.dart';
import 'package:delve/ui/shell/nav_motion.dart';
import 'package:flutter/physics.dart';
import 'package:flutter_test/flutter_test.dart';

/// The bottom bar's motion (N2 · Float, playful). The expected values come
/// from a Python copy of the model and of Flutter's SpringSimulation.
void main() {
  // the design's 448 dp screen: with the button the bar is 14–366, without
  // it 48–400
  NavMotion fromDashboard() =>
      NavMotion(index: 3, button: false, left: 48, right: 400);
  NavMotion fromChats() =>
      NavMotion(index: 0, button: true, left: 14, right: 366);

  group('DelveNavBar', () {
    test('the geometry of the design', () {
      expect(DelveNavBar.barWidthFor(448), 352);
      // a narrower phone: the bar gives way to the button
      expect(DelveNavBar.barWidthFor(412), 316);
      expect(DelveNavBar.barLeft(448, withButton: true), 14);
      expect(DelveNavBar.barLeft(448, withButton: false), 48);
      expect(DelveNavBar.buttonCentre(448), 404);
      expect(DelveNavBar.innerWidth(352), 342);
      // no inset: 14; gesture navigation: 7 above the handle (4 dp,
      // centred in the area); three buttons: 8 above the system bar
      expect(DelveNavBar.bottomFor(0), 14);
      expect(DelveNavBar.bottomFor(24), 21);
      expect(DelveNavBar.bottomFor(16), 17);
      expect(DelveNavBar.bottomFor(8), 14);
      expect(DelveNavBar.bottomFor(48), 56);
    });

    test('item widths: the label and an equal share of the rest', () {
      expect(DelveNavBar.itemWidths([40, 60, 50], 180), [50, 70, 60]);
      expect(DelveNavBar.itemWidths([50, 60], 100), [45, 55]);
      final w = DelveNavBar.itemWidths([44, 88, 55, 99, 44], 342);
      expect(w.fold<double>(0, (a, b) => a + b), closeTo(342, 1e-9));
    });

    test('match the design tokens', () {
      final tokens =
          jsonDecode(
                File(
                  'test/fixtures/design/delve_tokens.json',
                ).readAsStringSync(),
              )
              as Map<String, Object?>;
      Map<String, Object?> obj(Object? v) => v! as Map<String, Object?>;
      final nav = obj(tokens['nav']);
      final bar = obj(nav['bar']);
      expect(bar['width'], DelveNavBar.barWidth);
      expect(bar['height'], DelveNavBar.barHeight);
      expect(bar['radius'], DelveNavBar.barRadius);
      expect(bar['bottom'], DelveNavBar.bottom);
      expect(bar['paddingH'], DelveNavBar.barPaddingH);
      final capsule = obj(nav['capsule']);
      expect(capsule['height'], DelveNavBar.capsuleHeight);
      expect(capsule['radius'], DelveNavBar.capsuleRadius);
      expect(capsule['inset'], DelveNavBar.capsuleInset);
      expect(capsule['minWidth'], DelveNavBar.capsuleMinWidth);
      final button = obj(nav['button']);
      expect(button['size'], DelveNavBar.button);
      expect(button['gap'], DelveNavBar.gap);
      final springs = obj(nav['springs']);
      void spring(String name, SpringDescription s) {
        final t = obj(springs[name]);
        expect(s.mass, springs['mass'], reason: name);
        expect(s.stiffness, t['stiffness'], reason: name);
        expect(s.damping, t['damping'], reason: name);
      }

      spring('barLeft', DelveNavBar.barLeftSpring);
      spring('barRight', DelveNavBar.barRightSpring);
      spring('button', DelveNavBar.buttonSpring);
      spring('capsule', DelveNavBar.capsuleSpring);
      spring('beat', DelveNavBar.beatSpring);
      final starts = obj(nav['starts']);
      expect(
        obj(starts['withoutToWith'])['button'],
        DelveNavBar.buttonDelayOut.inMilliseconds,
      );
      final out = obj(starts['withToWithout']);
      expect(out['barEdges'], DelveNavBar.barDelayIn.inMilliseconds);
      expect(out['buttonInitialVelocity'], DelveNavBar.buttonWindUp);
      expect(
        obj(starts['withToWith'])['beatInitialVelocity'],
        DelveNavBar.beatKick,
      );
      final withButton = obj(obj(nav['positions'])['withButton']);
      expect(withButton['barLeft'], DelveNavBar.barLeft(448, withButton: true));
      expect(withButton['buttonCentre'], DelveNavBar.buttonCentre(448));
      final without = obj(obj(nav['positions'])['withoutButton']);
      expect(without['barLeft'], DelveNavBar.barLeft(448, withButton: false));
      final insets = obj(nav['insets']);
      expect(
        insets['listBottomPadding'],
        DelveNavBar.bottom + DelveNavBar.barHeight + DelveNavBar.gap,
      );
      expect(
        insets['terminalBottomInset'],
        DelveNavBar.bottom + DelveNavBar.barHeight + DelveNavBar.terminalGap,
      );
    });
  });

  group('NavMotion', () {
    test('without → with: the bar moves at once, the button 40 ms later and '
        'past its place', () {
      final m = fromDashboard()..go(0, 0, button: true, left: 14, right: 366);
      var p = m.at(0.039);
      expect(p.e, 0);
      expect(p.left, closeTo(41.8643, 1e-3));
      expect(p.right, closeTo(392.6107, 1e-3));
      expect(p.capsule, closeTo(2.401, 1e-3));
      expect(p.leaving, isFalse);
      p = m.at(0.06);
      expect(p.e, closeTo(0.0717, 1e-3));
      p = m.at(0.1);
      expect(p.e, closeTo(0.4506, 1e-3));
      expect(p.left, closeTo(24.2685, 1e-3));
      // a fresh one, in time order
      final f = fromDashboard()..go(0, 0, button: true, left: 14, right: 366);
      var most = 0.0;
      for (var ms = 0; ms < 800; ms++) {
        final e = f.at(ms / 1000).e;
        if (e > most) most = e;
      }
      expect(most, closeTo(1.1270, 1e-3));
      // settled once no swing can leave the tolerance (0.61 s)
      expect(m.settled(0.55), isFalse);
      expect(m.settled(0.65), isTrue);
      p = m.at(0.65);
      expect([p.left, p.right, p.e, p.capsule], [14, 366, 1, 0]);
    });

    test('with → without: the button winds up and goes, the bar follows '
        '60 ms later', () {
      final m = fromChats()..go(0, 1, button: false, left: 48, right: 400);
      var p = m.at(0.01);
      expect(p.e, closeTo(1.0028, 1e-3));
      expect(p.e, greaterThan(1));
      expect(p.leaving, isTrue);
      p = m.at(0.059);
      expect([p.left, p.right], [14, 366]);
      p = m.at(0.1);
      expect(p.left, closeTo(20.4021, 1e-3));
      expect(p.right, closeTo(373.7019, 1e-3));
      expect(p.e, closeTo(0.212, 1e-3));
      final f = fromChats()..go(0, 1, button: false, left: 48, right: 400);
      var least = 1.0;
      for (var ms = 0; ms < 800; ms++) {
        final e = f.at(ms / 1000).e;
        if (e < least) least = e;
      }
      // it goes a little past, behind the bar
      expect(least, closeTo(-0.1279, 1e-3));
      expect(m.settled(0.55), isFalse);
      expect(m.settled(0.7), isTrue);
      p = m.at(0.7);
      expect([p.left, p.right, p.e, p.capsule], [48, 400, 0, 1]);
    });

    test('with → with: the button beats and its icon swaps', () {
      final m = fromChats()
        ..go(0, 2, button: true, left: 14, right: 366, swapIcon: true);
      var p = m.at(0.02);
      expect(p.swap, closeTo(0.02, 1e-9));
      expect(p.e, 1);
      p = m.at(0.049);
      expect(p.beat, closeTo(0.866, 1e-3));
      // the new icon's spring starts at 50 ms
      expect(p.iconIn, 0);
      p = m.at(0.1);
      expect(p.iconIn, closeTo(0.4908, 1e-3));
      final f = fromChats()
        ..go(0, 2, button: true, left: 14, right: 366, swapIcon: true);
      var least = 1.0;
      for (var ms = 0; ms < 800; ms++) {
        final beat = f.at(ms / 1000).beat;
        if (beat < least) least = beat;
      }
      expect(least, closeTo(0.8658, 1e-3));
      expect(m.at(0.41).swap, isNull);
      expect(m.settled(0.75), isTrue);
      expect(m.at(0.75).capsule, 2);
    });

    test('a change midway starts from where everything is and how fast it '
        'goes', () {
      final m = fromDashboard()..go(0, 0, button: true, left: 14, right: 366);
      final before = m.at(0.1);
      m.go(0.1, 3, button: false, left: 48, right: 400);
      final after = m.at(0.1);
      expect(after.left, closeTo(before.left, 1e-9));
      expect(after.e, closeTo(before.e, 1e-9));
      expect(after.capsule, closeTo(before.capsule, 1e-9));
      expect(after.capsuleVelocity, closeTo(before.capsuleVelocity, 1e-9));
      // the bar's edges turn back 60 ms later, without a jump
      final a = m.at(0.1599).left;
      final b = m.at(0.16).left;
      final c = m.at(0.1601).left;
      expect((b - a).abs(), lessThan(0.02));
      expect((c - b).abs(), lessThan(0.02));
      expect(m.settled(0.85), isTrue);
      final p = m.at(0.85);
      expect([p.left, p.right, p.e, p.capsule], [48, 400, 0, 3]);
    });

    test('reduced motion: the end at once, the button fades in 120 ms', () {
      final m = fromDashboard()
        ..go(1, 0, button: true, left: 14, right: 366, reduced: true);
      var p = m.at(1);
      expect([p.left, p.right, p.e, p.capsule], [14, 366, 1, 0]);
      expect(p.fade, 0);
      expect(m.at(1.06).fade, closeTo(0.5, 1e-9));
      expect(m.at(1.12).fade, isNull);
      expect(m.settled(1.12), isTrue);
      m.go(2, 3, button: false, left: 48, right: 400, reduced: true);
      p = m.at(2.03);
      expect(p.e, 0);
      expect(p.fade, closeTo(0.75, 1e-9));
      expect(p.leaving, isTrue);
    });

    test('a press beats the button', () {
      final m = fromChats()..press(0);
      expect(m.at(0.049).beat, closeTo(0.866, 1e-3));
      expect(m.settled(0.6), isTrue);
    });
  });

  test('once settled it stays settled (no swing leaves the tolerance)', () {
    final m = NavMotion(index: 3, button: false, left: 48, right: 400)
      ..go(0, 0, button: true, left: 14, right: 366);
    var since = -1.0;
    for (var ms = 0; ms <= 1500; ms++) {
      final t = ms / 1000;
      final now = m.settled(t);
      if (now && since < 0) since = t;
      if (since >= 0) expect(now, isTrue, reason: '$t');
    }
    expect(since, closeTo(0.6085, 0.002));
  });

  group('the capsule', () {
    const widths = [60.0, 80.0, 50.0, 90.0, 62.0];
    test('on an item, between two, and stretched while it travels', () {
      var c = navCapsule(1, 0, widths, 342);
      expect([c.left, c.width], [60, 80]);
      c = navCapsule(0.5, 0, widths, 342);
      expect([c.left, c.width], [30, 70]);
      c = navCapsule(2, 10, widths, 342);
      expect(c.left, closeTo(135.32144, 1e-5));
      expect(c.width, closeTo(59.35712, 1e-5));
    });

    test('kept inside the bar when it overshoots', () {
      var c = navCapsule(0, -20, widths, 342);
      expect(c.left, 0);
      expect(c.width, closeTo(64.788, 1e-9));
      c = navCapsule(4.2, 0, widths, 342);
      expect(c.left, closeTo(292.4, 1e-9));
      expect(c.width, closeTo(49.6, 1e-9));
      c = navCapsule(-0.3, 0, widths, 342);
      expect([c.left, c.width], [0, closeTo(42, 1e-9)]);
    });

    test('an item shows as active within half a tab of the capsule', () {
      expect(navItemActive(0, 0), 1);
      expect(navItemActive(0, 1), 0);
      expect(navItemActive(0.5, 0), 0.5);
      expect(navItemActive(0.5, 1), 0.5);
      expect(navItemActive(0.25, 0), 1);
      expect(navItemActive(0.25, 1), 0);
    });
  });
}
