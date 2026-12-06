import 'package:delve/app/platform.dart';
import 'package:delve/haptics/haptics.dart';
import 'package:delve/terminal/secrets.dart';
import 'package:delve/terminal/terminal_providers.dart';
import 'package:delve/ui/widgets/delve_sheet.dart';
import 'package:delve/ui/widgets/pressable.dart';
import 'package:delve/ui/widgets/rolling_text.dart';
import 'package:delve/ui/widgets/skeleton.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/haptics_fakes.dart';

/// H1b: the sheet, the press, the rolling number and the breathing
/// skeleton.
void main() {
  late FakeHaptics fake;

  Widget app(Widget child) {
    fake = FakeHaptics();
    return ProviderScope(
      overrides: [
        hapticsPlatformProvider.overrideWithValue(fake),
        terminalStoreProvider.overrideWithValue(MemorySecretStore()),
        platformCapsProvider.overrideWithValue(PlatformCaps.android),
      ],
      child: MaterialApp(home: Scaffold(body: child)),
    );
  }

  Future<void> gap(WidgetTester t) =>
      t.runAsync(() => Future<void>.delayed(Haptics.minGap * 2));

  group('DelveSheet', () {
    test('follows at 0.7, lets go at 96 dp, gives little upward', () {
      expect(DelveSheetFrame.shown(0), 0);
      expect(DelveSheetFrame.shown(100), closeTo(70, 1e-9));
      const knee = 96 / 0.7;
      expect(DelveSheetFrame.shown(knee), closeTo(96, 1e-9));
      // past the line 1 : 1
      expect(DelveSheetFrame.shown(knee + 50), closeTo(146, 1e-9));
      expect(DelveSheetFrame.shown(-100), closeTo(-15, 1e-9));
      for (final o in [-12.0, 0.0, 40.0, 96.0, 180.0]) {
        expect(
          DelveSheetFrame.shown(DelveSheetFrame.travelFor(o)),
          closeTo(o, 1e-9),
        );
      }
    });

    Future<void> open(WidgetTester t, {Widget? body}) async {
      await t.pumpWidget(
        app(
          Builder(
            builder: (context) => TextButton(
              onPressed: () => showDelveSheet<void>(
                context: context,
                showDragHandle: true,
                builder: (_) =>
                    body ??
                    const SizedBox(
                      height: 300,
                      child: Center(child: Text('sheet body')),
                    ),
              ),
              child: const Text('open'),
            ),
          ),
        ),
      );
      await t.tap(find.text('open'));
      await t.pumpAndSettle();
      expect(find.byKey(const Key('delveSheet')), findsOneWidget);
      expect(find.byKey(const Key('delveSheet.handle')), findsOneWidget);
    }

    testWidgets('short of the line it springs back with a snap', (t) async {
      await open(t);
      fake.played.clear();
      await t.timedDrag(
        find.text('sheet body'),
        const Offset(0, 100),
        const Duration(milliseconds: 600),
      );
      await t.pumpAndSettle();
      expect(find.text('sheet body'), findsOneWidget);
      expect(fake.names, hasLength(1));
      expect(fake.names.single, startsWith('lowTick'));
      // back where it was
      final frame = t.widget<Transform>(
        find
            .ancestor(
              of: find.byKey(const Key('delveSheet')),
              matching: find.byType(Transform),
            )
            .first,
      );
      expect(frame.transform.getTranslation().y, closeTo(0, 0.5));
    });

    testWidgets('past the line it lets go (thresholdIn) and closes', (t) async {
      await open(t);
      await gap(t);
      fake.played.clear();
      await t.timedDrag(
        find.text('sheet body'),
        const Offset(0, 200),
        const Duration(milliseconds: 800),
      );
      await t.pumpAndSettle();
      expect(fake.names, ['click 0.80']);
      expect(find.text('sheet body'), findsNothing);
    });

    testWidgets('a swipe down on the dimmed screen above closes it', (t) async {
      await open(t);
      // above the sheet: the scrim
      await t.timedDragFrom(
        const Offset(400, 60),
        const Offset(0, 260),
        const Duration(milliseconds: 800),
      );
      await t.pumpAndSettle();
      expect(find.text('sheet body'), findsNothing);
    });

    testWidgets('a list at its top: pulled down, the sheet goes', (t) async {
      await open(
        t,
        body: SizedBox(
          height: 300,
          child: ListView(
            children: [
              for (var i = 0; i < 30; i++)
                SizedBox(height: 40, child: Text('row $i')),
            ],
          ),
        ),
      );
      await t.timedDrag(
        find.text('row 1'),
        const Offset(0, 260),
        const Duration(milliseconds: 800),
      );
      await t.pumpAndSettle();
      expect(find.text('row 1'), findsNothing);
    });

    testWidgets('a fast fling closes it short of the line', (t) async {
      await open(t);
      await t.fling(find.text('sheet body'), const Offset(0, 60), 1500);
      await t.pumpAndSettle();
      expect(find.text('sheet body'), findsNothing);
    });
  });

  group('Pressable', () {
    double scaleOf(WidgetTester t) => t
        .widget<Transform>(
          find.descendant(
            of: find.byType(Pressable),
            matching: find.byType(Transform),
          ),
        )
        .transform
        .storage[0];

    Widget box() => const Center(
      child: Pressable(
        child: SizedBox(
          width: 120,
          height: 120,
          child: ColoredBox(color: Colors.blue),
        ),
      ),
    );

    testWidgets('gives to 0.96 while pressed and comes back', (t) async {
      await t.pumpWidget(app(box()));
      final g = await t.startGesture(t.getCenter(find.byType(Pressable)));
      // a ticker's first frame is its zero
      await t.pump();
      await t.pump(const Duration(milliseconds: 400));
      expect(scaleOf(t), closeTo(Pressable.pressed, 0.005));
      await g.up();
      await t.pumpAndSettle();
      expect(scaleOf(t), closeTo(1, 0.001));
    });

    testWidgets('a finger that moves on lets it go', (t) async {
      await t.pumpWidget(app(box()));
      final g = await t.startGesture(t.getCenter(find.byType(Pressable)));
      await t.pump(const Duration(milliseconds: 50));
      await g.moveBy(const Offset(0, 40));
      await t.pumpAndSettle();
      expect(scaleOf(t), closeTo(1, 0.001));
      await g.up();
    });
  });

  group('RollingText', () {
    test('which way, and what changed', () {
      expect(RollingText.rising('42%', '43%'), isTrue);
      expect(RollingText.rising('43%', '42%'), isFalse);
      expect(RollingText.rising('—', '12%'), isTrue);
      expect(RollingText.changed('42%', '47%'), [1]);
      expect(RollingText.changed('42%', '51%'), [0, 1]);
    });

    // no provider scope: nothing here plays
    Widget roll(String text) => MaterialApp(
      home: Scaffold(
        body: Center(child: RollingText(text, textKey: const Key('roll'))),
      ),
    );

    testWidgets('only the changed digit rolls; at rest one plain Text', (
      t,
    ) async {
      await t.pumpWidget(roll('42%'));
      expect(t.widget<Text>(find.byKey(const Key('roll'))).data, '42%');
      await t.pumpWidget(roll('43%'));
      await t.pump(const Duration(milliseconds: 60));
      // mid-roll: the old and the new digit, the unchanged ones alone
      expect(find.text('2'), findsOneWidget);
      expect(find.text('3'), findsWidgets);
      expect(find.text('4'), findsOneWidget);
      expect(t.widget<Text>(find.byKey(const Key('roll'))).data, '43%');
      await t.pumpAndSettle();
      expect(find.text('2'), findsNothing);
      expect(find.text('43%'), findsOneWidget);
    });

    testWidgets('a change of length swaps at once', (t) async {
      await t.pumpWidget(roll('9%'));
      await t.pumpWidget(roll('10%'));
      await t.pump(const Duration(milliseconds: 60));
      expect(find.text('1'), findsNothing);
      expect(find.text('10%'), findsOneWidget);
    });
  });

  group('the skeleton breathes', () {
    test('a sine from rest to surface-3 and back', () {
      expect(SkeletonPulse.depth(0), 0);
      expect(SkeletonPulse.depth(0.5), closeTo(1, 1e-9));
      expect(SkeletonPulse.depth(1), closeTo(0, 1e-9));
      expect(SkeletonPulse.depth(0.25), closeTo(0.5, 1e-9));
    });

    testWidgets('still with reduced motion: the block at rest', (t) async {
      await t.pumpWidget(
        const MaterialApp(
          home: MediaQuery(
            data: MediaQueryData(disableAnimations: true),
            child: SkeletonPulse(
              child: SkeletonBlock(width: 80, height: 12, strong: false),
            ),
          ),
        ),
      );
      await t.pump(const Duration(milliseconds: 700));
      final box = t.widget<Container>(
        find.descendant(
          of: find.byType(SkeletonBlock),
          matching: find.byType(Container),
        ),
      );
      final cs = Theme.of(t.element(find.byType(SkeletonBlock))).colorScheme;
      expect((box.decoration! as BoxDecoration).color, cs.surfaceContainerLow);
    });
  });
}
