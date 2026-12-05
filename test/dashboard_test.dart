import 'package:delve/api/models/models.dart';
import 'package:delve/app/dashboard.dart';
import 'package:delve/data/db/database.dart';
import 'package:delve/data/db/store.dart';
import 'package:delve/theme/delve_colors.dart';
import 'package:delve/ui/format.dart';
import 'package:delve/ui/screens/dashboard_screen.dart';
import 'package:delve/ui/widgets/status_ui.dart';
import 'package:delve/ui/widgets/system_ui.dart';
import 'package:delve/ui/widgets/water_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/intl.dart';

import 'support/fake_server.dart';
import 'support/harness.dart';
import 'support/layout.dart';

AgentCard water(
  String id,
  DateTime ts, {
  double level = 98,
  double? lake = 101,
  double? trend = -2,
  String origin = 'script',
  String type = 'water',
  String station = 'Siófok',
}) => AgentCard(
  id: id,
  type: type,
  severity: 'info',
  ts: ts.toUtc(),
  origin: origin,
  payload: {
    'station': station,
    'level_cm': level,
    'measured_at': ts
        .subtract(const Duration(hours: 2))
        .toUtc()
        .toIso8601String(),
    'lake_avg_cm': ?lake,
    'trend_cm_24h': ?trend,
  },
  receivedAt: ts.toUtc(),
);

Map<String, Object?> json(AgentCard c) => Map<String, Object?>.from(c.toJson())
  ..['ts'] = c.ts.toIso8601String()
  ..['received_at'] = c.receivedAt.toIso8601String();

CardRow row(AgentCard c) => CardRow(
  id: c.id,
  type: c.type,
  severity: c.severity,
  ts: c.ts,
  origin: c.origin,
  payload: c.payload,
  receivedAt: c.receivedAt,
);

void main() {
  final now = DateTime(2026, 10, 20, 21); // a Tuesday evening, local

  group('water readings', () {
    test('lenient payload reading; other cards are not readings', () {
      final r = WaterReading.of(row(water('a', now)))!;
      expect(
        (r.station, r.levelCm, r.lakeAvgCm, r.trendCm),
        ('Siófok', 98.0, 101.0, -2.0),
      );
      expect(r.at, now.subtract(const Duration(hours: 2)).toUtc());
      expect(WaterReading.of(row(water('b', now, type: 'disk'))), isNull);
      final noLake = WaterReading.of(row(water('c', now, lake: null)))!;
      expect(noLake.lakeAvgCm, isNull);
    });

    test('a week ending today, each day its last reading, gaps stay', () {
      WaterReading at(DateTime t, double level) =>
          WaterReading.of(row(water('$t', t, level: level)))!;
      final days = waterDays([
        at(DateTime(2026, 10, 12, 12), 90), // too old
        at(DateTime(2026, 10, 14, 10), 101),
        at(DateTime(2026, 10, 14, 22), 102), // later the same day wins
        at(DateTime(2026, 10, 16, 10), 100),
        at(DateTime(2026, 10, 20, 20), 98),
      ], now);
      expect(days, hasLength(7));
      expect(days.first.day, DateTime(2026, 10, 14));
      expect(days.last.day, DateTime(2026, 10, 20));
      expect(
        [for (final d in days) d.levelCm],
        [102.0, null, 100.0, null, null, null, 98.0],
      );
    });

    test('chart scale: even, at least 8 cm, room for a middle line', () {
      expect(waterScale([98, 101, 104]), (lo: 98.0, hi: 106.0));
      expect(waterScale([100, 100.5]), (lo: 98.0, hi: 106.0));
      expect(waterScale([]), (lo: 0.0, hi: 8.0));
    });

    test('signed centimetres', () {
      expect(signedCm(-2.4), '−2');
      expect(signedCm(1.6), '+2');
      expect(signedCm(0.2), '0');
    });
  });

  group('database', () {
    test('cards upsert by id; filtered by type, origin and time', () async {
      final db = memoryDb();
      addTearDown(db.close);
      await db.putCard(water('a', now.subtract(const Duration(days: 9))));
      await db.putCard(water('b', now.subtract(const Duration(days: 1))));
      await db.putCard(water('c', now, origin: 'agent'));
      await db.putCard(water('d', now));
      await db.putCard(water('d', now, level: 97)); // the same card again
      final rows = await db
          .watchCards(type: 'water', origin: 'script', since: waterSince(now))
          .first;
      expect([for (final r in rows) r.id], ['b', 'd']);
      expect(rows.last.payload['level_cm'], 97);
    });
  });

  group('Dashboard (12)', () {
    Future<TestEnv> openDashboard(
      WidgetTester t, {
      List<AgentCard> cards = const [],
    }) async {
      final env = await pumpDelve(
        t,
        before: (env) async => env.server.on(
          'GET',
          '/api/v1/cards',
          (r) => FakeReply(200, {
            'data': [
              for (final c in cards.reversed)
                if (c.type == r.queryParameters['type']) json(c),
            ],
          }),
        ),
      );
      await t.tap(find.text('Dashboard').last);
      await t.pumpAndSettle();
      return env;
    }

    testWidgets('the latest reading, its change and the week', (t) async {
      final today = DateTime.now();
      final env = await openDashboard(
        t,
        cards: [
          water('y', today.subtract(const Duration(days: 1)), level: 100),
          water('t', today, level: 98.4, lake: 101.2, trend: -2),
        ],
      );
      final calls = [
        for (final r in env.server.requests)
          if (r.uri.path == '/api/v1/cards') r.uri.queryParameters,
      ];
      expect([
        for (final q in calls) q['type'],
      ], containsAll(['water', 'brief']));
      expect(calls.every((q) => q['since'] != null), isTrue);
      expect(find.byKey(const Key('dashboard.brief')), findsNothing);

      expect(find.text('Lake Balaton water level'), findsOneWidget);
      expect(find.text('98 cm', findRichText: true), findsOneWidget);
      expect(find.text('101 cm', findRichText: true), findsOneWidget);
      expect(find.text('Siófok'), findsNWidgets(2)); // label + legend
      expect(find.text('Lake average'), findsNWidgets(2));
      expect(
        t.widget<Text>(find.byKey(const Key('water.trend'))).data,
        '−2 cm',
      );
      expect(
        t.widget<Text>(find.byKey(const Key('water.time'))).data,
        'today ${DateFormat('HH:mm').format(today)}',
      );
      // the change against yesterday ends on the card's right edge
      final waterCard = find.byType(WaterCard);
      expectOnRightEdge(t, find.byKey(const Key('water.trend')), waterCard);
      expectOnRightEdge(t, find.text('vs yesterday'), waterCard);
      expectOnRightEdge(t, find.byKey(const Key('water.time')), waterCard);
      // both legend marks are drawn: the solid line and the two dashes
      expect(t.getSize(find.byKey(const Key('water.legend.solid'))).height, 2);
      final dashes = find.descendant(
        of: find.byKey(const Key('water.legend.dashed')),
        matching: find.byType(ColoredBox),
      );
      expect(dashes, findsNWidgets(2));
      for (final d in dashes.evaluate()) {
        expect(d.size, const Size(8, 2));
      }
      expect(find.byType(WaterChart), findsOneWidget);
      expect(find.byKey(const Key('dashboard.updated')), findsOneWidget);
      expect(find.text('Offline'), findsOneWidget); // no socket in widget tests
    });

    testWidgets('the header keeps its colour; the fade shows while the page '
        'is scrolled', (t) async {
      // bigger text: the page is surely taller than the screen
      t.platformDispatcher.textScaleFactorTestValue = 1.3;
      addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
      final today = DateTime.now();
      final brief = AgentCard.fromJson(FakeServer.sample('card_brief'));
      await openDashboard(
        t,
        cards: [
          water('t', today, level: 98),
          brief.copyWith(ts: today.toUtc()),
        ],
      );
      final page = find.byType(DashboardScreen);
      Color? header() =>
          (t
                      .widget<AnimatedContainer>(
                        find.descendant(
                          of: page,
                          matching: find.byKey(const Key('page.header')),
                        ),
                      )
                      .decoration!
                  as BoxDecoration)
              .color;
      final list = find
          .descendant(of: page, matching: find.byType(ListView))
          .first;

      double fade() => t
          .widget<AnimatedOpacity>(
            find.ancestor(
              of: find.descendant(
                of: page,
                matching: find.byKey(const Key('page.fade')),
              ),
              matching: find.byType(AnimatedOpacity),
            ),
          )
          .opacity;

      expect(header(), delveColorScheme.surface);
      expect(fade(), 0);
      await t.drag(list, const Offset(0, -300));
      await t.pumpAndSettle();
      expect(header(), delveColorScheme.surface);
      expect(fade(), 1);
      await t.drag(list, const Offset(0, 300));
      await t.pumpAndSettle();
      expect(header(), delveColorScheme.surface);
      expect(fade(), 0);
    });

    testWidgets('the morning brief: figures, llama-server, last boot', (
      t,
    ) async {
      final sample = AgentCard.fromJson(FakeServer.sample('card_brief'));
      final brief = sample.copyWith(ts: DateTime.now().toUtc());
      await openDashboard(t, cards: [brief]);
      await t.scrollUntilVisible(find.byKey(const Key('dashboard.brief')), 200);
      expect(find.text('Morning brief'), findsOneWidget);
      String tile(String key) => t
          .widgetList<Text>(
            find.descendant(
              of: find.byKey(Key(key)),
              matching: find.byType(Text),
            ),
          )
          .map((w) => w.data)
          .join('|');
      expect(tile('brief.uptime'), 'Uptime|3 d 4 h');
      expect(tile('brief.updates'), 'Package updates|44');
      expect(tile('brief.incidents'), 'Incidents|1');
      expect(find.text('Last boot'), findsOneWidget);
      expect(
        find.text(
          DateFormat(
            'EEE d MMM HH:mm',
          ).format(DateTime.fromMillisecondsSinceEpoch(1792443359 * 1000)),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: find.byKey(const Key('dashboard.brief')),
          matching: find.text('running'),
        ),
        findsOneWidget,
      );
      // the alerts it was written with speak for the incident (C3)
      final banner = t.widget<StatusBanner>(
        find.byKey(const Key('brief.alerts')),
      );
      expect(
        (banner.text, banner.kind),
        (
          '3 active alerts · GPU 1 is at 91 °C, / is 93.9 % full, +1',
          StatusKind.alert,
        ),
      );
      expect(find.byKey(const Key('brief.incident')), findsNothing);
      expect(find.byKey(const Key('brief.missing')), findsNothing);
      // the machine's part of the brief is the Machine card's (C1): the
      // brief shows none of it
      expect(find.text('Root file system'), findsNothing);
      expect(find.textContaining('delve-failtest.service'), findsNothing);

      // the time, the chip and the boot time end on the card's right edge
      final card = find.byKey(const Key('dashboard.brief'));
      Finder inCard(Finder f) => find.descendant(of: card, matching: f);
      final header = inCard(find.byType(CardHeader));
      expectOnRightEdge(
        t,
        find.descendant(of: header, matching: find.byType(Text)).last,
        card,
      );
      expectOnRightEdge(
        t,
        inCard(find.byKey(const Key('system.llama.status'))),
        card,
      );
      expectOnRightEdge(
        t,
        find.text(
          DateFormat(
            'EEE d MMM HH:mm',
          ).format(DateTime.fromMillisecondsSinceEpoch(1792443359 * 1000)),
        ),
        card,
      );
    });

    Future<void> briefWith(WidgetTester t, Object? alerts) async {
      final sample = AgentCard.fromJson(FakeServer.sample('card_brief'));
      await openDashboard(
        t,
        cards: [
          sample.copyWith(
            ts: DateTime.now().toUtc(),
            payload: {...sample.payload, 'alerts': alerts},
          ),
        ],
      );
      await t.scrollUntilVisible(find.byKey(const Key('dashboard.brief')), 200);
    }

    for (final (name, alerts) in [
      ('an older server or alerts off', null),
      ('none firing', {'firing': 0, 'items': <Object?>[]}),
    ]) {
      testWidgets('$name: the first incident, no alerts line', (t) async {
        await briefWith(t, alerts);
        expect(find.byKey(const Key('brief.alerts')), findsNothing);
        expect(
          find.textContaining('98de85fe6a1f · Script exited'),
          findsOneWidget,
        );
      });
    }

    testWidgets('one warning: its line in the warning colour', (t) async {
      await briefWith(t, {
        'firing': 1,
        'items': [
          {
            'rule': 'disk_space',
            'severity': 'warn',
            'title': '/ is 93.9 % full',
          },
        ],
      });
      final banner = t.widget<StatusBanner>(
        find.byKey(const Key('brief.alerts')),
      );
      expect(
        (banner.text, banner.kind),
        ('1 active alert · / is 93.9 % full', StatusKind.warn),
      );
      expect(find.byKey(const Key('brief.incident')), findsNothing);
    });

    testWidgets('a brief with gaps says what is missing', (t) async {
      final sample = AgentCard.fromJson(FakeServer.sample('card_brief'));
      final brief = sample.copyWith(
        ts: DateTime.now().toUtc(),
        payload: {
          ...sample.payload,
          'uptime_s': null,
          'open_incidents': 0,
          'incidents': <Object?>[],
          'missing': ['host'],
        },
      );
      await openDashboard(t, cards: [brief]);
      await t.scrollUntilVisible(find.byKey(const Key('dashboard.brief')), 200);
      expect(
        find.descendant(
          of: find.byKey(const Key('brief.uptime')),
          matching: find.text('—'),
        ),
        findsOneWidget,
      );
      expect(find.byKey(const Key('brief.incident')), findsNothing);
      expect(find.text('Not available this morning: host'), findsOneWidget);
    });

    testWidgets('the agent\'s own water cards stay out', (t) async {
      await openDashboard(
        t,
        cards: [water('a', DateTime.now(), origin: 'agent')],
      );
      expect(find.textContaining('No water reading yet'), findsOneWidget);
    });

    testWidgets('empty, and a failed reload says why', (t) async {
      final env = await openDashboard(t);
      expect(find.textContaining('No water reading yet'), findsOneWidget);
      env.server.json(
        'GET',
        '/api/v1/cards',
        FakeServer.detail('boom', 'boom'),
        status: 500,
      );
      await t.drag(find.byType(ListView).last, const Offset(0, 400));
      await t.pumpAndSettle();
      expect(find.textContaining("Couldn't reload"), findsOneWidget);
    });

    testWidgets('a big text size does not overflow the card', (t) async {
      t.platformDispatcher.textScaleFactorTestValue = 1.3;
      addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
      await openDashboard(
        t,
        cards: [water('t', DateTime.now(), station: 'Balatonfüred')],
      );
      expect(t.takeException(), isNull);
      expect(find.text('Lake Balaton water level'), findsOneWidget);
    });

    testWidgets('scrolling back up from the bottom does not jump', (t) async {
      // a tall page: the brief leaves the list's cache at the bottom
      t.platformDispatcher.textScaleFactorTestValue = 1.3;
      addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
      final today = DateTime.now();
      final brief = AgentCard.fromJson(FakeServer.sample('card_brief'));
      final cards = [
        water('t', today, level: 98),
        brief.copyWith(ts: today.toUtc()),
      ];
      await pumpDelve(
        t,
        before: (env) async => env.server
          ..on(
            'GET',
            '/api/v1/cards',
            (r) => FakeReply(200, {
              'data': [
                for (final c in cards.reversed)
                  if (c.type == r.queryParameters['type']) json(c),
              ],
            }),
          )
          ..json('GET', '/api/v1/news', FakeServer.sample('news_digest')),
      );
      // bounded pumps: pumpAndSettle can run for minutes on a tall page
      Future<void> settle() async {
        for (var i = 0; i < 10; i++) {
          await t.pump(const Duration(milliseconds: 50));
        }
      }

      await t.tap(find.text('Dashboard').last);
      await settle();

      final page = find.byType(DashboardScreen);
      final list = find.descendant(of: page, matching: find.byType(ListView));
      final position = t
          .state<ScrollableState>(
            find.descendant(of: list.first, matching: find.byType(Scrollable)),
          )
          .position;
      // down until the News card is built (downwards nothing jumps); where
      // it would be at offset 0: at offset p it must be p higher
      final news = find.byKey(const Key('dashboard.news'));
      for (var i = 0; i < 100 && news.evaluate().isEmpty; i++) {
        position.jumpTo(position.pixels + 40);
        await settle();
      }
      expect(news, findsOneWidget);
      final top = t.getTopLeft(news).dy + position.pixels;

      void check() {
        if (news.evaluate().isEmpty) return;
        expect(
          t.getTopLeft(news).dy,
          moreOrLessEquals(top - position.pixels, epsilon: 0.5),
          reason: 'at ${position.pixels}',
        );
      }

      for (var i = 0; i < 5; i++) {
        position.jumpTo(position.maxScrollExtent);
        await settle();
      }
      expect(
        find.byKey(const Key('dashboard.brief'), skipOffstage: false),
        findsNothing,
        reason: 'the brief must have left the cache for this test',
      );
      // the tags of a narrow Dashboard row at 1.3 shorten, nothing overflows
      expect(t.takeException(), isNull);

      // back up in small steps, as a finger would (at most 400 of them)
      for (var i = 0; i < 400 && position.pixels > 0; i++) {
        position.jumpTo(position.pixels > 40 ? position.pixels - 40 : 0);
        await t.pump();
        check();
        await settle();
        check();
      }
      expect(position.pixels, 0);
    });
  });
}
