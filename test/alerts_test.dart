import 'package:delve/api/models/models.dart';
import 'package:delve/app/alerts.dart';
import 'package:delve/app/platform.dart';
import 'package:delve/app/router.dart';
import 'package:delve/app/timeline.dart';
import 'package:delve/push/push_controller.dart';
import 'package:delve/ui/screens/machine_screen.dart';
import 'package:delve/ui/screens/system_screen.dart';
import 'package:delve/ui/screens/timeline_screen.dart';
import 'package:delve/ui/widgets/page_scaffolds.dart';
import 'package:delve/ui/widgets/status_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'machine_test.dart' show serveMachine;
import 'support/fake_server.dart';
import 'support/harness.dart';
import 'timeline_test.dart' show sampleRows, serveTimeline;

/// A server with alerts (API 28) beside the machine's state: the three of
/// `samples.json` – a hot GPU (alert), the root nearly full (warning), a
/// failed unit acknowledged on the phone. An acknowledgement (of 3 or 7)
/// is kept.
void serveAlerts(FakeServer server, {int revision = 28}) {
  serveMachine(server);
  final list = FakeServer.sample('alerts');
  final rows = [
    for (final a in list['data']! as List<Object?>)
      Map<String, Object?>.of(a! as Map<String, Object?>),
  ];
  server
    ..json('GET', '/api/v1/meta', {
      ...FakeServer.meta,
      'api_revision': revision,
    })
    ..on('GET', '/api/v1/alerts', (_) {
      final unacked = rows.where((a) => a['acked_at'] == null).length;
      return FakeReply(200, {...list, 'data': rows, 'unacked': unacked});
    });
  for (final id in [3, 7]) {
    server.on('POST', '/api/v1/alerts/$id/ack', (_) {
      final row = rows.firstWhere((a) => a['id'] == id)
        ..['acked_at'] = '2026-10-19T21:40:00+00:00'
        ..['acked_by'] = 'pixel';
      return FakeReply(200, row);
    });
  }
}

void main() {
  test('an acknowledgement takes the row off the open ones at once', () {
    final list = AlertList.fromJson(FakeServer.sample('alerts'));
    final at = DateTime.utc(2026, 10, 19, 21, 40);
    final after = markAcked(list, 3, 'pixel', at);
    expect(after.open.map((a) => a.id), [7]);
    expect((after.unacked, after.firing), (1, 3));
    final row = after.alerts.firstWhere((a) => a.id == 3);
    expect(
      (row.ackedAt, row.ackedBy, row.title),
      (at, 'pixel', list.alerts[1].title),
    );
    // one already acknowledged, or one that is not there: as it was
    expect(markAcked(after, 3, 'x', at).unacked, 1);
    expect(markAcked(list, 99, 'x', at).unacked, list.unacked);
  });

  test('where an alert opens', () {
    expect(alertRoute(AlertTarget.machine), Routes.machine);
    expect(alertRoute(AlertTarget.system), Routes.system);
    expect(alertRoute(AlertTarget.timeline), Routes.timeline);
    expect(alertRoute(AlertTarget.settings), Routes.settings);
  });

  group('the Alerts card on the Dashboard', () {
    Future<TestEnv> open(WidgetTester t, {int revision = 28}) async {
      final env = await pumpDelve(
        t,
        before: (env) async => serveAlerts(env.server, revision: revision),
      );
      await t.tap(find.text('Dashboard').last);
      await t.pumpAndSettle();
      return env;
    }

    testWidgets('the open ones, the worst first; Acknowledge takes one off; '
        'a row opens where it points', (t) async {
      final env = await open(t);
      final card = find.byKey(const Key('dashboard.alerts'));
      expect(card, findsOneWidget);
      // first on the page: above the water level
      expect(
        t.getTopLeft(card).dy,
        lessThan(t.getTopLeft(find.text('Lake Balaton water level')).dy),
      );
      Finder inCard(Finder f) => find.descendant(of: card, matching: f);
      expect(inCard(find.text('Alerts')), findsOneWidget);
      expect(inCard(find.text('2 open')), findsOneWidget);
      final state = t.widget<StatusText>(
        find.byKey(const Key('dashboard.alerts.state')),
      );
      expect((state.label, state.kind), ('alert', StatusKind.alert));
      expect(find.byKey(const Key('dashboard.alerts.title.7')), findsOneWidget);
      expect(inCard(find.text('/ is 93.9 % full')), findsOneWidget);
      expect(
        inCard(find.text('60.6 GB free · /dev/nvme2n1p2')),
        findsOneWidget,
      );
      // the one acknowledged on the phone is not listed
      expect(find.byKey(const Key('dashboard.alerts.row.6')), findsNothing);

      await t.tap(find.byKey(const Key('dashboard.alerts.ack.3')));
      await t.pumpAndSettle();
      expect(env.server.calls, contains('POST /api/v1/alerts/3/ack'));
      expect(find.byKey(const Key('dashboard.alerts.row.3')), findsNothing);
      expect(inCard(find.text('1 open')), findsOneWidget);

      await t.tap(find.byKey(const Key('dashboard.alerts.row.7')));
      await t.pumpAndSettle();
      expect(find.byType(SystemScreen), findsOneWidget); // a hot GPU
    });

    testWidgets('a failed acknowledgement keeps the row and says why', (
      t,
    ) async {
      final env = await open(t);
      env.server.json(
        'POST',
        '/api/v1/alerts/3/ack',
        FakeServer.detail('internal'),
        status: 500,
      );
      await t.tap(find.byKey(const Key('dashboard.alerts.ack.3')));
      await t.pumpAndSettle();
      expect(find.byKey(const Key('dashboard.alerts.row.3')), findsOneWidget);
      expect(find.textContaining("Couldn't acknowledge"), findsOneWidget);
    });

    testWidgets('the disk row opens the Machine screen', (t) async {
      await open(t);
      await t.tap(find.byKey(const Key('dashboard.alerts.row.3')));
      await t.pumpAndSettle();
      expect(find.byType(MachineScreen), findsOneWidget);
    });

    testWidgets('an older server: no card, nothing asked', (t) async {
      final env = await open(t, revision: 27);
      expect(find.byKey(const Key('dashboard.alerts')), findsNothing);
      expect(env.server.calls, isNot(contains('GET /api/v1/alerts')));
    });

    testWidgets('nothing open: no card', (t) async {
      final env = await pumpDelve(
        t,
        before: (env) async {
          serveAlerts(env.server);
          env.server.json('GET', '/api/v1/alerts', {
            'data': <Object?>[],
            'firing': 0,
            'unacked': 0,
            'severity': 'ok',
            'updated_at': null,
          });
        },
      );
      await t.tap(find.text('Dashboard').last);
      await t.pumpAndSettle();
      expect(env.server.calls, contains('GET /api/v1/alerts'));
      expect(find.byKey(const Key('dashboard.alerts')), findsNothing);
    });

    testWidgets('a big text size does not overflow', (t) async {
      t.platformDispatcher.textScaleFactorTestValue = 1.3;
      addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
      await open(t);
      expect(find.byKey(const Key('dashboard.alerts')), findsOneWidget);
      expect(t.takeException(), isNull);
    });
  });

  testWidgets('the desktop: across the page above the columns', (t) async {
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
      before: (env) async => serveAlerts(env.server),
    );
    await frames();
    await t.tap(find.byKey(const Key('rail.dashboard')));
    await frames();
    final card = find.byKey(const Key('dashboard.alerts'));
    final machine = find.byKey(const Key('dashboard.machine'));
    expect(card, findsOneWidget);
    expect(t.getTopLeft(card).dy, lessThan(t.getTopLeft(machine).dy));
    expect(t.getSize(card).width, greaterThan(t.getSize(machine).width * 2));
  });

  testWidgets('Settings → Notifications: the Alerts switch', (t) async {
    final env = await pumpDelve(
      t,
      push: const PushState(available: true, permitted: true),
      before: (env) async => serveAlerts(env.server),
    );
    await t.tap(find.text('More'));
    await t.pumpAndSettle();
    await t.tap(find.text('Settings'));
    await t.pumpAndSettle();
    final row = find.byKey(const Key('settings.notify.alerts'));
    await t.ensureVisible(row);
    await t.pumpAndSettle();
    expect(t.widget<Switch>(row).value, isTrue); // on by default
    final off = {
      ...FakeServer.device,
      'notify': {
        ...(FakeServer.device['notify']! as Map<String, Object?>),
        'alerts': false,
      },
    };
    env.server.on('PATCH', '/api/v1/devices/me', (r) {
      env.server.json('GET', '/api/v1/devices/me', off);
      return FakeReply(200, off);
    });
    await t.tap(row);
    await t.pumpAndSettle();
    final patch = env.server.requests.lastWhere((r) => r.method == 'PATCH');
    expect(patch.data, {
      'notify': {'alerts': false},
    });
    expect(t.widget<Switch>(row).value, isFalse);
  });

  // C3b2 – the alerts' other places

  /// A row of the alerts' category written [ago] (C3).
  Map<String, Object?> alertRow(
    int id,
    String kind, {
    required int alertId,
    required String target,
    String severity = 'warn',
    Duration ago = const Duration(hours: 1),
    String title = 'an alert',
  }) => {
    'id': id,
    'at': DateTime.now().toUtc().subtract(ago).toIso8601String(),
    'kind': kind,
    'category': 'alerts',
    'severity': severity,
    'title': title,
    'subtitle': null,
    'detail': {
      'alert_id': alertId,
      'rule': 'x',
      'key': 'k',
      'target': target,
      'started_at': '2026-10-19T21:33:00+00:00',
      'resolved_at': null,
      'duration_s': null,
    },
  };

  test('N702: a row speaks while its alert fires, any other for a day', () {
    final now = DateTime.utc(2026, 11, 30, 12);
    TimelineEvent ev(String kind, TimelineSeverity sev, Duration ago) =>
        TimelineEvent.fromJson({
          'id': 1,
          'at': now.subtract(ago).toIso8601String(),
          'kind': kind,
          'category': 'alerts',
          'severity': sev.name,
          'title': 't',
          'detail': {'alert_id': 3, 'target': 'machine'},
        });
    const hour = Duration(hours: 1);
    const days = Duration(days: 3);
    // an ordinary row never
    expect(
      timelineRowSpeaks(ev('boot', TimelineSeverity.info, hour), now, null),
      isFalse,
    );
    // a warning of another kind: a day
    final warn = ev('unit_failed', TimelineSeverity.warn, hour);
    expect(timelineRowSpeaks(warn, now, {3}), isTrue);
    expect(
      timelineRowSpeaks(
        ev('unit_failed', TimelineSeverity.alert, const Duration(hours: 25)),
        now,
        {3},
      ),
      isFalse,
    );
    // an alert's row: while it fires, however old; the day without a list
    final firing = ev('alert_firing', TimelineSeverity.warn, days);
    expect(timelineRowSpeaks(firing, now, {3, 7}), isTrue);
    expect(timelineRowSpeaks(firing, now, {7}), isFalse);
    expect(timelineRowSpeaks(firing, now, null), isFalse);
    final fresh = ev('alert_firing', TimelineSeverity.alert, hour);
    expect(timelineRowSpeaks(fresh, now, const {}), isFalse);
    expect(timelineRowSpeaks(fresh, now, null), isTrue);
    expect(fresh.alert?.target, AlertTarget.machine);
    expect(warn.alert, isNull);
  });

  group('the Machine screen: Active alerts', () {
    Future<TestEnv> open(WidgetTester t, {int revision = 28}) async {
      final env = await pumpDelve(
        t,
        before: (env) async => serveAlerts(env.server, revision: revision),
      );
      await t.tap(find.text('More'));
      await t.pumpAndSettle();
      await t.tap(find.text('Machine'));
      await t.pumpAndSettle();
      expect(find.byType(MachineScreen), findsOneWidget);
      return env;
    }

    testWidgets('every firing one, the acknowledged dimmed without the '
        'button; under the summary', (t) async {
      final env = await open(t);
      final card = find.byKey(const Key('machine.alerts'));
      expect(card, findsOneWidget);
      expect(
        t.getTopLeft(card).dy,
        greaterThan(t.getTopLeft(find.byKey(const Key('machine.summary'))).dy),
      );
      expect(
        t.getTopLeft(card).dy,
        lessThan(t.getTopLeft(find.byKey(const Key('machine.services'))).dy),
      );
      Finder inCard(Finder f) => find.descendant(of: card, matching: f);
      expect(inCard(find.text('Active alerts')), findsOneWidget);
      expect(inCard(find.text('2 open')), findsOneWidget);
      for (final id in [7, 3, 6]) {
        expect(find.byKey(Key('machine.alerts.row.$id')), findsOneWidget);
      }
      // the server's order: the alert first
      expect(
        t.getTopLeft(find.byKey(const Key('machine.alerts.row.7'))).dy,
        lessThan(
          t.getTopLeft(find.byKey(const Key('machine.alerts.row.3'))).dy,
        ),
      );
      expect(find.byKey(const Key('machine.alerts.ack.6')), findsNothing);
      expect(
        t.widget<Text>(find.byKey(const Key('machine.alerts.acked.6'))).data,
        startsWith('acknowledged by pixel · '),
      );
      final dim = t
          .widget<Text>(find.byKey(const Key('machine.alerts.title.6')))
          .style!
          .color!;
      final bright = t
          .widget<Text>(find.byKey(const Key('machine.alerts.title.3')))
          .style!
          .color!;
      expect(dim.a, lessThan(bright.a));
      expect(find.byKey(const Key('machine.alerts.acked.3')), findsNothing);

      // Acknowledge: the row stays, as acknowledged
      await t.tap(find.byKey(const Key('machine.alerts.ack.3')));
      await t.pumpAndSettle();
      expect(env.server.calls, contains('POST /api/v1/alerts/3/ack'));
      expect(find.byKey(const Key('machine.alerts.row.3')), findsOneWidget);
      expect(find.byKey(const Key('machine.alerts.ack.3')), findsNothing);
      expect(find.byKey(const Key('machine.alerts.acked.3')), findsOneWidget);
      expect(inCard(find.text('1 open')), findsOneWidget);
    });

    testWidgets('a row pointing here opens nothing, the GPU System', (t) async {
      await open(t);
      final disk = find.byKey(const Key('machine.alerts.row.3'));
      expect(
        find.descendant(of: disk, matching: find.byType(InkWell)),
        findsNothing,
      );
      await t.tap(disk);
      await t.pumpAndSettle();
      expect(find.byType(MachineScreen), findsOneWidget);
      await t.tap(find.byKey(const Key('machine.alerts.row.7')));
      await t.pumpAndSettle();
      expect(find.byType(SystemScreen), findsOneWidget);
    });

    testWidgets('an older server or none firing: no card', (t) async {
      await open(t, revision: 27);
      expect(find.byKey(const Key('machine.alerts')), findsNothing);
      expect(find.byKey(const Key('machine.services')), findsOneWidget);
    });

    testWidgets('a big text size does not overflow', (t) async {
      t.platformDispatcher.textScaleFactorTestValue = 1.3;
      addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
      await open(t);
      expect(find.byKey(const Key('machine.alerts')), findsOneWidget);
      expect(t.takeException(), isNull);
    });
  });

  group('the Timeline: the alerts\' rows', () {
    /// The sample rows under three of the alerts: the GPU firing (System),
    /// the disk's resolved (Machine), failing runs (the Timeline itself).
    List<Map<String, Object?>> rows() => [
      alertRow(
        203,
        'alert_firing',
        alertId: 9,
        target: 'timeline',
        title: 'The last 3 runs failed',
      ),
      alertRow(
        202,
        'alert_resolved',
        alertId: 3,
        target: 'machine',
        severity: 'info',
        ago: const Duration(hours: 2),
        title: '/ has room again',
      ),
      alertRow(
        201,
        'alert_firing',
        alertId: 7,
        target: 'system',
        severity: 'alert',
        ago: const Duration(hours: 3),
        title: 'GPU 1 is at 91 °C',
      ),
      ...sampleRows(),
    ];

    Future<TestEnv> open(WidgetTester t, {int revision = 28}) async {
      final env = await pumpDelve(
        t,
        before: (env) async {
          serveAlerts(env.server, revision: revision);
          serveTimeline(env.server, revision: revision, rows: rows());
        },
      );
      await t.tap(find.text('More'));
      await t.pumpAndSettle();
      await t.tap(find.text('Timeline'));
      await t.pumpAndSettle();
      expect(find.byType(TimelineScreen), findsOneWidget);
      return env;
    }

    testWidgets('the Alerts chip; the icons; a row opens where it points', (
      t,
    ) async {
      final env = await open(t);
      final chip = find.byKey(const Key('timeline.filter.alerts'));
      await t.ensureVisible(chip);
      await t.pumpAndSettle();
      await t.tap(chip);
      await t.pumpAndSettle();
      expect(
        env.server.requests
            .where((r) => r.uri.path == '/api/v1/timeline')
            .map((r) => r.uri.queryParameters['category']),
        contains('alerts'),
      );
      expect(find.byKey(const Key('timeline.event.200')), findsNothing);
      SymbolIcon icon(int id) => t.widget<SymbolIcon>(
        find
            .descendant(
              of: find.byKey(Key('timeline.event.$id')),
              matching: find.byType(SymbolIcon),
            )
            .first,
      );
      expect((icon(201).icon, icon(201).filled), (DelveIcons.warning, true));
      expect((icon(202).icon, icon(202).filled), (DelveIcons.ok, false));
      // pointing at the Timeline itself: nothing to open, no chevron
      final runs = find.byKey(const Key('timeline.event.203'));
      expect(
        find.descendant(of: runs, matching: find.byType(InkWell)),
        findsNothing,
      );
      await t.tap(find.byKey(const Key('timeline.event.202')));
      await t.pumpAndSettle();
      expect(find.byType(MachineScreen), findsOneWidget);
      await t.pageBack();
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('timeline.event.201')));
      await t.pumpAndSettle();
      expect(find.byType(SystemScreen), findsOneWidget);
    });

    testWidgets('an older server: no Alerts chip', (t) async {
      await open(t, revision: 27);
      expect(find.byKey(const Key('timeline.filter.alerts')), findsNothing);
      expect(
        find.byKey(const Key('timeline.filter.incidents')),
        findsOneWidget,
      );
    });

    testWidgets('N702: the Machine card\'s Timeline row keeps the word while '
        'its alert fires, an old warning loses it', (t) async {
      Future<void> card(List<Map<String, Object?>> rows) async {
        await pumpDelve(
          t,
          before: (env) async {
            serveAlerts(env.server);
            serveTimeline(env.server, revision: 28, rows: rows);
          },
        );
        await t.tap(find.text('Dashboard').last);
        await t.pumpAndSettle();
        await t.scrollUntilVisible(
          find.byKey(const Key('dashboard.machine')),
          200,
        );
        await t.pumpAndSettle();
      }

      // the disk's alert (3) fires: three days on, still a warning
      await card([
        alertRow(
          210,
          'alert_firing',
          alertId: 3,
          target: 'machine',
          ago: const Duration(days: 3),
          title: '/ is 93.9 % full',
        ),
      ]);
      expect(
        find.byKey(const Key('dashboard.machine.timeline.state')),
        findsOneWidget,
      );
    });

    testWidgets('N702: the row of an alert that is over is plain', (t) async {
      await pumpDelve(
        t,
        before: (env) async {
          serveAlerts(env.server);
          serveTimeline(
            env.server,
            revision: 28,
            rows: [
              alertRow(
                211,
                'alert_firing',
                alertId: 99,
                target: 'machine',
                title: 'gone',
              ),
            ],
          );
        },
      );
      await t.tap(find.text('Dashboard').last);
      await t.pumpAndSettle();
      await t.scrollUntilVisible(
        find.byKey(const Key('dashboard.machine')),
        200,
      );
      await t.pumpAndSettle();
      expect(
        find.byKey(const Key('dashboard.machine.timeline.event')),
        findsOneWidget,
      );
      expect(
        find.byKey(const Key('dashboard.machine.timeline.state')),
        findsNothing,
      );
    });
  });

  testWidgets('the desktop: the status bar\'s segment opens the Machine '
      'screen, where Active alerts goes across the page', (t) async {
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
      before: (env) async => serveAlerts(env.server),
    );
    await frames();
    final segment = find.byKey(const Key('status.alerts'));
    expect(segment, findsOneWidget);
    expect(
      find.descendant(of: segment, matching: find.text('2 alerts')),
      findsOneWidget,
    );
    await t.tap(segment);
    await frames();
    expect(find.byType(MachineScreen), findsOneWidget);
    final card = find.byKey(const Key('machine.alerts'));
    final services = find.byKey(const Key('machine.services'));
    expect(card, findsOneWidget);
    expect(t.getTopLeft(card).dy, lessThan(t.getTopLeft(services).dy));
    expect(t.getSize(card).width, greaterThan(t.getSize(services).width * 1.5));

    // acknowledged everywhere: the segment goes
    await t.tap(find.byKey(const Key('machine.alerts.ack.3')));
    await frames();
    expect(
      find.descendant(of: segment, matching: find.text('1 alert')),
      findsOneWidget,
    );
    await t.tap(find.byKey(const Key('machine.alerts.ack.7')));
    await frames();
    expect(find.byKey(const Key('status.alerts')), findsNothing);
  });

  testWidgets('the desktop with an older server: no segment', (t) async {
    await pumpDelve(
      t,
      caps: PlatformCaps.linux(host: 'archlinux'),
      window: const Size(1440, 900),
      settle: false,
      before: (env) async => serveAlerts(env.server, revision: 27),
    );
    for (var i = 0; i < 10; i++) {
      await t.pump(const Duration(milliseconds: 50));
    }
    expect(find.byKey(const Key('status.alerts')), findsNothing);
  });
}
