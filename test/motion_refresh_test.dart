import 'dart:async';

import 'package:delve/app/platform.dart';
import 'package:delve/haptics/haptics.dart';
import 'package:delve/l10n/app_localizations.dart';
import 'package:delve/terminal/secrets.dart';
import 'package:delve/terminal/terminal_providers.dart';
import 'package:delve/theme/delve_theme.dart';
import 'package:delve/ui/widgets/delve_refresh.dart';
import 'package:delve/ui/widgets/swipe_reveal.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart' show RenderProxyBox;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/haptics_fakes.dart';

/// H2a: the pull to refresh (M1 · A) and the swipe's haptics.
void main() {
  late FakeHaptics fake;

  Widget app(Widget child, {bool reduced = false}) {
    fake = FakeHaptics();
    return ProviderScope(
      overrides: [
        hapticsPlatformProvider.overrideWithValue(fake),
        terminalStoreProvider.overrideWithValue(MemorySecretStore()),
        platformCapsProvider.overrideWithValue(PlatformCaps.android),
      ],
      child: MaterialApp(
        theme: buildDelveTheme(),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        builder: reduced
            ? (context, child) => MediaQuery(
                data: MediaQuery.of(context).copyWith(disableAnimations: true),
                child: child!,
              )
            : null,
        home: Scaffold(body: child),
      ),
    );
  }

  /// Real time between two haptics (the 35 ms gap drops a second one).
  Future<void> gap(WidgetTester t) =>
      t.runAsync(() => Future<void>.delayed(Haptics.minGap * 2));

  group('DelveRefresh', () {
    late ValueNotifier<List<String>> rows;
    late int refreshes;
    Completer<Object?>? pending;

    setUp(() {
      rows = ValueNotifier([for (var i = 0; i < 30; i++) 'item $i']);
      refreshes = 0;
      pending = null;
    });

    Widget list() => DelveRefresh(
      onRefresh: () {
        refreshes++;
        pending = Completer<Object?>();
        return pending!.future;
      },
      items: () => rows.value,
      child: ValueListenableBuilder<List<String>>(
        valueListenable: rows,
        builder: (context, r, _) => ListView(
          key: const Key('list'),
          children: [for (final x in r) SizedBox(height: 64, child: Text(x))],
        ),
      ),
    );

    /// The refresh came back: a frame for the list, one for the words (no
    /// time passes).
    Future<void> words(WidgetTester t) async {
      for (var i = 0; i < 3; i++) {
        await t.pump();
      }
    }

    /// The first row's top under the list's own.
    double top(WidgetTester t, [String first = 'item 0']) =>
        t.getTopLeft(find.text(first)).dy -
        t.getTopLeft(find.byKey(const Key('list'))).dy;

    /// A finger down on the list and [finger] dp down: past the slop first
    /// (that way counts too), then the rest.
    Future<TestGesture> pull(WidgetTester t, double finger) async {
      final g = await t.startGesture(
        t.getCenter(find.byKey(const Key('list'))),
      );
      await g.moveBy(const Offset(0, 20));
      await t.pump();
      await g.moveBy(Offset(0, finger - 20));
      await t.pump();
      return g;
    }

    test('follows at 0.55, past 120 dp at a quarter of that', () {
      expect(DelveRefresh.shown(0), 0);
      expect(DelveRefresh.shown(100), closeTo(55, 1e-9));
      const knee = 120 / 0.55;
      expect(DelveRefresh.shown(knee), closeTo(120, 1e-9));
      expect(DelveRefresh.shown(knee + 40), closeTo(120 + 40 * 0.55 / 4, 1e-9));
      for (final o in [0.0, 30.0, 72.0, 120.0, 150.0]) {
        expect(DelveRefresh.shown(DelveRefresh.travelFor(o)), closeTo(o, 1e-9));
      }
    });

    testWidgets('past the line: it holds at 56, refreshes, says "2 new" and '
        'closes with a snap', (t) async {
      await t.pumpWidget(app(list()));
      final g = await pull(t, 200);
      expect(top(t), closeTo(DelveRefresh.shown(200), 0.5));
      expect(find.byKey(const Key('refresh.level')), findsOneWidget);
      expect(fake.names, contains('click 0.80'), reason: 'thresholdIn');
      await g.up();
      await t.pump();
      expect(refreshes, 1);
      await t.pump(const Duration(milliseconds: 600));
      expect(top(t), closeTo(DelveRefresh.hold, 0.5));
      expect(find.byKey(const Key('refresh.level')), findsOneWidget);

      rows.value = ['new a', 'new b', ...rows.value];
      pending!.complete(true);
      await words(t);
      expect(find.text('2 new'), findsOneWidget);
      // still held while it says so
      expect(top(t, 'new a'), closeTo(DelveRefresh.hold, 0.5));

      await gap(t);
      fake.played.clear();
      await t.pumpAndSettle();
      expect(top(t, 'new a'), 0);
      expect(find.byKey(const Key('refresh.level')), findsNothing);
      expect(fake.names, ['lowTick 0.75'], reason: 'snap 0.5 as it lands');
      expect(refreshes, 1);
    });

    testWidgets('nothing new: "up to date", no snap; a failure: "couldn\'t '
        'check"', (t) async {
      await t.pumpWidget(app(list()));
      var g = await pull(t, 200);
      await g.up();
      await t.pump(const Duration(milliseconds: 600));
      pending!.complete(null);
      await words(t);
      expect(find.text('up to date'), findsOneWidget);
      await gap(t);
      fake.played.clear();
      await t.pumpAndSettle();
      expect(top(t), 0);
      expect(fake.names, isEmpty);

      g = await pull(t, 200);
      await g.up();
      await t.pump(const Duration(milliseconds: 600));
      expect(refreshes, 2);
      pending!.complete(false);
      await words(t);
      expect(find.text("couldn't check"), findsOneWidget);
      await t.pumpAndSettle();
      expect(top(t), 0);
    });

    testWidgets('short of the line: teeth only, back without a refresh', (
      t,
    ) async {
      await t.pumpWidget(app(list()));
      final g = await pull(t, 80);
      expect(top(t), closeTo(DelveRefresh.shown(80), 0.5));
      expect(fake.names, isNotEmpty);
      expect(
        fake.names.every((n) => n.startsWith('tick ')),
        isTrue,
        reason: 'detents, no thresholdIn: ${fake.names}',
      );
      await g.up();
      await t.pumpAndSettle();
      expect(refreshes, 0);
      expect(top(t), 0);
      expect(find.byKey(const Key('refresh.level')), findsNothing);
    });

    testWidgets('a finger going back up closes the gap before the list '
        'scrolls', (t) async {
      await t.pumpWidget(app(list()));
      final g = await pull(t, 100);
      expect(top(t), closeTo(55, 0.5));
      await g.moveBy(const Offset(0, -100));
      await t.pump();
      expect(top(t), closeTo(0, 0.5));
      await g.moveBy(const Offset(0, -50));
      await t.pump();
      expect(top(t), closeTo(-50, 0.5));
      await g.up();
      await t.pumpAndSettle();
      expect(refreshes, 0);
    });

    testWidgets('a drag that starts down the list does not pull', (t) async {
      await t.pumpWidget(app(list()));
      await t.drag(find.byKey(const Key('list')), const Offset(0, -300));
      await t.pumpAndSettle();
      expect(find.text('item 0'), findsNothing, reason: 'scrolled away');
      final g = await t.startGesture(
        t.getCenter(find.byKey(const Key('list'))),
      );
      await g.moveBy(const Offset(0, 20));
      await t.pump();
      await g.moveBy(const Offset(0, 600));
      await t.pump();
      expect(find.byKey(const Key('refresh.level')), findsNothing);
      await g.up();
      await t.pumpAndSettle();
      expect(refreshes, 0);
      expect(top(t), 0);
    });

    testWidgets('a long load: after 4 s "still checking · 4 s"', (t) async {
      await t.pumpWidget(app(list()));
      final g = await pull(t, 200);
      await g.up();
      await t.pump(const Duration(milliseconds: 600));
      // the level's clock: its first frame is 0
      await t.pump();
      expect(find.textContaining('still checking'), findsNothing);
      await t.pump(const Duration(milliseconds: 4100));
      expect(find.text('still checking · 4 s'), findsOneWidget);
      pending!.complete(true);
      await t.pumpAndSettle();
      expect(top(t), 0);
    });

    testWidgets('reduced motion: the hold and the closing at once, the '
        'haptics stay', (t) async {
      await t.pumpWidget(app(list(), reduced: true));
      final g = await pull(t, 200);
      expect(top(t), closeTo(DelveRefresh.shown(200), 0.5));
      expect(fake.names, contains('click 0.80'));
      await g.up();
      await t.pump();
      await t.pump();
      expect(top(t), closeTo(DelveRefresh.hold, 0.5));
      rows.value = ['new a', ...rows.value];
      pending!.complete(true);
      await words(t);
      expect(find.text('1 new'), findsOneWidget);
      await gap(t);
      fake.played.clear();
      // an animation ends once its time is past (not at it)
      await t.pump(DelveRefresh.newShown + const Duration(milliseconds: 16));
      await t.pump();
      await t.pump();
      expect(top(t, 'new a'), 0);
      await t.pumpAndSettle();
      expect(fake.names, ['lowTick 0.75']);
    });
  });

  group('SwipeReveal', () {
    testWidgets('a rebuild of the list lays no row out again (H5a-4: no '
        'LayoutBuilder)', (t) async {
      final open = ValueNotifier<String?>(null);
      final tick = ValueNotifier<int>(0);
      addTearDown(open.dispose);
      addTearDown(tick.dispose);
      var layouts = 0;
      await t.pumpWidget(
        app(
          ValueListenableBuilder<int>(
            valueListenable: tick,
            builder: (context, n, _) => _LayoutCount(
              onLayout: () => layouts++,
              child: SwipeReveal(
                id: 'a',
                open: open,
                icon: Icons.archive_outlined,
                label: 'Archive',
                onAction: () async => n >= 0,
                child: const SizedBox(
                  height: 64,
                  child: Center(child: Text('row')),
                ),
              ),
            ),
          ),
        ),
      );
      final before = layouts;
      expect(before, greaterThan(0));
      tick.value++;
      await t.pump();
      tick.value++;
      await t.pump();
      expect(layouts, before);

      // the swipe still knows the row's width: it opens and acts
      final g = await t.startGesture(t.getCenter(find.text('row')));
      await g.moveBy(const Offset(-20, 0));
      await t.pump();
      await g.moveBy(const Offset(-200, 0));
      await t.pump();
      await g.up();
      await t.pumpAndSettle();
      expect(find.byKey(const Key('swipe.action')), findsOneWidget);
    });

    testWidgets('teeth on the way, the line where the action shows, a snap '
        'as it lands open, a confirm as it slides out', (t) async {
      final open = ValueNotifier<String?>(null);
      addTearDown(open.dispose);
      var done = 0;
      await t.pumpWidget(
        app(
          SwipeReveal(
            id: 'a',
            open: open,
            icon: Icons.archive_outlined,
            label: 'Archive',
            onAction: () async {
              done++;
              return true;
            },
            child: const SizedBox(
              height: 64,
              child: Center(child: Text('row')),
            ),
          ),
        ),
      );
      final g = await t.startGesture(t.getCenter(find.text('row')));
      await g.moveBy(const Offset(-20, 0));
      await t.pump();
      // a tooth on the way, then past where the action shows whole
      await g.moveBy(const Offset(-40, 0));
      await t.pump();
      await g.moveBy(const Offset(-160, 0));
      await t.pump();
      expect(fake.names.first, startsWith('tick '), reason: 'a detent');
      expect(fake.names, contains('click 0.80'), reason: 'thresholdIn');
      await gap(t);
      fake.played.clear();
      await g.up();
      await t.pumpAndSettle();
      expect(open.value, 'a');
      expect(fake.names, hasLength(1));
      expect(fake.names.single, startsWith('lowTick '), reason: 'the snap');

      await gap(t);
      fake.played.clear();
      // on the action where it shows (the open row covers the rest)
      await t.tapAt(
        t.getTopRight(find.byKey(const Key('swipe.action'))) +
            const Offset(-24, 32),
      );
      await t.pumpAndSettle();
      expect(done, 1);
      expect(fake.names, ['click 0.30 + click 0.60'], reason: 'confirm 0.6');
    });
  });
}

/// Counts its layouts (H5a-4).
class _LayoutCount extends SingleChildRenderObjectWidget {
  const _LayoutCount({required this.onLayout, super.child});

  final VoidCallback onLayout;

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderLayoutCount(onLayout);

  @override
  void updateRenderObject(
    BuildContext context,
    _RenderLayoutCount renderObject,
  ) => renderObject.onLayout = onLayout;
}

class _RenderLayoutCount extends RenderProxyBox {
  _RenderLayoutCount(this.onLayout);

  VoidCallback onLayout;

  @override
  void performLayout() {
    onLayout();
    super.performLayout();
  }
}
