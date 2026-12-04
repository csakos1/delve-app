import 'package:delve/l10n/app_localizations.dart';
import 'package:delve/theme/delve_theme.dart';
import 'package:delve/ui/format.dart';
import 'package:delve/ui/widgets/run_pulse.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

const _pool = [
  'Delving',
  'Digging in',
  'Pondering',
  'Mulling it over',
  'Connecting the dots',
  'Tinkering',
  'Brewing',
];

Future<void> _pulse(
  WidgetTester t, {
  required DateTime since,
  String seed = 'r_1',
  bool still = false,
}) => t.pumpWidget(
  MaterialApp(
    theme: buildDelveTheme(),
    localizationsDelegates: AppLocalizations.localizationsDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
    builder: (context, child) => MediaQuery(
      data: MediaQuery.of(context).copyWith(disableAnimations: still),
      child: child!,
    ),
    home: Scaffold(
      body: Center(
        child: RunPulse(since: since, seed: seed),
      ),
    ),
  ),
);

RunDotsPainter _painter(WidgetTester t) =>
    t
            .widget<CustomPaint>(
              find.descendant(
                of: find.byKey(const Key('run.pulse')),
                matching: find.byType(CustomPaint),
              ),
            )
            .painter!
        as RunDotsPainter;

void main() {
  test('the run clock: seconds, then minutes and seconds, then hours', () {
    expect(elapsedText(Duration.zero), '0s');
    expect(elapsedText(const Duration(seconds: 12)), '12s');
    expect(elapsedText(const Duration(seconds: 59, milliseconds: 900)), '59s');
    expect(elapsedText(const Duration(seconds: 60)), '1m 00s');
    expect(elapsedText(const Duration(seconds: 61)), '1m 01s');
    expect(elapsedText(const Duration(minutes: 12, seconds: 5)), '12m 05s');
    expect(elapsedText(const Duration(seconds: 3599)), '59m 59s');
    expect(elapsedText(const Duration(hours: 1)), '1h 00m');
    expect(
      elapsedText(const Duration(hours: 1, minutes: 2, seconds: 5)),
      '1h 02m',
    );
    expect(elapsedText(const Duration(seconds: -3)), '0s');
  });

  test("a run's word: one of the seven, the same for the same run, and "
      'the runs get different ones', () {
    final l = lookupAppLocalizations(const Locale('en'));
    expect(runPulseLabels(l), _pool);
    final seen = <String>{};
    for (var i = 0; i < 60; i++) {
      final word = runPulseLabel(l, 'run_$i');
      expect(_pool, contains(word));
      expect(runPulseLabel(l, 'run_$i'), word);
      seen.add(word);
    }
    expect(seen.length, greaterThan(3));
  });

  test('a breath: dim at its ends, bright in its middle, ease in-out', () {
    expect(RunDotsPainter.breath(0), 0);
    expect(RunDotsPainter.breath(0.5), closeTo(1, 1e-9));
    expect(RunDotsPainter.breath(0.25), closeTo(0.5, 0.01));
    expect(
      RunDotsPainter.breath(1.25),
      closeTo(RunDotsPainter.breath(0.25), 1e-9),
    );
    expect(RunDotsPainter.breath(0.1), lessThan(0.2));
  });

  testWidgets('the dots turn, the word stays, the clock ticks', (t) async {
    await _pulse(
      t,
      since: DateTime.now().subtract(const Duration(seconds: 58)),
      seed: 'r_dots',
    );
    final word = t.widget<Text>(find.byKey(const Key('run.pulse.label'))).data;
    expect(_pool, contains(word));
    expect(
      t.widget<Text>(find.byKey(const Key('run.pulse.clock'))).data,
      matches(RegExp(r'^5[89]s$')),
    );
    final painter = _painter(t);
    expect(painter.still, isFalse);
    final before = painter.loop.value;
    await t.pump(const Duration(milliseconds: 300));
    expect(painter.loop.value, isNot(before));
    expect(t.binding.hasScheduledFrame, isTrue);
    // a rebuild keeps the word
    await _pulse(
      t,
      since: DateTime.now().subtract(const Duration(seconds: 58)),
      seed: 'r_dots',
    );
    expect(t.widget<Text>(find.byKey(const Key('run.pulse.label'))).data, word);
  });

  testWidgets('reduced motion: the dots stand still', (t) async {
    await _pulse(t, since: DateTime.now(), still: true);
    expect(_painter(t).still, isTrue);
    await t.pumpAndSettle();
    expect(t.widget<Text>(find.byKey(const Key('run.pulse.clock'))).data, '0s');
  });
}
