import 'package:delve/api/models/models.dart';
import 'package:delve/api/wake_client.dart';
import 'package:delve/app/platform.dart';
import 'package:delve/app/session.dart';
import 'package:delve/app/wake.dart';
import 'package:delve/l10n/app_localizations.dart';
import 'package:delve/sync/connection_status.dart';
import 'package:delve/ui/widgets/status_ui.dart';
import 'package:delve/ui/widgets/wake_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/intl.dart';

import 'support/fake_server.dart';
import 'support/harness.dart';

/// The waking device of `samples.json` (W1): its own host and key.
final waker = Uri.parse('https://delve-wake.tail4f2a9c.ts.net');
const wakerKey = 'wake-test-key-000000000000000000000000000000';
final target = WakeTarget(url: waker, token: wakerKey);

const down = ConnectionStatus(
  phase: ConnectionPhase.backoff,
  attempt: 2,
  problem: ConnectionProblem.unreachable,
);
const live = ConnectionStatus(phase: ConnectionPhase.live);

/// When the waking device sent the packets (its answer).
final sentAt = DateTime.utc(2026, 12, 8, 18, 52);

/// A server with the waking device (API 33) – or an older one, or one
/// without a device – and the waking device itself, on its own host:
/// `POST /api/v1/wake` with its key sends, anything else is refused.
void serveWake(FakeServer server, {int revision = 33, bool configured = true}) {
  server
    ..json('GET', '/api/v1/meta', {
      ...FakeServer.meta,
      'api_revision': revision,
    })
    ..json(
      'GET',
      '/api/v1/wake',
      configured
          ? FakeServer.sample('wake')
          : FakeServer.detail('not_configured', 'no waking device'),
      status: configured ? 200 : 404,
    )
    ..on('POST', '/api/v1/wake', (r) {
      if (r.uri.host != waker.host) return const FakeReply(404);
      if (r.headers['Authorization'] != 'Bearer $wakerKey') {
        return const FakeReply(401, {
          'code': 'unauthorized',
          'message': 'missing or invalid token',
        });
      }
      return FakeReply(200, {
        'name': 'the computer',
        'sent_at': sentAt.toIso8601String(),
        'packets': 6,
        'repeated': false,
      });
    });
}

/// Lets the session, the socket's state and the calls settle (no frames).
Future<void> settle() => pumpEventQueue(times: 200);

/// A container whose app listens to the waking device, as the app's root does.
Future<(TestEnv, ProviderContainer)> start({
  ConnectionStatus status = live,
  int revision = 33,
  bool configured = true,
  WakeTarget? kept,
  PlatformCaps? caps,
}) async {
  final env = TestEnv(
    credentials: pairedCredentials(),
    status: status,
    caps: caps,
  );
  addTearDown(env.dispose);
  env.wakeStore.value = kept;
  serveWake(env.server, revision: revision, configured: configured);
  final c = env.container()..listen(wakeProvider, (_, _) {});
  await settle();
  return (env, c);
}

void main() {
  final l = lookupAppLocalizations(const Locale('en'));

  group('the waking device', () {
    test('learnt from the server when the socket is live (API 33), kept in '
        'secure storage', () async {
      final (env, c) = await start();
      expect(env.server.calls, contains('GET /api/v1/wake'));
      expect(env.wakeStore.value, target);
      expect(c.read(wakeProvider).target, target);
      expect(c.read(wakeProvider).step, WakeStep.idle);
    });

    test('an older server is not asked', () async {
      final (env, c) = await start(revision: 32);
      expect(env.server.calls, isNot(contains('GET /api/v1/wake')));
      expect(c.read(wakeProvider).target, isNull);
    });

    test('a server without one makes the app forget the kept one', () async {
      final (env, c) = await start(configured: false, kept: target);
      expect(env.server.calls, contains('GET /api/v1/wake'));
      expect(env.wakeStore.value, isNull);
      expect(c.read(wakeProvider).target, isNull);
    });

    test('the computer down: the kept one, nothing asked', () async {
      final (env, c) = await start(status: down, kept: target);
      expect(env.server.calls, isNot(contains('GET /api/v1/wake')));
      expect(c.read(wakeProvider).target, target);
    });

    test('the Linux app has none (it runs on the computer)', () async {
      final (env, c) = await start(kept: target, caps: PlatformCaps.linux());
      expect(env.server.calls, isNot(contains('GET /api/v1/wake')));
      expect(c.read(wakeProvider).target, isNull);
      expect(env.wakeStore.value, target); // not touched
    });

    test('unpairing forgets it with the credentials', () async {
      final (env, c) = await start();
      expect(env.wakeStore.value, target);
      await c.read(sessionProvider.notifier).unpair();
      await settle();
      expect(env.wakeStore.value, isNull);
      expect(await env.store.read(), isNull);
      expect(c.read(wakeProvider).target, isNull);
    });
  });

  group('Wake', () {
    test("the waking device's own key, on its own host; sent", () async {
      final (env, c) = await start(status: down, kept: target);
      final step = await c.read(wakeProvider.notifier).wake();
      expect(step, WakeStep.sent);
      final req = env.server.requests.last;
      expect(
        (req.method, req.uri.host, req.uri.path),
        ('POST', waker.host, '/api/v1/wake'),
      );
      expect(req.headers['Authorization'], 'Bearer $wakerKey');
      expect(req.headers['Authorization'], isNot(contains('dlv_test-token')));
      final view = c.read(wakeProvider);
      expect(view.step, WakeStep.sent);
      expect(view.sentAt, sentAt.toLocal());
    });

    test('a refused key fails the wake, not the session', () async {
      final (env, c) = await start(
        status: down,
        kept: WakeTarget(url: waker, token: 'an-old-key-' * 4),
      );
      final step = await c.read(wakeProvider.notifier).wake();
      expect(step, WakeStep.failed);
      expect(c.read(wakeProvider).failure, WakeFailure.refused);
      await settle();
      expect(c.read(sessionProvider), isA<SessionPaired>());
      expect(await env.store.read(), isNotNull);
    });

    test('the waking device away too', () async {
      final (env, c) = await start(status: down, kept: target);
      env.server.unreachable = true;
      expect(await c.read(wakeProvider.notifier).wake(), WakeStep.failed);
      expect(c.read(wakeProvider).failure, WakeFailure.unreachable);
    });

    test('a device that could not send', () async {
      final (env, c) = await start(status: down, kept: target);
      env.server.on(
        'POST',
        '/api/v1/wake',
        (_) => const FakeReply(502, {
          'code': 'send_failed',
          'message': 'the packets could not be sent',
        }),
      );
      expect(await c.read(wakeProvider.notifier).wake(), WakeStep.failed);
      expect(c.read(wakeProvider).failure, WakeFailure.failed);
    });

    test('nothing to wake with: nothing asked', () async {
      final (env, c) = await start(status: down);
      final before = env.server.requests.length;
      expect(await c.read(wakeProvider.notifier).wake(), WakeStep.idle);
      expect(env.server.requests.length, before);
    });
  });

  group('the banner', () {
    Future<WakeView?> banner(
      ConnectionStatus status, {
      WakeTarget? kept,
    }) async {
      final (_, c) = await start(status: status, kept: kept, revision: 32);
      c.listen(wakeBannerProvider, (_, _) {});
      await settle();
      return c.read(wakeBannerProvider);
    }

    test(
      'shown while the connection keeps failing and a device is known',
      () async {
        expect(await banner(down, kept: target), isNotNull);
        expect(
          await banner(
            const ConnectionStatus(
              phase: ConnectionPhase.connecting,
              attempt: 3,
              problem: ConnectionProblem.unreachable,
            ),
            kept: target,
          ),
          isNotNull,
          reason: 'between two attempts it stays',
        );
      },
    );

    test(
      'hidden: no device, live, the first attempt, paused, refused',
      () async {
        expect(await banner(down), isNull);
        expect(await banner(live, kept: target), isNull);
        expect(
          await banner(
            const ConnectionStatus(phase: ConnectionPhase.connecting),
            kept: target,
          ),
          isNull,
        );
        expect(await banner(ConnectionStatus.initial, kept: target), isNull);
        expect(
          await banner(
            const ConnectionStatus(phase: ConnectionPhase.authFailed),
            kept: target,
          ),
          isNull,
        );
      },
    );

    test('the words', () {
      final idle = wakeBannerText(l, WakeView(target: target));
      expect(
        (idle.text, idle.action),
        ("The computer doesn't answer.", 'Wake'),
      );
      expect(idle.kind, StatusKind.warn);
      final sending = wakeBannerText(
        l,
        WakeView(target: target, step: WakeStep.sending),
      );
      expect((sending.text, sending.action), ('Waking the computer…', null));
      final sent = wakeBannerText(
        l,
        WakeView(
          target: target,
          step: WakeStep.sent,
          sentAt: DateTime(2026, 12, 8, 19, 52),
        ),
      );
      expect(sent.text, startsWith('Wake-up sent at 19:52 – the computer is'));
      expect(sent.action, 'Again');
      for (final (failure, words) in [
        (WakeFailure.unreachable, 'check Tailscale on the phone'),
        (WakeFailure.refused, 'refused the key'),
        (WakeFailure.failed, 'could not send'),
      ]) {
        final t = wakeBannerText(
          l,
          WakeView(target: target, step: WakeStep.failed, failure: failure),
        );
        expect(t.text, contains(words));
        expect((t.kind, t.action), (StatusKind.alert, 'Retry'));
      }
    });
  });

  group('the pages', () {
    Future<TestEnv> pump(
      WidgetTester t, {
      ConnectionStatus status = down,
      WakeTarget? kept,
    }) => pumpDelve(
      t,
      status: status,
      before: (env) async {
        env.wakeStore.value = kept;
        serveWake(env.server);
      },
    );

    testWidgets('More: Wake above the sections; tapped, it says when the '
        'device sent it', (t) async {
      final env = await pump(t, kept: target);
      await t.tap(find.text('More'));
      await t.pumpAndSettle();
      expect(find.byKey(const Key('more.wake')), findsOneWidget);
      expect(find.text("The computer doesn't answer."), findsOneWidget);
      await t.tap(find.text('Wake'));
      await t.pumpAndSettle();
      expect(env.server.calls, contains('POST /api/v1/wake'));
      final hhmm = DateFormat('HH:mm').format(sentAt.toLocal());
      expect(find.textContaining('Wake-up sent at $hhmm'), findsOneWidget);
      expect(find.text('Again'), findsOneWidget);
    });

    testWidgets('More without a device, or with the computer live: no Wake', (
      t,
    ) async {
      await pump(t);
      await t.tap(find.text('More'));
      await t.pumpAndSettle();
      expect(find.byKey(const Key('more.wake')), findsNothing);
      expect(find.byKey(const Key('wake.banner')), findsNothing);
    });

    testWidgets('More with the computer live: no Wake', (t) async {
      await pump(t, status: live, kept: target);
      await t.tap(find.text('More'));
      await t.pumpAndSettle();
      expect(find.byKey(const Key('wake.banner')), findsNothing);
    });

    testWidgets('the Connection log: Wake under the state; the waking device '
        'away too says so, and Retry', (t) async {
      final env = await pump(t, kept: target);
      await t.tap(find.text('Details'));
      await t.pumpAndSettle();
      expect(find.text('Connection log'), findsOneWidget);
      expect(find.byKey(const Key('wake.banner')), findsOneWidget);
      env.server.unreachable = true;
      await t.tap(find.text('Wake'));
      await t.pumpAndSettle();
      expect(
        find.text(
          "The waking device doesn't answer either – check Tailscale on the "
          'phone.',
        ),
        findsOneWidget,
      );
      expect(find.text('Retry'), findsOneWidget);
    });
  });
}
