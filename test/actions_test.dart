import 'package:delve/api/models/models.dart';
import 'package:delve/l10n/app_localizations.dart';
import 'package:delve/push/notification_spec.dart';
import 'package:delve/push/push_message.dart';
import 'package:delve/ui/screens/actions_screen.dart';
import 'package:delve/ui/screens/machine_screen.dart';
import 'package:delve/ui/widgets/actions_ui.dart';
import 'package:delve/ui/widgets/more_tiles.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/fake_server.dart';
import 'support/harness.dart';

/// A server with the quick actions (API 32): the list of `samples.json` – the
/// cache cleaned 12 minutes before, a reboot the evening before, a failed
/// Hermes restart; one run active, two terminal commands. Doing one answers
/// its row with a new `last`.
void serveActions(FakeServer server, {int revision = 32}) {
  final list = FakeServer.sample('actions');
  server
    ..json('GET', '/api/v1/meta', {
      ...FakeServer.meta,
      'api_revision': revision,
    })
    ..json('GET', '/api/v1/actions', list)
    ..json(
      'GET',
      '/api/v1/actions/pacman_cache',
      FakeServer.sample('action_one'),
    );
  for (final name in ActionName.values) {
    server.on('POST', '/api/v1/actions/${name.wire}', (_) {
      final detail = switch (name) {
        ActionName.pacmanCache => {
          'removed': 143,
          'bytes': 2265595166,
          'left': 0,
        },
        ActionName.reboot => {
          'in_s': 10,
          'already': false,
          'boot_id': 'b',
          'stopped_run': null,
        },
        _ => <String, Object?>{},
      };
      final started =
          name == ActionName.updatesCheck || name == ActionName.waterLevel;
      return FakeReply(200, {
        'name': name.wire,
        'running': false,
        'last': {
          'at': DateTime.now().toUtc().toIso8601String(),
          'by': 'pixel',
          'result': started ? 'started' : 'ok',
          'error': null,
          'detail': detail,
        },
      });
    });
  }
}

void main() {
  final l = lookupAppLocalizations(const Locale('en'));

  group('the words', () {
    test('a row says what it did last, else what it does', () {
      final now = DateTime(2026, 10, 19, 23);
      final at = DateTime(2026, 10, 19, 17, 5);
      ActionLast last(String result, [Map<String, Object?> d = const {}]) =>
          ActionLast(at: at, result: ActionResult.of(result), detail: d);
      expect(actionLastText(l, null, now), isNull);
      expect(actionLastText(l, last('ok'), now), '17:05 · done');
      expect(actionLastText(l, last('started'), now), '17:05 · started');
      expect(actionLastText(l, last('failed'), now), '17:05 · failed');
      expect(
        actionLastText(l, last('ok', {'removed': 3, 'bytes': 2265595166}), now),
        '17:05 · 2.3 GB freed',
      );
      expect(
        actionDoneText(l, ActionName.pacmanCache, last('ok', {'removed': 0})),
        'Nothing to remove',
      );
      expect(
        actionDoneText(l, ActionName.reboot, last('ok', {'in_s': 10})),
        'Rebooting in 10 s – a report comes when it is back',
      );
      expect(
        actionDoneText(l, ActionName.reboot, last('ok', {'already': true})),
        'A reboot is already on its way',
      );
    });

    test("More's line: the one done last; a failed one warns", () {
      final now = DateTime(2026, 10, 20, 9);
      final list = ActionList.fromJson(FakeServer.sample('actions'));
      final line = actionsLine(l, list, now)!;
      expect(line.text, endsWith('· cache cleaned'));
      expect(line.kind, MoreLineKind.plain);
      final failed = ActionList(
        actions: [
          ActionRow(
            name: 'hermes_restart',
            last: ActionLast(
              at: DateTime(2026, 10, 20, 8, 15),
              result: ActionResult.failed,
            ),
          ),
        ],
      );
      expect(
        actionsLine(l, failed, now),
        const MoreLine('08:15 · Restart Hermes failed', MoreLineKind.warn),
      );
      expect(actionsLine(l, const ActionList(actions: []), now), isNull);
      expect(actionsLine(l, null, now), isNull);
    });

    test('the boot push: the backend\'s words, the Timeline', () {
      final push = PushMessage.parse({
        'kind': 'system',
        'event': 'boot',
        'title': 'The machine is back · ready in 1 min 42 s',
        'body': 'llama-server 1 min 12 s · Hermes 1 min 42 s',
        'severity': 'info',
        'event_id': '201',
        'at': '2026-12-08T17:02:30+00:00',
      });
      expect(push, isA<BootPush>());
      final boot = push! as BootPush;
      expect((boot.eventId, boot.warn), (201, false));
      final spec = bootNotification(l, boot);
      expect(spec.channel, NotifyChannel.system);
      expect(spec.title, 'The machine is back · ready in 1 min 42 s');
      expect(PushTarget.decode(spec.payload)!.kind, 'boot');
      expect(PushTarget.decode('{"kind":"boot"}')!.conversationId, isNull);
      // a model switch is still one
      expect(
        PushMessage.parse({
          'kind': 'system',
          'event': 'switch_failed',
          'to': 'Qwen',
          'back': '',
          'at': 't',
        }),
        isA<ModelSwitchPush>(),
      );
      expect(
        PushMessage.parse({'kind': 'system', 'event': 'boot', 'title': ''}),
        isNull,
      );
    });

    test("a unit's log as text: the time, then the message", () {
      final log = MachineLog.fromJson(FakeServer.sample('machine_log'));
      final text = machineLogText(log);
      expect(text.split('\n'), hasLength(log.lines.length));
      expect(text, contains(log.lines.first.message));
    });
  });

  group('the page', () {
    Future<TestEnv> openActions(WidgetTester t, {int revision = 32}) async {
      final env = await pumpDelve(
        t,
        before: (env) async => serveActions(env.server, revision: revision),
      );
      await t.tap(find.text('More'));
      await t.pumpAndSettle();
      return env;
    }

    testWidgets('an older server: no Actions in More', (t) async {
      await openActions(t, revision: 31);
      expect(find.byKey(const Key('more.tile.actions')), findsNothing);
    });

    testWidgets('More → Actions: three cards, each row with what it did '
        'last; the cache is cleaned after its dry run', (t) async {
      final env = await openActions(t);
      expect(find.byKey(const Key('more.tile.actions')), findsOneWidget);
      expect(env.server.calls, contains('GET /api/v1/actions'));
      await t.tap(find.byKey(const Key('more.tile.actions')));
      await t.pumpAndSettle();
      expect(find.byType(ActionsScreen), findsOneWidget);
      for (final name in ActionName.values) {
        expect(find.byKey(Key('actions.row.${name.wire}')), findsOneWidget);
      }
      String line(ActionName name) =>
          t.widget<Text>(find.byKey(Key('actions.line.${name.wire}'))).data!;
      expect(line(ActionName.pacmanCache), endsWith('· 2.3 GB freed'));
      expect(line(ActionName.hermesRestart), endsWith('· failed'));
      // never done: what it does
      expect(line(ActionName.updatesCheck), l.actionUpdatesCheckSub);

      await t.tap(find.byKey(const Key('actions.row.pacman_cache')));
      await t.pumpAndSettle();
      expect(env.server.calls, contains('GET /api/v1/actions/pacman_cache'));
      expect(
        t.widget<Text>(find.byKey(const Key('actions.preview'))).data,
        '143 packages · 2.3 GB to free',
      );
      await t.tap(find.byKey(const Key('actions.sheet.run')));
      await t.pumpAndSettle();
      expect(env.server.calls, contains('POST /api/v1/actions/pacman_cache'));
      expect(find.text('143 packages removed · 2.3 GB freed'), findsOneWidget);
    });

    testWidgets('the reboot: what it stops, held to the end it reboots; '
        'let go before, nothing', (t) async {
      final env = await openActions(t);
      await t.tap(find.byKey(const Key('more.tile.actions')));
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('actions.row.reboot')));
      await t.pumpAndSettle();
      expect(find.text('Reboot the computer?'), findsOneWidget);
      expect(find.textContaining('the run in progress'), findsOneWidget);
      expect(
        find.textContaining('2 commands running in terminals'),
        findsOneWidget,
      );
      expect(find.byKey(const Key('actions.nowake')), findsOneWidget);
      final hold = find.byKey(const Key('actions.reboot.hold'));

      // let go after half a second: nothing (the first frame only starts
      // the fill's ticker)
      var gesture = await t.startGesture(t.getCenter(hold));
      await t.pump();
      await t.pump(const Duration(milliseconds: 500));
      expect(find.text('Keep holding…'), findsOneWidget);
      await gesture.up();
      await t.pumpAndSettle();
      expect(env.server.calls, isNot(contains('POST /api/v1/actions/reboot')));
      expect(find.text('Hold to reboot'), findsOneWidget);

      // held to the end: the sheet closes, the reboot is asked
      gesture = await t.startGesture(t.getCenter(hold));
      await t.pump();
      await t.pump(kRebootHold + const Duration(milliseconds: 100));
      await gesture.up();
      await t.pumpAndSettle();
      expect(env.server.calls, contains('POST /api/v1/actions/reboot'));
      expect(
        find.text('Rebooting in 10 s – a report comes when it is back'),
        findsOneWidget,
      );
    });
  });
}
