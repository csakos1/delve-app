import 'package:delve/api/models/models.dart';
import 'package:delve/app/projects.dart';
import 'package:delve/data/db/database.dart';
import 'package:delve/data/db/store.dart';
import 'package:delve/general/general_database.dart';
import 'package:delve/l10n/app_localizations_en.dart';
import 'package:delve/theme/delve_projects.dart';
import 'package:delve/ui/general/general_widgets.dart';
import 'package:delve/ui/widgets/chats_header.dart';
import 'package:delve/ui/widgets/page_scaffolds.dart';
import 'package:delve/ui/widgets/projects_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/fake_openrouter.dart';
import 'support/fake_server.dart';
import 'support/harness.dart';
import 'support/ws_fixtures.dart';

// PR2a-1b: the Projects segment of the phone's Chats, the list of projects,
// the archived ones, New project with its templates.

final t0 = DateTime.utc(2026, 10, 20, 8);

Map<String, Object?> projectJson(
  String id,
  String name, {
  String description = '',
  int chats = 0,
  int proposals = 0,
  bool localOnly = false,
  bool archived = false,
  DateTime? active,
}) => sample('project', {
  'id': id,
  'name': name,
  'description': description,
  'chats': chats,
  'proposals': proposals,
  'local_only': localOnly,
  'archived': archived,
  'last_active_at': active?.toIso8601String(),
  'updated_at': t0.toIso8601String(),
  'created_at': t0.toIso8601String(),
});

/// A server with projects: what [active] and [archived] hold when asked; a
/// new project joins [active].
class ProjectsServer {
  ProjectsServer(
    this.server, {
    List<Map<String, Object?>>? active,
    List<Map<String, Object?>>? archived,
    int revision = 39,
  }) : active = active ?? [],
       archived = archived ?? [] {
    server
      ..json('GET', '/api/v1/meta', {
        ...FakeServer.meta,
        'api_revision': revision,
      })
      ..on('GET', '/api/v1/projects', (r) {
        if (failing) return FakeReply(500, FakeServer.detail('boom'));
        final old = r.uri.queryParameters['archived'] == 'true';
        return FakeReply(200, {
          'data': [...old ? this.archived : this.active],
          'updated_at': t0.toIso8601String(),
        });
      })
      ..on('POST', '/api/v1/projects', (r) {
        final body = r.data as Map<String, Object?>;
        posts.add(body);
        if (refusing) {
          return FakeReply(
            409,
            FakeServer.detail('too_many_projects', 'at most 100 projects'),
          );
        }
        final made = projectJson('${body['id']}', '${body['name']}');
        this.active.add(made);
        return FakeReply(201, made);
      });
  }

  final FakeServer server;
  final List<Map<String, Object?>> active;
  final List<Map<String, Object?>> archived;
  final List<Map<String, Object?>> posts = [];

  /// The list answers 500.
  bool failing = false;

  /// A new project is refused.
  bool refusing = false;
}

void main() {
  final l = AppLocalizationsEn();

  group('the words and the rules', () {
    test('the stored filter as far as the list has it', () {
      ChatsFilter shown(ChatsFilter f, {bool key = false, bool own = false}) =>
          chatsFilterShown(f, general: key, projects: own);
      for (final f in ChatsFilter.values) {
        expect(shown(f), ChatsFilter.all, reason: 'no switch: all chats');
        expect(shown(f, key: true, own: true), f);
      }
      expect(shown(ChatsFilter.agent, own: true), ChatsFilter.agent);
      expect(shown(ChatsFilter.general, own: true), ChatsFilter.all);
      expect(shown(ChatsFilter.projects, key: true), ChatsFilter.all);
      expect(chatsFilterOf('projects'), ChatsFilter.projects);
    });

    test('a project\'s line leaves out what there is none of', () {
      Project project(Map<String, Object?> j) => Project.fromJson(j);
      expect(
        projectLine(
          l,
          project(projectJson('a', 'A', chats: 12, proposals: 3)),
          live: 2,
        ),
        '12 chats · 2 live · 3 suggestions',
      );
      expect(
        projectLine(
          l,
          project(
            projectJson('a', 'A', chats: 1, proposals: 1, localOnly: true),
          ),
          live: 0,
        ),
        '1 chat · 1 suggestion · Local only',
      );
      expect(
        projectLine(l, project(projectJson('a', 'A')), live: 0),
        'No chats',
      );
    });

    test('the last active project first', () {
      final list = [
        for (final j in [
          projectJson('a', 'Old', active: t0),
          projectJson('b', 'New', active: t0.add(const Duration(days: 2))),
          // without a chat its own time counts
          projectJson('c', 'Made'),
        ])
          Project.fromJson(j),
      ];
      expect(
        [for (final p in projectsByActivity(list)) p.name],
        ['New', 'Old', 'Made'],
      );
    });

    test('a template fills the kind and the instruction', () {
      Map<String, Object?> body(
        ProjectTemplate template, {
        bool localOnly = false,
        bool key = true,
        String description = '',
      }) => newProjectIn(
        id: 'p1',
        name: '  Lola \n hajó ',
        description: description,
        template: template,
        localOnly: localOnly,
        generalKey: key,
      ).body();

      expect(body(ProjectTemplate.none, description: ' egy  sor '), {
        'id': 'p1',
        'name': 'Lola hajó',
        'description': 'egy sor',
        'default_kind': 'agent',
      });
      expect(body(ProjectTemplate.coding), {
        'id': 'p1',
        'name': 'Lola hajó',
        'instructions': ProjectTemplate.coding.instructions,
        'default_kind': 'agent',
      });
      // General chats get only what is marked Cloud: the instruction is
      expect(body(ProjectTemplate.research), {
        'id': 'p1',
        'name': 'Lola hajó',
        'instructions': ProjectTemplate.research.instructions,
        'instructions_cloud': true,
        'default_kind': 'general',
      });
      // no General chat can start there: Agent, and nothing for the cloud
      expect(body(ProjectTemplate.research, localOnly: true), {
        'id': 'p1',
        'name': 'Lola hajó',
        'instructions': ProjectTemplate.research.instructions,
        'default_kind': 'agent',
        'local_only': true,
      });
      expect(
        body(ProjectTemplate.research, key: false)['default_kind'],
        'agent',
      );
      expect(body(ProjectTemplate.machine)['default_kind'], 'agent');
    });
  });

  group('Projects in Chats', () {
    late ProjectsServer projects;

    final delve = projectJson(
      'p_delve',
      'Delve',
      description: 'Mobil + desktop app',
      chats: 12,
      proposals: 3,
      active: t0.add(const Duration(hours: 5)),
    );
    final lola = projectJson(
      'p_lola',
      'Lola',
      chats: 3,
      localOnly: true,
      active: t0.add(const Duration(days: 1)),
    );

    Future<TestEnv> open(
      WidgetTester t, {
      List<Map<String, Object?>>? active,
      List<Map<String, Object?>>? archived,
      int revision = 39,
      bool key = true,
      Size? window,
      Future<void> Function(TestEnv env)? before,
    }) => pumpDelve(
      t,
      generalKey: key ? testOpenRouterKey : null,
      window: window,
      before: (env) async {
        projects = ProjectsServer(
          env.server,
          active: active,
          archived: archived,
          revision: revision,
        );
        // a running chat of Delve
        await env.db.putConversation(
          Conversation.fromJson(
            sample('conversation', {
              'id': 'c_1',
              'title': 'J8b-3 terv',
              'updated_at': t0.toIso8601String(),
              'archived': false,
              'project_id': 'p_delve',
            }),
          ),
        );
        await env.db
            .into(env.db.runs)
            .insert(
              RunsCompanion.insert(
                runId: 'run_1',
                conversationId: 'c_1',
                status: 'running',
              ),
            );
        await before?.call(env);
      },
    );

    Finder segment(String kind) => find.byKey(Key('chats.filter.$kind'));
    final newChat = find.byKey(const Key('nav.newChat'));
    final newProject = find.byKey(const Key('nav.newProject'));
    final toggle = find.byKey(const Key('chats.archive.toggle'));

    Future<void> tapProjects(WidgetTester t) async {
      await t.tap(segment('projects'));
      await t.pumpAndSettle();
    }

    List<String> names(WidgetTester t) => [
      for (final e in find.byKey(const Key('project.name')).evaluate())
        (e.widget as Text).data!,
    ];

    testWidgets('a server without projects: no segment, all chats', (t) async {
      final env = await open(
        t,
        revision: 35,
        key: false,
        before: (env) =>
            env.general.setMeta(GeneralMetaKeys.chatsFilter, 'projects'),
      );
      expect(find.byKey(const Key('chats.filters')), findsNothing);
      expect(find.text('J8b-3 terv'), findsOneWidget);
      expect(newChat, findsOneWidget);
      expect(env.server.calls, isNot(contains('GET /api/v1/projects')));
    });

    testWidgets('without a General key: Agent · Projects, 236 wide', (t) async {
      await open(t, key: false);
      expect(segment('agent'), findsOneWidget);
      expect(segment('general'), findsNothing);
      expect(segment('projects'), findsOneWidget);
      expect(
        t.getSize(find.byType(ChatsKindSwitch)).width,
        ChatsHeaderTokens.switchWidth,
      );
    });

    testWidgets('the third segment lists the projects, the last active one '
        'first, and the bar\'s button makes one; off, the chats are back', (
      t,
    ) async {
      final env = await open(t, active: [delve, lola]);
      expect(
        t.getSize(find.byType(ChatsKindSwitch)),
        const Size(DelveProjects.kindSwitchWidth, ChatsHeaderTokens.control),
      );
      // three segments of 104
      for (final kind in ['agent', 'general', 'projects']) {
        expect(t.getSize(segment(kind)), const Size(104, 34));
      }
      expect(newChat, findsOneWidget);

      await tapProjects(t);
      expect(names(t), ['Lola', 'Delve']);
      expect(find.text('J8b-3 terv'), findsNothing);
      expect(find.text('3 chats · Local only'), findsOneWidget);
      // the live one is counted from the app's own chats
      expect(find.text('12 chats · 1 live · 3 suggestions'), findsOneWidget);
      final row = find.byKey(const ValueKey('project.p_delve'));
      expect(t.getSize(row).height, DelveProjects.rowHeight);
      expect(
        find.descendant(
          of: row,
          matching: find.byKey(const Key('project.live')),
        ),
        findsOneWidget,
      );
      expect(find.byKey(const Key('project.live')), findsOneWidget);
      // its page comes with the next package: no chevron, no tap
      expect(find.byIcon(DelveIcons.chevronRight), findsNothing);
      expect(
        await t.runAsync(() => env.general.meta(GeneralMetaKeys.chatsFilter)),
        'projects',
      );

      expect(newChat, findsNothing);
      final icon = t.widget<SymbolIcon>(
        find.descendant(of: newProject, matching: find.byType(SymbolIcon)),
      );
      expect((icon.icon, icon.size), (DelveIcons.add, 26));

      await tapProjects(t);
      expect(find.text('J8b-3 terv'), findsOneWidget);
      expect(find.byKey(const Key('projects.list')), findsNothing);
      expect(newChat, findsOneWidget);
      expect(newProject, findsNothing);
    });

    testWidgets('on a 393 dp phone the segments give way to the Archived '
        'button', (t) async {
      await open(t, window: const Size(393, 852));
      final kinds = t.getRect(find.byType(ChatsKindSwitch));
      expect(kinds.left, 16);
      expect(kinds.width, lessThan(DelveProjects.kindSwitchWidth));
      expect(kinds.right, lessThanOrEqualTo(t.getRect(toggle).left));
      expect(t.takeException(), isNull);
    });

    testWidgets('Archived lists the archived projects, without the chats\' '
        'swipe hint; Back leaves it', (t) async {
      final env = await open(
        t,
        active: [delve],
        archived: [projectJson('p_old', 'AC36', chats: 2, archived: true)],
      );
      await tapProjects(t);
      await t.tap(toggle);
      await t.pumpAndSettle();
      expect(names(t), ['AC36']);
      expect(find.text('Archived · 1 project'), findsOneWidget);
      expect(find.text(l.chatsArchivedHint), findsNothing);
      expect(
        env.server.requests.where(
          (r) =>
              r.uri.path == '/api/v1/projects' &&
              r.uri.queryParameters['archived'] == 'true',
        ),
        isNotEmpty,
      );
      await t.binding.handlePopRoute();
      await t.pumpAndSettle();
      expect(names(t), ['Delve']);
    });

    testWidgets('none archived: the page says so, then the button is off', (
      t,
    ) async {
      await open(t, active: [delve]);
      await tapProjects(t);
      expect(t.widget<ChatsArchivedButton>(toggle).onPressed, isNotNull);
      await t.tap(toggle);
      await t.pumpAndSettle();
      expect(find.byKey(const Key('projects.archiveEmpty')), findsOneWidget);
      await t.tap(toggle);
      await t.pumpAndSettle();
      expect(names(t), ['Delve']);
      expect(t.widget<ChatsArchivedButton>(toggle).onPressed, isNull);
    });

    testWidgets('no projects yet: the page, and + beside the bar', (t) async {
      await open(t);
      await tapProjects(t);
      expect(find.text('No projects yet'), findsOneWidget);
      expect(newProject, findsOneWidget);
    });

    testWidgets('the search looks at names and descriptions', (t) async {
      await open(t, active: [delve, lola]);
      await tapProjects(t);
      await t.tap(find.byKey(const Key('chats.search')));
      await t.pumpAndSettle();
      expect(find.text(l.projectsSearchHint), findsOneWidget);
      final field = find.byKey(const Key('chats.searchField'));
      await t.enterText(field, 'desktop');
      await t.pumpAndSettle();
      expect(names(t), ['Delve']);
      await t.enterText(field, 'balaton');
      await t.pumpAndSettle();
      expect(find.byKey(const Key('projects.noMatch')), findsOneWidget);
    });

    testWidgets('a failed load says why; Retry loads', (t) async {
      await open(
        t,
        active: [delve],
        before: (_) async {
          projects.failing = true;
        },
      );
      await tapProjects(t);
      expect(find.byKey(const Key('projects.failed')), findsOneWidget);
      projects.failing = false;
      await t.tap(find.text('Retry'));
      await t.pumpAndSettle();
      expect(names(t), ['Delve']);
    });

    testWidgets('the segment stays while the server does not answer', (
      t,
    ) async {
      await open(
        t,
        before: (env) async {
          env.server.unreachable = true;
          await env.general.setMeta(GeneralMetaKeys.projects, '1');
        },
      );
      expect(segment('projects'), findsOneWidget);
      await tapProjects(t);
      expect(find.byKey(const Key('projects.failed')), findsOneWidget);
    });

    testWidgets('that the server has projects is remembered', (t) async {
      final env = await open(t);
      expect(
        await t.runAsync(() => env.general.meta(GeneralMetaKeys.projects)),
        '1',
      );
    });

    testWidgets('a server that has none any more takes the segment away', (
      t,
    ) async {
      final env = await open(
        t,
        revision: 35,
        before: (env) => env.general.setMeta(GeneralMetaKeys.projects, '1'),
      );
      expect(segment('projects'), findsNothing);
      expect(segment('general'), findsOneWidget);
      expect(
        await t.runAsync(() => env.general.meta(GeneralMetaKeys.projects)),
        isNull,
      );
    });

    testWidgets('New project: a name, a template that says what it fills in, '
        'Create; the new one is in the list', (t) async {
      await open(t, active: [delve]);
      await tapProjects(t);
      await t.tap(newProject);
      await t.pumpAndSettle();
      final create = find.byKey(const Key('projects.new.create'));
      final presets = find.byKey(const Key('projects.new.presets'));
      final text = find.byKey(const Key('projects.new.instructions'));
      bool enabled() => t.widget<FilledButton>(create).onPressed != null;
      expect(enabled(), isFalse);
      expect(t.widget<Text>(presets).data, l.projectTemplateNoneBody);
      expect(text, findsNothing);

      await t.enterText(find.byKey(const Key('projects.new.name')), 'AC38');
      await t.enterText(
        find.byKey(const Key('projects.new.description')),
        'Nápoly, 2027',
      );
      await t.tap(find.byKey(const Key('projects.new.template.research')));
      await t.pumpAndSettle();
      expect(enabled(), isTrue);
      expect(t.widget<Text>(presets).data, l.projectTemplateGeneralBody);
      expect(t.widget<Text>(text).data, ProjectTemplate.research.instructions);
      // Local only: no General chat, so its chats start as Agent
      final local = find.byKey(const Key('projects.new.localOnly'));
      await t.ensureVisible(local);
      await t.tap(local);
      await t.pumpAndSettle();
      expect(t.widget<Text>(presets).data, l.projectTemplateAgentBody);

      await t.ensureVisible(create);
      await t.tap(create);
      await t.pumpAndSettle();
      expect(find.byKey(const Key('projects.new')), findsNothing);
      final body = projects.posts.single;
      expect('${body['id']}', hasLength(36));
      expect({...body}..remove('id'), {
        'name': 'AC38',
        'description': 'Nápoly, 2027',
        'instructions': ProjectTemplate.research.instructions,
        'default_kind': 'agent',
        'local_only': true,
      });
      expect(names(t), containsAll(['AC38', 'Delve']));
    });

    testWidgets('a refused project: the sheet stays with what was typed, and '
        'a second try is the same project', (t) async {
      await open(t);
      await tapProjects(t);
      await t.tap(newProject);
      await t.pumpAndSettle();
      projects.refusing = true;
      await t.enterText(find.byKey(const Key('projects.new.name')), 'AC38');
      await t.pumpAndSettle();
      final create = find.byKey(const Key('projects.new.create'));
      await t.tap(create);
      await t.pumpAndSettle();
      expect(find.byKey(const Key('projects.new.error')), findsOneWidget);
      expect(find.text('AC38'), findsOneWidget);
      projects.refusing = false;
      await t.ensureVisible(create);
      await t.tap(create);
      await t.pumpAndSettle();
      expect(find.byKey(const Key('projects.new')), findsNothing);
      expect(names(t), ['AC38']);
      expect(projects.posts, hasLength(2));
      expect(projects.posts.first['id'], projects.posts.last['id']);
    });
  });
}
