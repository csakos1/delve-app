import 'package:delve/api/models/models.dart';
import 'package:delve/app/projects.dart';
import 'package:delve/data/db/database.dart';
import 'package:delve/data/db/store.dart';
import 'package:delve/l10n/app_localizations_en.dart';
import 'package:delve/ui/screens/chat_screen.dart';
import 'package:delve/ui/screens/project_screen.dart';
import 'package:delve/ui/widgets/more_tiles.dart';
import 'package:delve/ui/widgets/projects_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'chat_screen_test.dart' show FakeChatActions, liveStatus;
import 'support/fake_openrouter.dart';
import 'support/fake_server.dart';
import 'support/harness.dart';
import 'support/ws_fixtures.dart';

// PR2a-2: a project's page (its head, tiles and chats), its ⋮ menu, a new
// chat in it, its name on its chats in the list of all chats.

final t0 = DateTime.utc(2026, 10, 20, 8);

Map<String, Object?> projectJson(
  String id,
  String name, {
  String description = '',
  int chats = 0,
  int memory = 0,
  int proposals = 0,
  int files = 0,
  int bytes = 0,
  bool localOnly = false,
  bool archived = false,
  String kind = 'agent',
  String instructions = '',
  String? path,
}) => sample('project', {
  'id': id,
  'name': name,
  'description': description,
  'chats': chats,
  'memory': memory,
  'proposals': proposals,
  'files': files,
  'bytes': bytes,
  'local_only': localOnly,
  'archived': archived,
  'default_kind': kind,
  'instructions': instructions,
  'machine_path': path,
  'notes_folder_id': null,
  'last_active_at': t0.toIso8601String(),
});

Map<String, Object?> chatJson(
  String id,
  String title, {
  String? project,
  Duration age = Duration.zero,
}) => sample('conversation', {
  'id': id,
  'title': title,
  'updated_at': t0.subtract(age).toIso8601String(),
  'archived': false,
  'project_id': project,
});

/// The server's projects, changed and deleted as asked.
class ProjectsServer {
  ProjectsServer(this.server, List<Map<String, Object?>> projects)
    : projects = {for (final p in projects) '${p['id']}': p} {
    server
      ..json('GET', '/api/v1/meta', {...FakeServer.meta, 'api_revision': 39})
      ..on('GET', '/api/v1/projects', (r) {
        final old = r.uri.queryParameters['archived'] == 'true';
        return FakeReply(200, {
          'data': [
            for (final p in this.projects.values)
              if (p['archived'] == old) p,
          ],
          'updated_at': t0.toIso8601String(),
        });
      });
    for (final id in this.projects.keys) {
      server
        ..on('GET', '/api/v1/projects/$id', (_) {
          final project = this.projects[id];
          return project == null
              ? FakeReply(404, FakeServer.detail('not_found', 'no project'))
              : FakeReply(
                  200,
                  sample('project_detail', {
                    'project': project,
                    'chats': chats,
                    'block': sample('project_block_size', {
                      'tokens': 6200,
                      'warn': false,
                    }),
                  }),
                );
        })
        ..on('PATCH', '/api/v1/projects/$id', (r) {
          final body = r.data as Map<String, Object?>;
          patches.add(body);
          return FakeReply(
            200,
            this.projects[id] = {...this.projects[id]!, ...body},
          );
        })
        ..on('DELETE', '/api/v1/projects/$id', (_) {
          this.projects.remove(id);
          return const FakeReply(200, {'deleted': true, 'chats': 2});
        });
    }
  }

  final FakeServer server;
  final Map<String, Map<String, Object?>> projects;
  final List<Map<String, Object?>> patches = [];

  /// What a project's page brings along.
  List<Map<String, Object?>> chats = const [];
}

void main() {
  final l = AppLocalizationsEn();

  group('the rules', () {
    Project project(Map<String, Object?> j) => Project.fromJson(j);

    test('the tiles\' lines', () {
      final p = project(
        projectJson(
          'p',
          'P',
          memory: 14,
          proposals: 3,
          files: 8,
          bytes: 3565158,
          instructions: 'Tömören.',
          path: '~/delve-app',
        ),
      );
      expect(
        projectMemoryLine(l, p),
        const MoreLine('14 entries · 3 suggestions', MoreLineKind.fresh),
      );
      expect(projectFilesLine(l, p), const MoreLine('8 · 3.4 MB'));
      expect(
        projectSettingsLine(l, p),
        const MoreLine('Instruction · 1 folder'),
      );
      final none = project(projectJson('p', 'P'));
      expect(projectMemoryLine(l, none), const MoreLine('No entries'));
      expect(projectFilesLine(l, none), const MoreLine('No files'));
      expect(projectSettingsLine(l, none), const MoreLine('No instruction'));
    });

    test('an edit sends what changed', () {
      final p = project(projectJson('p', 'Lola', kind: 'general'));
      Map<String, Object?>? changes({
        String name = 'Lola',
        String description = '',
        bool localOnly = false,
      }) => projectChanges(
        p,
        name: name,
        description: description,
        localOnly: localOnly,
      )?.body();
      expect(changes(name: ' Lola '), isNull);
      expect(changes(description: 'A hajó'), {'description': 'A hajó'});
      // no General chat can start there any more
      expect(changes(name: 'Lola 2', localOnly: true), {
        'name': 'Lola 2',
        'local_only': true,
        'default_kind': 'agent',
      });
    });

    test('a changed project is in the list it belongs to', () {
      final a = project(projectJson('a', 'A'));
      final b = project(projectJson('b', 'B'));
      final old = project(projectJson('a', 'A', archived: true));
      final view = ProjectsView(active: [a, b]);
      final moved = view.withProject('a', old);
      expect(moved.active, [b]);
      // not loaded: it stays so
      expect(moved.archived, isNull);
      expect(moved.find('a'), isNull);
      final both = ProjectsView(active: [b], archived: [old]);
      expect(both.withProject('a', a).active, [a, b]);
      expect(both.withProject('a', a).archived, isEmpty);
      expect(both.withProject('b', null).active, isEmpty);
      expect(both.find('a'), old);
    });
  });

  group('the page', () {
    late ProjectsServer projects;
    late FakeChatActions actions;

    Future<TestEnv> open(
      WidgetTester t, {
      List<Map<String, Object?>>? list,
      List<Map<String, Object?>> brings = const [],
      String? name = 'Delve',
      bool archived = false,
    }) async {
      actions = FakeChatActions();
      final env = await pumpDelve(
        t,
        generalKey: testOpenRouterKey,
        status: liveStatus,
        actions: actions,
        before: (env) async {
          actions.db = env.db;
          projects = ProjectsServer(
            env.server,
            list ??
                [
                  projectJson(
                    'p_delve',
                    'Delve',
                    description: 'Mobil + desktop app',
                    chats: 3,
                    memory: 14,
                    proposals: 3,
                    files: 8,
                    bytes: 3565158,
                    archived: archived,
                  ),
                ],
          )..chats = brings;
          for (final c in [
            chatJson('c_live', 'J8b-3 terv', project: 'p_delve'),
            chatJson(
              'c_done',
              'Átadó backend',
              project: 'p_delve',
              age: const Duration(hours: 1),
            ),
            chatJson('c_else', 'Balaton water'),
          ]) {
            await env.db.putConversation(Conversation.fromJson(c));
          }
          await env.db
              .into(env.db.runs)
              .insert(
                RunsCompanion.insert(
                  runId: 'run_1',
                  conversationId: 'c_live',
                  status: 'running',
                ),
              );
        },
      );
      if (name == null) return env;
      await t.tap(find.byKey(const Key('chats.filter.projects')));
      await t.pumpAndSettle();
      if (archived) {
        await t.tap(find.byKey(const Key('chats.archive.toggle')));
        await t.pumpAndSettle();
      }
      await t.tap(find.text(name));
      await t.pumpAndSettle();
      return env;
    }

    Finder onPage(Finder f) =>
        find.descendant(of: find.byType(ProjectScreen), matching: f);
    final newChat = find.byKey(const Key('project.newChat'));

    Future<void> menu(WidgetTester t, String item) async {
      await t.tap(find.byKey(const Key('project.menu')));
      await t.pumpAndSettle();
      await t.tap(find.byKey(Key('project.menu.$item')));
      await t.pumpAndSettle();
    }

    testWidgets('a project\'s chats carry its name in the list of all '
        'chats', (t) async {
      await open(t, name: null);
      final label = find.byKey(const Key('chats.project'));
      expect(label, findsNWidgets(2));
      expect(
        find.descendant(of: label, matching: find.text('Delve')),
        findsNWidgets(2),
      );
    });

    testWidgets('its line, the context, the tiles (dim without a page) and '
        'its chats, live first', (t) async {
      await open(
        t,
        // one the phone has not seen yet
        brings: [
          chatJson(
            'c_old',
            'DS-kör',
            project: 'p_delve',
            age: const Duration(days: 9),
          ),
        ],
      );
      expect(onPage(find.text('Delve')), findsOneWidget);
      expect(find.text('Mobil + desktop app'), findsOneWidget);
      expect(find.text('Project context · '), findsOneWidget);
      expect(
        t.widget<Text>(find.byKey(const Key('project.context.tokens'))).data,
        '6.2k',
      );
      expect(find.text('14 entries · 3 suggestions'), findsOneWidget);
      expect(find.text('8 · 3.4 MB'), findsOneWidget);
      for (final tile in ['memory', 'files', 'timeline', 'settings']) {
        final f = find.byKey(Key('project.tile.$tile'));
        expect(
          t.widget<MoreTile>(f).onTap,
          tile == 'memory' ? isNotNull : isNull,
        );
        expect(t.getSize(f), const Size(205, 76));
      }

      expect(find.text('Now · 1'), findsOneWidget);
      double top(String title) => t.getTopLeft(onPage(find.text(title))).dy;
      expect(top('J8b-3 terv'), lessThan(top('Átadó backend')));
      expect(top('Átadó backend'), lessThan(top('DS-kör')));
      expect(find.text('Balaton water'), findsNothing);
      // here they say what they are, not whose
      expect(onPage(find.text('Agent')), findsNWidgets(3));
      expect(find.byKey(const Key('chats.project')), findsNothing);

      // a chat opens from its row and Back is the page again
      await t.tap(find.text('Átadó backend'));
      await t.pumpAndSettle();
      expect(find.byType(ChatScreen), findsOneWidget);
      await t.binding.handlePopRoute();
      await t.pumpAndSettle();
      expect(find.byType(ChatScreen), findsNothing);
      expect(newChat, findsOneWidget);
    });

    testWidgets('the ink button: an Agent chat in the project', (t) async {
      await open(t);
      // where the bar's button stands on the tabs
      expect(t.getRect(newChat), const Rect.fromLTWH(374, 924, 60, 60));
      await t.tap(newChat);
      await t.pumpAndSettle();
      expect(find.text('New chat in Delve'), findsOneWidget);
      await t.enterText(find.byKey(const Key('composer.field')), 'szia');
      await t.pump();
      await t.tap(find.byKey(const Key('composer.send')));
      await t.pump();
      await t.pump(const Duration(milliseconds: 300));
      expect(actions.calls.where((c) => c.startsWith('send')), [
        'send szia null project:p_delve',
      ]);
    });

    testWidgets('no chats: the page says so', (t) async {
      await open(
        t,
        list: [projectJson('p_lola', 'Lola', localOnly: true)],
        name: 'Lola',
      );
      expect(find.byKey(const Key('project.noChats')), findsOneWidget);
      expect(onPage(find.text('Local only')), findsOneWidget);
    });

    testWidgets('Edit: only the name goes, and the page has it', (t) async {
      await open(t);
      await menu(t, 'edit');
      expect(find.byKey(const Key('projects.edit')), findsOneWidget);
      expect(find.text('Template'), findsNothing);
      await t.enterText(find.byKey(const Key('projects.new.name')), 'Delve 2');
      await t.pump();
      await t.tap(find.byKey(const Key('projects.new.create')));
      await t.pumpAndSettle();
      expect(projects.patches, [
        {'name': 'Delve 2'},
      ]);
      expect(onPage(find.text('Delve 2')), findsOneWidget);
    });

    testWidgets('Archive leaves the page; Undo brings the project back', (
      t,
    ) async {
      await open(t);
      await menu(t, 'archive');
      expect(find.byType(ProjectScreen), findsNothing);
      expect(find.text('Project archived'), findsOneWidget);
      expect(find.byKey(const Key('project.name')), findsNothing);
      await t.tap(find.text('Undo'));
      await t.pumpAndSettle();
      expect(projects.patches, [
        {'archived': true},
        {'archived': false},
      ]);
      expect(find.byKey(const Key('project.name')), findsOneWidget);
    });

    testWidgets('an archived one: no new chat; Restore brings it back', (
      t,
    ) async {
      await open(t, archived: true);
      expect(newChat, findsNothing);
      await menu(t, 'restore');
      expect(projects.patches, [
        {'archived': false},
      ]);
      expect(find.text('Project restored'), findsOneWidget);
      expect(newChat, findsOneWidget);
    });

    testWidgets('Delete asks first, then leaves the page', (t) async {
      await open(t);
      await menu(t, 'delete');
      expect(find.text('Delete Delve?'), findsOneWidget);
      expect(find.textContaining('Its 3 chats stay'), findsOneWidget);
      await t.tap(find.text('Cancel'));
      await t.pumpAndSettle();
      expect(projects.projects, isNotEmpty);
      await menu(t, 'delete');
      await t.tap(find.byKey(const Key('project.delete.confirm')));
      await t.pumpAndSettle();
      expect(projects.projects, isEmpty);
      expect(find.byType(ProjectScreen), findsNothing);
      expect(find.text('Project deleted'), findsOneWidget);
      expect(find.text('No projects yet'), findsOneWidget);
    });

    testWidgets('a project deleted elsewhere: the page says so', (t) async {
      await open(t);
      projects.projects.clear();
      // pulled past the line
      await t.fling(
        find.byKey(const Key('project.list')),
        const Offset(0, 400),
        1000,
      );
      await t.pumpAndSettle();
      expect(find.byKey(const Key('project.gone')), findsOneWidget);
      expect(find.byKey(const Key('project.menu')), findsNothing);
    });
  });
}
