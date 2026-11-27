import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../api/models/models.dart';
import '../api/protocol.dart' show kJobsRevision;
import '../sync/sync_providers.dart';
import 'session.dart';

/// How often the running commands are read again without an event: one
/// whose terminal was closed leaves the server's list silently.
const Duration kJobsPoll = Duration(minutes: 1);

/// The server has the running commands (API 25, [kJobsRevision]); false
/// until it has answered once. Without it the app shows nothing of them.
final jobsSupportedProvider = Provider<bool>((ref) {
  final revision = ref.watch(
    sessionProvider.select(
      (s) => s is SessionPaired ? s.meta?.apiRevision : null,
    ),
  );
  return revision != null && revision >= kJobsRevision;
});

/// The commands running in the desktop's terminals (T6), the oldest first.
/// Kept in memory only, as on the server.
@immutable
class JobsState {
  const JobsState({this.jobs = const [], this.loaded = false, this.error});

  final List<Job> jobs;

  /// The server answered at least once.
  final bool loaded;

  /// The last reload failed (the older [jobs] may still be shown).
  final Object? error;
}

/// Loads the list over REST and reads it again on `jobs.updated` (a command
/// appeared, ended or reported its progress) and once a minute.
class JobsController extends Notifier<JobsState> {
  Timer? _soon;

  /// Answers of requests older than the last one are dropped.
  int _seq = 0;

  @override
  JobsState build() {
    final supported = ref.watch(jobsSupportedProvider);
    ref.watch(apiProvider); // another server starts empty
    if (!supported) return const JobsState();

    final engine = ref.watch(syncEngineProvider);
    if (engine != null) {
      final sub = engine.jobsUpdates.listen((_) => reloadSoon());
      ref.onDispose(() => unawaited(sub.cancel()));
    }
    final poll = Timer.periodic(kJobsPoll, (_) => unawaited(_quiet()));
    ref.onDispose(() {
      poll.cancel();
      _soon?.cancel();
      _soon = null;
    });
    unawaited(
      Future<void>.microtask(() async {
        if (ref.mounted) await _quiet();
      }),
    );
    return const JobsState();
  }

  Future<void> _quiet() async {
    try {
      await refresh();
    } on Object {
      // kept in JobsState.error
    }
  }

  /// Reads the list again shortly (progress comes in bursts).
  void reloadSoon() {
    _soon?.cancel();
    _soon = Timer(const Duration(milliseconds: 250), () {
      _soon = null;
      unawaited(_quiet());
    });
  }

  /// Reloads the list; a failure is kept in [JobsState.error] and rethrown.
  Future<void> refresh() async {
    final api = ref.read(apiProvider);
    if (api == null || !ref.read(jobsSupportedProvider)) return;
    final n = ++_seq;
    try {
      final view = await api.jobs();
      if (ref.mounted && n == _seq) {
        state = JobsState(jobs: view.jobs, loaded: true);
      }
    } on Object catch (e) {
      if (ref.mounted && n == _seq) {
        state = JobsState(jobs: state.jobs, loaded: state.loaded, error: e);
      }
      rethrow;
    }
  }
}

final jobsProvider = NotifierProvider<JobsController, JobsState>(
  JobsController.new,
);

/// When a running command shows and when its end is pushed (the server's,
/// the same for every device); null with a server that has no such list.
final jobsSettingsProvider = FutureProvider<JobsSettings?>((ref) async {
  final api = ref.watch(apiProvider);
  if (api == null || !ref.watch(jobsSupportedProvider)) return null;
  return api.jobsSettings();
});
