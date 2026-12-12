import 'package:flutter/foundation.dart';

import '../api/models/notes.dart';
import '../api/rest_client.dart';
import 'notes_database.dart';

/// What one sync did: rows that came (or went) and went up, the conflict
/// copies the server made, whether it was everything again ([full]: the
/// first download, or a cursor too old), and the live notes after it.
@immutable
class NotesSyncReport {
  const NotesSyncReport({
    this.down = 0,
    this.up = 0,
    this.conflicts = 0,
    this.full = false,
    this.notes = 0,
  });

  final int down;
  final int up;
  final int conflicts;
  final bool full;
  final int notes;

  /// Worth a line in the Connection log.
  bool get eventful => down > 0 || up > 0 || conflicts > 0 || full;

  /// The Connection log's line: “↓3 ↑1 · 1 conflict copy · 12 notes”.
  String get logText => [
    if (full) 'all again',
    if (down > 0 || up > 0)
      [if (down > 0) '↓$down', if (up > 0) '↑$up'].join(' '),
    if (conflicts > 0)
      '$conflicts conflict ${conflicts == 1 ? 'copy' : 'copies'}',
    '$notes ${notes == 1 ? 'note' : 'notes'}',
  ].join(' · ');
}

/// One sync of the notes with the server (J3, 2487.): download what changed
/// after the cursor, upload what changed here (the server's rows for it come
/// back), and download once more after an upload so the cursor passes it.
/// The phone was paired with another server: everything starts over there
/// ([NotesDatabase.startOver]).
class NotesSync {
  NotesSync({
    required this.db,
    required this.api,
    required this.server,
    DateTime Function()? clock,
  }) : _clock = clock ?? DateTime.now;

  final NotesDatabase db;
  final DelveApi api;

  /// The paired server (its origin keys the cursor).
  final Uri server;
  final DateTime Function() _clock;

  static const int pageLimit = 500;
  static const int uploadLimit = 200;
  static const int maxPages = 50;
  static const int maxUploads = 20;

  Future<NotesSyncReport> run() async {
    final origin = server.origin;
    final known = await db.meta(NotesMetaKeys.server);
    if (known != origin) {
      if (known != null) await db.startOver();
      await db.setMeta(NotesMetaKeys.server, origin);
    }
    final first = await _download();
    var up = 0;
    var conflicts = 0;
    for (var round = 0; round < maxUploads; round++) {
      final folders = await db.pendingFolders(limit: uploadLimit);
      final notes = await db.pendingNotes(limit: uploadLimit);
      if (folders.isEmpty && notes.isEmpty) break;
      final sent = <String, SentRow>{
        for (final f in folders) f.id: SentRow(f.edits),
        for (final n in notes) n.id: SentRow(n.edits, n.body),
      };
      final answer = await api.uploadNotes(
        folders: [for (final f in folders) folderIn(f)],
        notes: [for (final n in notes) noteIn(n)],
      );
      await db.applyUpload(answer, sent);
      up += folders.length + notes.length;
      conflicts += answer.conflicts.length;
      // what was written while it was away waits for the next sync
      if (folders.length < uploadLimit && notes.length < uploadLimit) break;
    }
    if (up > 0) await _download();
    await db.setMeta(
      NotesMetaKeys.syncedAt,
      _clock().toUtc().toIso8601String(),
    );
    final tally = await db.watchTally().first;
    return NotesSyncReport(
      down: first.rows,
      up: up,
      conflicts: conflicts,
      full: first.full,
      notes: tally.notes,
    );
  }

  Future<({int rows, bool full})> _download() async {
    var since = await db.cursor();
    var rows = 0;
    var full = false;
    for (var page = 0; page < maxPages; page++) {
      final changes = await api.notesChanges(since: since, limit: pageLimit);
      final everything = since <= 0 || changes.reset;
      rows += await db.applyChanges(changes, full: everything);
      full |= everything;
      since = changes.seq;
      if (!changes.more) break;
    }
    return (rows: rows, full: full);
  }

  /// A folder as an upload sends it.
  static NoteFolderIn folderIn(NoteFolderRow f) => NoteFolderIn(
    id: f.id,
    name: f.name,
    kind: NoteKind.of(f.kind),
    position: f.position,
    updatedAt: f.updatedAt,
    deleted: f.deleted,
  );

  /// A note as an upload sends it: its body with the server's body revision
  /// it started from (none for a note the server has not seen).
  static NoteIn noteIn(NoteRow n) => NoteIn(
    id: n.id,
    folderId: n.folderId,
    title: n.title,
    body: n.body,
    done: n.done,
    pinned: n.pinned,
    position: n.position,
    createdAt: n.createdAt,
    updatedAt: n.updatedAt,
    trashedAt: n.trashedAt,
    purged: n.purged,
    baseBodyRev: n.rev == null ? null : n.bodyRev,
  );
}
