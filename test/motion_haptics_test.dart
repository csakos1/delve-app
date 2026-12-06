import 'package:delve/app/platform.dart';
import 'package:delve/haptics/haptics.dart';
import 'package:delve/haptics/list_edge.dart';
import 'package:delve/terminal/secrets.dart';
import 'package:delve/terminal/terminal_providers.dart';
import 'package:delve/theme/delve_motion.dart';
import 'package:delve/theme/delve_nav_bar.dart';
import 'package:delve/ui/shell/nav_bar.dart';
import 'package:delve/ui/shell/nav_motion.dart';
import 'package:flutter/material.dart';
import 'package:flutter/physics.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/haptics_fakes.dart';
import 'support/harness.dart';

/// H1a: the shared springs, the moment a spring lands, and the haptics on
/// the bottom bar, the switches, the chips and a list's end.
void main() {
  /// Feeds [landing] a run of [spring] from 0 to 1 a millisecond at a time;
  /// the ms it landed at and the speed it told, or null.
  ({int ms, double peak})? landOf(
    SpringDescription spring, {
    SpringLanding? landing,
    Object run = 1,
  }) {
    final watch = landing ?? SpringLanding();
    final sim = SpringSimulation(spring, 0, 1, 0);
    final swings = DelveMotion.swings(spring);
    for (var ms = 0; ms <= 2000; ms++) {
      final t = ms / 1000;
      final peak = watch.sample(
        run: run,
        value: sim.x(t),
        velocity: sim.dx(t),
        target: 1,
        swings: swings,
        done: sim.isDone(t),
      );
      if (peak != null) return (ms: ms, peak: peak);
    }
    return null;
  }

  group('DelveMotion', () {
    test('S2 · Lively, and S1\'s shake', () {
      expect(DelveMotion.snappy.stiffness, 1340);
      expect(DelveMotion.snappy.damping, 58.5);
      expect(DelveMotion.bouncy.stiffness, 1080);
      expect(DelveMotion.bouncy.damping, 36);
      expect(DelveMotion.gentle.stiffness, 330);
      expect(DelveMotion.gentle.damping, 33.5);
      expect(DelveMotion.shakeAmplitude, 6);
      expect(DelveMotion.shakeCycles, 2);
      expect(DelveMotion.shakeDuration, const Duration(milliseconds: 240));
    });

    test('how far each swings: bouncy and snappy wait for the peak, gentle '
        'lands on arrival', () {
      expect(DelveMotion.overshoot(DelveMotion.bouncy), closeTo(0.128, 0.002));
      expect(DelveMotion.overshoot(DelveMotion.snappy), closeTo(0.015, 0.002));
      expect(DelveMotion.overshoot(DelveMotion.gentle), lessThan(0.001));
      expect(DelveMotion.swings(DelveMotion.bouncy), isTrue);
      expect(DelveMotion.swings(DelveMotion.snappy), isTrue);
      expect(DelveMotion.swings(DelveMotion.gentle), isFalse);
      expect(
        DelveMotion.overshoot(
          const SpringDescription(mass: 1, stiffness: 100, damping: 30),
        ),
        0,
      );
    });

    test('the shake starts and ends at rest and stays within 6 dp', () {
      expect(DelveMotion.shake(0), 0);
      expect(DelveMotion.shake(1), closeTo(0, 1e-9));
      for (var i = 0; i <= 100; i++) {
        expect(DelveMotion.shake(i / 100).abs(), lessThanOrEqualTo(6));
      }
      // the first swing is the widest
      expect(DelveMotion.shake(0.125), greaterThan(4));
    });

    test('a run\'s highest speed', () {
      final v = DelveMotion.peakSpeed(DelveMotion.bouncy, 1);
      expect(v, greaterThan(10));
      // twice the distance, twice the speed
      expect(
        DelveMotion.peakSpeed(DelveMotion.bouncy, 2),
        closeTo(2 * v, 1e-9),
      );
    });
  });

  group('SpringLanding', () {
    test('a swinging spring lands at its first overshoot peak', () {
      final l = landOf(DelveMotion.bouncy)!;
      // ζ 0.55: the first peak at π / ω_d = π / √756 s ≈ 114 ms
      expect(l.ms, inInclusiveRange(113, 116));
      expect(
        l.peak,
        closeTo(DelveMotion.peakSpeed(DelveMotion.bouncy, 1), 0.05),
      );
    });

    test('gentle lands on arrival, within 0.4 % of the distance', () {
      final l = landOf(DelveMotion.gentle)!;
      final sim = SpringSimulation(DelveMotion.gentle, 0, 1, 0);
      expect((1 - sim.x(l.ms / 1000)).abs(), lessThanOrEqualTo(0.004));
      expect((1 - sim.x((l.ms - 1) / 1000)).abs(), greaterThan(0.004));
    });

    test('once a run; a new run lands again; a run with nowhere to go '
        'never', () {
      final watch = SpringLanding();
      expect(landOf(DelveMotion.bouncy, landing: watch, run: 1), isNotNull);
      // the same run sampled again tells nothing more
      expect(
        watch.sample(
          run: 1,
          value: 1,
          velocity: 0,
          target: 1,
          swings: true,
          done: true,
        ),
        isNull,
      );
      expect(landOf(DelveMotion.bouncy, landing: watch, run: 2), isNotNull);
      expect(
        watch.sample(
          run: 3,
          value: 1,
          velocity: 0,
          target: 1,
          swings: true,
          done: true,
        ),
        isNull,
      );
    });
  });

  group('the bottom bar lands', () {
    List<(double, NavLanding)> run(
      NavMotion m,
      void Function() change, {
      double until = 1.5,
    }) {
      change();
      final out = <(double, NavLanding)>[];
      for (var ms = 0; ms <= until * 1000; ms += 8) {
        final t = ms / 1000;
        for (final l in m.landings(t)) {
          out.add((t, l));
        }
      }
      return out;
    }

    test('the capsule on its new item once; the button out with a full '
        'snap; nothing when it tucks in', () {
      // Dashboard (no button) → Chats (the button comes out)
      final m = NavMotion(index: 3, button: false, left: 48, right: 400);
      final out = run(m, () => m.go(0, 0, button: true, left: 14, right: 366));
      final kinds = [for (final (_, l) in out) l.kind];
      // both land a few ms apart (the button: 40 ms late, a faster peak)
      expect(
        kinds,
        unorderedEquals([NavLandingKind.capsule, NavLandingKind.button]),
      );
      final button = out
          .firstWhere((e) => e.$2.kind == NavLandingKind.button)
          .$2;
      expect(button.strength, closeTo(1, 0.05));
      // the capsule lands at its first peak, well before it settles
      final capsuleAt = out
          .firstWhere((e) => e.$2.kind == NavLandingKind.capsule)
          .$1;
      expect(capsuleAt, lessThan(0.4));

      // Chats → More: the capsule lands, the button leaving says nothing
      final back = run(
        m,
        () => m.go(2, 4, button: false, left: 48, right: 400),
        until: 3.5,
      );
      expect([for (final (_, l) in back) l.kind], [NavLandingKind.capsule]);
    });

    test('a button already out and a tab with the same item: nothing', () {
      final m = NavMotion(index: 0, button: true, left: 14, right: 366);
      final out = run(m, () => m.go(0, 0, button: true, left: 14, right: 366));
      expect(out, isEmpty);
    });

    test('reduced motion: the same events, at once', () {
      final m = NavMotion(index: 3, button: false, left: 48, right: 400);
      m.go(0, 0, button: true, left: 14, right: 366, reduced: true);
      expect(m.landings(0), [
        const NavLanding(NavLandingKind.capsule, 1),
        const NavLanding(NavLandingKind.button, 1),
      ]);
      expect(m.landings(0.1), isEmpty);
    });

    testWidgets('a tab change plays segment when the capsule lands', (t) async {
      final env = await pumpDelve(t);
      env.haptics.played.clear();
      await t.tap(
        find.descendant(
          of: find.byType(FloatingNavBar),
          matching: find.text('More'),
        ),
      );
      await t.pumpAndSettle();
      expect(env.haptics.names, contains('tick 0.80'));
    });
  });

  group('switches, chips and a list\'s end', () {
    late FakeHaptics fake;

    Widget app(Widget Function(BuildContext) body) {
      fake = FakeHaptics();
      return ProviderScope(
        overrides: [
          hapticsPlatformProvider.overrideWithValue(fake),
          terminalStoreProvider.overrideWithValue(MemorySecretStore()),
          platformCapsProvider.overrideWithValue(PlatformCaps.android),
        ],
        child: MaterialApp(
          home: Scaffold(body: Builder(builder: body)),
        ),
      );
    }

    Future<void> gap(WidgetTester t) =>
        t.runAsync(() => Future<void>.delayed(Haptics.minGap * 2));

    testWidgets('a switch flips with toggleOn / toggleOff; a disabled one '
        'stays null', (t) async {
      var on = false;
      await t.pumpWidget(
        app(
          (context) => StatefulBuilder(
            builder: (context, setState) => Column(
              children: [
                Switch(
                  key: const Key('s'),
                  value: on,
                  onChanged: context.toggling((v) => setState(() => on = v)),
                ),
                Switch(
                  key: const Key('off'),
                  value: false,
                  onChanged: context.toggling(null),
                ),
              ],
            ),
          ),
        ),
      );
      await t.tap(find.byKey(const Key('s')));
      await t.pumpAndSettle();
      expect(on, isTrue);
      expect(fake.names, ['click 0.70']);
      await gap(t);
      await t.tap(find.byKey(const Key('s')));
      await t.pumpAndSettle();
      expect(on, isFalse);
      expect(fake.names, ['click 0.70', 'lowTick 0.60']);
      expect(t.widget<Switch>(find.byKey(const Key('off'))).onChanged, isNull);
    });

    testWidgets('a fling to the end knocks once, as strong as it was fast; '
        'a drag past the end does not', (t) async {
      await t.pumpWidget(
        app(
          (context) => ListEdgeHaptics(
            child: ListView(
              key: const Key('list'),
              children: [
                for (var i = 0; i < 40; i++)
                  SizedBox(height: 60, child: Text('row $i')),
              ],
            ),
          ),
        ),
      );
      final list = find.byKey(const Key('list'));
      await t.fling(list, const Offset(0, -300), 6000);
      await t.pumpAndSettle();
      expect(fake.played, hasLength(1));
      expect(fake.played.single.single['p'], 'lowTick');
      final s = fake.played.single.single['s']! as double;
      expect(s, inInclusiveRange(0.2, 0.8));

      await gap(t);
      // already at the end: pulled further, it stretches in silence
      await t.drag(list, const Offset(0, -300));
      await t.pumpAndSettle();
      expect(fake.played, hasLength(1));
    });

    test('the knock\'s strength from the fling\'s speed', () {
      expect(ListEdgeHaptics.strengthFor(0), 0);
      expect(ListEdgeHaptics.strengthFor(-1500), 0.5);
      expect(ListEdgeHaptics.strengthFor(9000), 1);
      // edge: 0.8 × (0.25 + 0.75 s) → 0.2 … 0.8
      expect(0.8 * HapticRecipe.edge.gainFor(0), closeTo(0.2, 1e-9));
      expect(0.8 * HapticRecipe.edge.gainFor(1), closeTo(0.8, 1e-9));
    });

    testWidgets('without a provider scope nothing plays and nothing breaks', (
      t,
    ) async {
      var copied = false;
      await t.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (context) => TextButton(
              onPressed: () {
                context.haptic(HapticRecipe.copy);
                copied = true;
              },
              child: const Text('copy'),
            ),
          ),
        ),
      );
      await t.tap(find.text('copy'));
      expect(copied, isTrue);
    });
  });

  group('cancel', () {
    test('stops on the phone, not on the desktop', () async {
      for (final (caps, expected) in [
        (PlatformCaps.android, 1),
        (PlatformCaps.linux(host: 'archlinux'), 0),
      ]) {
        final fake = FakeHaptics();
        final c = ProviderContainer(
          overrides: [
            hapticsPlatformProvider.overrideWithValue(fake),
            terminalStoreProvider.overrideWithValue(MemorySecretStore()),
            platformCapsProvider.overrideWithValue(caps),
          ],
        );
        addTearDown(c.dispose);
        await c.read(hapticsProvider.notifier).cancel();
        expect(fake.cancels, expected);
      }
    });
  });

  test('the bar\'s springs swing, so its haptics wait for the peak', () {
    expect(DelveMotion.swings(DelveNavBar.capsuleSpring), isTrue);
    expect(DelveMotion.swings(DelveNavBar.buttonSpring), isTrue);
  });
}
