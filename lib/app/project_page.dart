import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../api/api_error.dart';
import '../api/models/models.dart';
import '../data/db/store.dart';
import '../sync/connection_status.dart';
import '../sync/sync_providers.dart';
import 'providers.dart';
import 'session.dart';

/// A project's page (PR2a-2): the project with its memory, files, newest
/// chats and the size of what each of its chats starts with, as the server
/// last gave it. Kept while the page is open.
@immutable
class ProjectPageView {
  const ProjectPageView({this.detail, this.error});

  /// Null before the first answer.
  final ProjectDetail? detail;

  /// The last load failed (the older [detail] may still be shown).
  final Object? error;

  /// The server has no such project (any more).
  bool get gone => switch (error) {
    ApiRequestError(status: 404) => true,
    _ => false,
  };
}

/// Loads [id] as its page opens, and again on its `projects.updated` and
/// when the socket is back.
class ProjectPageController extends Notifier<ProjectPageView> {
  ProjectPageController(this.id);

  final String id;
  Timer? _soon;

  /// Answers of requests older than the last one are dropped.
  int _seq = 0;

  @override
  ProjectPageView build() {
    ref.watch(apiProvider); // another server starts empty
    _seq++;
    final engine = ref.watch(syncEngineProvider);
    if (engine != null) {
      final sub = engine.projectsUpdates.listen((e) {
        if (e.projectId == null || e.projectId == id) _reloadSoon();
      });
      ref.onDispose(() => unawaited(sub.cancel()));
    }
    ref.listen(
      connectionStatusProvider.select(
        (s) => s.value?.phase == ConnectionPhase.live,
      ),
      (was, live) {
        if (live && was == false) _reloadSoon();
      },
    );
    ref.onDispose(() {
      _soon?.cancel();
      _soon = null;
    });
    unawaited(
      Future<void>.microtask(() async {
        if (ref.mounted) await refreshQuietly();
      }),
    );
    return const ProjectPageView();
  }

  void _reloadSoon() {
    _soon?.cancel();
    _soon = Timer(const Duration(milliseconds: 250), () {
      _soon = null;
      unawaited(refreshQuietly());
    });
  }

  /// [refresh], the failure only kept in the view.
  Future<void> refreshQuietly() async {
    try {
      await refresh();
    } on Object {
      // kept in ProjectPageView
    }
  }

  /// Loads the project; its chats go into the app's own list, which the
  /// page shows them from (live ones move there by themselves). A failure
  /// is kept in the view and rethrown.
  Future<void> refresh() async {
    final api = ref.read(apiProvider);
    if (api == null) return;
    final n = ++_seq;
    bool last() => ref.mounted && n == _seq;
    try {
      final detail = await api.project(id);
      if (!last()) return;
      final db = ref.read(databaseProvider);
      await db.transaction(() async {
        for (final c in detail.chats) {
          await db.putConversation(c);
        }
      });
      if (last()) state = ProjectPageView(detail: detail);
    } on Object catch (e) {
      if (last()) {
        final next = ProjectPageView(detail: state.detail, error: e);
        // nothing of a project that is gone stays on its page
        state = next.gone ? ProjectPageView(error: e) : next;
      }
      rethrow;
    }
  }

  /// The project as a change on this page left it.
  void put(Project project) {
    final detail = state.detail;
    if (detail == null) return;
    state = ProjectPageView(
      detail: ProjectDetail(
        project: project,
        memory: detail.memory,
        files: detail.files,
        chats: detail.chats,
        block: detail.block,
      ),
    );
  }
}

final projectPageProvider = NotifierProvider.autoDispose
    .family<ProjectPageController, ProjectPageView, String>(
      ProjectPageController.new,
    );
