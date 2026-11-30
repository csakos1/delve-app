import 'dart:async';

import 'package:delve/api/rest_client.dart';
import 'package:delve/app/jobs.dart';
import 'package:delve/data/credentials.dart';
import 'package:delve/l10n/app_localizations.dart';
import 'package:delve/push/background.dart';
import 'package:delve/push/local_notifications.dart';
import 'package:delve/push/notification_spec.dart';
import 'package:delve/push/push_controller.dart';
import 'package:delve/push/push_message.dart';
import 'package:delve/push/push_transport.dart';
import 'package:delve/ui/format.dart';
import 'package:delve/ui/widgets/status_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/fake_server.dart';
import 'support/harness.dart';

final l = lookupAppLocalizations(const Locale('en'));
final now = DateTime.utc(2026, 10, 21, 10);

Map<String, Object?> approvalData({
  String status = 'pending',
  String title = 'Kernel and CPU count',
}) => {
  'kind': 'approval',
  'request_id': 'apr_3c9d1e2f',
  'conversation_id': 'c_1',
  'title': title,
  'action_class': 'delete_kill',
  'command': 'rm -r /tmp/x',
  'status': status,
  'hermes_deadline': now.add(const Duration(minutes: 4)).toIso8601String(),
  'expires_at': now.add(const Duration(minutes: 30)).toIso8601String(),
};

Map<String, Object?> approvalJson(String requestId, String status) => {
  'request_id': requestId,
  'run_id': 'run_1',
  'conversation_id': 'c_1',
  'command': 'rm -r /tmp/x',
  'description': null,
  'pattern_keys': <String>[],
  'action_class': 'delete_kill',
  'status': status,
  'choice': status == 'denied' ? 'deny' : 'once',
  'choices': ['once', 'session', 'deny'],
  'decided_by': 'pixel',
  'created_at': now.toIso8601String(),
  'hermes_deadline': now.add(const Duration(minutes: 5)).toIso8601String(),
  'expires_at': now.add(const Duration(minutes: 30)).toIso8601String(),
  'responded_at': now.toIso8601String(),
};

Map<String, Object?> runDoneData({String status = 'completed'}) => {
  'kind': 'run_done',
  'conversation_id': 'c_1',
  'run_id': 'run_1',
  'title': 'Kernel and CPU count',
  'status': status,
  'preview': 'Kernel 7.2.11, 24 CPUs.',
};

class FakeNotifications implements PhoneNotifications {
  final shown = <NotificationSpec>[];
  final cancelled = <int>[];
  int cancelAllCalls = 0;
  bool isEnabled = true;
  bool grantOnRequest = true;
  int permissionRequests = 0;
  NotificationTap? launch;
  final _taps = StreamController<NotificationTap>.broadcast();

  void tap(NotificationTap t) => _taps.add(t);

  @override
  Stream<NotificationTap> get taps => _taps.stream;

  @override
  Future<NotificationTap?> launchTap() async => launch;

  @override
  Future<bool> enabled() async => isEnabled;

  @override
  Future<bool> requestPermission() async {
    permissionRequests++;
    isEnabled = grantOnRequest;
    return grantOnRequest;
  }

  @override
  Future<void> show(NotificationSpec spec) async => shown.add(spec);

  @override
  Future<void> cancel(int id) async => cancelled.add(id);

  @override
  Future<void> cancelAll() async => cancelAllCalls++;
}

class FakeTransport implements PushTransport {
  FakeTransport({this.available = true, this.initialToken = 'tok1'});
  final bool available;
  final String? initialToken;

  /// Tokens FCM hands out: the first after register(), later ones on refresh.
  final refresh = StreamController<String>.broadcast();
  final incoming = StreamController<Map<String, Object?>>.broadcast();

  @override
  Future<bool> init() async => available;

  bool failRegister = false;

  @override
  Future<void> register() async {
    if (failRegister) throw StateError('API disabled');
    if (initialToken case final t?) refresh.add(t);
  }

  @override
  Stream<String> get tokens => refresh.stream;

  @override
  Stream<Map<String, Object?>> get messages => incoming.stream;

  Future<void> close() async {
    await refresh.close();
    await incoming.close();
  }
}

Future<void> flush() async {
  for (var i = 0; i < 50; i++) {
    await Future<void>.delayed(Duration.zero);
  }
}

void main() {
  desktopPushTests();
  alertPushTests();
  group('messages', () {
    test('parse every kind; malformed ones are ignored', () {
      final a = PushMessage.parse(approvalData())! as ApprovalPush;
      expect(
        (a.requestId, a.conversationId, a.actionClass, a.stoppedWaiting),
        ('apr_3c9d1e2f', 'c_1', 'delete_kill', false),
      );
      expect(a.hermesDeadline, now.add(const Duration(minutes: 4)));
      final r = PushMessage.parse({
        'kind': 'approval_resolved',
        'request_id': 'apr_1',
        'status': 'denied',
      });
      expect((r! as ApprovalResolvedPush).requestId, 'apr_1');
      final d =
          PushMessage.parse(runDoneData(status: 'failed'))! as RunDonePush;
      expect((d.runId, d.failed), ('run_1', true));

      expect(PushMessage.parse({}), isNull);
      expect(PushMessage.parse({'kind': 'water'}), isNull);
      expect(PushMessage.parse({...approvalData(), 'command': null}), isNull);
      expect(PushMessage.parse({'kind': 'run_done', 'run_id': 'r'}), isNull);
    });

    test('notification ids are stable and positive', () {
      expect(notificationId('apr_3c9d1e2f'), 1774532170);
      expect(notificationId('run_1'), 1339197210);
    });

    test('a target survives the payload round trip', () {
      const t = PushTarget(
        kind: 'approval',
        conversationId: 'c_1',
        requestId: 'apr_1',
      );
      final back = PushTarget.decode(t.encode())!;
      expect(
        (back.kind, back.conversationId, back.requestId),
        ('approval', 'c_1', 'apr_1'),
      );
      expect(PushTarget.decode('nonsense'), isNull);
      expect(PushTarget.decode(null), isNull);
    });
  });

  group('notifications (design 18)', () {
    test('approval: class, command, chat, countdown, three actions', () {
      final p = PushMessage.parse(approvalData())! as ApprovalPush;
      final n = approvalNotification(l, p, now);
      expect(n.id, notificationId('apr_3c9d1e2f'));
      expect(n.channel, NotifyChannel.approvals);
      expect(n.title, 'Approval needed · delete / kill');
      expect(n.body, 'rm -r /tmp/x\nAgent waits · Kernel and CPU count');
      expect(n.countdownTo, p.hermesDeadline);
      expect(n.timeoutAt, p.expiresAt);
      expect(
        [for (final a in n.actions) (a.id, a.label, a.opensApp)],
        [
          ('allow_once', 'Allow once', true), // unlock first
          ('deny', 'Deny', false), // also from the lock screen
          ('open', 'Open', true),
        ],
      );
      final target = PushTarget.decode(n.payload)!;
      expect((target.kind, target.requestId), ('approval', 'apr_3c9d1e2f'));
    });

    test('approval after the agent stopped waiting', () {
      final p =
          PushMessage.parse(approvalData(status: 'expired_in_hermes'))!
              as ApprovalPush;
      final n = approvalNotification(l, p, now);
      expect(n.title, 'Agent stopped waiting · delete / kill');
      final until = clockTime(p.expiresAt!, now);
      expect(
        n.body,
        'rm -r /tmp/x\nApprovable until $until · Kernel and CPU count',
      );
      expect(n.countdownTo, isNull);
      expect(n.actions, hasLength(3));
    });

    test('approval of a chat without a title yet', () {
      final p = PushMessage.parse(approvalData(title: ''))! as ApprovalPush;
      expect(approvalNotification(l, p, now).body, 'rm -r /tmp/x\nAgent waits');
    });

    test('finished and failed runs', () {
      final done = runDoneNotification(
        l,
        PushMessage.parse(runDoneData())! as RunDonePush,
      );
      expect(done.title, 'Run finished · Kernel and CPU count');
      expect(done.body, 'Kernel 7.2.11, 24 CPUs.');
      expect(done.channel, NotifyChannel.runs);
      expect([for (final a in done.actions) a.id], ['open']);
      expect(PushTarget.decode(done.payload)!.kind, 'run_done');
      final failed = runDoneNotification(
        l,
        PushMessage.parse(runDoneData(status: 'failed'))! as RunDonePush,
      );
      expect(failed.title, 'Run failed · Kernel and CPU count');
    });
  });

  group('handlePush', () {
    test('shows, replaces and removes', () async {
      final n = FakeNotifications();
      await handlePush(approvalData(), n, now: now);
      await handlePush(
        {
          'kind': 'approval_resolved',
          'request_id': 'apr_3c9d1e2f',
          'status': 'approved_once',
        },
        n,
        now: now,
      );
      await handlePush(runDoneData(), n, now: now);
      await handlePush({'kind': 'nope'}, n, now: now);
      expect(
        [for (final s in n.shown) s.id],
        [notificationId('apr_3c9d1e2f'), notificationId('run_1')],
      );
      expect(n.cancelled, [notificationId('apr_3c9d1e2f')]);
    });

    test(
      'in the foreground: no finished run, no approval of the open chat',
      () async {
        final n = FakeNotifications();
        await handlePush(runDoneData(), n, now: now, foreground: true);
        await handlePush(
          approvalData(),
          n,
          now: now,
          foreground: true,
          visibleChat: 'c_1',
        );
        expect(n.shown, isEmpty);
        await handlePush(
          approvalData(),
          n,
          now: now,
          foreground: true,
          visibleChat: 'c_2',
        );
        expect(n.shown, hasLength(1));
      },
    );
  });

  group('Deny from the notification', () {
    late FakeServer server;
    late FakeNotifications n;
    late MemoryCredentialStore store;
    final payload = const PushTarget(
      kind: 'approval',
      conversationId: 'c_1',
      requestId: 'apr_1',
    ).encode();

    setUp(() {
      server = FakeServer();
      n = FakeNotifications();
      store = MemoryCredentialStore(pairedCredentials());
    });

    Future<bool> deny([String? action = 'deny']) => denyFromNotification(
      action,
      payload,
      store: store,
      notifications: n,
      adapter: server,
    );

    test('answers deny over REST and removes the notification', () async {
      server.json(
        'POST',
        '/api/v1/approvals/apr_1',
        approvalJson('apr_1', 'denied'),
      );
      expect(await deny(), isTrue);
      expect(server.calls, ['POST /api/v1/approvals/apr_1']);
      expect(server.requests.single.data, {'choice': 'deny'});
      expect(
        server.requests.single.headers['Authorization'],
        'Bearer dlv_test-token',
      );
      expect(n.cancelled, [notificationId('apr_1')]);
    });

    test('already answered elsewhere: just removed', () async {
      server.json(
        'POST',
        '/api/v1/approvals/apr_1',
        FakeServer.detail('not_answerable'),
        status: 409,
      );
      expect(await deny(), isFalse);
      expect(n.cancelled, [notificationId('apr_1')]);
      expect(n.shown, isEmpty);
    });

    test('a failure replaces it with the reason and Open', () async {
      server.json(
        'POST',
        '/api/v1/approvals/apr_1',
        FakeServer.detail('hermes_unavailable', 'Hermes is down'),
        status: 503,
      );
      expect(await deny(), isFalse);
      final s = n.shown.single;
      expect(s.id, notificationId('apr_1'));
      expect(s.title, startsWith("Couldn't answer: "));
      expect([for (final a in s.actions) a.id], ['open']);
      expect(n.cancelled, isEmpty);
    });

    test('other actions and unpaired phones do nothing', () async {
      expect(await deny('open'), isFalse);
      await store.clear();
      expect(await deny(), isFalse);
      expect(server.calls, isEmpty);
      expect(n.cancelled, [notificationId('apr_1')]);
    });
  });

  group('PushController', () {
    late FakeServer server;
    late FakeNotifications n;
    late FakeTransport transport;
    late PushController c;
    String? visible;

    PushController make({bool available = true}) {
      transport = FakeTransport(available: available);
      addTearDown(transport.close);
      c = PushController(
        api: DelveApi(
          server: testServer,
          token: 'dlv_test-token',
          adapter: server,
        ),
        transport: transport,
        notifications: n,
        visibleChat: () => visible,
        clock: () => now,
      );
      addTearDown(c.dispose);
      return c;
    }

    setUp(() {
      server = FakeServer();
      n = FakeNotifications();
      visible = null;
    });

    test('registers the token, again only when it changes', () async {
      await make().start();
      await flush(); // the token arrives on the stream
      expect(server.calls, ['PUT /api/v1/devices/me/fcm']);
      expect(server.requests.single.data, {'token': 'tok1'});
      transport.refresh
        ..add('tok1')
        ..add('tok2');
      await flush();
      expect(server.calls, hasLength(2));
      expect(server.requests.last.data, {'token': 'tok2'});
      expect((c.state.available, c.state.permitted), (true, true));
    });

    test(
      'a failed FCM registration leaves push off, no error escapes',
      () async {
        make();
        transport.failRegister = true;
        await c.start();
        expect(server.calls, isEmpty);
        expect(c.state.available, isFalse);
      },
    );

    test('without Firebase: nothing registered, Settings is told', () async {
      await make(available: false).start();
      expect(server.calls, isEmpty);
      expect(c.state.available, isFalse);
    });

    test('asks for the permission when it is off', () async {
      n
        ..isEnabled = false
        ..grantOnRequest = false;
      await make().start();
      expect(n.permissionRequests, 1);
      expect(c.state.permitted, isFalse);
      n.grantOnRequest = true;
      expect(await c.requestPermission(), isTrue);
      expect(c.state.permitted, isTrue);
    });

    test('foreground pushes skip the chat on screen', () async {
      await make().start();
      visible = 'c_1';
      transport.incoming.add(approvalData());
      await flush();
      expect(n.shown, isEmpty);
      visible = null;
      transport.incoming.add(approvalData());
      transport.incoming.add(runDoneData());
      await flush();
      expect([for (final s in n.shown) s.channel], [NotifyChannel.approvals]);
    });

    test('a tap opens the chat; the launch tap counts too', () async {
      n.launch = NotificationTap(
        payload: const PushTarget(
          kind: 'run_done',
          conversationId: 'c_9',
        ).encode(),
      );
      make();
      final events = <PushEvent>[];
      c.events.listen(events.add);
      await c.start();
      n.tap(
        NotificationTap(
          actionId: 'open',
          payload: PushTarget.decode(
            approvalNotification(
              l,
              PushMessage.parse(approvalData())! as ApprovalPush,
              now,
            ).payload,
          )!.encode(),
        ),
      );
      await flush();
      expect(
        [for (final e in events) (e is PushOpen, e.target.conversationId)],
        [(true, 'c_9'), (true, 'c_1')],
      );
    });

    test('Allow once answers once over REST', () async {
      server.json(
        'POST',
        '/api/v1/approvals/apr_1',
        approvalJson('apr_1', 'approved_once'),
      );
      make();
      final events = <PushEvent>[];
      c.events.listen(events.add);
      await c.start();
      n.tap(
        NotificationTap(
          actionId: 'allow_once',
          payload: const PushTarget(
            kind: 'approval',
            conversationId: 'c_1',
            requestId: 'apr_1',
          ).encode(),
        ),
      );
      await flush();
      expect(server.requests.lastWhere((r) => r.method == 'POST').data, {
        'choice': 'once',
      });
      expect(n.cancelled, [notificationId('apr_1')]);
      final e = events.single as PushAnswered;
      expect(e.approval.status, 'approved_once');
    });

    test('a failed Allow once is reported', () async {
      server.json(
        'POST',
        '/api/v1/approvals/apr_1',
        FakeServer.detail('expired'),
        status: 409,
      );
      make();
      final events = <PushEvent>[];
      c.events.listen(events.add);
      await c.start();
      n.tap(
        NotificationTap(
          actionId: 'allow_once',
          payload: const PushTarget(
            kind: 'approval',
            conversationId: 'c_1',
            requestId: 'apr_1',
          ).encode(),
        ),
      );
      await flush();
      expect(events.single, isA<PushAnswerFailed>());
      expect(n.cancelled, isEmpty);
    });
  });

  group('Settings → Notifications', () {
    Future<TestEnv> openSettings(WidgetTester t, {PushState? push}) async {
      final env = await pumpDelve(
        t,
        push: push ?? const PushState(available: true, permitted: true),
      );
      await t.tap(find.text('More'));
      await t.pumpAndSettle();
      await t.tap(find.text('Settings'));
      await t.pumpAndSettle();
      return env;
    }

    bool switchOn(WidgetTester t, String key) =>
        t.widget<Switch>(find.byKey(Key('settings.notify.$key'))).value;

    bool switchEnabled(WidgetTester t, String key) =>
        t.widget<Switch>(find.byKey(Key('settings.notify.$key'))).onChanged !=
        null;

    testWidgets('four switches from the server', (t) async {
      await openSettings(t);
      expect(find.text('NOTIFICATIONS'), findsOneWidget);
      expect(switchOn(t, 'approvals'), isTrue);
      expect(switchOn(t, 'run_done'), isTrue);
      expect(switchOn(t, 'water'), isFalse);
      expect(switchEnabled(t, 'approvals'), isTrue);
      expect(switchEnabled(t, 'water'), isTrue);
      expect(switchEnabled(t, 'brief'), isTrue);
      expect(switchOn(t, 'brief'), isFalse);
      expect(find.text('After each scheduled reading'), findsOneWidget);
      expect(find.text('After each morning brief'), findsOneWidget);
      expect(find.byType(StatusBanner), findsNothing);
    });

    testWidgets('a switch saves on the server', (t) async {
      final env = await openSettings(t);
      env.server.on('PATCH', '/api/v1/devices/me', (r) {
        env.server.json('GET', '/api/v1/devices/me', {
          ...FakeServer.device,
          'notify': {
            'approvals': true,
            'run_done': false,
            'water': false,
            'brief': false,
          },
        });
        return FakeReply(200, {
          ...FakeServer.device,
          'notify': {
            'approvals': true,
            'run_done': false,
            'water': false,
            'brief': false,
          },
        });
      });
      await t.tap(find.byKey(const Key('settings.notify.run_done')));
      await t.pumpAndSettle();
      final patch = env.server.requests.lastWhere((r) => r.method == 'PATCH');
      expect(patch.data, {
        'notify': {'run_done': false},
      });
      expect(switchOn(t, 'run_done'), isFalse);
    });

    testWidgets('a failed save flips back and says why', (t) async {
      final env = await openSettings(t);
      env.server.json(
        'PATCH',
        '/api/v1/devices/me',
        FakeServer.detail('boom', 'boom'),
        status: 500,
      );
      await t.tap(find.byKey(const Key('settings.notify.approvals')));
      await t.pumpAndSettle();
      expect(switchOn(t, 'approvals'), isTrue);
      expect(find.textContaining("Couldn't save"), findsOneWidget);
    });

    testWidgets('banners: no permission, no Firebase, server cannot push', (
      t,
    ) async {
      await openSettings(
        t,
        push: const PushState(available: true, permitted: false),
      );
      expect(
        find.text('Notifications are off for Delve on this phone.'),
        findsOneWidget,
      );
      expect(find.text('Allow'), findsOneWidget);
    });

    testWidgets('a build without Firebase says so', (t) async {
      await openSettings(t, push: const PushState(available: false));
      expect(
        find.text(
          "This build can't receive notifications (no Firebase configuration).",
        ),
        findsOneWidget,
      );
    });

    testWidgets('a server without a Firebase key says so', (t) async {
      final env = await pumpDelve(
        t,
        push: const PushState(available: true, permitted: true),
      );
      env.server.json('GET', '/api/v1/devices/me', {
        ...FakeServer.device,
        'push': false,
      });
      await t.tap(find.text('More'));
      await t.pumpAndSettle();
      await t.tap(find.text('Settings'));
      await t.pumpAndSettle();
      expect(
        find.text("The server can't send notifications yet (no Firebase key)."),
        findsOneWidget,
      );
    });
  });

  group('water level', () {
    Map<String, Object?> waterData({String trend = '-2'}) => {
      'kind': 'card',
      'card_id': 'k1',
      'type': 'water',
      'severity': 'info',
      'station': 'Siófok',
      'level_cm': '98',
      'lake_avg_cm': '101',
      'trend_cm_24h': trend,
      'lake_avg_trend_cm_24h': '',
      'measured_at': '2026-10-20T18:00:00+00:00',
    };

    test('parses; other card types and broken ones are ignored', () {
      final w = PushMessage.parse(waterData())! as WaterPush;
      expect(
        (w.station, w.levelCm, w.lakeAvgCm, w.trendCm),
        ('Siófok', 98.0, 101.0, -2.0),
      );
      expect(PushMessage.parse({...waterData(), 'type': 'disk'}), isNull);
      expect(PushMessage.parse({...waterData(), 'level_cm': ''}), isNull);
    });

    test('one notification, replaced by the next reading', () {
      final n = waterNotification(
        l,
        PushMessage.parse(waterData())! as WaterPush,
      );
      expect(n.title, 'Water level · Siófok 98 cm');
      expect(n.body, 'Lake average 101 cm · \u22122 cm vs yesterday');
      expect(n.channel, NotifyChannel.cards);
      expect(n.id, notificationId('card:water'));
      final target = PushTarget.decode(n.payload)!;
      expect((target.kind, target.conversationId), ('card', null));
      final rising = waterNotification(
        l,
        PushMessage.parse(waterData(trend: '1'))! as WaterPush,
      );
      expect(rising.body, endsWith('+1 cm vs yesterday'));
    });

    test('shown in the background only', () async {
      final n = FakeNotifications();
      await handlePush(waterData(), n, now: now, foreground: true);
      expect(n.shown, isEmpty);
      await handlePush(waterData(), n, now: now);
      expect(n.shown.single.channel, NotifyChannel.cards);
    });
  });

  group('morning brief', () {
    Map<String, Object?> briefData({String incidents = '0'}) => {
      'kind': 'card',
      'card_id': 'b1',
      'type': 'brief',
      'severity': 'info',
      'date': '2026-10-22',
      'uptime_s': '275400',
      'updates_count': '44',
      'open_incidents': incidents,
      'llama_state': 'running',
      'level_cm': '98',
      'lake_avg_cm': '101',
    };

    test('parses; empty fields are null', () {
      final b = PushMessage.parse(briefData())! as BriefPush;
      expect(
        (b.uptimeS, b.updatesCount, b.openIncidents, b.llamaState, b.levelCm),
        (275400, 44, 0, 'running', 98.0),
      );
      final bare =
          PushMessage.parse({
                ...briefData(),
                'uptime_s': '',
                'updates_count': '',
                'llama_state': '',
                'level_cm': '',
              })!
              as BriefPush;
      expect(
        (bare.uptimeS, bare.updatesCount, bare.llamaState),
        (null, null, null),
      );
      expect(PushMessage.parse({...briefData(), 'card_id': null}), isNull);
    });

    test('one notification a day, replaced by the next brief', () {
      final n = briefNotification(
        l,
        PushMessage.parse(briefData(incidents: '1'))! as BriefPush,
      );
      expect(n.title, 'Morning brief · up 3 d 4 h');
      expect(
        n.body,
        '44 updates · 1 incident · llama-server running · water 98 cm',
      );
      expect(
        (n.channel, n.id),
        (NotifyChannel.cards, notificationId('card:brief')),
      );
      expect(PushTarget.decode(n.payload)!.kind, 'card');
      final bare = briefNotification(
        l,
        PushMessage.parse({...briefData(), 'uptime_s': '', 'level_cm': ''})!
            as BriefPush,
      );
      expect(bare.title, 'Morning brief');
      expect(bare.body, '44 updates · no incidents · llama-server running');
      // the alerts it was written with first (C3); none or unknown: nothing
      final alerts = briefNotification(
        l,
        PushMessage.parse({...briefData(), 'alerts_firing': '2'})! as BriefPush,
      );
      expect(
        alerts.body,
        '2 active alerts · 44 updates · no incidents · llama-server running · '
        'water 98 cm',
      );
      for (final v in ['0', '']) {
        final none =
            PushMessage.parse({...briefData(), 'alerts_firing': v})!
                as BriefPush;
        expect(briefNotification(l, none).body, startsWith('44 updates'));
      }
    });

    test('shown in the background only', () async {
      final n = FakeNotifications();
      await handlePush(briefData(), n, now: now, foreground: true);
      expect(n.shown, isEmpty);
      await handlePush(briefData(), n, now: now);
      expect(n.shown.single.title, startsWith('Morning brief'));
    });
  });

  group('terminal (T6)', () {
    Map<String, Object?> terminalData({
      String code = '0',
      String command = 'flutter test',
      String session = 'delve-1',
      String note = '',
    }) => {
      'kind': 'terminal',
      'id': '482350-1795819180-1',
      'exit_code': code,
      'duration_s': '134',
      'command': command,
      'session': session,
      'window': session.isEmpty ? '' : '0',
      'terminal': session.isEmpty ? 'kitty' : 'tmux',
      'tty': 'pts/3',
      'cwd': '~/delve-app',
      'note': note,
      'ended_at': '2026-11-27T22:40:04+00:00',
    };

    TerminalPush parse(Map<String, Object?> data) =>
        PushMessage.parse(data)! as TerminalPush;

    test('parses; empty fields are null; broken ones are ignored', () {
      final p = parse(terminalData());
      expect(
        (p.id, p.exitCode, p.duration, p.ok),
        ('482350-1795819180-1', 0, const Duration(seconds: 134), true),
      );
      expect(
        (p.command, p.session, p.window, p.cwd, p.note, p.place),
        ('flutter test', 'delve-1', '0', '~/delve-app', null, 'delve-1'),
      );
      final plain = parse(terminalData(code: '1', command: '', session: ''));
      expect((plain.ok, plain.command, plain.session), (false, null, null));
      expect(plain.place, 'kitty · pts/3');
      expect(PushMessage.parse({...terminalData(), 'exit_code': 'x'}), isNull);
      expect(PushMessage.parse({...terminalData()}..remove('id')), isNull);
      expect(
        PushMessage.parse({...terminalData()}..remove('duration_s')),
        isNull,
      );
    });

    test('how it ended and how long it took; the command; where', () {
      final s = terminalNotification(l, parse(terminalData()));
      expect(s.channel, NotifyChannel.terminal);
      expect(s.id, notificationId('terminal:482350-1795819180-1'));
      expect(s.title, '✓ Finished in 2:14');
      expect(s.body, 'flutter test\ndelve-1 · ~/delve-app');
      expect(s.actions.map((a) => (a.id, a.opensApp)), [
        (NotifyActions.open, true),
      ]);
      final target = PushTarget.decode(s.payload)!;
      expect((target.kind, target.session), ('terminal', 'delve-1'));

      final failed = terminalNotification(
        l,
        parse(terminalData(code: '1', note: 'qwen38 q6')),
      );
      expect(failed.title, '✗ Exit 1 after 2:14');
      expect(failed.body, 'flutter test\ndelve-1 · ~/delve-app · qwen38 q6');
      // without the command's text (typed with a space, or switched off)
      // and outside tmux
      final bare = terminalNotification(
        l,
        parse(terminalData(command: '', session: '')),
      );
      expect(bare.body, 'kitty · pts/3 · ~/delve-app');
      expect(PushTarget.decode(bare.payload)!.session, isNull);
      expect(
        (runClock(const Duration(seconds: 7)), runClock(Duration.zero)),
        ('0:07', '0:00'),
      );
      expect(
        runClock(const Duration(hours: 1, minutes: 2, seconds: 5)),
        '1:02:05',
      );
      expect(
        (jobsAfterText(20), jobsAfterText(120), jobsAfterText(90)),
        ('20 s', '2 min', '90 s'),
      );
    });

    test('shown in the foreground too – not for the tab on screen', () async {
      final n = FakeNotifications();
      await handlePush(terminalData(), n, now: now);
      await handlePush(terminalData(), n, now: now, foreground: true);
      await handlePush(
        terminalData(),
        n,
        now: now,
        foreground: true,
        visibleTerminal: 'delve-2',
      );
      expect(n.shown, hasLength(3));
      await handlePush(
        terminalData(),
        n,
        now: now,
        foreground: true,
        visibleTerminal: 'delve-1',
      );
      // a command outside tmux is never the tab on screen
      await handlePush(
        terminalData(session: ''),
        n,
        now: now,
        foreground: true,
        visibleTerminal: 'delve-1',
      );
      expect(n.shown, hasLength(4));
    });

    testWidgets('Settings → Notifications: the switch and the thresholds', (
      t,
    ) async {
      final env = await pumpDelve(
        t,
        push: const PushState(available: true, permitted: true),
        before: (env) async {
          env.server
            ..json('GET', '/api/v1/meta', {
              ...FakeServer.meta,
              'api_revision': 25,
            })
            ..json('GET', '/api/v1/inbox', FakeServer.sample('inbox'))
            ..json('GET', '/api/v1/jobs', {
              'data': <Object?>[],
              'updated_at': null,
            })
            ..json(
              'GET',
              '/api/v1/jobs/settings',
              FakeServer.sample('jobs_settings'),
            );
        },
      );
      await t.tap(find.text('More'));
      await t.pumpAndSettle();
      await t.tap(find.text('Settings'));
      await t.pumpAndSettle();
      final terminal = find.byKey(const Key('settings.notify.terminal'));
      await t.ensureVisible(terminal);
      await t.pumpAndSettle();
      // on unless turned off (the fake's device has no such key)
      expect(t.widget<Switch>(terminal).value, isTrue);
      expect(
        find.text(
          'When a command in a terminal of the desktop ends after 20 s or more',
        ),
        findsOneWidget,
      );
      final command = find.byKey(const Key('settings.jobs.command'));
      expect(t.widget<Switch>(command).value, isTrue);

      env.server.on('PATCH', '/api/v1/jobs/settings', (r) {
        final next = {
          ...FakeServer.sample('jobs_settings'),
          ...(r.data! as Map<String, Object?>),
        };
        env.server.json('GET', '/api/v1/jobs/settings', next);
        return FakeReply(200, next);
      });
      final after = find.byKey(const Key('settings.jobs.notifyAfter'));
      await t.ensureVisible(after);
      await t.pumpAndSettle();
      await t.tap(after);
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('settings.jobs.after.60')));
      await t.pumpAndSettle();
      final patch = env.server.requests.lastWhere((r) => r.method == 'PATCH');
      expect(patch.uri.path, '/api/v1/jobs/settings');
      expect(patch.data, {'notify_after_s': 60});
      expect(
        find.text('1 min: shorter commands end without a notification'),
        findsOneWidget,
      );
    });

    testWidgets('Dashboard: the running commands and their progress', (
      t,
    ) async {
      final started = DateTime.now().toUtc().subtract(
        const Duration(seconds: 75),
      );
      final first = {
        ...FakeServer.sample('job'),
        'started_at': started.toIso8601String(),
      };
      final second = FakeServer.sample('job_progress');
      final env = await pumpDelve(
        t,
        before: (env) async {
          env.server
            ..json('GET', '/api/v1/meta', {
              ...FakeServer.meta,
              'api_revision': 25,
            })
            ..json('GET', '/api/v1/inbox', FakeServer.sample('inbox'))
            ..json('GET', '/api/v1/jobs', {
              'data': [first, second],
              'updated_at': null,
            });
        },
      );
      await t.tap(find.text('Dashboard'));
      await t.pumpAndSettle();
      final card = find.byKey(const Key('dashboard.jobs'));
      await t.ensureVisible(card);
      await t.pumpAndSettle();
      Finder inCard(Finder what) => find.descendant(of: card, matching: what);
      expect(inCard(find.text('Running')), findsOneWidget);
      expect(find.text('2 commands'), findsOneWidget);
      expect(find.text('flutter test'), findsOneWidget);
      expect(find.text('delve-1 · ~/delve-app'), findsOneWidget);
      expect(find.text('kitty · pts/8 · ~/bench'), findsOneWidget);
      // only the one that reports its progress has a bar and a line
      expect(inCard(find.byType(LinearProgressIndicator)), findsOneWidget);
      expect(find.text('37 / 120 · qwen38 q6'), findsOneWidget);
      final time = t.widget<Text>(
        find.byKey(Key('dashboard.jobs.time.${first['id']}')),
      );
      expect(time.data, startsWith('1:1'));

      // the list is read again when the server says it changed: the first
      // command ended
      env.server.json('GET', '/api/v1/jobs', {
        'data': [second],
        'updated_at': null,
      });
      final container = ProviderScope.containerOf(t.element(card));
      unawaited(container.read(jobsProvider.notifier).refresh());
      await t.pumpAndSettle();
      expect(find.text('1 command'), findsOneWidget);
      expect(find.text('flutter test'), findsNothing);
    });
  });

  group('news (D3-f)', () {
    const title = 'Team USA launches its new AC75 ahead of the Naples regatta';
    const why = 'Vízre tette új AC75-ösét a Team USA Nápoly előtt.';

    Map<String, Object?> newsData({String sources = '7', String why = why}) => {
      'kind': 'news',
      'item': '8121',
      'title': title,
      'publisher': 'Sail-World',
      'topic': 'Sailing',
      'why': why,
      'url': 'https://www.sail-world.com/news/290112',
      'score': '9',
      'sources': sources,
    };

    NewsPush parse(Map<String, Object?> data) =>
        PushMessage.parse(data)! as NewsPush;

    test('parses; an older backend without sources counts one', () {
      final p = parse(newsData());
      expect(
        (p.item, p.title, p.topic, p.publisher, p.why, p.sources),
        (8121, title, 'Sailing', 'Sail-World', why, 7),
      );
      expect(parse({...newsData()}..remove('sources')).sources, 1);
      expect(parse(newsData(why: '')).why, isNull);
      expect(PushMessage.parse({...newsData(), 'item': 'x'}), isNull);
      expect(PushMessage.parse({...newsData(), 'title': ''}), isNull);
    });

    test('the title; topic · publisher · sources; the why; Save, Open', () {
      final s = newsNotification(l, parse(newsData()));
      expect(s.channel, NotifyChannel.news);
      expect(s.id, notificationId('news:8121'));
      expect(s.title, title);
      expect(s.body, 'Sailing · Sail-World · 7 sources\n$why');
      expect(
        [for (final a in s.actions) (a.id, a.opensApp)],
        [('save', false), ('open', true)],
      );
      final target = PushTarget.decode(s.payload)!;
      expect(
        (target.kind, target.item, target.url),
        ('news', 8121, 'https://www.sail-world.com/news/290112'),
      );
      // one source and no why: one line
      expect(
        newsNotification(l, parse(newsData(sources: '1', why: ''))).body,
        'Sailing · Sail-World',
      );
      // a story's target without its id is broken
      expect(PushTarget.decode('{"kind":"news"}'), isNull);
    });

    test('shown in the foreground too', () async {
      final n = FakeNotifications();
      await handlePush(newsData(), n, now: now, foreground: true);
      expect(n.shown.single.channel, NotifyChannel.news);
    });

    group('Save from the notification', () {
      late FakeServer server;
      late FakeNotifications n;
      late MemoryCredentialStore store;
      final payload = const PushTarget(
        kind: 'news',
        item: 8121,
        url: 'https://www.sail-world.com/news/290112',
      ).encode();

      setUp(() {
        server = FakeServer();
        n = FakeNotifications();
        store = MemoryCredentialStore(pairedCredentials());
      });

      Future<bool> save([String? action = 'save']) => saveNewsFromNotification(
        action,
        payload,
        store: store,
        notifications: n,
        adapter: server,
      );

      test('saves over REST and removes the notification', () async {
        server.json('PATCH', '/api/v1/news/items/8121', {
          ...FakeServer.sample('news_story'),
          'saved': true,
        });
        expect(await save(), isTrue);
        expect(server.calls, ['PATCH /api/v1/news/items/8121']);
        expect(server.requests.single.data, {'saved': true});
        expect(n.cancelled, [notificationId('news:8121')]);
      });

      test('the story is gone: just removed', () async {
        server.json(
          'PATCH',
          '/api/v1/news/items/8121',
          FakeServer.detail('news_item_not_found'),
          status: 404,
        );
        expect(await save(), isFalse);
        expect(n.cancelled, [notificationId('news:8121')]);
        expect(n.shown, isEmpty);
      });

      test('a failure replaces it with the reason and Open', () async {
        server.json(
          'PATCH',
          '/api/v1/news/items/8121',
          FakeServer.detail('internal'),
          status: 500,
        );
        expect(await save(), isFalse);
        final s = n.shown.single;
        expect(s.id, notificationId('news:8121'));
        expect(s.channel, NotifyChannel.news);
        expect(s.title, startsWith("Couldn't save: "));
        expect([for (final a in s.actions) a.id], ['open']);
      });

      test('other actions and unpaired phones do nothing', () async {
        expect(await save('open'), isFalse);
        await store.clear();
        expect(await save(), isFalse);
        expect(server.calls, isEmpty);
        expect(n.cancelled, [notificationId('news:8121')]);
      });
    });

    testWidgets('Settings → Notifications: the News switch', (t) async {
      final env = await pumpDelve(
        t,
        push: const PushState(available: true, permitted: true),
      );
      await t.tap(find.text('More'));
      await t.pumpAndSettle();
      await t.tap(find.text('Settings'));
      await t.pumpAndSettle();
      final news = find.byKey(const Key('settings.notify.news'));
      await t.ensureVisible(news);
      await t.pumpAndSettle();
      expect(t.widget<Switch>(news).value, isFalse);
      expect(find.text('Must-read stories, a few a day'), findsOneWidget);
      final on = {
        ...FakeServer.device,
        'notify': {
          ...(FakeServer.device['notify']! as Map<String, Object?>),
          'news': true,
        },
      };
      env.server.on('PATCH', '/api/v1/devices/me', (r) {
        env.server.json('GET', '/api/v1/devices/me', on);
        return FakeReply(200, on);
      });
      await t.tap(news);
      await t.pumpAndSettle();
      final patch = env.server.requests.lastWhere((r) => r.method == 'PATCH');
      expect(patch.data, {
        'notify': {'news': true},
      });
      expect(t.widget<Switch>(news).value, isTrue);
    });
  });
}

/// The desktop app (L3): pushes on the socket, shown while the window is not
/// focused.
void desktopPushTests() {
  group('desktop (L3)', () {
    test('the socket transport passes what comes while unfocused, and '
        'always an approval\'s removal', () async {
      final source = StreamController<Map<String, Object?>>.broadcast();
      addTearDown(source.close);
      var focused = true;
      final t = SocketPushTransport(source.stream, focused: () => focused);
      expect(await t.init(), isTrue);
      await t.register();
      final got = <Object?>[];
      final sub = t.messages.listen((d) => got.add(d['kind']));
      addTearDown(sub.cancel);
      source
        ..add(runDoneData())
        ..add({'kind': 'approval_resolved', 'request_id': 'apr_1'});
      await flush();
      focused = false;
      source.add(approvalData());
      await flush();
      expect(got, ['approval_resolved', 'approval']);
      expect(await t.tokens.isEmpty, isTrue);
    });

    test('unfocused: everything shows as in the background – also a run '
        'that finished in the chat on screen', () async {
      final server = FakeServer();
      final n = FakeNotifications();
      final transport = FakeTransport(initialToken: null);
      addTearDown(transport.close);
      final c = PushController(
        api: DelveApi(
          server: testServer,
          token: 'dlv_test-token',
          adapter: server,
        ),
        transport: transport,
        notifications: n,
        visibleChat: () => 'c_1',
        inForeground: () => false,
        clock: () => now,
      );
      addTearDown(c.dispose);
      await c.start();
      transport.incoming
        ..add(runDoneData())
        ..add(approvalData());
      await flush();
      expect(n.shown.map((s) => s.channel), [
        NotifyChannel.runs,
        NotifyChannel.approvals,
      ]);
      expect(server.calls, isEmpty); // no FCM token to register
    });

    test('freedesktop markup is escaped', () {
      expect(
        linuxMarkupEscape('ls > out && cat <f'),
        'ls &gt; out &amp;&amp; cat &lt;f',
      );
    });
  });
}

Map<String, Object?> alertData({
  String change = 'fired',
  String severity = 'warn',
}) => {
  'kind': 'alert',
  'id': '3',
  'rule': 'disk_space',
  'key': '/',
  'severity': severity,
  'change': change,
  'target': 'machine',
  'title': '/ is 93.9 % full',
  'subtitle': '60.6 GB free · /dev/nvme2n1p2',
  'started_at': '2026-11-30T21:33:42+00:00',
};

/// Alerts (C3): the push, its notification, its removal, Acknowledge.
void alertPushTests() {
  group('alerts (C3)', () {
    test('parses; a broken one is ignored', () {
      final p = PushMessage.parse(alertData())! as AlertPush;
      expect(
        (p.id, p.rule, p.alert, p.escalated, p.target),
        (3, 'disk_space', false, false, 'machine'),
      );
      expect(
        (p.title, p.subtitle),
        ('/ is 93.9 % full', '60.6 GB free · /dev/nvme2n1p2'),
      );
      expect(p.startedAt!.isUtc, isTrue);
      final up =
          PushMessage.parse(alertData(change: 'escalated', severity: 'alert'))!
              as AlertPush;
      expect((up.alert, up.escalated), (true, true));
      expect(PushMessage.parse({...alertData(), 'id': 'x'}), isNull);
      expect(PushMessage.parse({...alertData(), 'title': ''}), isNull);
      final gone =
          PushMessage.parse({
                'kind': 'alert_resolved',
                'id': '3',
                'status': 'acked',
              })!
              as AlertResolvedPush;
      expect((gone.id, gone.acked), (3, true));
      expect(PushMessage.parse({'kind': 'alert_resolved'}), isNull);
    });

    test('the title; the severity and the subtitle; Acknowledge, Open', () {
      final s = alertNotification(
        l,
        PushMessage.parse(alertData())! as AlertPush,
      );
      expect(s.id, alertNotificationId(3));
      expect(s.channel, NotifyChannel.alerts);
      expect(s.title, '/ is 93.9 % full');
      expect(s.body, 'warning · 60.6 GB free · /dev/nvme2n1p2');
      expect(
        [for (final a in s.actions) (a.id, a.opensApp)],
        [('ack', false), ('open', true)],
      );
      final target = PushTarget.decode(s.payload)!;
      expect(
        (target.kind, target.alert, target.place),
        ('alert', 3, 'machine'),
      );
      final worse = alertNotification(
        l,
        PushMessage.parse(alertData(change: 'escalated', severity: 'alert'))!
            as AlertPush,
      );
      expect(worse.id, s.id); // replaces the warning
      expect(worse.body, startsWith('Now an alert · '));
      // an alert's notification without an alert is no target
      expect(PushTarget.decode('{"kind":"alert"}'), isNull);
    });

    test('shown in the foreground too; removed when it is over', () async {
      final n = FakeNotifications();
      await handlePush(alertData(), n, now: DateTime(2026), foreground: true);
      expect(n.shown.single.channel, NotifyChannel.alerts);
      await handlePush(
        {'kind': 'alert_resolved', 'id': '3', 'status': 'resolved'},
        n,
        now: DateTime(2026),
      );
      expect(n.cancelled, [alertNotificationId(3)]);
    });

    test('the desktop passes an alert\'s removal while focused', () async {
      final source = StreamController<Map<String, Object?>>.broadcast();
      addTearDown(source.close);
      final t = SocketPushTransport(source.stream, focused: () => true);
      final got = <Object?>[];
      final sub = t.messages.listen((d) => got.add(d['kind']));
      addTearDown(sub.cancel);
      source
        ..add(alertData())
        ..add({'kind': 'alert_resolved', 'id': '3', 'status': 'acked'});
      await flush();
      expect(got, ['alert_resolved']);
    });

    group('Acknowledge from the notification', () {
      late FakeServer server;
      late FakeNotifications n;
      late MemoryCredentialStore store;
      final payload = const PushTarget(
        kind: 'alert',
        alert: 3,
        place: 'machine',
      ).encode();

      setUp(() {
        server = FakeServer();
        n = FakeNotifications();
        store = MemoryCredentialStore(pairedCredentials());
      });

      Future<bool> ack([String? action = 'ack']) => ackAlertFromNotification(
        action,
        payload,
        store: store,
        notifications: n,
        adapter: server,
      );

      test('acknowledges over REST and removes the notification', () async {
        server.json('POST', '/api/v1/alerts/3/ack', {
          ...FakeServer.sample('alert'),
          'id': 3,
          'acked_at': '2026-11-30T21:40:00+00:00',
          'acked_by': 'pixel',
        });
        expect(await ack(), isTrue);
        expect(server.calls, ['POST /api/v1/alerts/3/ack']);
        expect(n.cancelled, [alertNotificationId(3)]);
      });

      test('the alert is gone: just removed', () async {
        server.json(
          'POST',
          '/api/v1/alerts/3/ack',
          FakeServer.detail('alert_not_found'),
          status: 404,
        );
        expect(await ack(), isFalse);
        expect(n.cancelled, [alertNotificationId(3)]);
        expect(n.shown, isEmpty);
      });

      test('a failure replaces it with the reason and Open', () async {
        server.json(
          'POST',
          '/api/v1/alerts/3/ack',
          FakeServer.detail('internal'),
          status: 500,
        );
        expect(await ack(), isFalse);
        final s = n.shown.single;
        expect(
          (s.id, s.channel),
          (alertNotificationId(3), NotifyChannel.alerts),
        );
        expect(s.title, startsWith("Couldn't acknowledge: "));
        expect([for (final a in s.actions) a.id], ['open']);
      });

      test('other actions and unpaired phones do nothing', () async {
        expect(await ack('open'), isFalse);
        await store.clear();
        expect(await ack(), isFalse);
        expect(server.calls, isEmpty);
        expect(n.cancelled, [alertNotificationId(3)]);
      });
    });
  });
}
