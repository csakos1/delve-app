import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../api/protocol.dart' show kNotesRevision;
import '../app/platform.dart';
import '../app/providers.dart';
import '../app/session.dart';
import '../data/db/database.dart';
import '../sync/connection_status.dart';
import '../sync/sync_providers.dart';
import 'notes_database.dart';
import 'notes_mailbox.dart';
import 'notes_repository.dart';
import 'notes_sync.dart';

/// The notes' own database. Tests override it with an in-memory one.
final notesDatabaseProvider = Provider<NotesDatabase>((ref) {
  final db = NotesDatabase();
  ref.onDispose(db.close);
  return db;
});

/// The phone's writes to its notes.
final notesRepositoryProvider = Provider<NotesRepository>((ref) {
  final repo = NotesRepository(ref.watch(notesDatabaseProvider));
  ref.onDispose(repo.dispose);
  return repo;
});

/// The files the assistant and the main app share. Tests: in memory.
final notesMailboxProvider = Provider<NotesMailbox>(
  (ref) => FileNotesMailbox(),
);

/// The notes go to the server and come from it; widget tests turn it off
/// with the socket.
final notesSyncEnabledProvider = Provider<bool>(
  (ref) => ref.watch(syncEnabledProvider),
);

/// The paired server has the notes (API 35, [kNotesRevision]); false until
/// it has answered once. Without it the notes stay on the phone.
final notesSupportedProvider = Provider<bool>((ref) {
  final revision = ref.watch(
    sessionProvider.select(
      (s) => s is SessionPaired ? s.meta?.apiRevision : null,
    ),
  );
  return revision != null && revision >= kNotesRevision;
});

/// Live notes and rows waiting for an upload (Settings → Notes).
final notesTallyProvider = StreamProvider<NotesTally>(
  (ref) => ref.watch(notesDatabaseProvider).watchTally(),
);

/// When the last sync went through (null: never).
final notesSyncedAtProvider = StreamProvider<DateTime?>(
  (ref) => ref
      .watch(notesDatabaseProvider)
      .watchMeta(NotesMetaKeys.syncedAt)
      .map((v) => v == null ? null : DateTime.tryParse(v)?.toLocal()),
);

/// After a local write the upload waits this long for the next one.
const Duration kNotesWriteDelay = Duration(seconds: 2);

/// A `notes.updated` from the server: a short wait gathers a burst.
const Duration kNotesEventDelay = Duration(milliseconds: 250);

/// The folder pills' file is written this long after the last change.
const Duration kNotesSnapshotDelay = Duration(milliseconds: 500);

/// What the sync is doing (in memory; the last success is in the database).
@immutable
class NotesSyncState {
  const NotesSyncState({this.syncing = false, this.failedAt, this.error});

  final bool syncing;

  /// The last attempt failed (until one works).
  final DateTime? failedAt;
  final Object? error;

  NotesSyncState copyWith({
    bool? syncing,
    DateTime? failedAt,
    Object? error,
    bool clearFailure = false,
  }) => NotesSyncState(
    syncing: syncing ?? this.syncing,
    failedAt: clearFailure ? null : (failedAt ?? this.failedAt),
    error: clearFailure ? null : (error ?? this.error),
  );
}

/// Keeps the notes in step (J3), in the main app only (the assistant and
/// Quick ask never open the notes database):
///
/// - syncs when the socket comes up, on `notes.updated`, when the app comes
///   back ([resumed]) and [kNotesWriteDelay] after a local write – only
///   while the socket is up and the server has the notes (API 35);
/// - takes in the assistant's notes (the mailbox) at the start and on
///   coming back;
/// - writes the folder pills' file whenever the folders or their use
///   change (the phone).
///
/// Each sync that changed something is a line in the Connection log; a
/// failure is one line until a sync works again.
class NotesSyncController extends Notifier<NotesSyncState> {
  Timer? _soon;
  Timer? _snapshotSoon;
  Future<void>? _running;
  bool _again = false;
  FolderSnapshot? _written;

  @override
  NotesSyncState build() {
    final repo = ref.watch(notesRepositoryProvider);
    final db = ref.watch(notesDatabaseProvider);
    final mailbox = ref.watch(platformCapsProvider).assistant
        ? ref.watch(notesMailboxProvider)
        : null;
    final enabled =
        ref.watch(notesSyncEnabledProvider) &&
        ref.watch(notesSupportedProvider);
    ref.watch(apiProvider); // another server: start again

    final subs = <StreamSubscription<Object?>>[
      repo.changes.listen((_) => _later(kNotesWriteDelay)),
    ];
    if (enabled) {
      if (ref.watch(syncEngineProvider) case final engine?) {
        subs.add(engine.notesUpdates.listen((_) => _later(kNotesEventDelay)));
      }
      ref.listen(connectionStatusProvider, (prev, next) {
        final was = prev?.value?.isLive ?? false;
        if (!was && (next.value?.isLive ?? false)) _later(Duration.zero);
      });
    }
    if (mailbox != null) {
      subs.add(
        db.watchFolderUse().listen(
          (uses) => _snapshot(mailbox, FolderSnapshot.of(uses)),
          onError: (Object _) {},
        ),
      );
    }
    ref.onDispose(() {
      for (final s in subs) {
        unawaited(s.cancel());
      }
      _soon?.cancel();
      _soon = null;
      _snapshotSoon?.cancel();
      _snapshotSoon = null;
    });
    unawaited(
      Future<void>.microtask(() async {
        if (!ref.mounted) return;
        await takeMailbox();
        if (ref.mounted && _live) _later(Duration.zero);
      }),
    );
    return const NotesSyncState();
  }

  bool get _enabled =>
      ref.read(notesSyncEnabledProvider) && ref.read(notesSupportedProvider);

  bool get _live => ref.read(connectionStatusProvider).value?.isLive ?? false;

  /// Whether a sync can go now (the Notes page's pull): the socket is up
  /// and the server has the notes.
  bool get canSync => ref.mounted && _enabled && _live;

  /// The app came back to the front.
  void resumed() {
    unawaited(
      takeMailbox().then((_) {
        if (ref.mounted) _later(Duration.zero);
      }),
    );
  }

  void _later(Duration after) {
    if (!ref.mounted || !_enabled) return;
    _soon?.cancel();
    _soon = Timer(after, () {
      _soon = null;
      unawaited(syncNow());
    });
  }

  /// One sync now (one at a time: asked during one, another follows it).
  /// Nothing without the socket or a server that has the notes.
  Future<void> syncNow() async {
    if (!ref.mounted || !_enabled || !_live) return;
    if (_running case final running?) {
      _again = true;
      await running;
      return;
    }
    final run = _run();
    _running = run;
    try {
      await run;
    } finally {
      _running = null;
    }
    if (_again && ref.mounted) {
      _again = false;
      await syncNow();
    }
  }

  Future<void> _run() async {
    final api = ref.read(apiProvider);
    final creds = ref.read(sessionProvider).credentials;
    if (api == null || creds == null) return;
    final log = ref.read(databaseProvider);
    state = state.copyWith(syncing: true);
    try {
      final report = await NotesSync(
        db: ref.read(notesDatabaseProvider),
        api: api,
        server: creds.server,
      ).run();
      if (!ref.mounted) return;
      if (report.eventful || state.failedAt != null) {
        await _log(log, LogKind.notes, report.logText);
      }
      if (ref.mounted) {
        state = state.copyWith(syncing: false, clearFailure: true);
      }
    } on Object catch (e) {
      if (!ref.mounted) return;
      if (state.failedAt == null) await _log(log, LogKind.notesFailed, '$e');
      if (ref.mounted) {
        state = state.copyWith(
          syncing: false,
          failedAt: DateTime.now(),
          error: e,
        );
      }
    }
  }

  static Future<void> _log(AppDatabase log, LogKind kind, String detail) => log
      .addLogEntry(kind.name, detail)
      .then<void>((_) {}, onError: (Object _) {});

  /// The assistant's notes into the database, each file gone after it
  /// (the phone; nowhere else is there a mailbox).
  Future<int> takeMailbox() async {
    if (!ref.read(platformCapsProvider).assistant) return 0;
    final mailbox = ref.read(notesMailboxProvider);
    final repo = ref.read(notesRepositoryProvider);
    var taken = 0;
    try {
      for (final note in await mailbox.inbox()) {
        if (await repo.ingest(note)) taken++;
        await mailbox.remove(note.id);
      }
    } on Object catch (e) {
      debugPrint('notes: mailbox: $e');
    }
    return taken;
  }

  void _snapshot(NotesMailbox mailbox, FolderSnapshot snapshot) {
    if (snapshot == _written) return;
    _snapshotSoon?.cancel();
    _snapshotSoon = Timer(kNotesSnapshotDelay, () async {
      _snapshotSoon = null;
      try {
        await mailbox.writeFolders(snapshot);
        _written = snapshot;
      } on Object catch (e) {
        debugPrint('notes: folders: $e');
      }
    });
  }
}

final notesSyncProvider = NotifierProvider<NotesSyncController, NotesSyncState>(
  NotesSyncController.new,
);
