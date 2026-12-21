import 'package:delve/api/models/models.dart';
import 'package:delve/data/db/database.dart';
import 'package:delve/data/db/store.dart';
import 'package:delve/haptics/haptics.dart';
import 'package:delve/l10n/app_localizations_en.dart';
import 'package:delve/ui/chat/message_press.dart';
import 'package:delve/ui/screens/project_memory_screen.dart';
import 'package:delve/ui/widgets/memory_ui.dart';
import 'package:drift/drift.dart' show Value;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'chat_screen_test.dart'
    show FakeChatActions, liveStatus, openChat, seedFinished;
import 'project_page_test.dart' show ProjectsServer, chatJson, projectJson, t0;
import 'support/fake_openrouter.dart';
import 'support/fake_server.dart';
import 'support/harness.dart';
import 'support/ws_fixtures.dart';

// PR2b-1: a project's memory – the suggestions, the entries by kind, the
// sheets, how entries come and go – and Add to project memory in a chat.

const confirm = 'click 0.50 + click 1.00';

/// The entry `m<no>`.
Map<String, Object?> entryJson(
  int no,
  String kind,
  String text, {
  String state = 'accepted',
  bool cloud = false,
  String source = 'user',
  String? chat,
  int? closes,
  String? note,
}) => sample('project_memory', {
  'id': 'm$no',
  'project_id': 'p_delve',
  'no': no,
  'kind': kind,
  'text': text,
  'state': state,
  'closed_note': note,
  'closes_id': closes == null ? null : 'm$closes',
  'closes_no': closes,
  'cloud': cloud,
  'source': source,
  'conversation_id': chat,
  'created_at': t0.toIso8601String(),
  'updated_at': t0.toIso8601String(),
  'decided_at': state == 'proposed' ? null : t0.toIso8601String(),
  'closed_at': state == 'closed' ? t0.toIso8601String() : null,
});

/// The server with one project, Delve, and its memory.
class MemoryServer {
  MemoryServer(
    this.server,
    List<Map<String, Object?>> entries, {
    this.localOnly = false,
  }) : memory = {for (final e in entries) '${e['id']}': e} {
    ProjectsServer(server, [_project]);
    server
      ..on(
        'GET',
        _path,
        (_) => FakeReply(
          200,
          sample('project_detail', {
            'project': _project,
            'memory': [...memory.values],
            'files': <Object?>[],
            'chats': <Object?>[],
            'block': sample('project_block_size', {
              'tokens': 6000 + 100 * _count('accepted'),
              'warn': false,
            }),
          }),
        ),
      )
      ..on('POST', '$_path/memory', (r) {
        if (refuse) return _refused;
        final body = r.data as Map<String, Object?>;
        added.add(body);
        final no = memory.length + 1;
        return FakeReply(
          201,
          memory['m$no'] = {...entryJson(no, 'fact', ''), ...body},
        );
      });
    for (var no = 1; no <= 9; no++) {
      server
        ..on('PATCH', '$_path/memory/m$no', (r) {
          if (refuse) return _refused;
          final body = r.data as Map<String, Object?>;
          changes.add(body);
          return FakeReply(200, _change('m$no', body));
        })
        ..on('DELETE', '$_path/memory/m$no', (_) {
          memory.remove('m$no');
          return const FakeReply(204);
        });
    }
  }

  static const _path = '/api/v1/projects/p_delve';
  static final _refused = FakeReply(
    409,
    FakeServer.detail('invalid_transition', 'not now'),
  );

  final FakeServer server;
  final Map<String, Map<String, Object?>> memory;
  final bool localOnly;

  /// Refuse every change.
  bool refuse = false;
  final List<Map<String, Object?>> added = [];
  final List<Map<String, Object?>> changes = [];

  int _count(String state) => memory.values
      .where((e) => e['state'] == state && e['closes_id'] == null)
      .length;

  Map<String, Object?> get _project => projectJson(
    'p_delve',
    'Delve',
    memory: _count('accepted'),
    proposals: memory.values.where((e) => e['state'] == 'proposed').length,
    localOnly: localOnly,
  );

  Map<String, Object?> _change(String id, Map<String, Object?> body) {
    final entry = memory[id]!;
    final closes = entry['closes_id'];
    if (body['state'] == 'accepted' && closes != null) {
      memory['$closes'] = {
        ...memory['$closes']!,
        'state': 'closed',
        'closed_note': entry['text'],
        'closed_at': t0.toIso8601String(),
      };
    }
    return memory[id] = {
      ...entry,
      ...body,
      if (body['state'] == 'closed') 'closed_at': t0.toIso8601String(),
      if (body['state'] == 'accepted') ...{
        'closed_note': null,
        'closed_at': null,
        'decided_at': t0.toIso8601String(),
      },
    };
  }
}

void main() {
  final l = AppLocalizationsEn();

  group('the rules', () {
    ProjectMemory entry(Map<String, Object?> j) => ProjectMemory.fromJson(j);

    test('who wrote it, and in which chat', () {
      ProjectMemory by(String source) =>
          entry(entryJson(1, 'fact', 'x', source: source));
      expect(memorySource(l, by('user'), null), 'you');
      expect(memorySource(l, by('agent'), 'J8b-3 terv'), 'agent · J8b-3 terv');
      expect(memorySource(l, by('handoff'), 'DS-kör'), 'handoff · DS-kör');
      expect(memorySource(l, by('digest'), null), 'digest');
    });

    test('where the suggestions came from, when all came from one place', () {
      final now = t0.add(const Duration(days: 20));
      ProjectMemory of(int no, String source) =>
          entry(entryJson(no, 'fact', 'x', state: 'proposed', source: source));
      expect(
        memoryProposalsFrom(l, [of(1, 'handoff'), of(2, 'handoff')], now),
        'from the handoff of 20 Oct',
      );
      expect(memoryProposalsFrom(l, [of(1, 'agent')], now), 'from the agent');
      expect(
        memoryProposalsFrom(l, [of(1, 'handoff'), of(2, 'agent')], now),
        isNull,
      );
      expect(memoryProposalsFrom(l, const [], now), isNull);
    });

    test('a message as an entry: at most 600 characters, whole words', () {
      expect(memoryTextOf('  Rövid.\n'), 'Rövid.');
      final long = List.filled(200, 'szavak').join(' ');
      final cut = memoryTextOf(long);
      expect(cut.length, lessThanOrEqualTo(kMemoryTextMax));
      expect(cut, endsWith('szavak'));
      // one endless word is cut where it must be
      expect(memoryTextOf('x' * 900), 'x' * kMemoryTextMax);
    });

    test('what can be closed', () {
      expect(
        [
          for (final k in MemoryKind.values)
            if (memoryCloses(k)) k,
        ],
        [MemoryKind.decision, MemoryKind.open, MemoryKind.todo],
      );
    });
  });

  group('the page', () {
    late MemoryServer server;

    /// Six entries: a fact, an open item and a decision; two suggestions
    /// from a handoff and one that closes the open item.
    List<Map<String, Object?>> six() => [
      entryJson(1, 'fact', 'A backend FastAPI.', cloud: true),
      entryJson(2, 'open', 'Kell-e szín?', source: 'agent', chat: 'c_live'),
      entryJson(3, 'decision', 'Nincs Dashboard-kártya.'),
      for (final (no, kind, text, closes) in [
        (4, 'fact', 'A séma 7-es.', null),
        (5, 'decision', 'A név marad.', null),
        (6, 'open', 'Nem kell szín.', 2),
      ])
        entryJson(
          no,
          kind,
          text,
          state: 'proposed',
          source: 'handoff',
          closes: closes,
        ),
    ];

    Finder entry(int no) => find.byKey(Key('memory.entry.m$no'));
    Finder accept(int no) => find.byKey(Key('memory.accept.m$no'));
    final card = find.byKey(const Key('memory.card'));
    final page = find.byType(ProjectMemoryScreen);

    Future<TestEnv> open(
      WidgetTester t, {
      List<Map<String, Object?>>? entries,
      bool localOnly = false,
      bool suggestions = false,
    }) async {
      final env = await pumpDelve(
        t,
        generalKey: testOpenRouterKey,
        status: liveStatus,
        before: (env) async {
          server = MemoryServer(
            env.server,
            entries ?? six(),
            localOnly: localOnly,
          );
          await env.db.putConversation(
            Conversation.fromJson(
              chatJson('c_live', 'J8b-3 terv', project: 'p_delve'),
            ),
          );
        },
      );
      await t.tap(find.byKey(const Key('chats.filter.projects')));
      await t.pumpAndSettle();
      await t.tap(find.text('Delve'));
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('project.tile.memory')));
      await t.pumpAndSettle();
      if (suggestions) {
        await t.tap(find.byKey(const Key('memory.card.head')));
        await t.pumpAndSettle();
      }
      // real time between two haptics (the 35 ms gap drops a second one)
      await t.runAsync(() => Future<void>.delayed(Haptics.minGap * 2));
      env.haptics.played.clear();
      return env;
    }

    /// Pumps short frames until [done] (the server has answered).
    Future<void> until(WidgetTester t, bool Function() done) async {
      for (var i = 0; i < 60 && !done(); i++) {
        await t.pump(const Duration(milliseconds: 1));
      }
      expect(done(), isTrue);
    }

    /// How much the entry is lit, 0 – 1.
    double lit(WidgetTester t, int no) => t
        .widget<ColoredBox>(
          find.ancestor(of: entry(no), matching: find.byType(ColoredBox)).first,
        )
        .color
        .a;

    testWidgets('it opens from its tile: the context, the suggestions folded, '
        'the entries by kind', (t) async {
      await open(t);
      expect(page, findsOneWidget);
      expect(find.text('Memory'), findsOneWidget);
      expect(
        t.widget<Text>(find.byKey(const Key('subPage.over'))).data,
        'Delve',
      );
      expect(find.text('Project context · '), findsOneWidget);
      expect(find.text('6.3k'), findsOneWidget);

      expect(find.text('3 suggestions'), findsOneWidget);
      expect(find.textContaining('from the handoff of 20 Oct'), findsOneWidget);
      expect(t.getSize(card).height, 52);
      expect(accept(4), findsNothing);

      final tops = [
        for (final head in ['Open · 1', 'Decisions · 1', 'Facts · 1'])
          t.getTopLeft(find.text(head)).dy,
      ];
      expect(tops, orderedEquals([...tops]..sort()));
      expect(find.textContaining('To do ·'), findsNothing);
      expect(find.textContaining('Closed ·'), findsNothing);
      expect(find.text('#2'), findsOneWidget);
      expect(find.text('agent · J8b-3 terv'), findsOneWidget);
      // only the fact goes to General chats
      expect(find.byKey(const Key('memory.cloud')), findsOneWidget);

      await t.binding.handlePopRoute();
      await t.pumpAndSettle();
      expect(page, findsNothing);
      expect(find.byKey(const Key('project.tile.memory')), findsOneWidget);
    });

    testWidgets('accept: it leaves the card and drops into its section, '
        'lit', (t) async {
      final env = await open(t, suggestions: true);
      expect(find.text('Closes #2 · Kell-e szín?'), findsOneWidget);
      await t.tap(accept(4));
      await until(t, () => entry(4).evaluate().isNotEmpty);
      expect(accept(4), findsOneWidget, reason: 'on its way out');
      expect(lit(t, 4), greaterThan(0));
      await t.pumpAndSettle();
      expect(server.changes, [
        {'state': 'accepted'},
      ]);
      expect(accept(4), findsNothing);
      expect(lit(t, 4), 0);
      expect(find.text('Facts · 2'), findsOneWidget);
      expect(find.text('2 suggestions'), findsOneWidget);
      expect(find.text('6.4k'), findsOneWidget);
      expect(env.haptics.names, [confirm]);
    });

    testWidgets('reject: it goes, and nothing comes', (t) async {
      final env = await open(t, suggestions: true);
      await t.tap(find.byKey(const Key('memory.reject.m5')));
      await t.pumpAndSettle();
      expect(server.changes, [
        {'state': 'rejected'},
      ]);
      expect(accept(5), findsNothing);
      expect(entry(5), findsNothing);
      expect(find.text('Decisions · 1'), findsOneWidget);
      expect(find.text('2 suggestions'), findsOneWidget);
      expect(env.haptics.names, ['quickFall 0.60']);
    });

    testWidgets('Accept all: the card goes with the last; the one that closes '
        'an entry has closed it; one confirm', (t) async {
      final env = await open(t, suggestions: true);
      await t.tap(find.byKey(const Key('memory.acceptAll')));
      await t.pumpAndSettle();
      expect(server.changes, hasLength(3));
      expect(card, findsNothing);
      expect(find.text('Facts · 2'), findsOneWidget);
      expect(find.text('Decisions · 2'), findsOneWidget);
      expect(find.textContaining('Open ·'), findsNothing);
      expect(env.haptics.names, [confirm]);

      // folded away until asked for
      expect(find.text('Closed · 1'), findsOneWidget);
      expect(entry(2), findsNothing);
      await t.tap(find.byKey(const Key('memory.closed')));
      await t.pumpAndSettle();
      expect(entry(2), findsOneWidget);
      expect(find.text('“Nem kell szín.”'), findsOneWidget);
    });

    testWidgets('refused: it stays, and the page says why', (t) async {
      final env = await open(t, suggestions: true);
      server.refuse = true;
      await t.tap(accept(4));
      await t.pumpAndSettle();
      expect(accept(4), findsOneWidget);
      expect(entry(4), findsNothing);
      expect(find.textContaining("Couldn't save the entry"), findsOneWidget);
      expect(env.haptics.names, isEmpty);
    });

    testWidgets('a suggestion edited first: its text goes with the '
        'accept', (t) async {
      await open(t, suggestions: true);
      await t.tap(find.byKey(const Key('memory.edit.m4')));
      await t.pumpAndSettle();
      expect(find.text('Suggestion'), findsOneWidget);
      await t.enterText(
        find.byKey(const Key('memory.field')),
        'A drift séma 7-es.',
      );
      await t.pump();
      await t.tap(find.byKey(const Key('memory.save')));
      await t.pumpAndSettle();
      expect(server.changes, [
        {'text': 'A drift séma 7-es.', 'state': 'accepted'},
      ]);
      expect(
        find.descendant(
          of: entry(4),
          matching: find.text('A drift séma 7-es.'),
        ),
        findsOneWidget,
      );
    });

    testWidgets('an entry changed: only what differs goes; of another kind, '
        'it moves', (t) async {
      await open(t);
      await t.tap(entry(1));
      await t.pumpAndSettle();
      // a fact is not closed
      expect(find.byKey(const Key('memory.close')), findsNothing);
      await t.tap(find.byKey(const Key('memory.kind.todo')));
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('memory.save')));
      await t.pumpAndSettle();
      expect(server.changes, [
        {'kind': 'todo'},
      ]);
      expect(find.text('To do · 1'), findsOneWidget);
      expect(find.textContaining('Facts ·'), findsNothing);
      expect(entry(1), findsOneWidget);

      // nothing changed: nothing goes
      await t.tap(entry(1));
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('memory.save')));
      await t.pumpAndSettle();
      expect(server.changes, hasLength(1));
      expect(find.byKey(const Key('memory.sheet')), findsNothing);
    });

    testWidgets('Close… asks for a note; Reopen brings it back', (t) async {
      final env = await open(t);
      await t.tap(entry(2));
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('memory.close')));
      await t.pumpAndSettle();
      await t.enterText(find.byKey(const Key('memory.note')), ' Nem kell. ');
      await t.pump();
      await t.tap(find.byKey(const Key('memory.closeEntry')));
      await t.pumpAndSettle();
      expect(server.changes, [
        {'state': 'closed', 'closed_note': 'Nem kell.'},
      ]);
      expect(env.haptics.names, [confirm]);
      expect(find.textContaining('Open ·'), findsNothing);

      await t.tap(find.byKey(const Key('memory.closed')));
      await t.pumpAndSettle();
      final text = t.widget<Text>(
        find.descendant(
          of: entry(2),
          matching: find.byKey(const Key('memory.text')),
        ),
      );
      expect(text.style!.decoration, TextDecoration.lineThrough);
      expect(find.text('“Nem kell.”'), findsOneWidget);

      await t.ensureVisible(find.byKey(const Key('memory.reopen')));
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('memory.reopen')));
      await t.pumpAndSettle();
      expect(server.changes.last, {'state': 'accepted'});
      expect(find.text('Open · 1'), findsOneWidget);
      expect(find.textContaining('Closed ·'), findsNothing);
      expect(entry(2), findsOneWidget);
    });

    testWidgets('delete asks first', (t) async {
      await open(t);
      await t.tap(entry(3));
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('memory.delete')));
      await t.pumpAndSettle();
      expect(find.text('Delete #3?'), findsOneWidget);
      await t.tap(find.byKey(const Key('memory.delete.confirm')));
      await t.pumpAndSettle();
      expect(server.memory, isNot(contains('m3')));
      expect(entry(3), findsNothing);
      expect(find.textContaining('Decisions ·'), findsNothing);
      expect(find.byKey(const Key('memory.sheet')), findsNothing);
    });

    testWidgets('a new entry: a failure keeps the text; then it is in its '
        'section', (t) async {
      await open(t);
      await t.tap(find.byKey(const Key('memory.add')));
      await t.pumpAndSettle();
      final save = find.byKey(const Key('memory.save'));
      expect(t.widget<FilledButton>(save).onPressed, isNull);
      await t.enterText(find.byKey(const Key('memory.field')), 'Mérés a gépen');
      await t.pump();
      await t.tap(find.byKey(const Key('memory.kind.todo')));
      await t.pumpAndSettle();
      server.refuse = true;
      await t.tap(save);
      await t.pumpAndSettle();
      expect(find.byKey(const Key('memory.error')), findsOneWidget);
      expect(find.text('Mérés a gépen'), findsOneWidget);
      expect(server.added, isEmpty);

      server.refuse = false;
      await t.tap(save);
      await t.pumpAndSettle();
      expect(server.added, [
        {
          'kind': 'todo',
          'text': 'Mérés a gépen',
          'cloud': false,
          'state': 'accepted',
          'conversation_id': null,
          'closes_id': null,
        },
      ]);
      expect(find.byKey(const Key('memory.sheet')), findsNothing);
      expect(find.text('To do · 1'), findsOneWidget);
      expect(find.text('Mérés a gépen'), findsOneWidget);
    });

    testWidgets('nothing in it yet; in a Local only project Cloud is '
        'off', (t) async {
      await open(t, entries: const [], localOnly: true);
      expect(find.byKey(const Key('memory.empty')), findsOneWidget);
      expect(find.text('No memory yet'), findsOneWidget);
      await t.tap(find.byKey(const Key('memory.add')));
      await t.pumpAndSettle();
      final cloud = t.widget<SwitchListTile>(
        find.byKey(const Key('memory.cloudSwitch')),
      );
      expect(cloud.onChanged, isNull);
      expect(find.text('The project is Local only'), findsOneWidget);
    });

    testWidgets('with animations off everything is there at once', (t) async {
      t.platformDispatcher.accessibilityFeaturesTestValue =
          const FakeAccessibilityFeatures(disableAnimations: true);
      addTearDown(t.platformDispatcher.clearAccessibilityFeaturesTestValue);
      final env = await open(t, suggestions: true);
      await t.tap(accept(4));
      await until(t, () => entry(4).evaluate().isNotEmpty);
      expect(accept(4), findsNothing);
      expect(lit(t, 4), 0);
      await t.pumpAndSettle();
      expect(env.haptics.names, [confirm]);
    });
  });

  group('in a chat', () {
    late MemoryServer server;

    /// The answer of a finished chat, held until its menu shows.
    Future<void> hold(WidgetTester t, {required bool inProject}) async {
      final actions = FakeChatActions();
      await pumpDelve(
        t,
        actions: actions,
        before: (env) async {
          actions.db = env.db;
          server = MemoryServer(env.server, const []);
          await seedFinished(env);
          if (inProject) {
            await (env.db.update(
              env.db.conversations,
            )..where((c) => c.id.equals('c_1'))).write(
              const ConversationsCompanion(projectId: Value('p_delve')),
            );
          }
        },
      );
      await openChat(t);
      final answer = find
          .descendant(
            of: find.byKey(const ValueKey('text.2')),
            matching: find.byType(MessagePress),
          )
          .first;
      await t.ensureVisible(answer);
      await t.pumpAndSettle();
      await t.longPress(answer);
      await t.pumpAndSettle();
      expect(find.byKey(const Key('msgPress.menu')), findsOneWidget);
    }

    testWidgets('Add to project memory: the sheet has the message\'s words; '
        'the entry keeps the chat', (t) async {
      await hold(t, inProject: true);
      await t.tap(find.byKey(const Key('msgPress.remember')));
      await t.pumpAndSettle();
      expect(find.byKey(const Key('msgPress.menu')), findsNothing);
      final field = t.widget<TextField>(find.byKey(const Key('memory.field')));
      expect(field.controller!.text, 'Kernel 7.2.11, 24 CPUs.');
      await t.tap(find.byKey(const Key('memory.save')));
      await t.pumpAndSettle();
      expect(server.added.single, containsPair('conversation_id', 'c_1'));
      expect(server.added.single, containsPair('kind', 'fact'));
      expect(find.text('Added to the memory as #1'), findsOneWidget);
    });

    testWidgets('a chat of no project has no such row', (t) async {
      await hold(t, inProject: false);
      expect(find.byKey(const Key('msgPress.quote')), findsOneWidget);
      expect(find.byKey(const Key('msgPress.remember')), findsNothing);
    });
  });
}
