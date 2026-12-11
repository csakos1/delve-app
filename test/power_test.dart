import 'package:delve/api/api_error.dart';
import 'package:delve/api/models/models.dart';
import 'package:delve/api/wake_client.dart';
import 'package:delve/app/platform.dart';
import 'package:delve/app/power.dart';
import 'package:delve/l10n/app_localizations.dart';
import 'package:delve/sync/connection_status.dart';
import 'package:delve/theme/delve_power.dart';
import 'package:delve/ui/screens/actions_screen.dart';
import 'package:delve/ui/widgets/actions_ui.dart';
import 'package:delve/ui/widgets/power_strip.dart';
import 'package:delve/ui/widgets/status_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'actions_test.dart' show serveActions;
import 'support/fake_server.dart';
import 'support/harness.dart';
import 'wake_test.dart' show down, live, serveWake, target, waker, wakerKey;

final t0 = DateTime(2026, 12, 11, 22);

/// The waking device's probe (W2, delve-infra D-70) on its own host: [up]
/// says whether the computer answers; [configured] false is a device
/// without a probe (404).
void servePower(
  FakeServer server, {
  bool up = false,
  bool configured = true,
  DateTime? lastWakeAt,
}) => server.on('GET', '/api/v1/power', (r) {
  if (r.uri.host != waker.host) return const FakeReply(404);
  if (r.headers['Authorization'] != 'Bearer $wakerKey') {
    return const FakeReply(401, {
      'code': 'unauthorized',
      'message': 'missing or invalid token',
    });
  }
  if (!configured) {
    return const FakeReply(404, {
      'code': 'not_configured',
      'message': 'no probe is set up',
    });
  }
  return FakeReply(200, {
    'machine': up ? 'up' : 'down',
    'how': up ? 'connected' : 'timeout',
    'checked_at': DateTime.now().toUtc().toIso8601String(),
    'name': 'the computer',
    'last_wake_at': lastWakeAt?.toUtc().toIso8601String(),
  });
});

/// The waking device's wake, sent now (`serveWake` answers a fixed day).
void serveWakeNow(FakeServer server) => server.on('POST', '/api/v1/wake', (r) {
  if (r.uri.host != waker.host) return const FakeReply(404);
  return FakeReply(200, {
    'name': 'the computer',
    'sent_at': DateTime.now().toUtc().toIso8601String(),
    'packets': 6,
    'repeated': false,
  });
});

PowerInputs inputs({
  DateTime? now,
  bool live = false,
  bool failing = true,
  bool hasWaker = true,
  ProbeStatus? probe,
  DateTime? probeAt,
  DateTime? liveLostAt,
  DateTime? quietSince,
  DateTime? wakeAt,
  DateTime? rebootAt,
  DateTime? offAt,
}) => PowerInputs(
  now: now ?? t0,
  live: live,
  failing: failing,
  hasWaker: hasWaker,
  probe: probe == null ? null : PowerProbe(probe),
  probeAt: probeAt ?? (probe == null ? null : now ?? t0),
  liveLostAt: liveLostAt,
  quietSince: quietSince,
  wakeAt: wakeAt,
  rebootAt: rebootAt,
  offAt: offAt,
);

Duration s(int n) => Duration(seconds: n);
Duration m(int n) => Duration(minutes: n);

void main() {
  final l = lookupAppLocalizations(const Locale('en'));

  group('the state', () {
    test('live is On; the probe down is Off since the socket dropped', () {
      expect(derivePower(inputs(live: true)).state, DelvePowerState.on);
      final off = derivePower(
        inputs(probe: ProbeStatus.down, liveLostAt: t0.subtract(m(30))),
      );
      expect((off.state, off.since), (DelvePowerState.off, t0.subtract(m(30))));
      // the app started with the computer off: since when is not known
      expect(derivePower(inputs(probe: ProbeStatus.down)).since, isNull);
    });

    test('the Pi sees it up: Starting for 4 minutes of silence, then Not '
        'answering', () {
      final starting = derivePower(
        inputs(probe: ProbeStatus.up, liveLostAt: t0.subtract(m(1))),
      );
      expect(starting.state, DelvePowerState.starting);
      expect(starting.since, t0.subtract(m(1)));
      final quiet = derivePower(
        inputs(probe: ProbeStatus.up, liveLostAt: t0.subtract(m(5))),
      );
      expect(quiet.state, DelvePowerState.notAnswering);
      // never live in this run: the first "up" while failing counts
      expect(
        derivePower(
          inputs(probe: ProbeStatus.up, quietSince: t0.subtract(m(4))),
        ).state,
        DelvePowerState.notAnswering,
      );
      // the first attempt is still on its way: it answers in a moment
      final first = derivePower(inputs(probe: ProbeStatus.up, failing: false));
      expect((first.state, first.checking), (DelvePowerState.unknown, true));
    });

    test('a wake or a reboot of the last 4 minutes is Starting, whatever '
        'the probe says', () {
      for (final probe in [ProbeStatus.down, ProbeStatus.up, null]) {
        final r = derivePower(inputs(probe: probe, wakeAt: t0.subtract(s(42))));
        expect(
          (r.state, r.since),
          (DelvePowerState.starting, t0.subtract(s(42))),
          reason: '$probe',
        );
      }
      expect(
        derivePower(
          inputs(probe: ProbeStatus.down, rebootAt: t0.subtract(m(1))),
        ).state,
        DelvePowerState.starting,
      );
      // a wake that did not start it: Off after the 4 minutes
      expect(
        derivePower(
          inputs(probe: ProbeStatus.down, wakeAt: t0.subtract(m(5))),
        ).state,
        DelvePowerState.off,
      );
    });

    test('a power-off: Shutting down until the probe no longer sees it, '
        'then Off', () {
      final asked = t0.subtract(s(5));
      final going = derivePower(inputs(live: true, offAt: asked));
      expect((going.state, going.since), (DelvePowerState.shuttingDown, asked));
      expect(
        derivePower(
          inputs(
            probe: ProbeStatus.up,
            offAt: asked,
            liveLostAt: t0.subtract(s(1)),
          ),
        ).state,
        DelvePowerState.shuttingDown,
      );
      // a "down" from before the power-off does not count
      expect(
        derivePower(
          inputs(
            probe: ProbeStatus.down,
            probeAt: asked.subtract(s(1)),
            offAt: asked,
          ),
        ).state,
        DelvePowerState.shuttingDown,
      );
      final gone = derivePower(
        inputs(
          now: t0.add(m(1)),
          probe: ProbeStatus.down,
          offAt: asked,
          liveLostAt: t0.add(s(6)),
        ),
      );
      expect((gone.state, gone.since), (DelvePowerState.off, t0.add(s(6))));
      // it never went down: On again
      expect(
        derivePower(inputs(now: t0.add(s(40)), live: true, offAt: asked)).state,
        DelvePowerState.on,
      );
      // On pressed after the power-off: Starting, not Shutting down
      final woken = derivePower(
        inputs(
          now: t0.add(m(1)),
          probe: ProbeStatus.up,
          offAt: asked,
          wakeAt: t0.add(s(50)),
        ),
      );
      expect(woken.state, DelvePowerState.starting);
    });

    test('no answer from the Pi: Unknown; the first one still to come: '
        'checking', () {
      for (final probe in [
        ProbeStatus.unreachable,
        ProbeStatus.refused,
        ProbeStatus.failed,
      ]) {
        final r = derivePower(inputs(probe: probe));
        expect((r.state, r.checking), (DelvePowerState.unknown, false));
      }
      final first = derivePower(inputs());
      expect((first.state, first.checking), (DelvePowerState.unknown, true));
    });

    test('no probe: Off (Wake offered) once the connection failed; no '
        'waking device: Unknown', () {
      final guess = derivePower(inputs(probe: ProbeStatus.notConfigured));
      expect((guess.state, guess.noProbe), (DelvePowerState.off, true));
      expect(
        derivePower(
          inputs(probe: ProbeStatus.notConfigured, failing: false),
        ).checking,
        isTrue,
      );
      final none = derivePower(inputs(hasWaker: false));
      expect((none.state, none.noProbe), (DelvePowerState.unknown, true));
      // without a probe the power-off is done once the connection fails
      expect(
        derivePower(inputs(hasWaker: false, offAt: t0.subtract(s(30)))).state,
        DelvePowerState.off,
      );
    });

    test('the next window that ends', () {
      expect(nextPowerChange(inputs(wakeAt: t0.subtract(m(1)))), t0.add(m(3)));
      expect(
        nextPowerChange(
          inputs(offAt: t0.subtract(m(1)), wakeAt: t0.subtract(m(3))),
        ),
        t0.add(m(1)),
      );
      expect(nextPowerChange(inputs(offAt: t0)), t0.add(kStillUpAfter));
      expect(nextPowerChange(inputs(wakeAt: t0.subtract(m(9)))), isNull);
    });
  });

  group('the words', () {
    PowerView view(
      DelvePowerState state, {
      DateTime? since,
      bool checking = false,
      bool noProbe = false,
      bool hasWaker = true,
      bool justNow = false,
      WakeFailure? wakeFailure,
      bool piWarning = false,
    }) => PowerView(
      shown: true,
      reading: PowerReading(
        state,
        since: since,
        checking: checking,
        noProbe: noProbe,
      ),
      hasWaker: hasWaker,
      justNow: justNow,
      wakeFailure: wakeFailure,
      piWarning: piWarning,
    );

    test('the state line', () {
      String line(PowerView v) => powerLineText(l, v, t0);
      expect(line(view(DelvePowerState.on)), 'On');
      expect(line(view(DelvePowerState.on, justNow: true)), 'On · just now');
      expect(
        line(view(DelvePowerState.starting, since: t0.subtract(s(42)))),
        'Starting… 0:42',
      );
      expect(
        line(view(DelvePowerState.notAnswering)),
        "On · Delve isn't answering ›",
      );
      expect(
        line(view(DelvePowerState.shuttingDown, since: t0.subtract(s(3)))),
        'Shutting down… 7 s',
      );
      expect(
        line(view(DelvePowerState.shuttingDown, since: t0.subtract(s(12)))),
        'Shutting down…',
      );
      expect(
        line(view(DelvePowerState.off, since: DateTime(2026, 12, 11, 21, 14))),
        'Off since 21:14',
      );
      expect(line(view(DelvePowerState.off)), 'Off');
      expect(line(view(DelvePowerState.off, noProbe: true)), "Doesn't answer");
      expect(line(view(DelvePowerState.unknown)), "Can't reach home ↻");
      expect(line(view(DelvePowerState.unknown, checking: true)), 'Checking…');
      expect(
        line(view(DelvePowerState.unknown, hasWaker: false, noProbe: true)),
        "Doesn't answer",
      );
    });

    test('the note: what the hold ends, a failed wake, the Pi warning', () {
      const list = ActionList(actions: [], activeRuns: 1, jobs: 2);
      final holding = powerNoteText(
        l,
        view(DelvePowerState.on),
        holding: true,
        list: list,
      )!;
      expect(holding.text, 'Ends 1 run · 2 terminal commands');
      expect(holding.kind, StatusKind.warn);
      expect(
        powerNoteText(
          l,
          view(DelvePowerState.on),
          holding: true,
          list: const ActionList(actions: []),
        ),
        isNull,
      );
      final failed = powerNoteText(
        l,
        view(DelvePowerState.off, wakeFailure: WakeFailure.unreachable),
        holding: false,
      )!;
      expect(failed.text, contains('check Tailscale on the phone'));
      expect(failed.kind, StatusKind.alert);
      expect(
        powerNoteText(
          l,
          view(DelvePowerState.shuttingDown, piWarning: true),
          holding: false,
        )!.text,
        'If Wake was pressed in the last 2 minutes, the computer may start '
        'again.',
      );
      expect(
        powerNoteText(l, view(DelvePowerState.on), holding: false),
        isNull,
      );
    });

    test('the power-off in the Actions words', () {
      ActionLast last(Map<String, Object?> d) =>
          ActionLast(at: t0, result: ActionResult.ok, detail: d);
      expect(ActionName.poweroff.endsARun, isTrue);
      expect(ActionName.poweroff.goesDown, isTrue);
      expect(ActionName.hermesRestart.goesDown, isFalse);
      expect(
        actionDoneText(l, ActionName.poweroff, last({'in_s': 10})),
        'Powering off in 10 s',
      );
      expect(
        actionDoneText(
          l,
          ActionName.poweroff,
          last({'in_s': 10, 'wake_cancel': 'failed'}),
        ),
        startsWith('Powering off in 10 s – if Wake was pressed'),
      );
      expect(
        actionDoneText(l, ActionName.poweroff, last({'already': true})),
        'A power-off is already on its way',
      );
      expect(
        actionErrorText(
          l,
          ActionName.reboot,
          const ApiRequestError(409, code: 'going_down'),
        ),
        'A reboot or a power-off is already on its way.',
      );
      expect(last({'wake_cancel': 'ok', 'cancelled': 2}).cancelled, 2);
    });
  });

  group('the probe', () {
    Future<PowerProbe> ask(FakeServer server, {WakeTarget? to}) async {
      final client = WakeClient(to ?? target, adapter: server);
      try {
        return await client.power();
      } finally {
        client.close();
      }
    }

    test("the waking device's key, its own host; up and down", () async {
      final server = FakeServer();
      final woke = DateTime.utc(2026, 12, 11, 21, 3);
      servePower(server, up: true, lastWakeAt: woke);
      final up = await ask(server);
      expect(
        (up.status, up.how, up.lastWakeAt),
        (ProbeStatus.up, 'connected', woke),
      );
      final req = server.requests.last;
      expect(
        (req.method, req.uri.host, req.uri.path),
        ('GET', waker.host, '/api/v1/power'),
      );
      expect(req.headers['Authorization'], 'Bearer $wakerKey');
      servePower(server);
      expect((await ask(server)).status, ProbeStatus.down);
    });

    test('no probe, a refused key, the device away', () async {
      final server = FakeServer();
      servePower(server, configured: false);
      expect((await ask(server)).status, ProbeStatus.notConfigured);
      servePower(server);
      final old = WakeTarget(url: waker, token: 'an-old-key-' * 4);
      expect((await ask(server, to: old)).status, ProbeStatus.refused);
      server.unreachable = true;
      expect((await ask(server)).status, ProbeStatus.unreachable);
      expect(ProbeStatus.down.reached, isTrue);
      expect(ProbeStatus.unreachable.reached, isFalse);
    });
  });

  group('the strip', () {
    Future<TestEnv> openMore(
      WidgetTester t, {
      ConnectionStatus status = down,
      bool kept = true,
      bool probe = true,
      bool up = false,
      int? probeFails,
      int revision = 34,
    }) async {
      final env = await pumpDelve(
        t,
        status: status,
        before: (env) async {
          env.wakeStore.value = kept ? target : null;
          serveWake(env.server, revision: revision);
          serveWakeNow(env.server);
          serveActions(env.server, revision: revision);
          if (probe) servePower(env.server, up: up);
          if (probeFails case final status?) {
            env.server.json('GET', '/api/v1/power', {
              'code': 'x',
              'message': 'bad gateway',
            }, status: status);
          }
        },
      );
      await t.tap(find.text('More'));
      await t.pumpAndSettle();
      return env;
    }

    String line(WidgetTester t) =>
        t.widget<Text>(find.byKey(const Key('power.line'))).data!;

    testWidgets('at the top of More: the computer off, On wakes it → '
        'Starting', (t) async {
      final env = await openMore(t);
      expect(find.byKey(const Key('power.strip')), findsOneWidget);
      expect(find.byKey(const Key('more.wake')), findsNothing);
      expect(env.server.calls, contains('GET /api/v1/power'));
      expect(line(t), 'Off');
      await t.tap(find.byKey(const Key('power.on')));
      // Starting ticks once a second: no settling from here on
      await t.pump();
      await t.pump(const Duration(milliseconds: 100));
      expect(env.server.calls, contains('POST /api/v1/wake'));
      expect(line(t), startsWith('Starting… 0:0'));
    });

    testWidgets('the computer on: Off held 1.5 s says what ends and powers '
        'it off (force: a run is active)', (t) async {
      final env = await openMore(t, status: live);
      Object? body;
      Map<String, Object?>? done;
      env.server
        ..on('POST', '/api/v1/actions/poweroff', (r) {
          body = r.data;
          done = {
            'name': 'poweroff',
            'running': false,
            'last': {
              'at': DateTime.now().toUtc().toIso8601String(),
              'by': 'pixel',
              'result': 'ok',
              'error': null,
              'detail': {
                'in_s': 10,
                'already': false,
                'boot_id': 'b',
                'stopped_run': 'run_1',
                'wake_cancel': 'failed',
                'cancelled': null,
              },
            },
          };
          return FakeReply(200, done);
        })
        // the list read again after it: the power-off in its row
        ..on('GET', '/api/v1/actions', (_) {
          final list = FakeServer.sample('actions');
          final rows = (list['data']! as List<Object?>)
              .cast<Map<String, Object?>>();
          return FakeReply(200, {
            ...list,
            'data': [
              for (final r in rows)
                if (r['name'] == 'poweroff' && done != null) done else r,
            ],
          });
        });
      expect(line(t), 'On');
      final off = find.byKey(const Key('power.off'));
      final gesture = await t.startGesture(t.getCenter(off));
      await t.pump();
      await t.pump(const Duration(milliseconds: 750));
      expect(line(t), 'Keep holding…');
      expect(
        t.widget<Text>(find.byKey(const Key('power.note'))).data,
        'Ends 1 run · 2 terminal commands',
      );
      expect(
        env.server.calls,
        isNot(contains('POST /api/v1/actions/poweroff')),
      );
      await t.pump(const Duration(milliseconds: 850));
      await gesture.up();
      await t.pump();
      await t.pump(const Duration(milliseconds: 100));
      expect(env.server.calls, contains('POST /api/v1/actions/poweroff'));
      expect(body, {'force': true});
      // the note's cross-fade and the line's roll (Shutting down ticks: no
      // settling)
      await t.pump(const Duration(milliseconds: 400));
      expect(line(t), startsWith('Shutting down…'));
      // the Pi did not confirm that the follow-ups stopped
      expect(
        t.widget<Text>(find.byKey(const Key('power.note'))).data,
        startsWith('If Wake was pressed in the last 2 minutes'),
      );
    });

    testWidgets('let go before 1.5 s: nothing', (t) async {
      final env = await openMore(t, status: live);
      final gesture = await t.startGesture(
        t.getCenter(find.byKey(const Key('power.off'))),
      );
      await t.pump();
      await t.pump(const Duration(milliseconds: 600));
      await gesture.up();
      await t.pumpAndSettle();
      expect(
        env.server.calls,
        isNot(contains('POST /api/v1/actions/poweroff')),
      );
      expect(line(t), 'On');
      expect(find.byKey(const Key('power.note')), findsNothing);
    });

    testWidgets('an older server: Off cannot act', (t) async {
      final env = await openMore(t, status: live, revision: 33);
      final gesture = await t.startGesture(
        t.getCenter(find.byKey(const Key('power.off'))),
      );
      await t.pump(const Duration(seconds: 2));
      await gesture.up();
      await t.pumpAndSettle();
      expect(
        env.server.calls,
        isNot(contains('POST /api/v1/actions/poweroff')),
      );
    });

    testWidgets("no probe: the connection's guess, On still wakes; the "
        'waking device away: the reason under the row', (t) async {
      final env = await openMore(t, probe: false);
      expect(line(t), "Doesn't answer");
      env.server.unreachable = true;
      await t.tap(find.byKey(const Key('power.on')));
      await t.pumpAndSettle();
      expect(
        t.widget<Text>(find.byKey(const Key('power.note'))).data,
        contains('check Tailscale on the phone'),
      );
    });

    testWidgets("the Pi does not answer: Can't reach home; a tap asks again", (
      t,
    ) async {
      final env = await openMore(t, probe: false, probeFails: 502);
      int asked() =>
          env.server.calls.where((c) => c == 'GET /api/v1/power').length;
      expect(line(t), "Can't reach home ↻");
      final before = asked();
      await t.tap(find.byKey(const Key('power.line')));
      await t.pumpAndSettle();
      expect(asked(), before + 1);
      expect(line(t), "Can't reach home ↻");
    });

    test('no strip on Linux (the app runs on the computer); on the phone '
        'it is there', () async {
      for (final (caps, shown) in [
        (PlatformCaps.linux(host: 'csakos'), false),
        (PlatformCaps.android, true),
      ]) {
        final env = TestEnv(
          credentials: pairedCredentials(),
          status: down,
          caps: caps,
        );
        addTearDown(env.dispose);
        env.wakeStore.value = target;
        serveWake(env.server, revision: 34);
        servePower(env.server);
        final c = env.container()..listen(powerProvider, (_, _) {});
        await pumpEventQueue(times: 200);
        expect(c.read(powerProvider).shown, shown, reason: caps.deviceName);
        if (shown) {
          expect(c.read(powerProvider).state, DelvePowerState.off);
          expect(env.server.calls, contains('GET /api/v1/power'));
        }
      }
    });
  });

  group('Actions → Power off', () {
    testWidgets('the sheet says what stops and how it starts again; held, '
        'it powers off', (t) async {
      final env = await pumpDelve(
        t,
        status: live,
        before: (env) async {
          env.wakeStore.value = target;
          serveWake(env.server, revision: 34);
          serveActions(env.server, revision: 34);
        },
      );
      await t.tap(find.text('More'));
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('more.tile.actions')));
      await t.pumpAndSettle();
      final row = find.byKey(const Key('actions.row.poweroff'));
      await t.ensureVisible(row);
      await t.pumpAndSettle();
      await t.tap(row);
      await t.pumpAndSettle();
      expect(find.text('Power off the computer?'), findsOneWidget);
      expect(find.byKey(const Key('actions.wake')), findsOneWidget);
      expect(find.text('It can be turned on again from More.'), findsOneWidget);
      final hold = find.byKey(const Key('actions.poweroff.hold'));
      expect(find.text('Hold to power off'), findsOneWidget);
      final gesture = await t.startGesture(t.getCenter(hold));
      await t.pump();
      await t.pump(kRebootHold + const Duration(milliseconds: 100));
      await gesture.up();
      await t.pump();
      await t.pump(const Duration(milliseconds: 300));
      expect(env.server.calls, contains('POST /api/v1/actions/poweroff'));
      expect(find.text('Powering off in 10 s'), findsOneWidget);
    });

    testWidgets('the reboot with a waking device: Wake can start it', (
      t,
    ) async {
      await pumpDelve(
        t,
        status: live,
        before: (env) async {
          env.wakeStore.value = target;
          serveWake(env.server, revision: 34);
          serveActions(env.server, revision: 34);
        },
      );
      await t.tap(find.text('More'));
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('more.tile.actions')));
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('actions.row.reboot')));
      await t.pumpAndSettle();
      expect(
        find.text('If it does not come back, Wake can start it.'),
        findsOneWidget,
      );
      expect(find.byKey(const Key('actions.nowake')), findsNothing);
    });

    testWidgets('refused while a reboot is on its way: said so', (t) async {
      final env = await pumpDelve(
        t,
        status: live,
        before: (env) async {
          serveActions(env.server, revision: 34);
          env.server.on(
            'POST',
            '/api/v1/actions/poweroff',
            (_) => FakeReply(
              409,
              FakeServer.detail('going_down', 'a reboot is on its way'),
            ),
          );
        },
      );
      await t.tap(find.text('More'));
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('more.tile.actions')));
      await t.pumpAndSettle();
      final row = find.byKey(const Key('actions.row.poweroff'));
      await t.ensureVisible(row);
      await t.pumpAndSettle();
      await t.tap(row);
      await t.pumpAndSettle();
      expect(find.byKey(const Key('actions.nowake')), findsOneWidget);
      final gesture = await t.startGesture(
        t.getCenter(find.byKey(const Key('actions.poweroff.hold'))),
      );
      await t.pump();
      await t.pump(kRebootHold + const Duration(milliseconds: 100));
      await gesture.up();
      await t.pumpAndSettle();
      expect(env.server.calls, contains('POST /api/v1/actions/poweroff'));
      expect(
        find.text('A reboot or a power-off is already on its way.'),
        findsOneWidget,
      );
    });
  });
}
