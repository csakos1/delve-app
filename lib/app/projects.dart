import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../api/models/models.dart';
import '../api/protocol.dart' show kProjectsRevision;
import '../data/db/database.dart' show ChatListItem;
import '../general/general_database.dart' show GeneralMetaKeys;
import '../general/general_providers.dart';
import '../sync/connection_status.dart';
import '../sync/sync_providers.dart';
import 'chat_list.dart';
import 'session.dart';

/// The server has projects (API 36, [kProjectsRevision]). Without them Chats
/// has no Projects segment. Until it has answered – at every start of the
/// app, and as long as it cannot be reached – what it last said holds
/// ([GeneralMetaKeys.projects]), so the header does not change as it does.
final projectsSupportedProvider = Provider<bool>((ref) {
  final (paired, revision) = ref.watch(
    sessionProvider.select(
      (s) => s is SessionPaired ? (true, s.meta?.apiRevision) : (false, null),
    ),
  );
  if (!paired) return false;
  final last =
      ref.watch(generalMetaProvider(GeneralMetaKeys.projects)).value == '1';
  if (revision == null) return last;
  final has = revision >= kProjectsRevision;
  if (has != last) {
    unawaited(
      ref
          .read(generalDatabaseProvider)
          .setMeta(GeneralMetaKeys.projects, has ? '1' : null),
    );
  }
  return has;
});

/// The projects as the server last gave them, the archived ones apart. Kept
/// in memory only (decision 2821): a screen loads them when it opens.
@immutable
class ProjectsView {
  const ProjectsView({
    this.active,
    this.archived,
    this.activeError,
    this.archivedError,
  });

  /// Null before the first answer.
  final List<Project>? active;
  final List<Project>? archived;

  /// The last load of a list failed (the older list may still be shown).
  final Object? activeError;
  final Object? archivedError;

  List<Project>? list({required bool archived}) =>
      archived ? this.archived : active;

  Object? error({required bool archived}) =>
      archived ? archivedError : activeError;

  /// The project [id], if one of the lists has it.
  Project? find(String id) {
    for (final p in [...?active, ...?archived]) {
      if (p.id == id) return p;
    }
    return null;
  }

  /// The list was asked for at least once (it has an answer or an error).
  bool asked({required bool archived}) =>
      list(archived: archived) != null || error(archived: archived) != null;

  ProjectsView loaded(List<Project> projects, {required bool archived}) =>
      archived
      ? ProjectsView(
          active: active,
          activeError: activeError,
          archived: projects,
        )
      : ProjectsView(
          active: projects,
          archived: this.archived,
          archivedError: archivedError,
        );

  /// [project] as it is now, in the list it belongs to (a list that is not
  /// loaded stays so); null: [id] is gone.
  ProjectsView withProject(String id, Project? project) {
    List<Project>? put(List<Project>? list, {required bool here}) =>
        list == null
        ? null
        : [
            if (here) ?project,
            for (final p in list)
              if (p.id != id) p,
          ];
    return ProjectsView(
      active: put(active, here: project?.archived == false),
      archived: put(archived, here: project?.archived ?? false),
      activeError: activeError,
      archivedError: archivedError,
    );
  }

  ProjectsView failed(Object error, {required bool archived}) => ProjectsView(
    active: active,
    archived: this.archived,
    activeError: archived ? activeError : error,
    archivedError: archived ? error : archivedError,
  );
}

/// Loads the projects over REST, reads them again on `projects.updated` and
/// when the socket is back; makes, changes and deletes one.
class ProjectsController extends Notifier<ProjectsView> {
  Timer? _soon;

  /// The lists a screen has asked for (the archived ones: their mode).
  final _wanted = <bool>{false};

  /// Answers of requests older than a list's last one are dropped.
  int _activeSeq = 0;
  int _archivedSeq = 0;

  @override
  ProjectsView build() {
    final supported = ref.watch(projectsSupportedProvider);
    ref.watch(apiProvider); // another server starts empty
    _activeSeq++;
    _archivedSeq++;
    if (!supported) return const ProjectsView();

    final engine = ref.watch(syncEngineProvider);
    if (engine != null) {
      final sub = engine.projectsUpdates.listen((_) => reloadSoon());
      ref.onDispose(() => unawaited(sub.cancel()));
    }
    // what happened while the socket was away came with no event
    ref.listen(
      connectionStatusProvider.select(
        (s) => s.value?.phase == ConnectionPhase.live,
      ),
      (was, live) {
        if (live && was == false) reloadSoon();
      },
    );
    ref.onDispose(() {
      _soon?.cancel();
      _soon = null;
    });
    // the chats' rows need the names before anyone opens the list
    unawaited(
      Future<void>.microtask(() async {
        if (ref.mounted) await refreshQuietly(archived: false);
      }),
    );
    return const ProjectsView();
  }

  /// Reads again, shortly, every list a screen has asked for.
  void reloadSoon() {
    _soon?.cancel();
    _soon = Timer(const Duration(milliseconds: 250), () {
      _soon = null;
      for (final archived in [..._wanted]) {
        unawaited(refreshQuietly(archived: archived));
      }
    });
  }

  /// [refresh], the failure only kept in the view.
  Future<void> refreshQuietly({required bool archived}) async {
    try {
      await refresh(archived: archived);
    } on Object {
      // kept in ProjectsView
    }
  }

  /// Loads the projects, or the archived ones; a failure is kept in the
  /// view and rethrown.
  Future<void> refresh({required bool archived}) async {
    final api = ref.read(apiProvider);
    if (api == null || !ref.read(projectsSupportedProvider)) return;
    _wanted.add(archived);
    final n = archived ? ++_archivedSeq : ++_activeSeq;
    bool last() => ref.mounted && n == (archived ? _archivedSeq : _activeSeq);
    try {
      final list = await api.projects(archived: archived);
      if (last()) state = state.loaded(list.projects, archived: archived);
    } on Object catch (e) {
      if (last()) state = state.failed(e, archived: archived);
      rethrow;
    }
  }

  /// Makes [project]; it is in the list at once. The server's error is
  /// rethrown unchanged; null: not paired.
  Future<Project?> create(ProjectIn project) async {
    final api = ref.read(apiProvider);
    if (api == null) return null;
    final made = await api.createProject(project);
    if (ref.mounted) {
      _activeSeq++; // a load on its way may not know of it yet
      state = state.loaded([
        made,
        for (final p in state.active ?? const <Project>[])
          if (p.id != made.id) p,
      ], archived: false);
      reloadSoon();
    }
    return made;
  }

  /// Changes [id] (only what is set; `archived` hides or restores it). The
  /// server's error is rethrown unchanged; null: not paired.
  Future<Project?> patch(String id, ProjectIn changes) async {
    final api = ref.read(apiProvider);
    if (api == null) return null;
    final project = await api.patchProject(id, changes);
    _changed(id, project);
    return project;
  }

  /// Deletes [id] with its memory and files; its chats stay, without a
  /// project (2754).
  Future<void> delete(String id) async {
    final api = ref.read(apiProvider);
    if (api == null) return;
    await api.deleteProject(id);
    _changed(id, null);
  }

  void _changed(String id, Project? project) {
    if (!ref.mounted) return;
    // loads on their way may not know of it yet
    _activeSeq++;
    _archivedSeq++;
    state = state.withProject(id, project);
    reloadSoon();
  }
}

final projectsProvider = NotifierProvider<ProjectsController, ProjectsView>(
  ProjectsController.new,
);

/// The projects' names by id, for the rows of their chats.
final projectNamesProvider = Provider<Map<String, String>>((ref) {
  final view = ref.watch(projectsProvider);
  return {
    for (final p in [...?view.archived, ...?view.active]) p.id: p.name,
  };
});

/// How many chats of each project are live now – one runs, waits in the
/// queue or for an approval (R6's Now). From the chats the app has: the
/// server's `project` does not count them, and a live chat is always among
/// the newest.
final liveProjectChatsProvider = Provider<Map<String, int>>((ref) {
  final items =
      ref.watch(chatListProvider(false)).value ?? const <ChatListItem>[];
  final live = <String, int>{};
  for (final item in items) {
    final project = item.conversation.projectId;
    if (project == null || liveRankOf(item) == null) continue;
    live[project] = (live[project] ?? 0) + 1;
  }
  return live;
});

/// The list's order: the last activity first.
List<Project> projectsByActivity(List<Project> projects) =>
    [...projects]..sort((a, b) {
      final (at, bt) = (a.activeAt, b.activeAt);
      if (at != null && bt != null) {
        final byTime = bt.compareTo(at);
        if (byTime != 0) return byTime;
      } else if (at != null || bt != null) {
        return at == null ? 1 : -1;
      }
      return a.id.compareTo(b.id);
    });

/// What New project can start from (PX7). A template is the app's: it fills
/// the kind of the project's new chats and its instruction, which can be
/// changed later. The texts are Ákos's content, so Hungarian (2823).
enum ProjectTemplate {
  none(''),
  coding(
    'Módosítás előtt nézd meg az érintett fájlokat, és kövesd a meglévő '
    'stílust. A parancsokat bash blokkban add, egyenként. Ami nincs futtatva '
    'vagy ellenőrizve, azt jelöld.',
  ),
  research(
    'Minden állításhoz adj forrást és dátumot. Válaszd szét a tényt, a '
    'becslést és a véleményt. Ha a források ellentmondanak, mutasd meg '
    'mindkettőt.',
  ),
  machine(
    'Előbb olvasó parancsokkal mérd fel az állapotot, és csak utána javasolj '
    'módosítást. Minden módosításhoz add meg a visszavonását is.',
  );

  const ProjectTemplate(this.instructions);

  final String instructions;

  /// The kind its chats start as; [general]: a General chat can start in
  /// the project (a key is saved and it is not Local only).
  ProjectChatKind kind({required bool general}) =>
      this == ProjectTemplate.research && general
      ? ProjectChatKind.general
      : ProjectChatKind.agent;
}

/// A name or a description as it is sent: one line.
String projectLineOf(String text) =>
    text.replaceAll(RegExp(r'\s+'), ' ').trim();

/// The request New project sends. A template whose chats start as General
/// marks its instruction Cloud: without the mark a General chat would not
/// get it.
ProjectIn newProjectIn({
  required String id,
  required String name,
  required String description,
  required ProjectTemplate template,
  required bool localOnly,
  required bool generalKey,
}) {
  final kind = template.kind(general: generalKey && !localOnly);
  final about = projectLineOf(description);
  return ProjectIn(
    id: id,
    name: projectLineOf(name),
    description: about.isEmpty ? null : about,
    instructions: template.instructions.isEmpty ? null : template.instructions,
    instructionsCloud: kind == ProjectChatKind.general ? true : null,
    defaultKind: kind,
    localOnly: localOnly ? true : null,
  );
}

/// What editing [project] changes; null: nothing. A project that becomes
/// Local only starts its chats as Agent.
ProjectIn? projectChanges(
  Project project, {
  required String name,
  required String description,
  required bool localOnly,
}) {
  final called = projectLineOf(name);
  final about = projectLineOf(description);
  final changes = ProjectIn(
    name: called == project.name ? null : called,
    description: about == project.description ? null : about,
    localOnly: localOnly == project.localOnly ? null : localOnly,
    defaultKind: localOnly && project.defaultKind == ProjectChatKind.general
        ? ProjectChatKind.agent
        : null,
  );
  return changes.body().isEmpty ? null : changes;
}
