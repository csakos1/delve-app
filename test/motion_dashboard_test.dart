import 'dart:math' as math;

import 'package:delve/api/models/models.dart';
import 'package:delve/app/platform.dart';
import 'package:delve/app/system.dart';
import 'package:delve/haptics/haptics.dart';
import 'package:delve/l10n/app_localizations.dart';
import 'package:delve/terminal/secrets.dart';
import 'package:delve/terminal/terminal_providers.dart';
import 'package:delve/theme/delve_theme.dart';
import 'package:delve/ui/widgets/chart_paint.dart';
import 'package:delve/ui/widgets/hold_press.dart';
import 'package:delve/ui/widgets/model_ui.dart';
import 'package:delve/ui/widgets/rolling_text.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/haptics_fakes.dart';
import 'system_test.dart'
    show failedSwitch, idle, presetsWith, q6k, switching, withLlama;

/// The system view as nothing loads it: [ModelRow] only reads `busy`.
class _System extends SystemController {
  @override
  SystemView build() => const SystemView();
}

/// The Q6 preset loaded, the switch over.
Map<String, Object?> readyQ6() => withLlama(
  {'preset': q6k, 'models': presetsWith(q6k), 'quant': 'Q6_K'},
  queue: const {'active': 0, 'queued': 0},
);

/// H4a: the Dashboard's motion – the model switch (M5 · A), the line that
/// rolls, the figures that roll on the end edge, a chart's first draw, a
/// link held to copy. (The rest in their screens' tests.)
void main() {
  late FakeHaptics fake;

  Widget app(Widget child, {bool reduced = false}) {
    fake = FakeHaptics();
    return ProviderScope(
      overrides: [
        hapticsPlatformProvider.overrideWithValue(fake),
        terminalStoreProvider.overrideWithValue(MemorySecretStore()),
        platformCapsProvider.overrideWithValue(PlatformCaps.android),
        systemProvider.overrideWith(_System.new),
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

  group('M5 · A: a model switch on the Model row', () {
    final row = find.byKey(const Key('system.model'));
    final line = find.byKey(const Key('system.model.line'));
    SystemInfo info(Map<String, Object?> json) => SystemInfo.fromJson(json);
    double fill(WidgetTester t) => t
        .widget<FractionallySizedBox>(
          find.descendant(
            of: line,
            matching: find.byType(FractionallySizedBox),
          ),
        )
        .widthFactor!;
    // the row's two transforms: the settle (nearest), the shake around it
    Transform around(WidgetTester t, int i) => t.widget<Transform>(
      find.ancestor(of: row, matching: find.byType(Transform)).at(i),
    );
    double scale(WidgetTester t) => around(t, 0).transform.storage[0];
    double shift(WidgetTester t) => around(t, 1).transform.getTranslation().x;
    Color? colour(WidgetTester t) => t.widget<Material>(row).color;

    /// The row with [json]; the returned notifier changes what it shows.
    Future<ValueNotifier<SystemInfo>> show(
      WidgetTester t,
      Map<String, Object?> json, {
      bool reduced = false,
      bool covered = false,
    }) async {
      final v = ValueNotifier(info(json));
      addTearDown(v.dispose);
      Widget body = ValueListenableBuilder<SystemInfo>(
        valueListenable: v,
        builder: (_, i, _) => Padding(
          padding: const EdgeInsets.all(24),
          child: ModelRow(info: i),
        ),
      );
      if (covered) body = TickerMode(enabled: false, child: body);
      await t.pumpWidget(app(body, reduced: reduced));
      await t.pump();
      await gap(t);
      fake.played.clear();
      return v;
    }

    test('the line: 1 − e^(−t/τ) of 94 %, never past it', () {
      expect(ModelRow.lineAt(Duration.zero), 0);
      expect(
        ModelRow.lineAt(ModelRow.tau),
        closeTo(ModelRow.lineTop * (1 - math.exp(-1)), 1e-9),
      );
      final long = ModelRow.lineAt(const Duration(minutes: 10));
      expect(long, lessThan(ModelRow.lineTop));
      expect(long, greaterThan(0.93));
    });

    testWidgets('it begins: the row breathes, its line runs from the '
        "desktop's start and slows, silently; ready: the line fills and "
        'goes, the row settles from 0.975 with a wake', (t) async {
      final v = await show(t, idle());
      expect(line, findsNothing);
      v.value = info(switching());
      await t.pump();
      await t.pump(const Duration(milliseconds: 600));
      expect(line, findsOneWidget);
      final first = fill(t);
      // the desktop started 14 s ago: the line is on its way already
      expect(
        first,
        closeTo(ModelRow.lineAt(const Duration(seconds: 14)), 0.03),
      );
      await t.pump(const Duration(milliseconds: 600)); // half a breath
      expect(colour(t), isNot(Colors.transparent));
      await t.pump(const Duration(seconds: 3));
      expect(fill(t), greaterThan(first));
      expect(fill(t), lessThan(ModelRow.lineTop));
      expect(fake.names, isEmpty, reason: 'loading is silent');

      v.value = info(readyQ6());
      await t.pump();
      expect(fake.names, ['slowRise 0.50 + click 1.00']);
      expect(scale(t), closeTo(ModelRow.settleFrom, 0.005));
      await t.pumpAndSettle();
      expect(line, findsNothing);
      expect(scale(t), 1);
      expect(t.takeException(), isNull);
    });

    testWidgets('opened during a switch, then it fails: the line from where '
        'the switch is, then it goes; the row shakes with a reject', (t) async {
      final v = await show(t, switching());
      await t.pump(const Duration(milliseconds: 100));
      expect(line, findsOneWidget);
      expect(
        fill(t),
        closeTo(ModelRow.lineAt(const Duration(seconds: 14)), 0.03),
      );
      v.value = info(failedSwitch());
      await t.pump();
      expect(fake.names, ['click 1.00 + lowTick 0.50']);
      await t.pump(const Duration(milliseconds: 40));
      expect(shift(t), isNot(0));
      await t.pumpAndSettle();
      expect(shift(t), 0);
      expect(scale(t), 1);
      expect(line, findsNothing);
    });

    testWidgets('reduced motion: no breath and no settle; the line runs; '
        'the wake stays', (t) async {
      final v = await show(t, idle(), reduced: true);
      v.value = info(switching());
      await t.pump();
      await t.pump(const Duration(milliseconds: 1200));
      expect(colour(t), Colors.transparent);
      expect(line, findsOneWidget);
      v.value = info(readyQ6());
      await t.pump();
      expect(fake.names, ['slowRise 0.50 + click 1.00']);
      expect(scale(t), 1);
      await t.pumpAndSettle();
      expect(line, findsNothing);
    });

    testWidgets('out of sight (a covered page): ready says nothing', (t) async {
      final v = await show(t, switching(), covered: true);
      v.value = info(readyQ6());
      await t.pump();
      expect(fake.names, isEmpty);
    });
  });

  group('RollingLine', () {
    Widget name(String text, {bool reduced = false}) => MaterialApp(
      builder: reduced
          ? (context, child) => MediaQuery(
              data: MediaQuery.of(context).copyWith(disableAnimations: true),
              child: child!,
            )
          : null,
      home: Scaffold(
        body: Align(
          alignment: Alignment.topLeft,
          child: SizedBox(
            width: 300,
            child: RollingLine(
              text,
              textKey: const Key('name'),
              textAlign: TextAlign.end,
            ),
          ),
        ),
      ),
    );

    testWidgets('a new name rolls in from below, the old one leaves '
        'upward; one keyed Text throughout', (t) async {
      const before = 'Qwen3.8-27B · IQ4_XS';
      const after = 'Reasoner-32B · Q4_K_M';
      await t.pumpWidget(name(before));
      await t.pumpWidget(name(after));
      await t.pump(const Duration(milliseconds: 100));
      expect(find.text(before), findsOneWidget);
      expect(t.widget<Text>(find.byKey(const Key('name'))).data, after);
      expect(
        t.getTopLeft(find.text(before)).dy,
        lessThan(t.getTopLeft(find.byKey(const Key('name'))).dy),
      );
      await t.pumpAndSettle();
      expect(find.text(before), findsNothing);
      expect(find.text(after), findsOneWidget);
    });

    testWidgets('reduced motion: at once', (t) async {
      await t.pumpWidget(name('a', reduced: true));
      await t.pumpWidget(name('b', reduced: true));
      await t.pump(const Duration(milliseconds: 50));
      expect(find.text('a'), findsNothing);
      expect(find.text('b'), findsOneWidget);
    });
  });

  testWidgets('RollingText on the end edge: the rolling figures stand where '
      'the text stands (the GPU row)', (t) async {
    Widget figures(String s) => MaterialApp(
      home: Scaffold(
        body: Align(
          alignment: Alignment.topLeft,
          child: SizedBox(
            width: 300,
            child: RollingText(
              s,
              textKey: const Key('figures'),
              textAlign: TextAlign.end,
            ),
          ),
        ),
      ),
    );
    await t.pumpWidget(figures('64 °C'));
    await t.pumpWidget(figures('65 °C'));
    await t.pump(const Duration(milliseconds: 60));
    // mid-roll the unchanged "C" is a character of its own, on the end edge
    expect(t.getTopRight(find.text('C')).dx, closeTo(300, 1));
    await t.pumpAndSettle();
    expect(find.text('C'), findsNothing);
    expect(t.widget<Text>(find.byKey(const Key('figures'))).data, '65 °C');
  });

  group('ChartReveal', () {
    test("the clip: from the left edge to the plot's left plus the share", () {
      const size = Size(344, 122);
      const plot = Rect.fromLTRB(44, 8, 344, 100);
      expect(
        ChartReveal.revealClip(size, plot, 0),
        const Rect.fromLTRB(0, 0, 44, 122),
      );
      expect(ChartReveal.revealClip(size, plot, 0.5).right, 194);
      expect(ChartReveal.revealClip(size, plot, 1).right, 344);
      expect(ChartReveal.revealClip(size, plot, 1.2).right, 344);
    });

    testWidgets('the first draw runs 0 → 1 in 300 ms; a rebuild does not '
        'run it again; reduced motion: whole at once', (t) async {
      Animation<double>? reveal;
      Widget chart(int data, {bool reduced = false}) => MaterialApp(
        builder: reduced
            ? (context, child) => MediaQuery(
                data: MediaQuery.of(context).copyWith(disableAnimations: true),
                child: child!,
              )
            : null,
        home: ChartReveal(
          builder: (context, r) {
            reveal = r;
            return Text('$data');
          },
        ),
      );
      await t.pumpWidget(chart(0));
      expect(reveal!.value, 0);
      await t.pump(const Duration(milliseconds: 150));
      expect(reveal!.value, inExclusiveRange(0, 1));
      await t.pumpAndSettle();
      expect(reveal!.value, 1);
      await t.pumpWidget(chart(1));
      expect(reveal!.value, 1);

      await t.pumpWidget(const SizedBox());
      await t.pumpWidget(chart(2, reduced: true));
      expect(reveal!.value, 1);
    });
  });

  testWidgets('HoldToCopy: a tap goes through; held, the charge, and at '
      '450 ms the link is copied (copy in place of fire)', (t) async {
    String? copied;
    t.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async {
        if (call.method == 'Clipboard.setData') {
          copied = (call.arguments as Map)['text'] as String?;
        }
        return null;
      },
    );
    addTearDown(
      () => t.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        null,
      ),
    );
    var taps = 0;
    await t.pumpWidget(
      app(
        Align(
          alignment: Alignment.topLeft,
          child: HoldToCopy(
            url: 'https://example.com/x',
            child: InkWell(
              key: const Key('row'),
              onTap: () => taps++,
              child: const SizedBox(height: 56, width: 300),
            ),
          ),
        ),
      ),
    );
    await gap(t);
    fake.played.clear();
    final rowAt = t.getCenter(find.byKey(const Key('row')));
    await t.tapAt(rowAt);
    await t.pump();
    expect(taps, 1);
    expect(copied, isNull);
    expect(fake.names, isEmpty);

    final g = await t.startGesture(rowAt);
    await t.pump();
    await t.pump(const Duration(milliseconds: 200));
    expect(fake.names, ['slowRise 0.35']);
    await gap(t);
    await t.pump(const Duration(milliseconds: 300)); // past 450 ms
    expect(fake.names, ['slowRise 0.35', 'tick 0.60 + tick 0.40']);
    await g.up();
    await t.pumpAndSettle();
    expect(copied, 'https://example.com/x');
    expect(find.text('Link copied'), findsOneWidget);
    expect(taps, 1);
  });
}
