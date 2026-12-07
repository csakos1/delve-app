import 'package:delve/app/platform.dart';
import 'package:delve/haptics/haptics.dart';
import 'package:delve/haptics/measure.dart';
import 'package:delve/haptics/probe.dart';
import 'package:delve/terminal/secrets.dart';
import 'package:delve/terminal/terminal_providers.dart';
import 'package:delve/ui/screens/haptics_screen.dart';
import 'package:delve/ui/screens/settings_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/haptics_fakes.dart';
import 'support/harness.dart';

void main() {
  ProviderContainer container({
    FakeHaptics? haptics,
    MemorySecretStore? store,
    PlatformCaps caps = PlatformCaps.android,
  }) {
    final c = ProviderContainer(
      overrides: [
        hapticsPlatformProvider.overrideWithValue(haptics ?? FakeHaptics()),
        terminalStoreProvider.overrideWithValue(store ?? MemorySecretStore()),
        platformCapsProvider.overrideWithValue(caps),
      ],
    );
    addTearDown(c.dispose);
    return c;
  }

  Future<void> settle() async {
    for (var i = 0; i < 5; i++) {
      await Future<void>.delayed(Duration.zero);
    }
  }

  double scaleOf(Map<String, Object> step) => step['s']! as double;

  group('recipes and the level', () {
    test('Full plays the steps as they are; Subtle at 0.6 without teeth; '
        'Off nothing', () async {
      final fake = FakeHaptics();
      final c = container(haptics: fake);
      final h = c.read(hapticsProvider.notifier);

      await h.play(HapticRecipe.confirm);
      expect(fake.played.single, [
        {'p': 'click', 's': 0.5, 'd': 0},
        {'p': 'click', 's': 1.0, 'd': 60},
      ]);

      await h.setLevel(HapticLevel.subtle);
      await Future<void>.delayed(Haptics.minGap);
      await h.play(HapticRecipe.toggleOn);
      expect(scaleOf(fake.played.last.single), closeTo(0.42, 1e-9));
      await Future<void>.delayed(Haptics.minGap);
      expect(await h.play(HapticRecipe.detent, strength: 1), isNull);

      await h.setLevel(HapticLevel.off);
      await Future<void>.delayed(Haptics.minGap);
      expect(await h.play(HapticRecipe.stop), isNull);
      expect(fake.played, hasLength(2));

      // the lab plays whatever the level
      expect(await h.play(HapticRecipe.stop, lab: true), 120);
      expect(scaleOf(fake.played.last.single), 0.7);
    });

    test('a gesture scales detent, snap and edge', () async {
      expect(HapticRecipe.detent.gainFor(0), 0.3);
      expect(HapticRecipe.detent.gainFor(1), 1);
      expect(HapticRecipe.snap.gainFor(0), 0.5);
      expect(HapticRecipe.edge.gainFor(0), 0.25);
      expect(HapticRecipe.send.gainFor(0.5), 0.5);
      expect(HapticRecipe.edge.gainFor(4), 1); // clamped

      final fake = FakeHaptics();
      final h = container(haptics: fake).read(hapticsProvider.notifier);
      await h.play(HapticRecipe.detent, strength: 0);
      // 0.5 × 0.3: the first tooth of a drag
      expect(scaleOf(fake.played.single.single), closeTo(0.15, 1e-9));
    });

    test('events closer than 35 ms: a tooth never cuts in, an event may cut '
        'a tooth, a second event is dropped', () async {
      final fake = FakeHaptics();
      final h = container(haptics: fake).read(hapticsProvider.notifier);
      await h.play(HapticRecipe.detent, strength: 0.5);
      await h.play(HapticRecipe.thresholdIn); // cuts the tooth
      await h.play(HapticRecipe.detent, strength: 0.6); // dropped
      await h.play(HapticRecipe.segment); // dropped
      expect(fake.played, hasLength(2));
      await Future<void>.delayed(Haptics.minGap);
      await h.play(HapticRecipe.segment);
      expect(fake.played, hasLength(3));
    });

    test(
      'the first haptic waits for the stored level: Off is off from the '
      'first one (H4b, N918 – the assistant starts an engine per call)',
      () async {
        final store = MemorySecretStore({
          kHapticsStore: const HapticsSettings(level: HapticLevel.off).toJson(),
        });
        final fake = FakeHaptics();
        final h = container(
          haptics: fake,
          store: store,
        ).read(hapticsProvider.notifier);
        // asked before the store has answered
        expect(await h.play(HapticRecipe.roll), isNull);
        await h.cancel();
        expect(fake.played, isEmpty);

        // Full: the assistant's recipes as they start
        await h.setLevel(HapticLevel.full);
        await h.play(HapticRecipe.listenOn);
        await Future<void>.delayed(Haptics.minGap * 2);
        await h.play(HapticRecipe.listenOff);
        await Future<void>.delayed(Haptics.minGap * 2);
        await h.play(HapticRecipe.roll);
        expect(fake.played, [
          [
            {'p': 'quickRise', 's': 0.4, 'd': 0},
          ],
          [
            {'p': 'quickFall', 's': 0.4, 'd': 0},
          ],
          [
            {'p': 'lowTick', 's': 0.35, 'd': 0},
          ],
        ]);
      },
    );

    test('nothing plays on the desktop', () async {
      final fake = FakeHaptics();
      final h = container(
        haptics: fake,
        caps: PlatformCaps.linux(host: 'archlinux'),
      ).read(hapticsProvider.notifier);
      expect(await h.play(HapticRecipe.confirm, lab: true), isNull);
      expect(fake.played, isEmpty);
    });
  });

  group('the tuning is kept', () {
    test('the level and tuned steps are stored and read back', () async {
      final store = MemorySecretStore();
      final h = container(store: store).read(hapticsProvider.notifier);
      await h.setLevel(HapticLevel.subtle);
      await h.tune(HapticRecipe.copy, const [
        HapticStep(HapticPrimitive.tick, 0.8),
        HapticStep(HapticPrimitive.tick, 0.3, delay: 55),
      ]);

      final again = container(store: store);
      again.read(hapticsProvider);
      await settle();
      final s = again.read(hapticsProvider);
      expect(s.level, HapticLevel.subtle);
      expect(s.stepsOf(HapticRecipe.copy)[1].delay, 55);
      expect(s.stepsOf(HapticRecipe.send), HapticRecipe.send.steps);

      await again.read(hapticsProvider.notifier).reset(HapticRecipe.copy);
      expect(
        again.read(hapticsProvider).stepsOf(HapticRecipe.copy),
        HapticRecipe.copy.steps,
      );
    });

    test('broken, unknown or reshaped recipes fall back to the starting '
        'steps', () {
      final s = HapticsSettings.fromJson(
        '{"level":"nope","tuned":{'
        '"copy":[{"p":"tick","s":0.9,"d":0}],'
        '"zap":[{"p":"tick","s":1,"d":0}],'
        '"send":[{"p":"thud","s":0.4,"d":0}],'
        '"stop":[{"p":"tick","s":"x","d":0}]}}',
      );
      expect(s.level, HapticLevel.full);
      // copy has two steps: a one-step tuning is dropped
      expect(s.tuned.containsKey(HapticRecipe.copy), isFalse);
      expect(s.tuned.containsKey(HapticRecipe.stop), isFalse);
      // the primitive stays the recipe's; only strength and pause tune
      expect(
        s.stepsOf(HapticRecipe.send).single.primitive,
        HapticPrimitive.click,
      );
      expect(s.stepsOf(HapticRecipe.send).single.scale, 0.4);
      expect(HapticsSettings.fromJson('not json').level, HapticLevel.full);
    });
  });

  group('measurements', () {
    test('the frame report counts frames over one refresh', () {
      final r = FrameReport.of(
        [
          for (var i = 0; i < 18; i++) (build: 2.0, raster: 3.0),
          (build: 9.5, raster: 3.0),
          (build: 2.0, raster: 12.0),
        ],
        refreshRate: 120,
        seconds: 4,
      );
      expect(r.frames, 20);
      expect(r.budgetMs, closeTo(8.33, 0.01));
      expect(r.over, 2);
      expect(r.worstMs, [12.0, 9.5, 3.0]);
      expect(r.buildMs.p50, 2);
      expect(r.text(), contains('over 8.3 ms: 2 (10.0 %)'));
    });

    test('the slowest frames are taken apart by what the probes saw in '
        'them, by the engine\'s frame number (H5-0)', () {
      final probes = ProbeFrame()
        ..add('page.chat', ProbePhase.build, 6000, top: true)
        ..add('chat.item', ProbePhase.build, 4000)
        ..add('chat.item', ProbePhase.build, 1000)
        ..add('chat.item', ProbePhase.layout, 70000, top: true)
        ..add('markdown', ProbePhase.layout, 60000);
      final r = FrameReport.of(
        [
          for (var i = 0; i < 10; i++) (build: 2.0, raster: 3.0),
          (build: 101.0, raster: 4.0),
        ],
        refreshRate: 120,
        seconds: 2,
        numbers: [for (var i = 0; i < 11; i++) 500 + i],
        probes: {510: probes, 503: ProbeFrame()},
      );
      expect(r.slow, hasLength(1));
      expect(r.slow.single.probes, same(probes));
      expect(r.probedOnly, isEmpty);
      expect(
        r.text(),
        contains(
          '- 101.0 build / 4.0 raster ms · probed 76.0 – '
          'chat.item ×2 5.0/70.0/– · markdown –/60.0/– · page.chat 6.0/–/–',
        ),
      );

      // no frame numbers from the engine: the probes' own costliest frames
      final blind = FrameReport.of(
        [(build: 50.0, raster: 3.0)],
        refreshRate: 60,
        seconds: 1,
        probes: {-1: probes},
      );
      expect(blind.slow.single.probes, isNull);
      expect(blind.probedOnly.single, same(probes));
      expect(blind.text(), contains('no frame numbers'));
      expect(blind.text(), contains('- 50.0 build / 3.0 raster ms · no probe'));
    });

    test('the binding\'s phases go beside the probes: a slow frame says '
        'where its time went, with no probe in it too (H5a-1)', () {
      addTearDown(Probe.reset);
      Probe.reset();
      Probe.drawBegins();
      Probe.flushed(ProbeFlush.layout, 20000);
      Probe.flushed(ProbeFlush.paint, 6000);
      Probe.flushed(ProbeFlush.paint, 2000);
      Probe.flushed(ProbeFlush.semantics, 500);
      Probe.framePhases(
        anim: 300,
        micro: 100,
        draw: 40500,
        handle: 41000,
        number: 77,
      );
      final frame = Probe.frames[77]!;
      // build: the draw less its flushes; post: semantics and after the draw
      expect(frame.phases, [300, 100, 12000, 20000, 8000, 1000]);
      const phases =
          'anim 0.3 · micro 0.1 · build 12.0 · layout 20.0 · paint 8.0 · '
          'post 1.0';
      expect(frame.phaseText(), phases);

      FrameReport report() => FrameReport.of(
        [(build: 2.0, raster: 3.0), (build: 41.0, raster: 5.0)],
        refreshRate: 120,
        seconds: 1,
        numbers: [76, 77],
        probes: Map.of(Probe.frames),
      );
      expect(
        report().text(),
        contains('- 41.0 build / 5.0 raster ms · $phases · no probe'),
      );
      frame.add('tab.files', ProbePhase.build, 9000, top: true);
      expect(
        report().text(),
        contains('· $phases · probed 9.0 – tab.files 9.0/–/–'),
      );
      // a new draw starts its flushes from nothing
      Probe.drawBegins();
      Probe.framePhases(
        anim: 0,
        micro: 0,
        draw: 1000,
        handle: 1000,
        number: 78,
      );
      expect(Probe.frames[78]!.phases, [0, 0, 1000, 0, 0, 0]);
    });

    testWidgets('a dependency probe names why a part was rebuilt from '
        'outside – its MediaQuery, its TickerMode, a move (H5-0e)', (t) async {
      addTearDown(() {
        Probe.active = false;
        Probe.reset();
      });
      final key = GlobalKey();
      Widget tree({double pad = 0, bool ticking = true, bool left = true}) {
        final probe = DepProbe(key: key, label: 'x', child: const SizedBox());
        return Directionality(
          textDirection: TextDirection.ltr,
          child: MediaQuery(
            data: MediaQueryData(padding: EdgeInsets.only(bottom: pad)),
            child: TickerMode(
              enabled: ticking,
              child: Row(
                children: [
                  SizedBox(width: 10, child: left ? probe : null),
                  SizedBox(width: 10, child: left ? null : probe),
                ],
              ),
            ),
          ),
        );
      }

      await t.pumpWidget(tree());
      Probe.reset();
      Probe.active = true;
      await t.pumpWidget(tree(pad: 8));
      await t.pumpWidget(tree(pad: 8, ticking: false));
      await t.pumpWidget(tree(pad: 8, ticking: false, left: false));
      final notes = <String, int>{};
      for (final f in Probe.frames.values) {
        f.notes.forEach((k, v) => notes[k] = (notes[k] ?? 0) + v);
      }
      expect(notes['x.mq'], 1);
      expect(notes['x.ticker'], 1);
      expect(notes['x.activate'], 1);
      expect(notes['x.deps'], greaterThanOrEqualTo(2));
      expect(notes.containsKey('x.route'), isFalse);

      // the report names them after the parts
      final frame = ProbeFrame()
        ..note('b')
        ..note('a')
        ..note('b');
      expect(frame.noteText(), 'notes: a, b ×2');
      final r = FrameReport.of(
        [(build: 30.0, raster: 3.0)],
        refreshRate: 120,
        seconds: 1,
        numbers: [9],
        probes: {9: frame},
      );
      expect(
        r.text(),
        contains(
          '30.0 build / 3.0 raster ms · no probe · '
          'notes: a, b ×2',
        ),
      );
      // not recording: nothing is named
      Probe.active = false;
      Probe.reset();
      await t.pumpWidget(tree());
      expect(Probe.frames, isEmpty);
    });

    testWidgets('a probe times its part while the meter records – build, '
        'layout and paint, inclusive and nested – and only passes through '
        'otherwise', (t) async {
      addTearDown(() {
        Probe.active = false;
        Probe.reset();
      });
      // loose constraints: a new width lays the parts out again from above
      Widget tree(double width) => Directionality(
        textDirection: TextDirection.ltr,
        child: Align(
          alignment: Alignment.topLeft,
          child: CostProbe(
            label: 'outer',
            child: CostProbe(
              label: 'inner',
              child: SizedBox(width: width, height: 10),
            ),
          ),
        ),
      );
      Probe.reset();
      await t.pumpWidget(tree(10));
      expect(Probe.frames, isEmpty);

      final c = ProviderContainer();
      addTearDown(c.dispose);
      final meter = c.read(frameMeterProvider.notifier)..start();
      expect(Probe.active, isTrue);
      await t.pumpWidget(const SizedBox());
      await t.pumpWidget(tree(20));
      final frame = Probe.frames.values.firstWhere(
        (f) => f.parts.containsKey('outer'),
      );
      expect(frame.parts['outer']!.runs, [1, 1, 1]);
      expect(frame.parts['inner']!.runs, [1, 1, 1]);
      // the inner one is inside the outer: the frame counts it once
      expect(frame.topMicros, frame.parts['outer']!.totalMicros);
      // a width that changes: the parts update and lay out again
      int runs(String label, ProbePhase phase) => Probe.frames.values.fold(
        0,
        (n, f) => n + (f.parts[label]?.runs[phase.index] ?? 0),
      );
      await t.pumpWidget(tree(30));
      expect(runs('inner', ProbePhase.build), 2);
      expect(runs('inner', ProbePhase.layout), 2);

      meter.stop();
      expect(Probe.active, isFalse);
      expect(Probe.frames, isEmpty); // handed to the report
      expect(c.read(frameMeterProvider).report, isNotNull);
      await t.pumpWidget(tree(40));
      expect(Probe.frames, isEmpty);
    });

    test('the keyboard trace tells a moving inset from a jump', () {
      final moving = InsetTrace.of([
        (ms: 0, inset: 0),
        for (var i = 1; i <= 20; i++) (ms: i * 8, inset: i * 16.0),
        (ms: 200, inset: 320),
      ], opening: true);
      expect(moving.animated, isTrue);
      expect(moving.steps, 20);
      expect(moving.spanMs, 160);
      expect(moving.text(), contains('moves with the keyboard'));

      final jump = InsetTrace.of([
        (ms: 0, inset: 320),
        (ms: 8, inset: 320),
        (ms: 16, inset: 0),
        (ms: 24, inset: 0),
      ], opening: false);
      expect(jump.animated, isFalse);
      expect(jump.text(), startsWith('close: 320 → 0 dp, 1 steps'));
    });
  });

  group('Settings → Haptics', () {
    testWidgets('the row shows the level; the page sets it, plays a recipe '
        'and shows what the phone can do', (t) async {
      final env = await pumpDelve(t);
      env.haptics.caps = {
        'model': 'Pixel 9 Pro XL',
        'sdk': 37,
        'hasVibrator': true,
        'amplitudeControl': true,
        'touchFeedback': true,
        'envelope': true,
        'primitives': {for (final p in HapticPrimitive.values) p.name: true},
        'durations': {'click': 12},
      };
      await t.tap(find.text('More'));
      await t.pumpAndSettle();
      await t.tap(find.text('Settings'));
      await t.pumpAndSettle();
      final row = find.byKey(const Key('settings.haptics'));
      await t.scrollUntilVisible(
        row,
        200,
        scrollable: find
            .descendant(
              of: find.byType(SettingsScreen),
              matching: find.byType(Scrollable),
            )
            .first,
      );
      expect(
        find.descendant(of: row, matching: find.textContaining('Full')),
        findsOneWidget,
      );

      await t.ensureVisible(row);
      await t.pumpAndSettle();
      await t.tap(row);
      await t.pumpAndSettle();
      expect(find.textContaining('Pixel 9 Pro XL'), findsOneWidget);
      expect(find.textContaining('click: yes · 12 ms'), findsOneWidget);

      await t.tap(find.byKey(const Key('haptics.level.subtle')));
      await t.pumpAndSettle();
      expect(
        env.terminal.store.values[kHapticsStore],
        contains('"level":"subtle"'),
      );

      final play = find.byKey(const Key('haptics.play.confirm'));
      await t.scrollUntilVisible(
        play,
        200,
        scrollable: find
            .descendant(
              of: find.byType(HapticsScreen),
              matching: find.byType(Scrollable),
            )
            .first,
      );
      await t.ensureVisible(play);
      await t.pumpAndSettle();
      await t.tap(play);
      await t.pumpAndSettle();
      // the lab plays at full strength whatever the level
      expect(env.haptics.played.last.last['s'], 1.0);
    });
  });
}
