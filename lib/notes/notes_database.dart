import 'package:drift/drift.dart';
import 'package:drift_flutter/drift_flutter.dart';
import 'package:flutter/foundation.dart';

import '../api/models/notes.dart';
import '../data/db/db_location.dart';
import 'notes_tables.dart';

export 'notes_tables.dart';

part 'notes_database.g.dart';

/// The notes' own file (J3, 2486.): the phone works with its notes without
/// the computer. The sync (notes_sync.dart) brings the server's rows in with
/// [applyChanges] and [applyUpload]; the repository (notes_repository.dart)
/// writes the local changes.
@DriftDatabase(tables: [NoteFolders, Notes, NotesMeta])
class NotesDatabase extends _$NotesDatabase {
  NotesDatabase([QueryExecutor? executor])
    : super(
        executor ??
            driftDatabase(name: fileName, native: databaseOptions(fileName)),
      );

  static const fileName = 'delve_notes';

  /// The default folder before the server has said anything of it.
  static final DateTime defaultFolderTime = DateTime.utc(2000);

  /// 1: J3.
  @override
  int get schemaVersion => 1;

  @override
  MigrationStrategy get migration => MigrationStrategy(
    onCreate: (m) => m.createAll(),
    beforeOpen: (details) async {
      // the default folder is there from the start, on every client (J1
      // 2544.)
      await into(noteFolders).insert(
        NoteFoldersCompanion.insert(
          id: kDefaultNoteFolderId,
          name: kDefaultNoteFolderName,
          isDefault: const Value(true),
          updatedAt: defaultFolderTime,
        ),
        mode: InsertMode.insertOrIgnore,
      );
    },
  );

  // ---- reading

  Future<NoteFolderRow?> folder(String id) =>
      (select(noteFolders)..where((t) => t.id.equals(id))).getSingleOrNull();

  Future<NoteRow?> note(String id) =>
      (select(notes)..where((t) => t.id.equals(id))).getSingleOrNull();

  Stream<NoteRow?> watchNote(String id) =>
      (select(notes)..where((t) => t.id.equals(id))).watchSingleOrNull();

  /// The live folders in their order (J4b: the folder manager orders them,
  /// the default one too – it is first until moved), then by name.
  Stream<List<NoteFolderRow>> watchFolders() =>
      (select(noteFolders)
            ..where((t) => t.deleted.equals(false))
            ..orderBy([
              (t) => OrderingTerm.asc(t.position),
              (t) => OrderingTerm.desc(t.isDefault),
              (t) => OrderingTerm.asc(t.name),
            ]))
          .watch();

  /// The live notes (not in the Trash), the newest change first.
  Stream<List<NoteRow>> watchLiveNotes() =>
      (select(notes)
            ..where((t) => t.trashedAt.isNull() & t.purged.equals(false))
            ..orderBy([
              (t) => OrderingTerm.desc(t.updatedAt),
              (t) => OrderingTerm.desc(t.id),
            ]))
          .watch();

  /// The live notes now, the newest change first (J8b: the hand-made
  /// order's writes).
  Future<List<NoteRow>> liveNotesNow() =>
      (select(notes)
            ..where((t) => t.trashedAt.isNull() & t.purged.equals(false))
            ..orderBy([
              (t) => OrderingTerm.desc(t.updatedAt),
              (t) => OrderingTerm.desc(t.id),
            ]))
          .get();

  /// J8b: the first place in the hand-made order among the live notes that
  /// have one (position 0: none) – null when none has.
  Future<int?> firstPlace() async {
    final first = notes.position.min();
    final q = selectOnly(notes)
      ..addColumns([first])
      ..where(
        notes.trashedAt.isNull() &
            notes.purged.equals(false) &
            notes.position.equals(0).not(),
      );
    return (await q.getSingle()).read(first);
  }

  /// The notes in the Trash, the last one thrown away first.
  Stream<List<NoteRow>> watchTrash() =>
      (select(notes)
            ..where((t) => t.trashedAt.isNotNull() & t.purged.equals(false))
            ..orderBy([
              (t) => OrderingTerm.desc(t.trashedAt),
              (t) => OrderingTerm.desc(t.id),
            ]))
          .watch();

  /// How many live notes there are and how many rows wait for an upload
  /// (Settings → Notes).
  Stream<NotesTally> watchTally() =>
      customSelect(
        'SELECT '
        '(SELECT COUNT(*) FROM notes '
        'WHERE trashed_at IS NULL AND purged = 0) AS live, '
        '(SELECT COUNT(*) FROM notes WHERE pending > 0) + '
        '(SELECT COUNT(*) FROM note_folders WHERE pending > 0) AS waiting',
        readsFrom: {notes, noteFolders},
      ).watchSingle().map(
        (r) => NotesTally(
          notes: r.read<int>('live'),
          waiting: r.read<int>('waiting'),
        ),
      );

  /// The live folders with when a live note of theirs last changed (the
  /// assistant's folder pills, `notes-folders.json`).
  Stream<List<NoteFolderUse>> watchFolderUse() {
    final f = noteFolders;
    final n = notes;
    final used = n.updatedAt.max();
    final q =
        select(f).join([
            leftOuterJoin(
              n,
              n.folderId.equalsExp(f.id) &
                  n.trashedAt.isNull() &
                  n.purged.equals(false),
            ),
          ])
          ..where(f.deleted.equals(false))
          ..addColumns([used])
          ..groupBy([f.id]);
    return q.watch().map(
      (rows) => [
        for (final r in rows)
          NoteFolderUse(folder: r.readTable(f), usedAt: r.read(used)),
      ],
    );
  }

  /// Rows changed here, waiting for an upload.
  Future<List<NoteFolderRow>> pendingFolders({int limit = 200}) =>
      (select(noteFolders)
            ..where((t) => t.pending.isBiggerThanValue(0))
            ..orderBy([(t) => OrderingTerm.asc(t.updatedAt)])
            ..limit(limit))
          .get();

  Future<List<NoteRow>> pendingNotes({int limit = 200}) =>
      (select(notes)
            ..where((t) => t.pending.isBiggerThanValue(0))
            ..orderBy([(t) => OrderingTerm.asc(t.updatedAt)])
            ..limit(limit))
          .get();

  // ---- the server's rows

  /// A download: the server's rows win over rows with nothing pending; on a
  /// row changed here only the fields not changed here are taken (the upload
  /// decides the rest). [full]: everything the server has (a first download
  /// or `reset`) – rows not in it, with nothing pending, go. The cursor
  /// moves to the answer's `seq` with them. Returns how many rows came or
  /// went.
  Future<int> applyChanges(NotesChanges changes, {required bool full}) =>
      transaction(() async {
        var n = 0;
        for (final f in changes.folders) {
          n += await _takeFolder(f);
        }
        for (final note in changes.notes) {
          n += await _takeNote(note);
        }
        if (full) n += await _prune(changes);
        await _rehome();
        await setMeta(NotesMetaKeys.cursor, '${changes.seq}');
        return n;
      });

  /// An upload's answer: the rows sent take the server's values unless they
  /// changed while it was away ([sent]: their [NoteRow.edits] and body then);
  /// conflict copies come in as new notes.
  Future<void> applyUpload(NotesUpload answer, Map<String, SentRow> sent) =>
      transaction(() async {
        for (final f in answer.folders) {
          await _takeFolder(f, sent: sent[f.id]);
        }
        for (final note in answer.notes) {
          await _takeNote(note, sent: sent[note.id]);
        }
        await _rehome();
      });

  /// What stays pending on a row: on a download all of it; on an upload's
  /// answer nothing, unless it was written to meanwhile.
  static int _kept(int pending, int edits, SentRow? sent, bool upload) =>
      !upload || sent == null || edits != sent.edits ? pending : 0;

  Future<int> _takeFolder(NoteFolderWire w, {SentRow? sent}) async {
    final local = await folder(w.id);
    if (w.deleted) {
      // a folder the server deleted stays deleted; its notes are in the
      // default folder there (they come too), here [_rehome] moves them
      if (local == null || local.isDefault) return 0;
      await (delete(noteFolders)..where((t) => t.id.equals(w.id))).go();
      return 1;
    }
    if (local == null) {
      await into(noteFolders).insert(_folderFrom(w));
      return 1;
    }
    final keep = _kept(local.pending, local.edits, sent, sent != null);
    bool mine(int field) => keep & field != 0;
    await (update(noteFolders)..where((t) => t.id.equals(w.id))).write(
      NoteFoldersCompanion(
        name: Value(mine(FolderFields.name) ? local.name : w.name),
        kind: Value(mine(FolderFields.kind) ? local.kind : w.kind.wire),
        position: Value(
          mine(FolderFields.position) ? local.position : w.position,
        ),
        isDefault: Value(local.isDefault || w.isDefault),
        rev: Value(w.rev),
        seq: Value(w.seq),
        updatedAt: Value(
          keep != 0 ? local.updatedAt : (w.updatedAt ?? local.updatedAt),
        ),
        updatedBy: Value(keep != 0 ? local.updatedBy : w.by),
        deleted: Value(mine(FolderFields.deleted) && local.deleted),
        pending: Value(keep),
      ),
    );
    return 1;
  }

  Future<int> _takeNote(NoteWire w, {SentRow? sent}) async {
    final local = await note(w.id);
    if (w.purged) {
      if (local == null) return 0;
      await (delete(notes)..where((t) => t.id.equals(w.id))).go();
      return 1;
    }
    if (local == null) {
      await into(notes).insert(_noteFrom(w));
      return 1;
    }
    final keep = _kept(local.pending, local.edits, sent, sent != null);
    bool mine(int field) => keep & field != 0;
    if (mine(NoteFields.purge)) {
      // deleted for good here: the upload says so
      await (update(notes)..where((t) => t.id.equals(w.id))).write(
        NotesCompanion(rev: Value(w.rev), seq: Value(w.seq)),
      );
      return 0;
    }
    final String body;
    final int? bodyRev;
    if (mine(NoteFields.body)) {
      body = local.body;
      // the body sent was taken: what was written since starts from it
      bodyRev = sent != null && sent.body == w.body ? w.bodyRev : local.bodyRev;
    } else {
      body = w.body;
      bodyRev = w.bodyRev;
    }
    await (update(notes)..where((t) => t.id.equals(w.id))).write(
      NotesCompanion(
        folderId: Value(mine(NoteFields.folder) ? local.folderId : w.folderId),
        title: Value(mine(NoteFields.title) ? local.title : w.title),
        body: Value(body),
        done: Value(mine(NoteFields.done) ? local.done : w.done),
        pinned: Value(mine(NoteFields.pinned) ? local.pinned : w.pinned),
        position: Value(
          mine(NoteFields.position) ? local.position : w.position,
        ),
        rev: Value(w.rev),
        bodyRev: Value(bodyRev),
        seq: Value(w.seq),
        createdAt: Value(w.createdAt ?? local.createdAt),
        updatedAt: Value(
          keep != 0 ? local.updatedAt : (w.updatedAt ?? local.updatedAt),
        ),
        updatedBy: Value(keep != 0 ? local.updatedBy : w.by),
        trashedAt: Value(
          mine(NoteFields.trash) ? local.trashedAt : w.trashedAt,
        ),
        pending: Value(keep),
      ),
    );
    return 1;
  }

  /// Everything the server has came: what is not in it went there.
  Future<int> _prune(NotesChanges changes) async {
    final folderIds = {for (final f in changes.folders) f.id};
    final noteIds = {for (final n in changes.notes) n.id};
    final goneNotes = [
      for (final r in await (select(
        notes,
      )..where((t) => t.pending.equals(0))).get())
        if (!noteIds.contains(r.id)) r.id,
    ];
    final goneFolders = [
      for (final r in await (select(
        noteFolders,
      )..where((t) => t.pending.equals(0) & t.isDefault.equals(false))).get())
        if (!folderIds.contains(r.id)) r.id,
    ];
    for (var i = 0; i < goneNotes.length; i += 500) {
      final part = goneNotes.sublist(i, (i + 500).clamp(0, goneNotes.length));
      await (delete(notes)..where((t) => t.id.isIn(part))).go();
    }
    for (var i = 0; i < goneFolders.length; i += 500) {
      final part = goneFolders.sublist(
        i,
        (i + 500).clamp(0, goneFolders.length),
      );
      await (delete(noteFolders)..where((t) => t.id.isIn(part))).go();
    }
    return goneNotes.length + goneFolders.length;
  }

  /// Notes whose folder is gone go to the default folder (as the server
  /// moved them); what is pending on them stays.
  Future<void> _rehome() async {
    final ids = selectOnly(noteFolders)..addColumns([noteFolders.id]);
    await (update(notes)..where((t) => t.folderId.isNotInQuery(ids))).write(
      const NotesCompanion(folderId: Value(kDefaultNoteFolderId)),
    );
  }

  static NoteFoldersCompanion _folderFrom(NoteFolderWire w) =>
      NoteFoldersCompanion.insert(
        id: w.id,
        name: w.name,
        kind: Value(w.kind.wire),
        position: Value(w.position),
        isDefault: Value(w.isDefault),
        rev: Value(w.rev),
        seq: Value(w.seq),
        updatedAt: w.updatedAt ?? defaultFolderTime,
        updatedBy: Value(w.by),
      );

  static NotesCompanion _noteFrom(NoteWire w) {
    final now = DateTime.now().toUtc();
    return NotesCompanion.insert(
      id: w.id,
      folderId: w.folderId,
      title: Value(w.title),
      body: Value(w.body),
      done: Value(w.done),
      pinned: Value(w.pinned),
      position: Value(w.position),
      rev: Value(w.rev),
      bodyRev: Value(w.bodyRev),
      seq: Value(w.seq),
      createdAt: w.createdAt ?? w.updatedAt ?? now,
      updatedAt: w.updatedAt ?? now,
      updatedBy: Value(w.by),
      trashedAt: Value(w.trashedAt),
    );
  }

  // ---- another server

  /// The phone was paired with another server: its notes are new there.
  /// Everything is pending again, nothing has a server revision; what was
  /// deleted here and not yet uploaded simply goes.
  Future<void> startOver() => transaction(() async {
    await (delete(notes)..where((t) => t.purged.equals(true))).go();
    await (delete(
      noteFolders,
    )..where((t) => t.deleted.equals(true) & t.isDefault.equals(false))).go();
    await update(notes).write(
      const NotesCompanion(
        rev: Value(null),
        bodyRev: Value(null),
        seq: Value(null),
        pending: Value(NoteFields.all),
      ),
    );
    await update(noteFolders).write(
      const NoteFoldersCompanion(
        rev: Value(null),
        seq: Value(null),
        pending: Value(FolderFields.all),
      ),
    );
    await setMeta(NotesMetaKeys.cursor, null);
  });

  // ---- meta

  Future<String?> meta(String key) async => (await (select(
    notesMeta,
  )..where((t) => t.key.equals(key))).getSingleOrNull())?.value;

  Stream<String?> watchMeta(String key) => (select(
    notesMeta,
  )..where((t) => t.key.equals(key))).watchSingleOrNull().map((r) => r?.value);

  Future<void> setMeta(String key, String? value) => value == null
      ? (delete(notesMeta)..where((t) => t.key.equals(key))).go()
      : into(notesMeta).insertOnConflictUpdate(
          NotesMetaCompanion.insert(key: key, value: value),
        );

  /// The download cursor (0: nothing downloaded yet).
  Future<int> cursor() async =>
      int.tryParse(await meta(NotesMetaKeys.cursor) ?? '') ?? 0;
}

/// Keys of [NotesMeta].
abstract final class NotesMetaKeys {
  /// The last `seq` downloaded.
  static const cursor = 'cursor';

  /// The server the cursor belongs to (its origin).
  static const server = 'server';

  /// When the last sync went through (ISO 8601, UTC).
  static const syncedAt = 'synced_at';
}

/// A row as an upload sent it: its local writes then, and its body.
@immutable
class SentRow {
  const SentRow(this.edits, [this.body]);
  final int edits;
  final String? body;
}

/// Settings → Notes: live notes, rows waiting for an upload.
@immutable
class NotesTally {
  const NotesTally({this.notes = 0, this.waiting = 0});
  final int notes;
  final int waiting;

  @override
  bool operator ==(Object other) =>
      other is NotesTally && other.notes == notes && other.waiting == waiting;

  @override
  int get hashCode => Object.hash(notes, waiting);
}

/// A live folder and when a live note of it last changed.
@immutable
class NoteFolderUse {
  const NoteFolderUse({required this.folder, this.usedAt});
  final NoteFolderRow folder;
  final DateTime? usedAt;
}
