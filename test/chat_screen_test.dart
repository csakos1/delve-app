import 'package:delve/api/models/models.dart';
import 'package:delve/api/protocol.dart';
import 'package:delve/app/chat.dart';
import 'package:delve/data/db/database.dart';
import 'package:delve/data/db/store.dart';
import 'package:delve/haptics/haptics.dart';
import 'package:delve/l10n/app_localizations.dart';
import 'package:delve/l10n/app_localizations_en.dart';
import 'package:delve/sync/connection_status.dart';
import 'package:delve/sync/live_runs.dart';
import 'package:delve/sync/sync_engine.dart';
import 'package:delve/sync/sync_providers.dart';
import 'package:delve/theme/delve_theme.dart';
import 'package:delve/ui/chat/approval_card.dart';
import 'package:delve/ui/chat/chat_items.dart';
import 'package:delve/ui/chat/markdown.dart';
import 'package:delve/ui/chat/message_press.dart';
import 'package:delve/ui/chat/tool_step_card.dart';
import 'package:delve/ui/chat/usage.dart';
import 'package:delve/ui/format.dart';
import 'package:delve/ui/screens/chat_screen.dart';
import 'package:delve/ui/shell/nav_bar.dart';
import 'package:drift/drift.dart' hide isNull, isNotNull;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_markdown_plus/flutter_markdown_plus.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/harness.dart';
import 'support/ws_fixtures.dart';

final t0 = DateTime.utc(2026, 10, 20, 8);

/// Records what the chat asks for; sending writes the outbox like the
/// engine does.
class FakeChatActions implements ChatActions {
  late AppDatabase db;
  final calls = <String>[];
  Object? stopError;
  Object? answerError;
  int _n = 0;

  @override
  Future<String> send(
    String text, {
    String? conversationId,
    bool? thinking,
    List<Attachment> attachments = const [],
    MessageContext? context,
    String? projectId,
  }) async {
    final files = attachments.isEmpty
        ? ''
        : ' [${attachments.map((a) => a.id).join(',')}]';
    final screen = context == null ? '' : ' screen:${context.app}';
    final project = projectId == null ? '' : ' project:$projectId';
    calls.add(
      'send $text $conversationId${thinking ?? false ? ' thinking' : ''}'
      '$files$screen$project',
    );
    final id = 'cm_${++_n}';
    await db
        .into(db.outbox)
        .insert(
          OutboxCompanion.insert(
            clientMsgId: id,
            conversationId: Value(conversationId),
            body: text,
            createdAt: t0,
            attachments: Value(attachments),
            context: Value(context),
            projectId: Value(projectId),
          ),
        );
    return id;
  }

  @override
  Future<void> retry(String clientMsgId) async =>
      calls.add('retry $clientMsgId');

  @override
  Future<void> discard(String clientMsgId) async {
    calls.add('discard $clientMsgId');
    await db.forgetOutbox(clientMsgId);
  }

  @override
  Future<String> stop(String runId) async {
    calls.add('stop $runId');
    final e = stopError;
    if (e != null) throw e;
    return 'stopping';
  }

  @override
  Future<void> setThinking(
    String conversationId, {
    required bool thinking,
  }) async {
    calls.add('thinking $conversationId $thinking');
    await (db.update(db.conversations)
          ..where((c) => c.id.equals(conversationId)))
        .write(ConversationsCompanion(thinking: Value(thinking)));
  }

  @override
  Future<void> answer(String requestId, ApprovalChoice choice) async {
    calls.add('answer $requestId ${choice.wire}');
    final e = answerError;
    if (e != null) throw e;
  }

  @override
  Future<void> open(String conversationId) async =>
      calls.add('open $conversationId');

  @override
  void close() => calls.add('close');
}

Conversation conversation(
  String id, {
  String? title = 'Kernel check',
  double pct = 13.3,
  bool warn = false,
}) => Conversation.fromJson(
  sample('conversation', {
    'id': id,
    'title': title,
    'updated_at': t0.toIso8601String(),
    'thinking': false,
    'context': {
      'tokens': 8728,
      'max': 65536,
      'pct': pct,
      'warn': warn,
      'measured_at': t0.toIso8601String(),
    },
  }),
);

MessagesCompanion message(
  int id,
  String role,
  String content, {
  String conversationId = 'c_1',
  String? runId,
  String status = 'final',
  String? interim,
  String? clientMsgId,
}) => MessagesCompanion.insert(
  id: Value(id),
  conversationId: conversationId,
  runId: Value(runId),
  role: role,
  content: content,
  interim: Value(interim),
  status: status,
  clientMsgId: Value(clientMsgId),
  createdAt: t0.add(Duration(seconds: id)),
);

RunsCompanion run(String id, String status, {String? error, int? minute}) =>
    RunsCompanion.insert(
      runId: id,
      conversationId: 'c_1',
      status: status,
      error: Value(error),
      queuedAt: Value(t0.add(Duration(minutes: minute ?? 0))),
      startedAt: Value(status == 'queued' ? null : DateTime.now().toUtc()),
    );

ToolStepsCompanion step(
  int id,
  String runId,
  String status,
  String command,
  Map<String, Object?>? result, {
  double? duration,
}) => ToolStepsCompanion.insert(
  id: Value(id),
  runId: runId,
  tool: 'terminal',
  status: status,
  preview: Value(command),
  result: Value(result),
  durationS: Value(duration),
);

/// A finished exchange with three tool steps, then a run that failed.
Future<void> seedFinished(TestEnv env) async {
  final db = env.db;
  await db.putConversation(conversation('c_1'));
  await db.batch(
    (b) => b
      ..insertAll(db.messages, [
        message(1, 'user', 'Check the kernel', runId: 'run_a'),
        message(
          2,
          'assistant',
          '**Kernel** 7.2.11, `24` CPUs.',
          runId: 'run_a',
          interim: "I'll check uname.",
        ),
        message(3, 'user', 'Now fail', runId: 'run_b'),
        message(4, 'assistant', '', runId: 'run_b', status: 'failed'),
      ])
      ..insertAll(db.runs, [
        run('run_a', 'completed'),
        run('run_b', 'failed', error: 'run_lost'),
      ])
      ..insertAll(db.toolSteps, [
        step(1, 'run_a', 'ok', 'uname -r && nproc', {
          'exit_code': 0,
          'output': '7.2.11\n24',
        }, duration: 0.41),
        step(2, 'run_a', 'denied', 'rm -r /tmp/x', {
          'exit_code': -1,
          'output': '',
          'error': 'BLOCKED: Command denied by user.',
        }),
        step(3, 'run_a', 'error', 'false', {
          'exit_code': 1,
          'output': 'boom',
        }, duration: 2.3),
      ]),
  );
}

/// A run streaming now, a second message queued behind it.
Future<void> seedRunning(TestEnv env) async {
  final db = env.db;
  await db.putConversation(conversation('c_1'));
  await db.batch(
    (b) => b
      ..insertAll(db.messages, [
        message(1, 'user', 'Run uptime', runId: 'run_c'),
        message(2, 'assistant', '', runId: 'run_c', status: 'streaming'),
        message(3, 'user', 'And then free -h', runId: 'q_d'),
      ])
      ..insertAll(db.runs, [run('run_c', 'running'), run('q_d', 'queued')]),
  );
}

/// N1030 (b): one run of [count] steps (`echo i`); [errors] failed,
/// [running] still running (the run then too).
Future<void> seedLongRun(
  TestEnv env, {
  int count = 12,
  Set<int> errors = const {},
  int? running,
}) async {
  final db = env.db;
  final open = running != null;
  await db.putConversation(conversation('c_1'));
  await db.batch(
    (b) => b
      ..insertAll(db.messages, [
        message(1, 'user', 'Clean the disk', runId: 'run_l'),
        message(
          2,
          'assistant',
          open ? '' : 'Done.',
          runId: 'run_l',
          status: open ? 'streaming' : 'final',
        ),
      ])
      ..insertAll(db.runs, [run('run_l', open ? 'running' : 'completed')])
      ..insertAll(db.toolSteps, [
        for (var i = 1; i <= count; i++)
          step(
            i,
            'run_l',
            i == running
                ? 'running'
                : errors.contains(i)
                ? 'error'
                : 'ok',
            'echo $i',
            i == running
                ? null
                : {'exit_code': errors.contains(i) ? 1 : 0, 'output': '$i'},
          ),
      ]),
  );
}

const restartCommand = 'systemctl --user restart llama-server';

/// A run whose step asked for approval: [status] of the approval, the
/// agent's deadline [left] from now. [approval] false: the step has not
/// asked yet ([askApproval] asks).
Future<void> seedApproval(
  TestEnv env, {
  String status = 'pending',
  Duration left = const Duration(seconds: 250),
  String stepStatus = 'running',
  String? decidedBy,
  String? choice,
  bool approval = true,
}) async {
  final db = env.db;
  final waiting = status == 'pending';
  await db.putConversation(conversation('c_1'));
  await db.batch(
    (b) => b
      ..insertAll(db.messages, [
        message(1, 'user', 'Restart it', runId: 'run_e'),
        message(
          2,
          'assistant',
          waiting ? '' : 'Done.',
          runId: 'run_e',
          status: waiting ? 'streaming' : 'final',
        ),
      ])
      ..insertAll(db.runs, [
        run('run_e', waiting ? 'waiting_for_approval' : 'completed'),
      ])
      ..insertAll(db.toolSteps, [
        step(5, 'run_e', stepStatus, restartCommand, null).copyWith(
          approvalRequestId: approval
              ? const Value('apr_1')
              : const Value.absent(),
        ),
      ]),
  );
  if (approval) {
    await putApprovalRow(
      db,
      status: status,
      left: left,
      decidedBy: decidedBy,
      choice: choice,
    );
  }
}

/// The approval apr_1 of step 5 (run_e, c_1) as [status].
Future<void> putApprovalRow(
  AppDatabase db, {
  String status = 'pending',
  Duration left = const Duration(seconds: 250),
  String? decidedBy,
  String? choice,
}) async {
  final now = DateTime.now().toUtc();
  await db.putApproval(
    Approval.fromJson(
      sample('approval', {
        'request_id': 'apr_1',
        'run_id': 'run_e',
        'conversation_id': 'c_1',
        'command': restartCommand,
        'description': 'restart a user service',
        'action_class': 'service_restart',
        'status': status,
        'choice': choice,
        'decided_by': decidedBy,
        'created_at': now
            .subtract(Duration(seconds: 300 - left.inSeconds))
            .toIso8601String(),
        'hermes_deadline': now.add(left).toIso8601String(),
        'expires_at': now.add(const Duration(minutes: 30)).toIso8601String(),
        'responded_at': decidedBy == null ? null : now.toIso8601String(),
      }),
    ),
    stepId: 5,
  );
}

/// Step 5 asks for approval apr_1, as the server's event does (one
/// transaction: the row and the step's link).
Future<void> askApproval(AppDatabase db) => db.transaction(() async {
  await putApprovalRow(db);
  await (db.update(db.toolSteps)..where((s) => s.id.equals(5))).write(
    const ToolStepsCompanion(approvalRequestId: Value('apr_1')),
  );
});

const liveStatus = ConnectionStatus(phase: ConnectionPhase.live);

Future<void> openChat(WidgetTester t, {bool settle = true}) async {
  await t.tap(find.text('Kernel check'));
  if (settle) {
    await t.pumpAndSettle();
  } else {
    for (var i = 0; i < 10; i++) {
      await t.pump(const Duration(milliseconds: 100));
    }
  }
}

Finder inStep(int id, Finder f) =>
    find.descendant(of: find.byKey(ValueKey('step.$id')), matching: f);

void main() {
  late FakeChatActions fake;
  setUp(() => fake = FakeChatActions());

  Future<TestEnv> start(WidgetTester t, Future<void> Function(TestEnv) seed) =>
      pumpDelve(
        t,
        actions: fake,
        before: (env) async {
          fake.db = env.db;
          await seed(env);
        },
      );

  group('finished chat', () {
    testWidgets('messages, run rail, tool steps, failed run', (t) async {
      await start(t, seedFinished);
      await openChat(t);

      expect(fake.calls, ['open c_1']);
      expect(find.byKey(const Key('chat.title')), findsOneWidget);
      expect(find.text('Kernel check'), findsOneWidget);
      expect(find.text('Check the kernel'), findsOneWidget);
      expect(find.text("I'll check uname."), findsOneWidget);
      expect(find.byType(MarkdownBody), findsWidgets);

      expect(inStep(1, find.text('OK')), findsOneWidget);
      expect(
        inStep(1, find.text(displayCommand('uname -r && nproc'))),
        findsOneWidget,
      );
      expect(inStep(1, find.text('0.4 s')), findsOneWidget);
      expect(inStep(2, find.text('Denied')), findsOneWidget);
      expect(
        inStep(2, find.text('Not run. The agent was told it was denied.')),
        findsOneWidget,
      );
      expect(inStep(2, find.byKey(const Key('step.result'))), findsNothing);
      expect(inStep(3, find.text('Error')), findsOneWidget);
      expect(inStep(3, find.text('exit 1 · boom')), findsOneWidget);

      expect(find.text('Run failed'), findsOneWidget);
      expect(
        find.text('The agent restarted and lost this run.'),
        findsOneWidget,
      );
      // no run is open: Send (disabled), no Stop, no queue note
      expect(find.byKey(const Key('composer.stop')), findsNothing);
      expect(find.byKey(const Key('composer.queued')), findsNothing);
    });

    testWidgets('the phone screen that went with a question: a tag above '
        'the bubble, a tap shows what went (V2b)', (t) async {
      const screen = MessageContext(
        app: 'Firefox',
        package: 'org.mozilla.firefox',
        url: 'https://www.hardverapro.hu/apro/x.html',
        text: 'ASUS Dual RTX 3060 12 GB\n78 000 Ft',
        truncated: true,
        at: '2026-12-01T18:40:00+01:00',
      );
      await start(t, (env) async {
        await seedFinished(env);
        await (env.db.update(env.db.messages)..where((m) => m.id.equals(1)))
            .write(const MessagesCompanion(context: Value(screen)));
      });
      await openChat(t);
      expect(find.byKey(const Key('msg.screen')), findsOneWidget);
      expect(find.text('Screen · Firefox · hardverapro.hu'), findsOneWidget);
      await t.tap(find.byKey(const Key('msg.screen')));
      await t.pumpAndSettle();
      expect(find.byKey(const Key('screen.details')), findsOneWidget);
      expect(find.text('The phone screen'), findsOneWidget);
      expect(
        find.text('https://www.hardverapro.hu/apro/x.html'),
        findsOneWidget,
      );
      expect(find.text('ASUS Dual RTX 3060 12 GB\n78 000 Ft'), findsOneWidget);
      expect(
        find.text('There was more text on the screen than this.'),
        findsOneWidget,
      );
      await t.tap(find.byKey(const Key('screen.copy')));
      await t.pump();
      expect(find.text('Copied'), findsOneWidget);
      expect(t.takeException(), isNull);
    });

    testWidgets('Retry sends the message of the failed run again', (t) async {
      await start(t, seedFinished);
      await openChat(t);
      await t.ensureVisible(find.text('Retry'));
      await t.tap(find.text('Retry'));
      await t.pumpAndSettle();
      expect(fake.calls, contains('send Now fail c_1'));
      expect(find.text('Waiting for the connection'), findsOneWidget);
    });

    testWidgets('a result expands with a copy button', (t) async {
      await start(t, seedFinished);
      await openChat(t);
      expect(inStep(1, find.byTooltip('Copy')), findsNothing);
      await t.tap(inStep(1, find.text('terminal')));
      await t.pumpAndSettle();
      expect(inStep(1, find.byTooltip('Copy')), findsOneWidget);
      await t.tap(inStep(1, find.byTooltip('Copy')));
      await t.pump();
      expect(find.text('Copied'), findsOneWidget);
    });

    testWidgets('composer sends into this chat and clears', (t) async {
      await start(t, seedFinished);
      await openChat(t);
      final send = find.byKey(const Key('composer.send'));
      await t.enterText(find.byKey(const Key('composer.field')), ' hello ');
      await t.pump();
      await t.tap(send);
      await t.pumpAndSettle();
      expect(fake.calls, contains('send hello c_1'));
      final field = t.widget<TextField>(
        find.byKey(const Key('composer.field')),
      );
      expect(field.controller!.text, isEmpty);
      expect(find.text('hello'), findsOneWidget); // the outbox bubble
    });

    testWidgets('failed outbox row: Retry and Discard', (t) async {
      await start(t, (env) async {
        await seedFinished(env);
        await env.db
            .into(env.db.outbox)
            .insert(
              OutboxCompanion.insert(
                clientMsgId: 'cm_x',
                conversationId: const Value('c_1'),
                body: 'stuck message',
                createdAt: t0,
                state: const Value('failed'),
                lastError: const Value('busy'),
              ),
            );
      });
      await openChat(t);
      expect(find.text('Not sent: busy'), findsOneWidget);
      await t.tap(
        find.descendant(
          of: find.byKey(const ValueKey('outbox.cm_x')),
          matching: find.text('Retry'),
        ),
      );
      await t.pump();
      expect(fake.calls, contains('retry cm_x'));
      await t.tap(find.text('Discard'));
      await t.pumpAndSettle();
      expect(fake.calls, contains('discard cm_x'));
      expect(find.text('stuck message'), findsNothing);
    });

    testWidgets('context above 75 % shows the warning', (t) async {
      await start(t, (env) async {
        await seedFinished(env);
        await env.db.putConversation(conversation('c_1', pct: 82, warn: true));
      });
      await openChat(t);
      expect(
        find.text('Context 82% full — consider a new chat'),
        findsOneWidget,
      );
    });

    testWidgets('leaving the chat closes it', (t) async {
      await start(t, seedFinished);
      await openChat(t);
      await t.tap(find.byType(BackButton));
      await t.pumpAndSettle();
      expect(fake.calls, ['open c_1', 'close']);
      expect(find.byType(FloatingNavBar), findsOneWidget);
    });
  });

  group('top bar', () {
    testWidgets('page colour, a fade under it, the chip on the right edge', (
      t,
    ) async {
      await start(t, seedFinished);
      await openChat(t);
      final bar = t.widget<AppBar>(find.byKey(const Key('chat.topBar')));
      expect(bar.backgroundColor, const Color(0xFF111213));
      expect(find.byKey(const Key('chat.menu')), findsNothing);
      expect(find.byTooltip('Chat options'), findsNothing);
      // the chip ends on the 16 dp gutter (the screen is 448 dp wide)
      expect(t.getTopRight(find.byKey(const Key('chat.contextChip'))).dx, 432);
      // the fade sits right under the bar, page colour to transparent
      final fade = find.byKey(const Key('chat.fade'));
      expect(
        t.getTopLeft(fade).dy,
        t.getBottomLeft(find.byKey(const Key('chat.topBar'))).dy,
      );
      expect(t.getSize(fade).height, 12);
      final gradient =
          (t.widget<DecoratedBox>(fade).decoration as BoxDecoration).gradient!
              as LinearGradient;
      expect(gradient.colors.first, const Color(0xFF111213));
      expect(gradient.colors.last.a, 0);
      // the composer: the 1 dp outline of the More tiles and the bottom bar
      final box =
          t.widget<Container>(find.byKey(const Key('composer.box'))).decoration!
              as BoxDecoration;
      expect((box.border! as Border).top.color, const Color(0xFF7A7D83));
    });

    testWidgets('the composer (12-05): 36 dp “+” and Send 10 dp inside the '
        'box, the pill 8 after the “+” on their centre line, the word only, '
        'the text 17', (t) async {
      await start(t, seedFinished);
      await openChat(t);
      Rect circle(String key) => t.getRect(
        find.descendant(
          of: find.byKey(Key(key)),
          matching: find.byType(Material),
        ),
      );
      final box = t.getRect(find.byKey(const Key('composer.box')));
      final add = circle('composer.add');
      final send = circle('composer.send');
      expect(add.size, const Size.square(36));
      expect(send.size, const Size.square(36));
      // the box's 1 dp edge, then 10 to the circles
      expect(add.left - box.left, moreOrLessEquals(11, epsilon: 0.5));
      expect(box.bottom - add.bottom, moreOrLessEquals(11, epsilon: 0.5));
      expect(box.right - send.right, moreOrLessEquals(11, epsilon: 0.5));
      // the targets stay 48
      expect(
        t.getSize(find.byKey(const Key('composer.add'))),
        const Size.square(48),
      );
      // the pill's outer edge (its 1 dp outline is inside it)
      final pill = t.getRect(
        find
            .ancestor(
              of: find.byKey(const Key('composer.thinking')),
              matching: find.byType(AnimatedContainer),
            )
            .first,
      );
      expect(pill.height, 32);
      expect(pill.left - add.right, moreOrLessEquals(8, epsilon: 0.5));
      expect(pill.center.dy, moreOrLessEquals(add.center.dy, epsilon: 0.5));
      expect(
        find.descendant(
          of: find.byKey(const Key('composer.thinking')),
          matching: find.byType(Icon),
        ),
        findsNothing,
      );
      final field = t.widget<TextField>(
        find.byKey(const Key('composer.field')),
      );
      expect(field.style!.fontSize, 17);
      expect(field.decoration!.hintStyle!.fontSize, 17);
    });

    testWidgets('closing the Usage sheet does not open a closed keyboard', (
      t,
    ) async {
      await start(t, seedFinished);
      await openChat(t);
      final field = find.byKey(const Key('composer.field'));
      FocusNode focus() => t
          .state<EditableTextState>(
            find.descendant(of: field, matching: find.byType(EditableText)),
          )
          .widget
          .focusNode;
      await t.tap(field);
      await t.pump();
      expect(focus().hasFocus, isTrue);
      // Back hides the keyboard, the field keeps the focus
      t.testTextInput.hide();
      await t.pump();

      await t.tap(find.byKey(const Key('chat.contextChip')));
      await t.pumpAndSettle();
      expect(find.byKey(const Key('usage.sheet')), findsOneWidget);
      await t.tap(find.byKey(const Key('usage.close')));
      await t.pumpAndSettle();
      expect(focus().hasFocus, isFalse);
      expect(t.testTextInput.isVisible, isFalse);
    });
  });

  group('running chat', () {
    testWidgets('live text overlays the message; Stop and queue note', (
      t,
    ) async {
      await start(t, seedRunning);
      await openChat(t, settle: false);
      expect(find.byKey(const Key('run.footer')), findsOneWidget);
      // the turning dots with the run's word and time (12-04), no Working…
      expect(find.byKey(const Key('run.pulse')), findsOneWidget);
      expect(find.text('Working…'), findsNothing);
      expect(
        t.widget<Text>(find.byKey(const Key('run.pulse.clock'))).data,
        matches(RegExp(r'^[0-9]s$')),
      );
      expect(find.text('1 more message queued'), findsOneWidget);

      final container = ProviderScope.containerOf(
        t.element(find.byType(ChatScreen)),
      );
      container.read(liveRunsProvider.notifier).set({
        'c_1': LiveRun(
          conversationId: 'c_1',
          runId: 'run_c',
          thinking: false,
          startedAt: DateTime.now(),
          messageId: 2,
          text: 'Load average is low.',
          firstDeltaAt: DateTime.now(),
        ),
      });
      await t.pump();
      // the dots stay under the text to the run's end
      expect(find.byKey(const Key('run.pulse')), findsOneWidget);
      expect(find.byType(MarkdownBody), findsOneWidget);

      await t.tap(find.byKey(const Key('composer.stop')));
      await t.pump();
      expect(fake.calls, contains('stop run_c'));

      // typing turns Stop into Send (the message would be queued)
      await t.enterText(find.byKey(const Key('composer.field')), 'more');
      await t.pump();
      await t.pump(const Duration(milliseconds: 200));
      expect(find.byKey(const Key('composer.stop')), findsNothing);
      expect(find.byKey(const Key('composer.send')), findsOneWidget);
    });

    testWidgets('a refused Stop says why', (t) async {
      fake.stopError = const NotConnected();
      await start(t, seedRunning);
      await openChat(t, settle: false);
      await t.tap(find.byKey(const Key('composer.stop')));
      await t.pump();
      await t.pump(const Duration(milliseconds: 100));
      expect(
        find.text("Couldn't stop: not connected to the server"),
        findsOneWidget,
      );
    });
  });

  group('H2b: the run ends', () {
    /// run_c of [seedRunning] ends as [status]; its message with it.
    Future<void> end(TestEnv env, String status) async {
      final db = env.db;
      await (db.update(db.runs)..where((r) => r.runId.equals('run_c'))).write(
        RunsCompanion(
          status: Value(status),
          endedAt: Value(DateTime.now().toUtc()),
        ),
      );
      await (db.update(db.messages)..where((m) => m.id.equals(2))).write(
        MessagesCompanion(
          content: const Value('Up 3 days.'),
          status: Value(status == 'completed' ? 'final' : status),
        ),
      );
    }

    /// The run block's scale, frame by frame for [ms]: the lowest.
    Future<double> settle(WidgetTester t, {int ms = 800}) async {
      var low = 1.0;
      for (var i = 0; i < ms ~/ 16; i++) {
        await t.pump(const Duration(milliseconds: 16));
        final block = find.ancestor(
          of: find.byKey(const ValueKey('run.2')),
          matching: find.byType(Transform),
        );
        if (block.evaluate().isEmpty) continue;
        // x (getMaxScaleOnAxis counts z's 1)
        final s = t.widget<Transform>(block.first).transform.storage[0];
        if (s < low) low = s;
      }
      return low;
    }

    Future<TestEnv> running(WidgetTester t) async {
      final env = await start(t, seedRunning);
      await openChat(t, settle: false);
      await t.runAsync(() => Future<void>.delayed(Haptics.minGap * 2));
      env.haptics.played.clear();
      return env;
    }

    testWidgets('done in sight: the block settles from 0.97 and lands with '
        'a confirm (0.5); the footer folds away', (t) async {
      final env = await running(t);
      expect(find.byKey(const Key('run.footer')), findsOneWidget);
      await end(env, 'completed');
      final low = await settle(t);
      expect(low, lessThan(0.99));
      expect(low, greaterThanOrEqualTo(0.97 - 1e-6));
      const confirm = 'click 0.25 + click 0.50';
      expect(env.haptics.names.where((n) => n == confirm), hasLength(1));
      expect(find.byKey(const Key('run.footer')), findsNothing);
    });

    testWidgets('failed: a reject (1.0)', (t) async {
      final env = await running(t);
      await end(env, 'failed');
      await settle(t);
      const reject = 'click 1.00 + lowTick 0.50';
      expect(env.haptics.names.where((n) => n == reject), hasLength(1));
      expect(env.haptics.names, isNot(contains('click 0.25 + click 0.50')));
    });

    testWidgets('stopped: nothing to say', (t) async {
      final env = await running(t);
      await end(env, 'cancelled');
      expect(await settle(t), 1);
      expect(env.haptics.names, isEmpty);
    });
  });

  group('H2b: the approval in place', () {
    const attention = 'quickRise 0.60 + click 1.00 + click 1.00';
    const confirm = 'click 0.50 + click 1.00';
    const reject = 'click 1.00 + lowTick 0.50';

    /// The chat open on run_e; [asked]: step 5 already waits for apr_1.
    Future<TestEnv> open(WidgetTester t, {bool asked = true}) async {
      final env = await pumpDelve(
        t,
        actions: fake,
        status: liveStatus,
        settle: false,
        before: (env) async {
          fake.db = env.db;
          await seedApproval(env, approval: asked);
        },
      );
      await openChat(t, settle: false);
      await t.runAsync(() => Future<void>.delayed(Haptics.minGap * 2));
      env.haptics.played.clear();
      return env;
    }

    Future<void> frames(WidgetTester t, int n) async {
      for (var i = 0; i < n; i++) {
        await t.pump(const Duration(milliseconds: 16));
      }
    }

    Future<void> tap(WidgetTester t, String key) async {
      final f = find.byKey(Key(key));
      await t.ensureVisible(f);
      await t.pump();
      await t.tap(f);
      await t.pump();
    }

    final card = find.byKey(const Key('approval.apr_1'));
    final slot = find.byKey(const ValueKey('approvalSlot.5'));
    final outcome = find.byKey(const ValueKey('approval.outcome.apr_1'));

    Color outline(WidgetTester t) =>
        ((t.widget<Container>(card).decoration! as BoxDecoration).border!
                as Border)
            .top
            .color;

    Iterable<String> said(TestEnv env, String name) =>
        env.haptics.names.where((n) => n == name);

    testWidgets('it arrives in sight: the step unfolds into the card, its '
        'outline passes once, attention as it lands', (t) async {
      final env = await open(t, asked: false);
      expect(card, findsNothing);
      final step = t.getSize(slot).height;

      await askApproval(env.db);
      for (var i = 0; i < 10 && card.evaluate().isEmpty; i++) {
        await t.pump(const Duration(milliseconds: 16));
      }
      expect(card, findsOneWidget);
      expect(said(env, attention), isEmpty, reason: 'not before it lands');

      final heights = <double>[t.getSize(slot).height];
      final colors = <Color>{outline(t)};
      for (var i = 0; i < 30; i++) {
        await t.pump(const Duration(milliseconds: 16));
        heights.add(t.getSize(slot).height);
        colors.add(outline(t));
      }
      expect(heights.first, lessThan(heights.last));
      expect(heights.first, greaterThanOrEqualTo(step - 1));
      for (var i = 1; i < heights.length; i++) {
        expect(heights[i], greaterThanOrEqualTo(heights[i - 1] - 0.5));
      }
      expect(colors.length, greaterThan(2), reason: 'the outline moves');
      await frames(t, 20);
      expect(said(env, attention), hasLength(1));
      final rest = outline(t);
      await frames(t, 10);
      expect(outline(t), rest, reason: 'back to its own colour');
    });

    testWidgets('a chat opened on a waiting approval says nothing', (t) async {
      final env = await open(t);
      await frames(t, 60);
      expect(card, findsOneWidget);
      expect(said(env, attention), isEmpty);
    });

    testWidgets('Allow: the button fills, the card holds until it is '
        'answered, folds into the step and confirms as it lands', (t) async {
      final env = await open(t);
      final tall = t.getSize(slot).height;
      await tap(t, 'approval.once');
      expect(fake.calls.last, 'answer apr_1 once');
      await t.pump(const Duration(milliseconds: 16));
      expect(find.byKey(const Key('approval.fill.once')), findsOneWidget);

      // the answer is in before the fill is over: the card holds
      await putApprovalRow(
        env.db,
        status: 'approved_once',
        decidedBy: 'pixel',
        choice: 'once',
      );
      await (env.db.update(env.db.toolSteps)..where((s) => s.id.equals(5)))
          .write(const ToolStepsCompanion(status: Value('ok')));
      await t.pump();
      await t.pump(const Duration(milliseconds: 16));
      expect(card, findsOneWidget, reason: 'it fills, then a moment more');
      expect(said(env, confirm), isEmpty);

      var last = t.getSize(slot).height;
      for (var i = 0; i < 50; i++) {
        await t.pump(const Duration(milliseconds: 16));
        final now = t.getSize(slot).height;
        expect(now, lessThanOrEqualTo(last + 0.5), reason: 'it folds');
        last = now;
      }
      expect(card, findsNothing);
      expect(outcome, findsOneWidget);
      expect(last, lessThan(tall));
      expect(said(env, confirm), hasLength(1));
    });

    testWidgets('Deny: reject and the shake at once; it folds once the '
        'answer is in, without a confirm', (t) async {
      final env = await open(t);
      final x = t.getRect(card).left;
      await tap(t, 'approval.deny');
      expect(said(env, reject), hasLength(1));
      var moved = false;
      for (var i = 0; i < 8; i++) {
        await t.pump(const Duration(milliseconds: 16));
        if ((t.getRect(card).left - x).abs() > 1) moved = true;
      }
      expect(moved, isTrue, reason: 'it shakes');

      await putApprovalRow(env.db, status: 'denied', decidedBy: 'pixel');
      await t.pump();
      await frames(t, 50);
      expect(card, findsNothing);
      expect(outcome, findsOneWidget);
      expect(said(env, confirm), isEmpty);
    });

    testWidgets('expired: it fades and narrows, then folds; nothing to feel', (
      t,
    ) async {
      final env = await open(t);
      await putApprovalRow(env.db, status: 'expired');
      await t.pump();
      await frames(t, 12);
      expect(card, findsOneWidget, reason: 'it fades first');
      final faded = t
          .widget<Opacity>(
            find.ancestor(of: card, matching: find.byType(Opacity)).first,
          )
          .opacity;
      expect(faded, lessThan(0.9));
      await frames(t, 60);
      expect(card, findsNothing);
      expect(outcome, findsOneWidget);
      expect(env.haptics.names, isEmpty);
    });

    testWidgets('a refused Allow takes its fill back; the card stays', (
      t,
    ) async {
      fake.answerError = const RequestRejected(
        'approval_not_pending',
        'approval is no longer pending',
      );
      final env = await open(t);
      await tap(t, 'approval.once');
      await frames(t, 30);
      expect(find.byKey(const Key('approval.fill.once')), findsNothing);
      expect(card, findsOneWidget);
      expect(said(env, confirm), isEmpty);
    });
  });

  group('H2b: a long press on a message', () {
    final menu = find.byKey(const Key('msgPress.menu'));

    /// The message [of] held until its menu shows.
    Future<void> hold(WidgetTester t, Finder of) async {
      final press = find
          .ancestor(of: of, matching: find.byType(MessagePress))
          .first;
      await t.ensureVisible(press);
      await t.pumpAndSettle();
      await t.longPress(press);
      await t.pumpAndSettle();
      expect(menu, findsOneWidget);
    }

    testWidgets('the answer: Quote puts "> …" into the composer, which takes '
        'the focus', (t) async {
      await start(t, seedFinished);
      await openChat(t);
      await hold(
        t,
        find.descendant(
          of: find.byKey(const ValueKey('text.2')),
          matching: find.byType(DelveMarkdown),
        ),
      );
      await t.tap(find.byKey(const Key('msgPress.quote')));
      await t.pumpAndSettle();
      expect(menu, findsNothing);
      final field = t.widget<TextField>(
        find.byKey(const Key('composer.field')),
      );
      expect(field.controller!.text, '> **Kernel** 7.2.11, `24` CPUs.\n\n');
      expect(field.focusNode!.hasFocus, isTrue);
    });

    testWidgets('the user\'s message: Copy takes it as written; the menu '
        'goes after its check', (t) async {
      String? copied;
      t.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        (call) async {
          if (call.method == 'Clipboard.setData') {
            copied = (call.arguments as Map)['text'] as String?;
          }
          return null;
        },
      );
      addTearDown(
        () => t.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          SystemChannels.platform,
          null,
        ),
      );
      await start(t, seedFinished);
      await openChat(t);
      await hold(t, find.text('Check the kernel'));
      await t.tap(find.byKey(const Key('msgPress.copy')));
      await t.pump();
      expect(copied, 'Check the kernel');
      await t.pumpAndSettle();
      expect(menu, findsNothing);
    });
  });

  group('new chat', () {
    testWidgets('first message, then the screen moves to the new chat', (
      t,
    ) async {
      final env = await start(t, (_) async {});
      await t.tap(find.byKey(const Key('chats.emptyNew')));
      await t.pumpAndSettle();
      expect(
        find.text('Your agent on archlinux · over Tailscale'),
        findsOneWidget,
      );

      await t.enterText(find.byKey(const Key('composer.field')), 'hi there');
      await t.pump();
      await t.tap(find.byKey(const Key('composer.send')));
      await t.pumpAndSettle();
      expect(fake.calls, ['send hi there null']);
      expect(find.text('hi there'), findsOneWidget);
      expect(find.text('Waiting for the connection'), findsOneWidget);

      // the server answers: a conversation and the message made of cm_1
      await env.db.putConversation(conversation('c_new', title: null));
      await env.db
          .into(env.db.messages)
          .insert(
            message(
              9,
              'user',
              'hi there',
              conversationId: 'c_new',
              clientMsgId: 'cm_1',
            ),
          );
      await env.db.forgetOutbox('cm_1');
      // every frame until the move is done shows the message: no empty
      // intro, no empty chat in between
      for (var i = 0; i < 12; i++) {
        await t.pump(const Duration(milliseconds: 16));
        expect(
          find.text('Your agent on archlinux · over Tailscale'),
          findsNothing,
        );
        expect(
          find.byKey(const ValueKey('msg.9')).evaluate().isNotEmpty ||
              find.byKey(const ValueKey('outbox.cm_1')).evaluate().isNotEmpty,
          isTrue,
          reason: 'frame $i',
        );
      }
      await t.pumpAndSettle();
      expect(fake.calls, contains('open c_new'));
      expect(find.byKey(const ValueKey('msg.9')), findsOneWidget);
      expect(
        t.widget<Text>(find.byKey(const Key('chat.title'))).data,
        'hi there',
      );
    });
  });

  group('approvals', () {
    Future<void> startApproval(
      WidgetTester t, {
      bool live = true,
      String status = 'pending',
      Duration left = const Duration(seconds: 250),
      String stepStatus = 'running',
      String? decidedBy,
      String? choice,
    }) async {
      await pumpDelve(
        t,
        actions: fake,
        status: live ? liveStatus : null,
        settle: false,
        before: (env) async {
          fake.db = env.db;
          await seedApproval(
            env,
            status: status,
            left: left,
            stepStatus: stepStatus,
            decidedBy: decidedBy,
            choice: choice,
          );
        },
      );
      await openChat(t, settle: false);
    }

    Future<void> tapKey(WidgetTester t, String key) async {
      final f = find.byKey(Key(key));
      await t.ensureVisible(f);
      await t.pump();
      await t.tap(f);
      await t.pump();
      await t.pump();
    }

    FilledButton button(WidgetTester t, String key) =>
        t.widget<FilledButton>(find.byKey(Key(key)));

    testWidgets('waiting: class, command, countdown and three answers', (
      t,
    ) async {
      await startApproval(t);
      expect(find.byKey(const Key('approval.apr_1')), findsOneWidget);
      expect(find.byKey(const ValueKey('step.5')), findsNothing);
      expect(find.text('Approval needed'), findsOneWidget);
      expect(find.text('service restart'), findsOneWidget);
      expect(find.text('restart a user service'), findsOneWidget);
      expect(find.textContaining('Agent waits 4:'), findsOneWidget);
      expect(find.byKey(const Key('approval.offline')), findsNothing);

      await tapKey(t, 'approval.once');
      await tapKey(t, 'approval.session');
      await tapKey(t, 'approval.deny');
      expect(fake.calls, [
        'open c_1',
        'answer apr_1 once',
        'answer apr_1 session',
        'answer apr_1 deny',
      ]);
    });

    testWidgets('not connected: the buttons are off, never queued', (t) async {
      await startApproval(t, live: false);
      expect(find.byKey(const Key('approval.offline')), findsOneWidget);
      expect(button(t, 'approval.once').onPressed, isNull);
      expect(button(t, 'approval.deny').onPressed, isNull);
      expect(
        t
            .widget<TextButton>(find.byKey(const Key('approval.session')))
            .onPressed,
        isNull,
      );
      await tapKey(t, 'approval.once');
      expect(fake.calls.where((c) => c.startsWith('answer')), isEmpty);
    });

    testWidgets('under a minute the countdown is urgent', (t) async {
      await startApproval(t, left: const Duration(seconds: 45));
      expect(find.textContaining('Agent waits 0:4'), findsOneWidget);
    });

    testWidgets('expired in the agent: late approval, no session', (t) async {
      await startApproval(
        t,
        status: 'expired_in_hermes',
        stepStatus: 'timeout',
      );
      expect(find.text('Agent stopped waiting'), findsOneWidget);
      expect(find.byKey(const Key('approval.late')), findsOneWidget);
      expect(find.byKey(const Key('approval.session')), findsNothing);
      expect(find.byKey(const Key('approval.countdown')), findsNothing);
      await tapKey(t, 'approval.once');
      expect(fake.calls.last, 'answer apr_1 once');
    });

    testWidgets('answered: the step card says who and how', (t) async {
      await startApproval(
        t,
        status: 'approved_once',
        stepStatus: 'ok',
        decidedBy: 'pixel',
        choice: 'once',
      );
      expect(find.byKey(const Key('approval.apr_1')), findsNothing);
      expect(find.byKey(const ValueKey('step.5')), findsOneWidget);
      expect(
        find.byKey(const ValueKey('approval.outcome.apr_1')),
        findsOneWidget,
      );
      expect(find.text('Approved'), findsOneWidget);
      expect(find.textContaining('by you · Allow once'), findsOneWidget);
    });

    testWidgets('a refused answer says why', (t) async {
      fake.answerError = const RequestRejected(
        'approval_not_pending',
        'approval is no longer pending',
      );
      await startApproval(t);
      await tapKey(t, 'approval.deny');
      await t.pump(const Duration(milliseconds: 100));
      expect(
        find.text("Couldn't answer: approval is no longer pending"),
        findsOneWidget,
      );
      // the buttons work again after a failure
      expect(button(t, 'approval.deny').onPressed, isNotNull);
    });

    testWidgets('a follow-up run after a late approval reads as one', (
      t,
    ) async {
      await pumpDelve(
        t,
        actions: fake,
        settle: false,
        before: (env) async {
          fake.db = env.db;
          final db = env.db;
          await db.putConversation(conversation('c_1'));
          await db.batch(
            (b) => b
              ..insertAll(db.messages, [
                message(
                  1,
                  'system',
                  'A felhasználó utólag jóváhagyta …:\n\n$restartCommand',
                  runId: 'run_f',
                ),
                message(2, 'assistant', 'Restarted.', runId: 'run_f'),
              ])
              ..insertAll(db.runs, [
                run(
                  'run_f',
                  'completed',
                ).copyWith(origin: const Value('late_approval')),
              ]),
          );
        },
      );
      await openChat(t, settle: false);
      expect(find.text('Follow-up run: approved'), findsOneWidget);
      expect(
        t.widget<Text>(find.byKey(const Key('followUp.command'))).data,
        displayCommand(restartCommand),
      );
      expect(find.textContaining('utólag'), findsNothing);
    });

    test('countdown, clock time and class labels', () {
      expect(countdownText(const Duration(seconds: 252)), '4:12');
      expect(countdownText(const Duration(seconds: 45)), '0:45');
      expect(countdownText(const Duration(seconds: -3)), '0:00');
      final at = DateTime(2026, 10, 20, 1, 30);
      expect(clockTime(at, DateTime(2026, 10, 20, 0, 5)), '01:30');
      expect(clockTime(at, DateTime(2026, 10, 19, 23)), 'Tue 01:30');
      final l = AppLocalizationsEn();
      expect(approvalClassLabel(l, 'pkg_upgrade'), 'package upgrade');
      expect(approvalClassLabel(l, 'delete_kill'), 'delete / kill');
      expect(approvalClassLabel(l, 'whatever'), 'command');
      expect(followUpCommand('Prompt:\n\nrm -r /tmp/x'), 'rm -r /tmp/x');
      expect(followUpCommand('only text'), 'only text');
    });
  });

  group('thinking and usage', () {
    /// A finished Thinking run with its reasoning.
    Future<void> seedThought(TestEnv env) async {
      final db = env.db;
      await db.putConversation(conversation('c_1'));
      await db.batch(
        (b) => b
          ..insertAll(db.messages, [
            message(1, 'user', 'Why did it restart?', runId: 'run_t'),
            message(
              2,
              'assistant',
              'Out of memory.',
              runId: 'run_t',
            ).copyWith(reasoning: const Value('Plan: read the journal.')),
          ])
          ..insertAll(db.runs, [
            run('run_t', 'completed').copyWith(
              thinking: const Value(true),
              perf: const Value({'first_delta_s': 23.4}),
            ),
          ]),
      );
    }

    /// A Thinking run that has not written anything yet.
    Future<void> seedThinking(TestEnv env) async {
      final db = env.db;
      await db.putConversation(conversation('c_1'));
      await db.batch(
        (b) => b
          ..insertAll(db.messages, [
            message(1, 'user', 'Think hard', runId: 'run_k'),
            message(2, 'assistant', '', runId: 'run_k', status: 'streaming'),
          ])
          ..insertAll(db.runs, [
            run('run_k', 'running').copyWith(thinking: const Value(true)),
          ]),
      );
    }

    testWidgets('the pill saves Thinking for this chat; caption for 2 s', (
      t,
    ) async {
      final env = await start(t, seedFinished);
      await openChat(t);
      expect(find.byKey(const Key('composer.caption')), findsNothing);
      await t.tap(find.byKey(const Key('composer.thinking')));
      await t.pump();
      await t.pump(const Duration(milliseconds: 200));
      expect(fake.calls, contains('thinking c_1 true'));
      expect(find.byKey(const Key('composer.caption')), findsOneWidget);
      final stored = await env.db.select(env.db.conversations).getSingle();
      expect(stored.thinking, isTrue);
      await t.pump(const Duration(seconds: 2));
      await t.pump(const Duration(milliseconds: 300));
      expect(find.byKey(const Key('composer.caption')), findsNothing);
    });

    testWidgets('a new chat sends its first message with Thinking', (t) async {
      await start(t, (_) async {});
      await t.tap(find.byKey(const Key('chats.emptyNew')));
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('composer.thinking')));
      await t.pumpAndSettle();
      await t.enterText(find.byKey(const Key('composer.field')), 'hi');
      await t.pump();
      await t.tap(find.byKey(const Key('composer.send')));
      await t.pumpAndSettle();
      expect(fake.calls, ['send hi null thinking']);
    });

    testWidgets('a finished Thinking run: "Thought for 23 s" opens it', (
      t,
    ) async {
      await start(t, seedThought);
      await openChat(t);
      expect(find.text('Thought for 23 s'), findsOneWidget);
      expect(find.text('Plan: read the journal.'), findsNothing);
      await t.tap(find.byKey(const Key('thinking.toggle')));
      await t.pump();
      await t.pump(const Duration(milliseconds: 300));
      expect(find.text('Plan: read the journal.'), findsOneWidget);
    });

    testWidgets('live thinking: clock and tokens, then "Thought for"', (
      t,
    ) async {
      await start(t, seedThinking);
      await openChat(t, settle: false);
      expect(find.byKey(const Key('thinking.live')), findsOneWidget);
      expect(find.byKey(const Key('run.pulse')), findsOneWidget);

      final container = ProviderScope.containerOf(
        t.element(find.byType(ChatScreen)),
      );
      final started = DateTime.now();
      LiveContext sample(int tokens) => LiveContext(
        tokens: tokens,
        max: 65536,
        pct: tokens / 655.36,
        warn: false,
        source: 'sample',
        measuredAt: DateTime.now(),
      );
      container.read(liveRunsProvider.notifier).set({
        'c_1': LiveRun(
          conversationId: 'c_1',
          runId: 'run_k',
          thinking: true,
          startedAt: started,
          messageId: 2,
          context: sample(9100),
          contextStart: 8600,
        ),
      });
      await t.pump();
      expect(find.textContaining('500 tok'), findsOneWidget);
      // the chip follows the live sample (9,100 / 65,536)
      expect(
        t.widget<Text>(find.byKey(const Key('contextChip.label'))).data,
        '14%',
      );
      // 12-08: no pill at rest (the bar's colour), the ring in signal, as
      // the Chats rows' level
      expect(
        t
            .widget<Material>(
              find
                  .ancestor(
                    of: find.byKey(const Key('chat.contextChip')),
                    matching: find.byType(Material),
                  )
                  .first,
            )
            .color,
        Colors.transparent,
      );
      expect(
        t
            .widget<CircularProgressIndicator>(
              find.byKey(const Key('contextChip.ring')),
            )
            .color,
        const Color(0xFF6394F0),
      );

      container.read(liveRunsProvider.notifier).set({
        'c_1': LiveRun(
          conversationId: 'c_1',
          runId: 'run_k',
          thinking: true,
          startedAt: started,
          messageId: 2,
          text: 'Done.',
          firstDeltaAt: started.add(const Duration(seconds: 12)),
        ),
      });
      await t.pump();
      await t.pump(const Duration(milliseconds: 300));
      expect(find.byKey(const Key('thinking.live')), findsNothing);
      expect(find.text('Thought for 12 s'), findsOneWidget);
    });

    testWidgets('the context chip opens the Usage sheet', (t) async {
      final env = await start(t, seedFinished);
      Map<String, Object?> runJson(
        String id,
        String status,
        Map<String, Object?> perf,
      ) => sample('run', {
        'run_id': id,
        'conversation_id': 'c_1',
        'status': status,
        'perf': perf,
      });
      env.server.json('GET', '/api/v1/conversations/c_1/usage', {
        'conversation_id': 'c_1',
        'totals': sample('conversation')['totals'],
        'context': sample('conversation')['context'],
        'runs': [
          runJson('run_a', 'completed', {
            'prompt_tokens': 122,
            'prefill_tps': 210.4,
            'gen_tps': 20.6,
            'first_delta_s': 2.96,
          }),
          {
            ...runJson('run_b', 'running', {
              'prompt_tokens': 900,
              'prefill_tps': 642.3,
              'gen_tps': 21.4,
              'first_delta_s': 6.8,
            }),
            'model': 'Qwen3.8-27B · Q6_K',
          },
        ],
        'last_model': 'Qwen3.8-27B · Q6_K',
      });
      await openChat(t);
      expect(
        t.widget<Text>(find.byKey(const Key('contextChip.label'))).data,
        '13%',
      );
      expect(find.byKey(const Key('contextChip.warn')), findsNothing);
      await t.tap(find.byKey(const Key('chat.contextChip')));
      await t.pumpAndSettle();
      expect(find.byKey(const Key('usage.sheet')), findsOneWidget);
      expect(find.text('Usage'), findsOneWidget);
      expect(find.text('Kernel check · 2 runs'), findsOneWidget);
      expect(find.text('25,954'), findsOneWidget);
      expect(find.text('Run 1'), findsOneWidget);
      expect(find.text('Run 2 · running'), findsOneWidget);
      // 25g: who wrote the newest answer; two models, so each run names its
      expect(
        t.widget<Text>(find.byKey(const Key('usage.lastModel'))).data,
        'Qwen3.8-27B · Q6_K',
      );
      expect(
        t
            .widget<Text>(find.byKey(const ValueKey('usage.run.run_a.model')))
            .data,
        'Qwen3.8-27B · IQ4_XS',
      );
      expect(
        find.byKey(const ValueKey('usage.run.run_b.model')),
        findsOneWidget,
      );
      expect(find.text('642 tok/s'), findsOneWidget);
      expect(find.text('21.4 tok/s'), findsOneWidget);
      // run 1 prefilled only 122 tokens: no prefill speed
      expect(
        find.descendant(
          of: find.byKey(const ValueKey('usage.run.run_a')),
          matching: find.text('—'),
        ),
        findsOneWidget,
      );
      await t.tap(find.byKey(const Key('usage.close')));
      await t.pumpAndSettle();
      expect(find.byKey(const Key('usage.sheet')), findsNothing);
    });

    testWidgets('the sheet says when usage cannot be loaded', (t) async {
      final env = await start(t, seedFinished);
      await openChat(t);
      env.server.unreachable = true;
      await t.tap(find.byKey(const Key('chat.contextChip')));
      await t.pumpAndSettle();
      expect(find.byKey(const Key('usage.error')), findsOneWidget);
    });

    testWidgets('the chip warns above 75 % and is empty before a measure', (
      t,
    ) async {
      await start(t, (env) async {
        await env.db.putConversation(conversation('c_1', pct: 81, warn: true));
        await env.db.putConversation(
          Conversation.fromJson(
            sample('conversation', {
              'id': 'c_2',
              'title': 'Fresh chat',
              'updated_at': t0
                  .subtract(const Duration(hours: 1))
                  .toIso8601String(),
              'context': {
                'tokens': null,
                'max': null,
                'pct': null,
                'warn': false,
                'measured_at': null,
              },
            }),
          ),
        );
      });
      await openChat(t);
      expect(find.byKey(const Key('contextChip.warn')), findsOneWidget);
      expect(
        t.widget<Text>(find.byKey(const Key('contextChip.label'))).data,
        '81%',
      );
      await t.tap(find.byType(BackButton));
      await t.pumpAndSettle();
      await t.tap(find.text('Fresh chat'));
      await t.pumpAndSettle();
      expect(find.byKey(const Key('contextChip.empty')), findsOneWidget);
      expect(
        t.widget<Text>(find.byKey(const Key('contextChip.label'))).data,
        '—',
      );
    });

    test('numbers: counts, context text, speeds, live context', () {
      expect(tokenCount(48210), '48,210');
      expect(contextText(41980, 65536, 64.1), '41,980 / 65,536 · 64%');
      expect(contextText(null, 65536, null), isNull);

      final speeds = runSpeeds(
        Run.fromJson(
          sample('run', {
            'perf': {'prompt_tokens': 499, 'prefill_tps': 210.0},
          }),
        ),
      );
      expect(speeds.prefill, '—');
      expect(speeds.generation, '—');
      expect(speeds.firstToken, '—');

      final buffer = LiveRunsBuffer()
        ..started(
          conversationId: 'c',
          runId: 'r',
          thinking: true,
          at: DateTime.now(),
        );
      LiveContext ctx(int n) => LiveContext(
        tokens: n,
        max: 100,
        pct: n.toDouble(),
        warn: n >= 75,
        source: 'sample',
        measuredAt: DateTime.now(),
      );
      buffer
        ..context('c', 'r', ctx(40))
        ..context('c', 'r', ctx(80));
      final live = buffer['c']!;
      expect(live.contextStart, 40);
      expect(live.contextGrowth, 40);
    });
  });

  group('a long run folds (N1030 b)', () {
    Finder stepCard(int id) => find.byKey(ValueKey('step.$id'));
    String label(WidgetTester t) =>
        t.widget<Text>(find.byKey(const Key('steps.fold.label'))).data!;

    testWidgets('above 8 steps the earlier ones fold into one row; the last '
        '3 show; a tap opens them in place and folds them again', (t) async {
      await start(t, (env) => seedLongRun(env, errors: {2, 5}));
      await openChat(t);

      expect(find.byKey(const Key('steps.fold')), findsOneWidget);
      expect(label(t), '9 earlier steps');
      expect(find.text('2 failed'), findsOneWidget);
      for (var i = 1; i <= 9; i++) {
        expect(stepCard(i), findsNothing, reason: 'step $i is folded');
      }
      for (var i = 10; i <= 12; i++) {
        expect(stepCard(i), findsOneWidget);
      }
      await t.tap(find.byKey(const Key('steps.fold')));
      await t.pumpAndSettle();
      for (var i = 1; i <= 12; i++) {
        expect(stepCard(i), findsOneWidget);
      }
      // in order: the folded ones above the ones that showed
      expect(
        t.getTopLeft(stepCard(9)).dy,
        lessThan(t.getTopLeft(stepCard(10)).dy),
      );

      await t.ensureVisible(find.byKey(const Key('steps.fold')));
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('steps.fold')));
      await t.pumpAndSettle();
      expect(stepCard(1), findsNothing);
      expect(stepCard(10), findsOneWidget);
    });

    testWidgets('8 steps or fewer stay as they are', (t) async {
      await start(t, (env) => seedLongRun(env, count: 8));
      await openChat(t);
      expect(find.byKey(const Key('steps.fold')), findsNothing);
      for (var i = 1; i <= 8; i++) {
        expect(stepCard(i), findsOneWidget);
      }
    });

    testWidgets('while the run goes on, finished steps slip into the row and '
        'the running one always shows', (t) async {
      final env = await start(
        t,
        (env) => seedLongRun(env, count: 10, running: 10),
      );
      await openChat(t, settle: false);
      // 10 steps, the 10th running: all but the last 3 fold
      expect(label(t), '7 earlier steps');
      expect(stepCard(10), findsOneWidget);

      final db = env.db;
      await (db.update(db.toolSteps)..where((s) => s.id.equals(10))).write(
        const ToolStepsCompanion(
          status: Value('ok'),
          result: Value({'exit_code': 0, 'output': '10'}),
        ),
      );
      await db
          .into(db.toolSteps)
          .insert(step(11, 'run_l', 'running', 'x', null));
      for (var i = 0; i < 6; i++) {
        await t.pump(const Duration(milliseconds: 100));
      }
      expect(label(t), '8 earlier steps');
      expect(stepCard(8), findsNothing);
      expect(stepCard(9), findsOneWidget);
      expect(stepCard(11), findsOneWidget);
    });

    test('what folds: none up to 8, all but 3 above, never from a running '
        'step on, at least two', () {
      List<ToolStepRow> steps(int n, {int? running}) => [
        for (var i = 1; i <= n; i++)
          ToolStepRow(
            id: i,
            runId: 'r',
            tool: 'terminal',
            status: i == running ? 'running' : 'ok',
          ),
      ];
      expect(foldedSteps(steps(8), const {}), 0);
      expect(foldedSteps(steps(9), const {}), 6);
      expect(foldedSteps(steps(84), const {}), 81);
      expect(foldedSteps(steps(20, running: 5), const {}), 4);
      expect(foldedSteps(steps(20, running: 2), const {}), 0);
      expect(foldedSteps(steps(20, running: 19), const {}), 17);
    });
  });

  group('pieces', () {
    test('result text, durations, commands, failure reasons', () {
      ToolStepRow row(String status, Map<String, Object?>? result) =>
          ToolStepRow(
            id: 1,
            runId: 'r',
            tool: 'terminal',
            status: status,
            result: result,
          );
      expect(
        stepResultText(row('ok', {'exit_code': 0, 'output': 'a\nb\n'})),
        'a\nb',
      );
      expect(
        stepResultText(row('error', {'exit_code': 2, 'output': ''})),
        'exit 2',
      );
      expect(
        stepResultText(
          row('error', {
            'success': false,
            'error': 'validation_failed',
            'details': ['severity: bad'],
          }),
        ),
        'validation_failed\nseverity: bad',
      );
      expect(stepResultText(row('ok', {'card_id': 'x1'})), '{"card_id":"x1"}');
      expect(stepResultText(row('running', null)), isNull);

      expect(formatDuration(0.41), '0.4 s');
      expect(formatDuration(12.4), '12 s');
      expect(formatDuration(65), '1:05');
      expect(displayCommand('rm -rf x'), 'rm -⁠rf x');

      final l = AppLocalizationsEn();
      expect(FailedRunCard.reason(l, 'stream_unstable'), l.runFailedUnstable);
      expect(
        FailedRunCard.reason(l, 'hermes_400_bad'),
        'The agent refused the run (hermes_400_bad).',
      );
      expect(FailedRunCard.reason(l, null), l.runFailedUnknown);
    });

    test('step look follows the approval', () {
      final s = ToolStepRow(
        id: 1,
        runId: 'r',
        tool: 'terminal',
        status: 'running',
        approvalRequestId: 'a1',
      );
      ApprovalRow approval(String status) => ApprovalRow(
        requestId: 'a1',
        runId: 'r',
        conversationId: 'c',
        command: 'x',
        patternKeys: const [],
        actionClass: 'other',
        status: status,
        choices: const ['once', 'deny'],
        createdAt: t0,
        hermesDeadline: t0,
        expiresAt: t0,
      );
      expect(stepLook(s, null), StepLook.running);
      expect(stepLook(s, approval('pending')), StepLook.waiting);
      expect(stepLook(s, approval('denied')), StepLook.running);
    });

    test('a result well lays out only what its lines can show (H5a-1)', () {
      const short = 'a\nb\nc';
      expect(clipLines(short, 2), same(short));
      final lines = [for (var i = 0; i < 30; i++) 'line $i'].join('\n');
      // two lines: four hard lines (the ellipsis falls the same)
      expect(clipLines(lines, 2), 'line 0\nline 1\nline 2\nline 3');
      expect(clipLines(lines, 12).split('\n'), hasLength(14));
      // one long line (a JSON result): 400 characters a line
      final json = 'x' * 50000;
      expect(clipLines(json, 2), hasLength(800));
      expect(clipLines(json, 12), hasLength(4800));
      // never half a surrogate pair
      expect(clipLines('${'x' * 799}😀${'y' * 100}', 2), 'x' * 799);

      String hard(int n) => [for (var i = 0; i < n; i++) 'l'].join('\n');
      expect(moreLinesThan(hard(12), 12), isFalse);
      expect(moreLinesThan(hard(13), 12), isTrue);
      expect(moreLinesThan(lines, 12), isTrue);
    });

    testWidgets('a closed result well holds its start, an open one its '
        'first lines, Show more all of it; Copy takes all of it (H5a-1)', (
      t,
    ) async {
      final output = [
        for (var i = 0; i < 40; i++) 'line $i ${'-' * 20}',
      ].join('\n');
      String? copied;
      t.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        (call) async {
          if (call.method == 'Clipboard.setData') {
            copied = (call.arguments as Map)['text'] as String?;
          }
          return null;
        },
      );
      addTearDown(
        () => t.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          SystemChannels.platform,
          null,
        ),
      );
      await t.pumpWidget(
        MaterialApp(
          theme: buildDelveTheme(),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(
            body: SingleChildScrollView(
              child: ToolStepCard(
                step: ToolStepRow(
                  id: 7,
                  runId: 'r',
                  tool: 'terminal',
                  status: 'ok',
                  preview: 'cat big.log',
                  result: {'exit_code': 0, 'output': output},
                  durationS: 0.4,
                ),
              ),
            ),
          ),
        ),
      );
      String shown() =>
          t.widget<Text>(find.byKey(const Key('step.result'))).data!;
      expect(shown(), output.split('\n').take(4).join('\n'));

      await t.tap(find.text('terminal'));
      await t.pumpAndSettle();
      expect(shown().split('\n'), hasLength(14));
      // Copy takes all of it, the first lines open too
      await t.ensureVisible(find.byTooltip('Copy'));
      await t.tap(find.byTooltip('Copy'));
      await t.pump();
      expect(copied, output);
      await t.ensureVisible(find.text('Show more'));
      await t.tap(find.text('Show more'));
      await t.pumpAndSettle();
      expect(shown(), output);
    });

    test('open runs: the active one first, then the queue in order', () async {
      final db = memoryDb();
      addTearDown(db.close);
      await db.putConversation(conversation('c_1'));
      await db.batch(
        (b) => b.insertAll(db.runs, [
          run('q_2', 'queued', minute: 3),
          run('q_1', 'queued', minute: 2),
          run('run_x', 'completed', minute: 0),
          run('run_y', 'waiting_for_approval', minute: 1),
        ]),
      );
      final data = await db.loadChat('c_1');
      expect([for (final r in data.openRuns) r.runId], ['run_y', 'q_1', 'q_2']);
      expect(data.queuedCount, 2);
    });
  });

  testWidgets('composer stays above the system navigation bar', (t) async {
    t.view.padding = const FakeViewPadding(bottom: 48 * 3); // 48 dp at 3x
    addTearDown(t.view.resetPadding);
    await start(t, seedFinished);
    await openChat(t);
    final send = t.getRect(find.byKey(const Key('composer.send')));
    expect(send.bottom, lessThanOrEqualTo(998 - 48 - 8));
  });
}
