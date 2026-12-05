import 'dart:math' as math;

import 'package:delve/api/models/models.dart';
import 'package:delve/app/platform.dart';
import 'package:delve/app/router.dart';
import 'package:delve/app/timeline.dart';
import 'package:delve/l10n/app_localizations.dart';
import 'package:delve/ui/desktop/areas.dart';
import 'package:delve/ui/screens/machine_screen.dart';
import 'package:delve/ui/screens/timeline_screen.dart';
import 'package:delve/ui/widgets/page_scaffolds.dart';
import 'package:delve/ui/widgets/status_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/fake_server.dart';
import 'support/harness.dart';

/// The rows of `samples.json`: twelve over three days, ids 200 … 189, the
/// newest first.
List<Map<String, Object?>> sampleRows() =>
    (FakeServer.sample('timeline')['data']! as List<Object?>)
        .cast<Map<String, Object?>>();

/// A server with the timeline (API 27) beside the machine's state: the
/// list ([rows], those of `samples.json` by default) in pages of eight, by
/// category and from `before` on; the upgrade's row (191) whole.
void serveTimeline(
  FakeServer server, {
  int revision = 27,
  List<Map<String, Object?>>? rows,
}) {
  final all = rows ?? sampleRows();
  server
    ..json('GET', '/api/v1/meta', {
      ...FakeServer.meta,
      'api_revision': revision,
    })
    ..json('GET', '/api/v1/inbox', FakeServer.sample('inbox'))
    ..json('GET', '/api/v1/jobs', {'data': <Object?>[], 'updated_at': null})
    ..json('GET', '/api/v1/machine', FakeServer.sample('machine'))
    ..json('GET', '/api/v1/machine/errors', FakeServer.sample('machine_errors'))
    ..on('GET', '/api/v1/timeline', (r) {
      final q = r.uri.queryParameters;
      final before = int.tryParse(q['before'] ?? '');
      final found = [
        for (final e in all)
          if ((q['category'] == null || e['category'] == q['category']) &&
              (before == null || (e['id']! as int) < before))
            e,
      ];
      final size = math.min(int.parse(q['limit'] ?? '50'), 8);
      return FakeReply(200, {
        'data': found.take(size).toList(),
        'more': found.length > size,
        'updated_at': '2026-10-19T21:39:00+00:00',
      });
    })
    ..json('GET', '/api/v1/timeline/191', FakeServer.sample('timeline_event'));
}

TimelineEvent row(int id, DateTime at, {String kind = 'boot'}) => TimelineEvent(
  id: id,
  at: at,
  kind: kind,
  category: 'system',
  severity: TimelineSeverity.info,
  title: 'row $id',
);

void main() {
  final l = lookupAppLocalizations(const Locale('en'));

  test('days: today, yesterday, then the date; rows stay in their order', () {
    final now = DateTime(2026, 11, 30, 10, 0);
    expect(timelineDay(l, DateTime(2026, 11, 30), now), 'Today');
    expect(timelineDay(l, DateTime(2026, 11, 29), now), 'Yesterday');
    expect(timelineDay(l, DateTime(2026, 11, 24), now), 'Tuesday 24 November');
    expect(
      timelineDay(l, DateTime(2025, 12, 31), now),
      'Wednesday 31 December 2025',
    );
    final days = timelineDays([
      row(5, DateTime(2026, 11, 30, 9, 0)),
      row(4, DateTime(2026, 11, 30, 0, 5)),
      row(3, DateTime(2026, 11, 29, 23, 55)),
      row(2, DateTime(2026, 11, 27, 12, 0)),
    ]);
    expect(days.map((d) => d.$1), [
      DateTime(2026, 11, 30),
      DateTime(2026, 11, 29),
      DateTime(2026, 11, 27),
    ]);
    expect(days.map((d) => d.$2.length), [2, 1, 1]);
    expect(days.first.$2.map((e) => e.id), [5, 4]);
    expect(timelineDays(const []), isEmpty);
  });

  test('a reload keeps the older rows already read', () {
    final t = DateTime.utc(2026, 11, 30, 10);
    TimelineEvent at(int id, int minutesAgo) =>
        row(id, t.subtract(Duration(minutes: minutesAgo)));
    final known = [at(5, 10), at(4, 20), at(3, 30), at(2, 40)];
    // two new rows; the first page now ends at 5
    final merged = mergeTimeline([at(7, 1), at(6, 2), at(5, 10)], known);
    expect(merged.map((e) => e.id), [7, 6, 5, 4, 3, 2]);
    // a row written late for an earlier time lands where it belongs
    final late = mergeTimeline([at(8, 15), at(4, 20)], known);
    expect(late.map((e) => e.id), [8, 4, 3, 2]);
    // rows of one moment: the id decides
    final same = mergeTimeline([at(6, 10)], [at(5, 10), at(9, 10)]);
    expect(same.map((e) => e.id), [6, 5]);
    expect(mergeTimeline(const [], known), known);
    expect(mergeTimeline(known, const []), known);
  });

  test('icons and colours: a known kind, else the category', () {
    expect(
      timelineIcon(row(1, DateTime(2026), kind: 'boot')),
      DelveIcons.power,
    );
    expect(
      timelineIcon(row(1, DateTime(2026), kind: 'packages')),
      DelveIcons.packages,
    );
    final later = TimelineEvent(
      id: 1,
      at: DateTime(2026),
      kind: 'solar_flare',
      category: 'packages',
      severity: TimelineSeverity.alert,
      title: 't',
    );
    expect(timelineIcon(later), DelveIcons.packages);
    expect(timelineIcon(row(1, DateTime(2026), kind: 'x')), DelveIcons.info);
    expect(timelineKind(TimelineSeverity.info), isNull);
    expect(timelineKind(TimelineSeverity.warn), StatusKind.warn);
    expect(timelineKind(TimelineSeverity.alert), StatusKind.alert);
  });

  group('the Timeline page', () {
    Future<TestEnv> open(WidgetTester t) async {
      final env = await pumpDelve(
        t,
        before: (env) async => serveTimeline(env.server),
      );
      await t.tap(find.text('More'));
      await t.pumpAndSettle();
      // the tile's live line: the newest row (More B2a)
      expect(find.byKey(const Key('more.tile.timeline')), findsOneWidget);
      await t.tap(find.text('Timeline'));
      await t.pumpAndSettle();
      expect(find.byType(TimelineScreen), findsOneWidget);
      return env;
    }

    final list = find.descendant(
      of: find.byKey(const Key('timeline.list')),
      matching: find.byType(Scrollable),
    );

    Future<void> show(WidgetTester t, Finder what) async {
      await t.scrollUntilVisible(what, 150, scrollable: list.first);
      await t.pumpAndSettle();
    }

    /// A chip of the filter row (it scrolls sideways on a phone).
    Future<void> filter(WidgetTester t, String name) async {
      final chip = find.byKey(Key('timeline.filter.$name'));
      await t.ensureVisible(chip);
      await t.pumpAndSettle();
      await t.tap(chip);
      await t.pumpAndSettle();
    }

    Iterable<Uri> asked(TestEnv env) => env.server.requests
        .where((r) => r.uri.path == '/api/v1/timeline')
        .map((r) => r.uri);

    testWidgets('rows by day, newest first; older ones on demand', (t) async {
      final env = await open(t);
      final first = sampleRows().first;
      final at = DateTime.parse(first['at']! as String);
      // the first page is the newest day
      expect(find.text(timelineDay(l, at, DateTime.now())), findsOneWidget);
      final top = find.byKey(const Key('timeline.event.200'));
      expect(
        find.descendant(
          of: top,
          matching: find.text('Reasoner 32B · Q5 did not load'),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: top,
          matching: find.text('back on Qwen3.8-27B · Q6 · by pixel'),
        ),
        findsOneWidget,
      );
      expect(find.text('hermes-gateway.service is down'), findsOneWidget);
      expect(find.byKey(const Key('timeline.event.192')), findsNothing);
      expect(asked(env).last.queryParameters, {'limit': '$kTimelinePage'});

      final more = find.byKey(const Key('timeline.more'));
      await show(t, more);
      await t.tap(more);
      await t.pumpAndSettle();
      expect(asked(env).last.queryParameters, {
        'limit': '$kTimelinePage',
        'before': '193',
      });
      await show(t, find.byKey(const Key('timeline.event.189')));
      expect(find.text('A transaction failed'), findsOneWidget);
      // nothing older follows
      expect(find.byKey(const Key('timeline.more')), findsNothing);
      expect(t.takeException(), isNull);
    });

    testWidgets('a category; a transaction opens its packages', (t) async {
      final env = await open(t);
      await filter(t, 'packages');
      expect(asked(env).last.queryParameters, {
        'limit': '$kTimelinePage',
        'category': 'packages',
      });
      expect(find.text('The machine booted'), findsNothing);
      expect(find.text('A transaction failed'), findsOneWidget);
      final upgrade = find.byKey(const Key('timeline.event.191'));
      expect(
        find.descendant(of: upgrade, matching: find.text('pacman -Syu')),
        findsOneWidget,
      );

      await t.tap(upgrade);
      await t.pumpAndSettle();
      final sheet = find.byType(TimelinePackagesSheet);
      expect(sheet, findsOneWidget);
      // the placeholders are gone with the answer
      expect(find.byKey(const Key('timeline.packages.loading')), findsNothing);
      expect(env.server.calls, contains('GET /api/v1/timeline/191'));
      Finder inSheet(Finder f) => find.descendant(of: sheet, matching: f);
      expect(inSheet(find.text('3 upgraded, 1 installed')), findsOneWidget);
      expect(inSheet(find.text('linux')), findsOneWidget);
      expect(
        inSheet(find.text('upgraded · 6.17.8.arch1-1 → 6.17.9.arch1-1')),
        findsOneWidget,
      );
      expect(inSheet(find.text('installed · 1:2.0-1')), findsOneWidget);
      expect(
        t.widget<Text>(find.byKey(const Key('timeline.packages.notes'))).data,
        '2 warnings · 1 .pacnew file',
      );
      await t.tap(find.byKey(const Key('timeline.sheet.close')));
      await t.pumpAndSettle();
      expect(sheet, findsNothing);

      // back to all of them
      await filter(t, 'all');
      expect(asked(env).last.queryParameters, {'limit': '$kTimelinePage'});
      expect(find.byKey(const Key('timeline.event.200')), findsOneWidget);
    });

    testWidgets('a category with nothing in it says so', (t) async {
      await pumpDelve(
        t,
        before: (env) async {
          serveTimeline(env.server);
          env.server.json('GET', '/api/v1/timeline', {
            'data': <Object?>[],
            'more': false,
            'updated_at': null,
          });
        },
      );
      await t.tap(find.text('More'));
      await t.pumpAndSettle();
      await t.tap(find.text('Timeline'));
      await t.pumpAndSettle();
      expect(
        t.widget<Text>(find.byKey(const Key('timeline.empty'))).data,
        'Nothing has happened yet',
      );
      await filter(t, 'llama');
      expect(
        t.widget<Text>(find.byKey(const Key('timeline.empty'))).data,
        'Nothing of this kind yet',
      );
    });

    testWidgets('a failed load says why, and Retry reads again', (t) async {
      final env = await pumpDelve(
        t,
        before: (env) async {
          serveTimeline(env.server);
          env.server.json(
            'GET',
            '/api/v1/timeline',
            FakeServer.detail('boom', 'boom'),
            status: 500,
          );
        },
      );
      await t.tap(find.text('More'));
      await t.pumpAndSettle();
      await t.tap(find.text('Timeline'));
      await t.pumpAndSettle();
      expect(find.textContaining("Couldn't load the timeline"), findsOneWidget);
      serveTimeline(env.server);
      await t.tap(find.text('Retry'));
      await t.pumpAndSettle();
      expect(find.byKey(const Key('timeline.event.200')), findsOneWidget);
    });

    testWidgets('a big text size does not overflow', (t) async {
      t.platformDispatcher.textScaleFactorTestValue = 1.3;
      addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
      await open(t);
      await show(t, find.byKey(const Key('timeline.event.193')));
      expect(t.takeException(), isNull);
    });
  });

  group('beside the machine', () {
    testWidgets('the Machine card ends with the Timeline\'s row: what '
        'happened last; the row opens the Timeline, the card the Machine '
        'screen', (t) async {
      // the newest row an hour ago: its warning still speaks (N702)
      final rows = sampleRows();
      final env = await pumpDelve(
        t,
        before: (env) async => serveTimeline(
          env.server,
          rows: [
            {
              ...rows.first,
              'at': DateTime.now()
                  .toUtc()
                  .subtract(const Duration(hours: 1))
                  .toIso8601String(),
            },
            ...rows.skip(1),
          ],
        ),
      );
      await t.tap(find.text('Dashboard').last);
      await t.pumpAndSettle();
      final card = find.byKey(const Key('dashboard.machine'));
      await t.scrollUntilVisible(card, 200);
      await t.pumpAndSettle();
      final row = find.byKey(const Key('dashboard.machine.timeline'));
      expect(find.descendant(of: card, matching: row), findsOneWidget);
      expect(
        find.descendant(of: row, matching: find.text('Timeline')),
        findsOneWidget,
      );
      final line = t.widget<Text>(
        find.byKey(const Key('dashboard.machine.timeline.event')),
      );
      expect(line.data, 'Reasoner 32B · Q5 did not load');
      // no icon before the word; the trouble is a word on the right, and
      // the time is under it, beside what happened
      expect(
        find.descendant(of: row, matching: find.byType(SymbolIcon)),
        findsOneWidget,
      );
      final word = find.byKey(const Key('dashboard.machine.timeline.state'));
      final time = find.byKey(const Key('dashboard.machine.timeline.time'));
      expect(word, findsOneWidget);
      expect(t.getTopLeft(time).dy, greaterThan(t.getBottomLeft(word).dy));
      expect(line.style!.color, isNot(t.widget<Text>(time).style!.color));
      expect(
        env.server.requests
            .where((r) => r.uri.path == '/api/v1/timeline')
            .map((r) => r.uri.queryParameters),
        contains(equals({'limit': '1'})),
      );

      await t.ensureVisible(row);
      await t.pumpAndSettle();
      await t.tap(row);
      await t.pumpAndSettle();
      expect(find.byType(TimelineScreen), findsOneWidget);
      expect(find.byType(MachineScreen), findsNothing);
      await t.pageBack();
      await t.pumpAndSettle();
      expect(find.byType(TimelineScreen), findsNothing);

      // the rest of the card is still the Machine screen's
      await t.ensureVisible(card);
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('dashboard.machine.state')));
      await t.pumpAndSettle();
      expect(find.byType(MachineScreen), findsOneWidget);
      expect(t.takeException(), isNull);
    });

    testWidgets('the Machine screen leads to the Timeline', (t) async {
      await pumpDelve(t, before: (env) async => serveTimeline(env.server));
      await t.tap(find.text('More'));
      await t.pumpAndSettle();
      await t.tap(find.text('Machine'));
      await t.pumpAndSettle();
      expect(find.byType(MachineScreen), findsOneWidget);
      // the summary's footer: what happened last, and the way there
      final row = find.byKey(const Key('machine.timeline'));
      expect(
        find.descendant(
          of: find.byKey(const Key('machine.summary')),
          matching: row,
        ),
        findsOneWidget,
      );
      expect(
        t.widget<Text>(find.byKey(const Key('machine.timeline.event'))).data,
        'Reasoner 32B · Q5 did not load',
      );
      // a warning weeks old: no word any more (N702)
      expect(find.byKey(const Key('machine.timeline.state')), findsNothing);
      await t.tap(row);
      await t.pumpAndSettle();
      expect(find.byType(TimelineScreen), findsOneWidget);
      expect(find.byKey(const Key('timeline.event.200')), findsOneWidget);
    });

    testWidgets('a server without the timeline: none of it', (t) async {
      final env = await pumpDelve(
        t,
        before: (env) async => serveTimeline(env.server, revision: 26),
      );
      await t.tap(find.text('Dashboard').last);
      await t.pumpAndSettle();
      await t.scrollUntilVisible(
        find.byKey(const Key('dashboard.machine')),
        200,
      );
      await t.pumpAndSettle();
      expect(find.byKey(const Key('dashboard.machine.timeline')), findsNothing);
      await t.tap(find.text('More'));
      await t.pumpAndSettle();
      expect(find.text('Machine'), findsOneWidget);
      expect(find.text('Timeline'), findsNothing);
      await t.tap(find.text('Machine'));
      await t.pumpAndSettle();
      expect(find.byKey(const Key('machine.timeline')), findsNothing);
      expect(env.server.calls, isNot(contains('GET /api/v1/timeline')));
    });
  });

  testWidgets('the desktop: an area of the rail, the packages in a dialog', (
    t,
  ) async {
    Future<void> frames() async {
      for (var i = 0; i < 10; i++) {
        await t.pump(const Duration(milliseconds: 50));
      }
    }

    await pumpDelve(
      t,
      caps: PlatformCaps.linux(host: 'archlinux'),
      window: const Size(1440, 900),
      settle: false,
      before: (env) async => serveTimeline(env.server),
    );
    await frames();
    // under Machine in the rail
    final rail = find.byKey(const Key('rail.timeline'));
    expect(rail, findsOneWidget);
    expect(
      t.getTopLeft(rail).dy,
      greaterThan(t.getTopLeft(find.byKey(const Key('rail.machine'))).dy),
    );
    expect(
      t.getTopLeft(rail).dy,
      lessThan(t.getTopLeft(find.byKey(const Key('rail.observability'))).dy),
    );
    await t.tap(find.byKey(const Key('rail.machine')));
    await frames();
    expect(find.byType(MachineScreen), findsOneWidget);
    // the summary's row leads there as well
    await t.tap(find.byKey(const Key('machine.timeline')));
    await frames();
    expect(find.byType(TimelineScreen), findsOneWidget);
    expect(find.byType(MachineScreen), findsNothing);
    expect(DesktopArea.of(Routes.timeline), DesktopArea.timeline);
    expect(find.byKey(const Key('timeline.event.200')), findsOneWidget);
    // one column of the detail width, the filters above it
    expect(
      t.getSize(find.byKey(const Key('timeline.column'))).width,
      lessThanOrEqualTo(720),
    );
    await t.tap(find.byKey(const Key('timeline.filter.packages')));
    await frames();
    await t.tap(find.byKey(const Key('timeline.event.191')));
    await frames();
    expect(find.byKey(const Key('desktop.dialog')), findsOneWidget);
    expect(find.byType(TimelinePackagesSheet), findsOneWidget);
    expect(find.text('nvidia-open'), findsOneWidget);
    await t.tap(find.byKey(const Key('timeline.sheet.close')));
    await frames();
    expect(find.byType(TimelinePackagesSheet), findsNothing);
    // the rail goes between the two
    await t.tap(find.byKey(const Key('rail.machine')));
    await frames();
    expect(find.byType(MachineScreen), findsOneWidget);
    expect(find.byType(TimelineScreen), findsNothing);
    await t.tap(rail);
    await frames();
    expect(find.byType(TimelineScreen), findsOneWidget);
    expect(find.byType(MachineScreen), findsNothing);
  });
}
