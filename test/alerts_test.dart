import 'package:delve/api/models/models.dart';
import 'package:delve/app/alerts.dart';
import 'package:delve/app/platform.dart';
import 'package:delve/app/router.dart';
import 'package:delve/push/push_controller.dart';
import 'package:delve/ui/screens/machine_screen.dart';
import 'package:delve/ui/screens/system_screen.dart';
import 'package:delve/ui/widgets/status_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'machine_test.dart' show serveMachine;
import 'support/fake_server.dart';
import 'support/harness.dart';

/// A server with alerts (API 28) beside the machine's state: the three of
/// `samples.json` – a hot GPU (alert), the root nearly full (warning), a
/// failed unit acknowledged on the phone. An acknowledgement is kept.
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
    })
    ..on('POST', '/api/v1/alerts/3/ack', (_) {
      final row = rows.firstWhere((a) => a['id'] == 3)
        ..['acked_at'] = '2026-10-19T21:40:00+00:00'
        ..['acked_by'] = 'pixel';
      return FakeReply(200, row);
    });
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
}
