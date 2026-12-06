import 'package:delve/api/api_error.dart';
import 'package:delve/api/models/models.dart';
import 'package:delve/app/chat_list.dart';
import 'package:delve/app/session.dart';
import 'package:delve/data/db/database.dart';
import 'package:delve/data/db/store.dart';
import 'package:delve/haptics/haptics.dart';
import 'package:delve/l10n/app_localizations_en.dart';
import 'package:delve/sync/connection_status.dart';
import 'package:delve/theme/delve_colors.dart';
import 'package:delve/ui/format.dart';
import 'package:delve/ui/screens/chats_screen.dart';
import 'package:delve/ui/shell/nav_bar.dart';
import 'package:delve/ui/widgets/chats_header.dart';
import 'package:drift/drift.dart' hide isNull, isNotNull;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/fake_openrouter.dart';
import 'support/fake_server.dart';
import 'support/harness.dart';
import 'support/ws_fixtures.dart';

final t0 = DateTime.utc(2026, 10, 20, 8);

Conversation conversation(
  String id, {
  String? title = 'Kernel and CPU count',
  DateTime? updated,
  bool archived = false,
  bool thinking = false,
  double? pct = 13.3,
  bool warn = false,
}) => Conversation.fromJson(
  sample('conversation', {
    'id': id,
    'title': title,
    'preview': null,
    'updated_at': (updated ?? t0).toIso8601String(),
    'archived': archived,
    'thinking': thinking,
    'context': {
      'tokens': pct == null ? null : 8728,
      'max': pct == null ? null : 65536,
      'pct': pct,
      'warn': warn,
      'measured_at': pct == null ? null : t0.toIso8601String(),
    },
  }),
);

Map<String, Object?> conversationJson(String id, {bool archived = false}) =>
    conversation(id, archived: archived).toJson();

MessagesCompanion message(
  int id,
  String conversationId,
  String role,
  String content,
) => MessagesCompanion.insert(
  id: Value(id),
  conversationId: conversationId,
  role: role,
  content: content,
  status: 'final',
  createdAt: t0,
);

RunsCompanion run(String id, String conversationId, String status) =>
    RunsCompanion.insert(
      runId: id,
      conversationId: conversationId,
      status: status,
    );

ApprovalsCompanion approval(
  String id,
  String conversationId,
  String command,
  String status, {
  DateTime? created,
}) => ApprovalsCompanion.insert(
  requestId: id,
  runId: 'run_1',
  conversationId: conversationId,
  command: command,
  patternKeys: const [],
  actionClass: 'delete_kill',
  status: status,
  choices: const ['once', 'session', 'deny'],
  createdAt: created ?? t0,
  hermesDeadline: t0.add(const Duration(minutes: 5)),
  expiresAt: t0.add(const Duration(hours: 24)),
);

void main() {
  group('chat list query', () {
    late AppDatabase db;
    setUp(() => db = memoryDb());
    tearDown(() => db.close());

    test('newest first, archived apart, previews and counters', () async {
      await db.putConversation(conversation('c_old', updated: t0));
      await db.putConversation(
        conversation('c_new', updated: t0.add(const Duration(hours: 1))),
      );
      await db.putConversation(conversation('c_arch', archived: true));
      await db.batch(
        (b) => b
          ..insertAll(db.messages, [
            message(1, 'c_old', 'user', 'first question'),
            message(2, 'c_old', 'assistant', 'an answer'),
            message(3, 'c_old', 'system', 'late approval prompt'),
            message(4, 'c_old', 'user', 'second question'),
            message(5, 'c_old', 'assistant', ''), // streaming, no text yet
          ])
          ..insertAll(db.runs, [
            run('run_a', 'c_old', 'waiting_for_approval'),
            run('q_b', 'c_old', 'queued'),
            run('q_c', 'c_old', 'queued'),
            run('run_d', 'c_old', 'completed'),
            run('run_e', 'c_new', 'failed'),
          ])
          ..insertAll(db.approvals, [
            approval('a1', 'c_old', 'rm -r /tmp/old', 'denied'),
            approval(
              'a2',
              'c_old',
              'rm -r /tmp/x',
              'pending',
              created: t0.add(const Duration(minutes: 1)),
            ),
            approval('a3', 'c_new', 'paru -Syu', 'expired'),
          ]),
      );

      final list = await db.watchChatList().first;
      expect([for (final i in list) i.conversation.id], ['c_new', 'c_old']);
      final old = list[1];
      expect(old.lastText, 'second question');
      expect(old.firstUserText, 'first question');
      expect(old.approvalCommand, 'rm -r /tmp/x');
      expect(old.activeRuns, 1);
      expect(old.queuedRuns, 2);
      final fresh = list[0];
      expect(fresh.lastText, isNull);
      expect(fresh.approvalCommand, isNull); // expired cannot be answered
      expect(fresh.activeRuns, 0);
      expect(fresh.queuedRuns, 0);

      final archived = await db.watchChatList(archived: true).first;
      expect([for (final i in archived) i.conversation.id], ['c_arch']);
    });

    test('re-emits when a message or approval arrives', () async {
      await db.putConversation(conversation('c_1'));
      final seen = <String?>[];
      final sub = db.watchChatList().listen(
        (l) => seen.add(l.single.approvalCommand ?? l.single.lastText),
      );
      await pumpEventQueue();
      await db.into(db.messages).insert(message(1, 'c_1', 'user', 'hi'));
      await pumpEventQueue();
      await db
          .into(db.approvals)
          .insert(approval('a1', 'c_1', 'kill 42', 'expired_in_hermes'));
      await pumpEventQueue();
      await sub.cancel();
      expect(seen, [null, 'hi', 'kill 42']);
    });

    test('sync state stream', () async {
      expect((await db.watchSyncState().first).lastSeq, isNull);
      await db.writeSyncState(epoch: 'e1', lastSeq: 7);
      expect((await db.watchSyncState().first).lastSeq, 7);
    });
  });

  group('formatting', () {
    test('list time', () {
      final now = DateTime(2026, 10, 20, 23, 41); // a Tuesday
      expect(listTime(DateTime(2026, 10, 20, 7, 30), now), '07:30');
      expect(listTime(DateTime(2026, 10, 19, 20, 52), now), 'Mon');
      expect(listTime(DateTime(2026, 10, 14, 9), now), 'Wed');
      expect(listTime(DateTime(2026, 10, 13, 9), now), '13 Oct');
      expect(listTime(DateTime(2025, 12, 31, 9), now), '31 Dec 2025');
    });

    test('preview text', () {
      expect(
        previewText('**Done.**\n\n```bash\nuname -r\n```\nok'),
        'Done. uname -r ok',
      );
      expect(previewText('  a \t b  '), 'a b');
    });

    test('api errors read as short reasons', () {
      final l = AppLocalizationsEn();
      expect(
        apiErrorText(l, const ApiUnreachable('h', 'x')),
        l.pairUnreachable,
      );
      expect(
        apiErrorText(
          l,
          const ApiRequestError(409, code: 'busy', message: 'Run active'),
        ),
        'Run active (HTTP 409)',
      );
      expect(
        apiErrorText(l, const ApiRequestError(500)),
        'server error (HTTP 500)',
      );
      expect(
        apiErrorText(l, const ApiRateLimited(Duration(seconds: 7))),
        'too many requests, try again in 7 s',
      );
    });
  });

  group('pager', () {
    /// A container whose session has loaded (the pager needs the API client);
    /// the session's own `/meta` call is forgotten.
    Future<ProviderContainer> paired(TestEnv env) async {
      final c = env.container()..read(sessionProvider);
      await pumpEventQueue(times: 200);
      expect(c.read(apiProvider), isNotNull);
      env.server.requests.clear();
      return c;
    }

    test(
      'refresh stores the first page; loadMore follows the cursor',
      () async {
        final env = TestEnv(credentials: pairedCredentials());
        addTearDown(env.dispose);
        env.server.on('GET', '/api/v1/conversations', (r) {
          final cursor = r.uri.queryParameters['cursor'];
          return cursor == null
              ? FakeReply(200, {
                  'data': [conversationJson('c_1'), conversationJson('c_2')],
                  'next_cursor': 'cur2',
                })
              : FakeReply(200, {
                  'data': [conversationJson('c_3')],
                  'next_cursor': null,
                });
        });
        final c = await paired(env);
        final pager = c.read(chatListPagerProvider(false).notifier);

        await pager.loadMore(); // first page, then the second
        expect(
          env.server.requests.map((r) => r.uri.queryParameters['cursor']),
          [null, 'cur2'],
        );
        expect(env.server.requests.first.uri.queryParameters['limit'], '50');
        final rows = await env.db.select(env.db.conversations).get();
        expect(rows.map((r) => r.id).toSet(), {'c_1', 'c_2', 'c_3'});
        expect(c.read(chatListPagerProvider(false)).exhausted, isTrue);

        await pager.loadMore(); // nothing left
        expect(env.server.requests, hasLength(2));

        await pager.refresh();
        expect(env.server.requests, hasLength(3));
        expect(c.read(chatListPagerProvider(false)).cursor, 'cur2');
      },
    );

    test('a failed page keeps the state and rethrows', () async {
      final env = TestEnv(credentials: pairedCredentials());
      addTearDown(env.dispose);
      env.server.unreachable = true;
      final c = await paired(env);
      await expectLater(
        c.read(chatListPagerProvider(false).notifier).refresh(),
        throwsA(isA<ApiUnreachable>()),
      );
      final s = c.read(chatListPagerProvider(false));
      expect(s.loading, isFalse);
      expect(s.fetched, isFalse);
    });

    test('the archived pager asks for archived conversations', () async {
      final env = TestEnv(credentials: pairedCredentials());
      addTearDown(env.dispose);
      env.server.json('GET', '/api/v1/conversations', {
        'data': [conversationJson('c_9', archived: true)],
        'next_cursor': null,
      });
      final c = await paired(env);
      await c.read(chatListPagerProvider(true).notifier).refresh();
      expect(
        env.server.requests.single.uri.queryParameters['archived'],
        'true',
      );
      final archived = await env.db.watchChatList(archived: true).first;
      expect(archived.single.conversation.id, 'c_9');
      expect(c.read(chatListPagerProvider(true)).exhausted, isTrue);
      expect(c.read(chatListPagerProvider(false)).fetched, isFalse);
    });

    test('archive writes the server answer', () async {
      final env = TestEnv(credentials: pairedCredentials());
      addTearDown(env.dispose);
      await env.db.putConversation(conversation('c_1'));
      env.server.on(
        'PATCH',
        '/api/v1/conversations/c_1',
        (r) => FakeReply(200, conversationJson('c_1', archived: true)),
      );
      final c = await paired(env);
      await c
          .read(chatListPagerProvider(false).notifier)
          .setArchived('c_1', archived: true);
      expect(env.server.requests.single.data, {'archived': true});
      expect(await env.db.watchChatList().first, isEmpty);
    });
  });

  group('Chats screen', () {
    Future<void> seed(TestEnv env) async {
      final db = env.db;
      await db.putConversation(
        conversation(
          'c_run',
          title: 'llama-server memory after update',
          updated: t0.add(const Duration(hours: 2)),
          thinking: true,
          pct: 64,
        ),
      );
      await db.putConversation(
        conversation(
          'c_appr',
          title: null,
          updated: t0.add(const Duration(hours: 1)),
          pct: 82,
          warn: true,
        ),
      );
      await db.putConversation(conversation('c_done', title: 'Balaton water'));
      await db.batch(
        (b) => b
          ..insertAll(db.messages, [
            message(1, 'c_run', 'user', 'Why is llama using more memory?'),
            message(2, 'c_appr', 'user', 'Clean up the LoRA dataset'),
            message(3, 'c_done', 'assistant', 'Siófok 98 cm'),
          ])
          ..insertAll(db.runs, [
            run('run_1', 'c_run', 'running'),
            run('q_2', 'c_run', 'queued'),
          ])
          ..insert(
            db.approvals,
            approval('a1', 'c_appr', 'rm ~/out/tmp_*.png', 'pending'),
          ),
      );
    }

    testWidgets('rows: title, context, markers, no message preview', (t) async {
      await pumpDelve(t, before: seed);
      expect(find.text('llama-server memory after update'), findsOneWidget);
      // the last message is not shown under the title
      expect(find.text('Why is llama using more memory?'), findsNothing);
      expect(find.text('64%'), findsOneWidget);
      expect(find.text('running · 1 queued'), findsOneWidget);
      expect(find.byKey(const Key('chats.thinking')), findsOneWidget);

      // untitled: the first user message stands in
      expect(find.text('Clean up the LoRA dataset'), findsOneWidget);
      expect(find.textContaining('rm ~/out/tmp_*.png'), findsNothing);
      expect(find.byKey(const Key('chats.marker.approval')), findsOneWidget);
      expect(find.text('82%'), findsOneWidget);

      expect(find.text('Balaton water'), findsOneWidget);
      expect(find.text('Siófok 98 cm'), findsNothing);
      expect(find.byKey(const Key('chats.banner')), findsNothing);
      expect(find.byKey(const Key('nav.newChat')), findsOneWidget);

      // the title is 16 sp (a step above titleSmall)
      for (final e in find.byKey(const Key('chats.title')).evaluate()) {
        expect((e.widget as Text).style!.fontSize, 16);
      }

      // the time sits on the right edge whatever the title length: 16 from
      // the screen's edge in the cards and in the rows (R6, as before)
      final edges = {
        for (final e in find.byKey(const Key('chats.time')).evaluate())
          t.getTopRight(find.byWidget(e.widget)).dx,
      };
      expect(edges, {448 - 16.0});
    });

    testWidgets('R6 (12-05): an approval, then the running chat, as cards '
        'under Now; the rest under Recent; the context a level at the left, '
        'warn-fg from 75 % without an icon; a run that ends moves its chat '
        'to Recent with a short motion', (t) async {
      final env = await pumpDelve(t, before: seed);
      const appr = 'Clean up the LoRA dataset';
      const running = 'llama-server memory after update';
      Finder card(String title) => find.ancestor(
        of: find.text(title),
        matching: find.byKey(const Key('chats.card')),
      );
      Finder quiet(String title) => find.ancestor(
        of: find.text(title),
        matching: find.byKey(const Key('chats.quiet')),
      );
      double top(Finder f) => t.getTopLeft(f).dy;

      expect(find.text('Now · 2'), findsOneWidget);
      expect(find.text('Recent'), findsOneWidget);
      expect(card(appr), findsOneWidget);
      expect(card(running), findsOneWidget);
      expect(quiet('Balaton water'), findsOneWidget);
      // an approval first, then running; Recent under them
      expect(top(find.text(appr)), lessThan(top(find.text(running))));
      expect(
        top(find.text(running)),
        lessThan(top(find.byKey(const Key('chats.recent')))),
      );
      expect(
        top(find.byKey(const Key('chats.recent'))),
        lessThan(top(find.text('Balaton water'))),
      );
      // the cards 8 from the edges; the level and the text line up with
      // the rows' (16 and 16 + 4 + 12), as do the heads
      final c = t.getRect(card(appr));
      expect(c.left, 8);
      expect(c.right, 448 - 8);
      for (final title in [appr, 'Balaton water']) {
        expect(t.getTopLeft(find.text(title)).dx, 32);
      }
      Finder inCard(String title, Key key) =>
          find.descendant(of: card(title), matching: find.byKey(key));
      expect(t.getTopLeft(inCard(appr, const Key('chats.level'))).dx, 16);
      expect(
        t
            .getTopLeft(
              find.descendant(
                of: quiet('Balaton water'),
                matching: find.byKey(const Key('chats.level')),
              ),
            )
            .dx,
        16,
      );
      expect(t.getTopLeft(find.byKey(const Key('chats.now'))).dx, 16);
      // the level is as high as the two lines; 64 % of it is filled
      final level = t.getRect(inCard(running, const Key('chats.level')));
      final fill = t.getRect(inCard(running, const Key('chats.level.fill')));
      expect(level.top, t.getTopLeft(find.text(running)).dy);
      expect(fill.bottom, level.bottom);
      expect(fill.height, moreOrLessEquals(level.height * 0.64, epsilon: 0.5));
      Color fillOf(String title) =>
          (t
                      .widget<DecoratedBox>(
                        inCard(title, const Key('chats.level.fill')),
                      )
                      .decoration
                  as BoxDecoration)
              .color!;
      expect(fillOf(running), const Color(0xFF6394F0));
      // above 75 %: the level and the number in warn-fg, no warning icon
      expect(fillOf(appr), const Color(0xFFECB553));
      expect(
        t.widget<Text>(inCard(appr, const Key('chats.pct'))).style!.color,
        const Color(0xFFECB553),
      );
      expect(
        find.descendant(of: card(appr), matching: find.byType(Icon)),
        findsOneWidget,
        reason: 'only the approval marker’s icon',
      );

      // the run ends: the card shrinks away while the row grows in
      await (env.db.delete(
        env.db.runs,
      )..where((r) => r.conversationId.equals('c_run'))).go();
      for (var i = 0; i < 6; i++) {
        await t.pump(const Duration(milliseconds: 16));
        if (find.text(running).evaluate().length == 2) break;
      }
      expect(find.text(running), findsNWidgets(2));
      expect(card(running), findsOneWidget);
      expect(quiet(running), findsOneWidget);
      await t.pumpAndSettle();
      expect(find.text(running), findsOneWidget);
      expect(card(running), findsNothing);
      expect(quiet(running), findsOneWidget);
      expect(find.text('Now · 1'), findsOneWidget);
      expect(
        top(find.text(running)),
        lessThan(top(find.text('Balaton water'))),
        reason: 'by time under Recent',
      );
    });

    /// [conversation]'s runs end as [status].
    Future<void> endRuns(TestEnv env, String conversation, String status) =>
        (env.db.update(env.db.runs)
              ..where((r) => r.conversationId.equals(conversation)))
            .write(RunsCompanion(status: Value(status), endedAt: Value(t0)));

    const confirmHalf = 'click 0.25 + click 0.50';

    testWidgets('H2a: a run sent from this phone ends with the list in '
        'sight: its row settles under Recent with a confirm', (t) async {
      final env = await pumpDelve(t, before: seed);
      ProviderScope.containerOf(
        t.element(find.byType(ChatsScreen)),
      ).read(sentHereProvider).mark('c_run');
      await t.runAsync(() => Future<void>.delayed(Haptics.minGap * 2));
      env.haptics.played.clear();
      await endRuns(env, 'c_run', 'completed');
      await t.pumpAndSettle();
      expect(find.text('Now · 1'), findsOneWidget);
      expect(env.haptics.names, contains(confirmHalf));
    });

    testWidgets('H2a: no confirm when the run failed, or when this phone '
        'did not send to the chat', (t) async {
      final env = await pumpDelve(t, before: seed);
      final sent = ProviderScope.containerOf(
        t.element(find.byType(ChatsScreen)),
      ).read(sentHereProvider)..mark('c_run');
      await t.runAsync(() => Future<void>.delayed(Haptics.minGap * 2));
      env.haptics.played.clear();
      await endRuns(env, 'c_run', 'failed');
      await t.pumpAndSettle();
      expect(find.text('Now · 1'), findsOneWidget);
      expect(env.haptics.names, isNot(contains(confirmHalf)));
      expect(sent.take('c_run'), isFalse, reason: 'taken as it left Now');

      // another run there (the desktop's): back under Now, then it ends
      await env.db.into(env.db.runs).insert(run('run_9', 'c_run', 'running'));
      await t.pumpAndSettle();
      expect(find.text('Now · 2'), findsOneWidget);
      await endRuns(env, 'c_run', 'completed');
      await t.pumpAndSettle();
      expect(find.text('Now · 1'), findsOneWidget);
      expect(env.haptics.names, isNot(contains(confirmHalf)));
    });

    testWidgets('the header keeps its colour; the fade shows while the list '
        'is scrolled', (t) async {
      await pumpDelve(
        t,
        before: (env) async {
          for (var i = 0; i < 30; i++) {
            await env.db.putConversation(
              conversation(
                'c_$i',
                title: 'Chat $i',
                updated: t0.add(Duration(minutes: i)),
              ),
            );
          }
        },
      );
      final page = find.byType(ChatsScreen);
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
      // the header keeps the page colour; the fade under it shows while the
      // list is off its top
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
      // the fade starts under the header (the controls included), 12 high
      final under = find.descendant(
        of: page,
        matching: find.byKey(const Key('page.fade')),
      );
      expect(
        t.getTopLeft(under).dy,
        t.getBottomLeft(find.byKey(const Key('page.header'))).dy,
      );
      expect(t.getSize(under).height, 12);
      await t.drag(list, const Offset(0, 300));
      await t.pumpAndSettle();
      expect(header(), delveColorScheme.surface);
      expect(fade(), 0);
    });

    testWidgets('the chips under the title stay in the header', (t) async {
      await pumpDelve(
        t,
        generalKey: testOpenRouterKey,
        before: (env) async {
          for (var i = 0; i < 30; i++) {
            await env.db.putConversation(
              conversation(
                'c_$i',
                title: 'Chat $i',
                updated: t0.add(Duration(minutes: i)),
              ),
            );
          }
        },
      );
      final page = find.byType(ChatsScreen);
      final header = find.descendant(
        of: page,
        matching: find.byKey(const Key('page.header')),
      );
      Color? color() =>
          (t.widget<AnimatedContainer>(header).decoration! as BoxDecoration)
              .color;
      // the chips are in the header, not in the scrolled part
      expect(
        find.descendant(
          of: header,
          matching: find.byKey(const Key('chats.filters')),
        ),
        findsOneWidget,
      );
      final list = find.byKey(const Key('chats.list'));
      expect(color(), delveColorScheme.surface);
      await t.drag(list, const Offset(0, -300));
      await t.pumpAndSettle();
      expect(color(), delveColorScheme.surface);
    });

    testWidgets('General on and no General chat: New chat stays beside the '
        'bar', (t) async {
      await pumpDelve(t, generalKey: testOpenRouterKey, before: seed);
      await t.tap(find.byKey(const Key('chats.filter.general')));
      await t.pumpAndSettle();
      expect(find.byKey(const Key('chats.generalEmpty')), findsOneWidget);
      expect(find.byKey(const Key('nav.newChat')), findsOneWidget);
    });

    testWidgets('empty: message and a single New chat button', (t) async {
      await pumpDelve(t);
      expect(find.text('No chats yet'), findsOneWidget);
      expect(find.byKey(const Key('chats.emptyNew')), findsOneWidget);
      // the bar's button gives way to the page's
      expect(find.byKey(const Key('nav.newChat')), findsNothing);
    });

    testWidgets('first load while connecting shows the skeleton', (t) async {
      await pumpDelve(
        t,
        status: const ConnectionStatus(phase: ConnectionPhase.connecting),
        settle: false,
      );
      expect(find.byKey(const Key('chats.skeleton')), findsOneWidget);
      expect(find.byKey(const Key('chats.progress')), findsOneWidget);
      expect(find.text('No chats yet'), findsNothing);
    });

    testWidgets('retrying: banner with Details to the connection log', (
      t,
    ) async {
      await pumpDelve(
        t,
        before: seed,
        status: const ConnectionStatus(
          phase: ConnectionPhase.backoff,
          attempt: 3,
          problem: ConnectionProblem.unreachable,
        ),
      );
      expect(find.byKey(const Key('chats.banner')), findsOneWidget);
      expect(find.textContaining('Retrying (attempt 3)'), findsOneWidget);
      expect(find.textContaining('is Tailscale on?'), findsOneWidget);
      expect(find.text('Balaton water'), findsOneWidget); // list stays

      await t.tap(find.text('Details'));
      await t.pumpAndSettle();
      expect(find.text('Connection log'), findsOneWidget);
      expect(find.byType(FloatingNavBar), findsNothing);
    });

    testWidgets('a swipe only opens Archive (12-05), however far: the row '
        'springs back to show it, the icon 24 from the row, the word 24 '
        'from the edge; a tap on the row closes it, opening another row '
        'closes it; a tap on Archive archives', (t) async {
      final env = await pumpDelve(t, before: seed);
      env.server.on(
        'PATCH',
        '/api/v1/conversations/c_done',
        (r) => FakeReply(200, {
          ...conversation('c_done', title: 'Balaton water').toJson(),
          'archived': true,
        }),
      );
      final action = find.byKey(const Key('swipe.action'));
      Rect row() => t.getRect(
        find.ancestor(
          of: find.text('Balaton water'),
          matching: find.byKey(const Key('chats.quiet')),
        ),
      );
      const patch = 'PATCH /api/v1/conversations/c_done';

      await t.drag(find.text('Balaton water'), const Offset(-60, 0));
      await t.pumpAndSettle();
      expect(action, findsOneWidget);
      expect(env.server.calls, isNot(contains(patch)));
      final icon = t.getRect(
        find.descendant(of: action, matching: find.byType(Icon)),
      );
      final word = t.getRect(
        find.descendant(of: action, matching: find.text('Archive')),
      );
      final open = row().right;
      expect(icon.left - open, moreOrLessEquals(24, epsilon: 0.5));
      expect(448 - word.right, moreOrLessEquals(24, epsilon: 0.5));

      // a tap on the row closes it (the chat does not open)
      await t.tapAt(row().center);
      await t.pumpAndSettle();
      expect(action, findsNothing);
      expect(row().right, 448);
      expect(find.byType(FloatingNavBar), findsOneWidget);

      // far and fast: the same place, nothing archived
      await t.fling(find.text('Balaton water'), const Offset(-400, 0), 2000);
      await t.pump(const Duration(milliseconds: 80));
      await t.pumpAndSettle();
      expect(row().right, moreOrLessEquals(open, epsilon: 0.5));
      expect(env.server.calls, isNot(contains(patch)));

      // another row opens: this one closes
      await t.drag(
        find.text('llama-server memory after update'),
        const Offset(-60, 0),
      );
      await t.pumpAndSettle();
      expect(action, findsOneWidget);
      expect(row().right, 448);
      await t.tapAt(
        t
            .getRect(
              find.ancestor(
                of: find.text('llama-server memory after update'),
                matching: find.byKey(const Key('chats.card')),
              ),
            )
            .center,
      );
      await t.pumpAndSettle();
      expect(action, findsNothing);

      // open again, a tap on Archive archives
      await t.drag(find.text('Balaton water'), const Offset(-60, 0));
      await t.pumpAndSettle();
      await t.tap(find.descendant(of: action, matching: find.text('Archive')));
      await t.pumpAndSettle();
      expect(env.server.calls, contains(patch));
      expect(find.text('Balaton water'), findsNothing);
      expect(find.text('Chat archived'), findsOneWidget);
    });

    testWidgets('swipe archives on the server, Undo restores', (t) async {
      final env = await pumpDelve(t, before: seed);
      env.server.on('PATCH', '/api/v1/conversations/c_done', (r) {
        final archived = (r.data as Map<String, Object?>)['archived']! as bool;
        return FakeReply(200, {
          ...conversation('c_done', title: 'Balaton water').toJson(),
          'archived': archived,
        });
      });

      // the first swipe opens Archive, the second archives (12-05)
      await t.drag(find.text('Balaton water'), const Offset(-500, 0));
      await t.pumpAndSettle();
      expect(find.byKey(const Key('swipe.action')), findsOneWidget);
      await t.dragFrom(
        t.getCenter(
          find.ancestor(
            of: find.text('Balaton water'),
            matching: find.byKey(const Key('chats.quiet')),
          ),
        ),
        const Offset(-500, 0),
      );
      await t.pumpAndSettle();
      expect(env.server.calls, contains('PATCH /api/v1/conversations/c_done'));
      expect(find.text('Balaton water'), findsNothing);
      expect(find.text('Chat archived'), findsOneWidget);

      await t.runAsync(() => Future<void>.delayed(Haptics.minGap * 2));
      env.haptics.played.clear();
      await t.tap(find.text('Undo'));
      // H2a: no snap on the tap; it comes as the row settles back
      expect(env.haptics.names, isEmpty);
      await t.pumpAndSettle();
      expect(env.server.requests.last.data, {'archived': false});
      expect(find.text('Balaton water'), findsOneWidget);
      expect(env.haptics.names, contains('lowTick 0.75'));
    });

    testWidgets('the archive snackbar goes by itself after 5 s', (t) async {
      final env = await pumpDelve(t, before: seed);
      env.server.on(
        'PATCH',
        '/api/v1/conversations/c_done',
        (r) => FakeReply(200, {
          ...conversation('c_done', title: 'Balaton water').toJson(),
          'archived': true,
        }),
      );
      // the first swipe opens Archive, the second archives (12-05)
      await t.drag(find.text('Balaton water'), const Offset(-500, 0));
      await t.pumpAndSettle();
      expect(find.byKey(const Key('swipe.action')), findsOneWidget);
      await t.dragFrom(
        t.getCenter(
          find.ancestor(
            of: find.text('Balaton water'),
            matching: find.byKey(const Key('chats.quiet')),
          ),
        ),
        const Offset(-500, 0),
      );
      await t.pumpAndSettle();
      expect(find.text('Chat archived'), findsOneWidget);
      await t.pump(const Duration(milliseconds: 4800));
      expect(find.text('Chat archived'), findsOneWidget);
      await t.pump(const Duration(milliseconds: 400));
      await t.pumpAndSettle();
      expect(find.text('Chat archived'), findsNothing);
    });

    testWidgets('archive failure keeps the row and says why', (t) async {
      final env = await pumpDelve(t, before: seed);
      env.server.unreachable = true;
      // the first swipe opens Archive, the second archives (12-05)
      await t.drag(find.text('Balaton water'), const Offset(-500, 0));
      await t.pumpAndSettle();
      expect(find.byKey(const Key('swipe.action')), findsOneWidget);
      await t.dragFrom(
        t.getCenter(
          find.ancestor(
            of: find.text('Balaton water'),
            matching: find.byKey(const Key('chats.quiet')),
          ),
        ),
        const Offset(-500, 0),
      );
      await t.pumpAndSettle();
      expect(find.text('Balaton water'), findsOneWidget);
      expect(find.textContaining("Couldn't archive"), findsOneWidget);
    });

    testWidgets('search filters titles and messages', (t) async {
      await pumpDelve(t, before: seed);
      await t.tap(find.byKey(const Key('chats.search')));
      await t.pumpAndSettle();
      await t.enterText(find.byKey(const Key('chats.searchField')), 'siófok');
      await t.pump();
      expect(find.text('Balaton water'), findsOneWidget);
      expect(find.text('llama-server memory after update'), findsNothing);

      await t.enterText(find.byKey(const Key('chats.searchField')), 'zzz');
      await t.pump();
      expect(find.text('No chats match “zzz”'), findsOneWidget);

      await t.tap(find.byKey(const Key('chats.search'))); // close
      await t.pumpAndSettle();
      expect(find.text('llama-server memory after update'), findsOneWidget);
    });

    Future<TestEnv> withArchive(WidgetTester t) async {
      final env = await pumpDelve(t, before: seed);
      env.server.on('GET', '/api/v1/conversations', (r) {
        final archived = r.uri.queryParameters['archived'] == 'true';
        return FakeReply(200, {
          'data': [
            if (archived)
              conversation(
                'c_old',
                title: 'Old archived chat',
                archived: true,
              ).toJson(),
          ],
          'next_cursor': null,
        });
      });
      env.server.on(
        'PATCH',
        '/api/v1/conversations/c_old',
        (r) => FakeReply(
          200,
          conversation('c_old', title: 'Old archived chat').toJson(),
        ),
      );
      return env;
    }

    final toggle = find.byKey(const Key('chats.archive.toggle'));
    final strip = find.byKey(const Key('chats.archivedStrip'));
    Finder navItem(String label) => find.descendant(
      of: find.byType(FloatingNavBar),
      matching: find.text(label),
    );

    testWidgets('Archived (H2): the header button shows the archive in the '
        'list; a swipe to the right restores; Back leaves it', (t) async {
      final env = await withArchive(t);
      expect(find.text('Old archived chat'), findsNothing);
      // More no longer lists it: the archive is a mode of Chats
      await t.tap(navItem('More'));
      await t.pumpAndSettle();
      expect(find.text('Archived chats'), findsNothing);
      await t.tap(navItem('Chats'));
      await t.pumpAndSettle();

      await t.tap(toggle);
      await t.pumpAndSettle();
      // still the Chats tab, its title stays; the strip says it
      expect(find.byType(FloatingNavBar), findsOneWidget);
      expect(find.byKey(const Key('nav.newChat')), findsOneWidget);
      expect(find.text('Old archived chat'), findsOneWidget);
      expect(find.text('Balaton water'), findsNothing); // not archived
      expect(strip, findsOneWidget);
      expect(find.text('Archived · 1 chat'), findsOneWidget);
      expect(find.text('Swipe right to restore'), findsOneWidget);

      // a swipe to the left does nothing here
      await t.drag(find.text('Old archived chat'), const Offset(-500, 0));
      await t.pumpAndSettle();
      expect(find.text('Old archived chat'), findsOneWidget);
      // the first swipe opens Restore, the second restores (12-05)
      await t.drag(find.text('Old archived chat'), const Offset(500, 0));
      await t.pumpAndSettle();
      expect(find.text('Restore'), findsOneWidget);
      await t.dragFrom(
        t.getCenter(
          find.ancestor(
            of: find.text('Old archived chat'),
            matching: find.byKey(const Key('chats.quiet')),
          ),
        ),
        const Offset(500, 0),
      );
      await t.pumpAndSettle();
      expect(env.server.requests.last.data, {'archived': false});
      expect(find.text('Old archived chat'), findsNothing);
      expect(find.text('Chat restored'), findsOneWidget);
      expect(find.text('No archived chats'), findsOneWidget);

      // Back leaves the archive
      await t.binding.handlePopRoute();
      await t.pumpAndSettle();
      expect(strip, findsNothing);
      expect(find.text('Old archived chat'), findsOneWidget);
      expect(find.text('Balaton water'), findsOneWidget);
    });

    testWidgets('Archived: a tap on the open Chats tab leaves it; with '
        'nothing archived the button is disabled', (t) async {
      final env = await pumpDelve(t, before: seed);
      env.server.on(
        'GET',
        '/api/v1/conversations',
        (r) => FakeReply(200, {'data': <Object>[], 'next_cursor': null}),
      );
      expect(t.widget<ChatsArchivedButton>(toggle).onPressed, isNotNull);
      await t.tap(toggle);
      await t.pumpAndSettle();
      expect(strip, findsOneWidget);
      expect(find.text('No archived chats'), findsOneWidget);
      await t.tap(navItem('Chats'));
      await t.pumpAndSettle();
      expect(strip, findsNothing);
      expect(find.text('Balaton water'), findsOneWidget);
      // the archive was fetched and is empty: nothing to open
      expect(t.widget<ChatsArchivedButton>(toggle).onPressed, isNull);
    });

    testWidgets('a row opens its chat without bottom navigation', (t) async {
      await pumpDelve(t, before: seed);
      await t.tap(find.text('Balaton water'));
      await t.pumpAndSettle();
      expect(find.byType(FloatingNavBar), findsNothing);
    });
  });

  group('the floating bar (N2)', () {
    Future<void> one(TestEnv env) =>
        env.db.putConversation(conversation('c_1'));
    Rect bar(WidgetTester t) => t.getRect(find.byKey(const Key('nav.bar')));
    Finder item(String label) => find.descendant(
      of: find.byType(FloatingNavBar),
      matching: find.text(label),
    );
    final newChat = find.byKey(const Key('nav.newChat'));

    testWidgets('Chats: the bar at the left, New chat beside it; the list '
        'ends above them', (t) async {
      await pumpDelve(t, before: one);
      // 14 above the bottom of the 448 × 998 screen
      expect(bar(t), const Rect.fromLTWH(14, 924, 352, 60));
      expect(t.getRect(newChat), const Rect.fromLTWH(374, 924, 60, 60));
      expect(
        t.widget<ListView>(find.byKey(const Key('chats.list'))).padding,
        const EdgeInsets.only(bottom: 82),
      );
      await t.tap(newChat);
      await t.pumpAndSettle();
      expect(find.byType(FloatingNavBar), findsNothing);
    });

    testWidgets('the bar has the More tiles\' outline: 1 dp outline', (
      t,
    ) async {
      await pumpDelve(t, before: one);
      final box =
          t.widget<Positioned>(find.byKey(const Key('nav.bar'))).child
              as DecoratedBox;
      final border = (box.decoration as BoxDecoration).border! as Border;
      expect(border.top.color, const Color(0xFF7A7D83));
      expect(border.top.width, 1);
    });

    testWidgets('gesture navigation: the bar 7 above the handle, the list '
        'ends above the bar', (t) async {
      // a 24 dp gesture area: the handle's top is 14 above the bottom
      t.view.viewPadding = const FakeViewPadding(bottom: 24 * 3);
      t.view.padding = const FakeViewPadding(bottom: 24 * 3);
      await pumpDelve(t, before: one);
      expect(bar(t), const Rect.fromLTWH(14, 998 - 21 - 60, 352, 60));
      expect(t.getRect(newChat), const Rect.fromLTWH(374, 917, 60, 60));
      expect(
        t.widget<ListView>(find.byKey(const Key('chats.list'))).padding,
        const EdgeInsets.only(bottom: 21 + 60 + 8),
      );
    });

    testWidgets('Dashboard: the button goes back into the bar and the bar '
        'centres; on Chats it comes out again', (t) async {
      await pumpDelve(t, before: one);
      await t.tap(item('Dashboard'));
      await t.pump();
      // on its way in it takes no taps
      expect(newChat, findsNothing);
      await t.pumpAndSettle();
      expect(bar(t).left, 48);
      expect(find.byKey(const Key('nav.action.idle')), findsNothing);
      await t.tap(item('Chats'));
      await t.pump(const Duration(milliseconds: 30));
      // still behind the bar (it starts 40 ms after the bar)
      expect(newChat, findsNothing);
      await t.pumpAndSettle();
      expect(bar(t).left, 14);
      expect(newChat, findsOneWidget);
    });

    testWidgets('with animations off it is there at once', (t) async {
      t.platformDispatcher.accessibilityFeaturesTestValue =
          const FakeAccessibilityFeatures(disableAnimations: true);
      addTearDown(t.platformDispatcher.clearAccessibilityFeaturesTestValue);
      await pumpDelve(t, before: one);
      await t.tap(item('Dashboard'));
      await t.pump();
      expect(bar(t).left, 48);
      // the Dashboard's first build leaves short timers: let them run
      await t.pump(const Duration(seconds: 2));
      expect(bar(t).left, 48);
    });
  });
}
