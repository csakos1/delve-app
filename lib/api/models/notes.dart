import 'package:flutter/foundation.dart';

// Notes (J1, API 35): the wire shapes of `GET` / `POST /api/v1/notes/changes`,
// `POST /api/v1/notes` and `GET /api/v1/notes/folders`. The phone keeps its
// own copy (lib/notes/); these only cross the wire.

/// The default folder's id – the same on every client and on the server.
const String kDefaultNoteFolderId = '00000000-0000-0000-0000-000000000001';

/// The default folder's name until someone renames it.
const String kDefaultNoteFolderName = 'Notes';

/// What a folder holds: plain notes, or tasks (every note can be ticked).
enum NoteKind {
  notes,
  checklist;

  String get wire => name;

  /// An unknown kind is a plain folder.
  static NoteKind of(String? wire) =>
      wire == 'checklist' ? NoteKind.checklist : NoteKind.notes;
}

DateTime? _time(Object? v) =>
    v is String ? DateTime.tryParse(v)?.toUtc() : null;

String? _iso(DateTime? t) => t?.toUtc().toIso8601String();

String _str(Map<String, Object?> j, String k) => switch (j[k]) {
  final String s => s,
  _ => '',
};

int _int(Map<String, Object?> j, String k) => switch (j[k]) {
  final int i => i,
  final num n => n.toInt(),
  _ => 0,
};

bool _bool(Map<String, Object?> j, String k) => j[k] == true;

List<Map<String, Object?>> _list(Map<String, Object?> j, String k) => [
  for (final e in (j[k] as List<Object?>?) ?? const <Object?>[])
    if (e is Map<String, Object?>) e,
];

/// `note_folder`: a folder as the server has it; [deleted]: a tombstone.
@immutable
class NoteFolderWire {
  const NoteFolderWire({
    required this.id,
    required this.name,
    this.kind = NoteKind.notes,
    this.position = 0,
    this.isDefault = false,
    this.rev = 1,
    this.seq = 0,
    this.updatedAt,
    this.by = '',
    this.deleted = false,
  });

  factory NoteFolderWire.fromJson(Map<String, Object?> j) => NoteFolderWire(
    id: _str(j, 'id'),
    name: _str(j, 'name'),
    kind: NoteKind.of(j['kind'] as String?),
    position: _int(j, 'position'),
    isDefault: _bool(j, 'is_default'),
    rev: _int(j, 'rev'),
    seq: _int(j, 'seq'),
    updatedAt: _time(j['updated_at']),
    by: _str(j, 'by'),
    deleted: _bool(j, 'deleted'),
  );

  final String id;
  final String name;
  final NoteKind kind;
  final int position;
  final bool isDefault;
  final int rev;
  final int seq;
  final DateTime? updatedAt;

  /// Who changed it last: a device's name, `agent` or `cleanup`.
  final String by;
  final bool deleted;

  Map<String, Object?> toJson() => {
    'id': id,
    'name': name,
    'kind': kind.wire,
    'position': position,
    'is_default': isDefault,
    'rev': rev,
    'seq': seq,
    'updated_at': _iso(updatedAt),
    'by': by,
    'deleted': deleted,
  };
}

/// `note`: a note as the server has it. [body] is a Markdown subset (a
/// `- [ ] ` / `- [x] ` line is an item); [trashedAt]: in the Trash;
/// [purged]: gone for good (title and body empty).
@immutable
class NoteWire {
  const NoteWire({
    required this.id,
    required this.folderId,
    this.title = '',
    this.body = '',
    this.done = false,
    this.pinned = false,
    this.position = 0,
    this.rev = 1,
    this.bodyRev = 1,
    this.seq = 0,
    this.createdAt,
    this.updatedAt,
    this.by = '',
    this.trashedAt,
    this.purged = false,
  });

  factory NoteWire.fromJson(Map<String, Object?> j) => NoteWire(
    id: _str(j, 'id'),
    folderId: _str(j, 'folder_id'),
    title: _str(j, 'title'),
    body: _str(j, 'body'),
    done: _bool(j, 'done'),
    pinned: _bool(j, 'pinned'),
    position: _int(j, 'position'),
    rev: _int(j, 'rev'),
    bodyRev: _int(j, 'body_rev'),
    seq: _int(j, 'seq'),
    createdAt: _time(j['created_at']),
    updatedAt: _time(j['updated_at']),
    by: _str(j, 'by'),
    trashedAt: _time(j['trashed_at']),
    purged: _bool(j, 'purged'),
  );

  final String id;
  final String folderId;
  final String title;
  final String body;

  /// A task's tick (a checklist folder's note).
  final bool done;
  final bool pinned;
  final int position;
  final int rev;

  /// The body's own revision: an upload says which one its body started
  /// from ([NoteIn.baseBodyRev]).
  final int bodyRev;
  final int seq;
  final DateTime? createdAt;
  final DateTime? updatedAt;
  final String by;
  final DateTime? trashedAt;
  final bool purged;

  Map<String, Object?> toJson() => {
    'id': id,
    'folder_id': folderId,
    'title': title,
    'body': body,
    'done': done,
    'pinned': pinned,
    'position': position,
    'rev': rev,
    'body_rev': bodyRev,
    'seq': seq,
    'created_at': _iso(createdAt),
    'updated_at': _iso(updatedAt),
    'by': by,
    'trashed_at': _iso(trashedAt),
    'purged': purged,
  };
}

/// `note_folder_stat`: a live folder with how many live notes it holds and
/// what is open in it (a checklist folder's tasks not done, a notes
/// folder's unchecked items).
@immutable
class NoteFolderStat {
  const NoteFolderStat({
    required this.folder,
    required this.notes,
    required this.open,
  });

  factory NoteFolderStat.fromJson(Map<String, Object?> j) => NoteFolderStat(
    folder: NoteFolderWire.fromJson(j),
    notes: _int(j, 'notes'),
    open: _int(j, 'open'),
  );

  final NoteFolderWire folder;
  final int notes;
  final int open;

  Map<String, Object?> toJson() => {
    ...folder.toJson(),
    'notes': notes,
    'open': open,
  };
}

/// `notes_changes`: what changed after a cursor. [seq]: the cursor for the
/// next call; [more]: call again at once; [reset]: the cursor was too old –
/// this is everything, drop what is not in it.
@immutable
class NotesChanges {
  const NotesChanges({
    this.folders = const [],
    this.notes = const [],
    this.seq = 0,
    this.more = false,
    this.reset = false,
  });

  factory NotesChanges.fromJson(Map<String, Object?> j) => NotesChanges(
    folders: [for (final f in _list(j, 'folders')) NoteFolderWire.fromJson(f)],
    notes: [for (final n in _list(j, 'notes')) NoteWire.fromJson(n)],
    seq: _int(j, 'seq'),
    more: _bool(j, 'more'),
    reset: _bool(j, 'reset'),
  );

  final List<NoteFolderWire> folders;
  final List<NoteWire> notes;
  final int seq;
  final bool more;
  final bool reset;

  Map<String, Object?> toJson() => {
    'folders': [for (final f in folders) f.toJson()],
    'notes': [for (final n in notes) n.toJson()],
    'seq': seq,
    'more': more,
    'reset': reset,
  };
}

/// `notes_upload`: the server's rows for what was uploaded, conflict copies
/// among the notes ([conflicts]: their ids); [seq]: the last change.
@immutable
class NotesUpload {
  const NotesUpload({
    this.folders = const [],
    this.notes = const [],
    this.conflicts = const [],
    this.seq = 0,
  });

  factory NotesUpload.fromJson(Map<String, Object?> j) => NotesUpload(
    folders: [for (final f in _list(j, 'folders')) NoteFolderWire.fromJson(f)],
    notes: [for (final n in _list(j, 'notes')) NoteWire.fromJson(n)],
    conflicts: [
      for (final c in (j['conflicts'] as List<Object?>?) ?? const <Object?>[])
        if (c is String) c,
    ],
    seq: _int(j, 'seq'),
  );

  final List<NoteFolderWire> folders;
  final List<NoteWire> notes;
  final List<String> conflicts;
  final int seq;

  Map<String, Object?> toJson() => {
    'folders': [for (final f in folders) f.toJson()],
    'notes': [for (final n in notes) n.toJson()],
    'conflicts': conflicts,
    'seq': seq,
  };
}

/// `notes_folders`: the live folders, the default one first.
@immutable
class NotesFolders {
  const NotesFolders({this.folders = const [], this.seq = 0, this.updatedAt});

  factory NotesFolders.fromJson(Map<String, Object?> j) => NotesFolders(
    folders: [for (final f in _list(j, 'data')) NoteFolderStat.fromJson(f)],
    seq: _int(j, 'seq'),
    updatedAt: _time(j['updated_at']),
  );

  final List<NoteFolderStat> folders;
  final int seq;
  final DateTime? updatedAt;

  Map<String, Object?> toJson() => {
    'data': [for (final f in folders) f.toJson()],
    'seq': seq,
    'updated_at': _iso(updatedAt),
  };
}

/// `note_folder_in`: a folder this phone changed (an upload).
@immutable
class NoteFolderIn {
  const NoteFolderIn({
    required this.id,
    required this.name,
    required this.kind,
    required this.position,
    required this.updatedAt,
    this.deleted = false,
  });

  factory NoteFolderIn.fromJson(Map<String, Object?> j) => NoteFolderIn(
    id: _str(j, 'id'),
    name: _str(j, 'name'),
    kind: NoteKind.of(j['kind'] as String?),
    position: _int(j, 'position'),
    updatedAt: _time(j['updated_at']) ?? DateTime.utc(2000),
    deleted: _bool(j, 'deleted'),
  );

  final String id;
  final String name;
  final NoteKind kind;
  final int position;
  final DateTime updatedAt;
  final bool deleted;

  Map<String, Object?> toJson() => {
    'id': id,
    'name': name,
    'kind': kind.wire,
    'position': position,
    'updated_at': _iso(updatedAt),
    'deleted': deleted,
  };
}

/// `note_in`: a note this phone changed (an upload). [baseBodyRev]: the
/// server's body revision this body started from; null for a note the
/// server has not seen.
@immutable
class NoteIn {
  const NoteIn({
    required this.id,
    required this.folderId,
    required this.title,
    required this.body,
    required this.done,
    required this.pinned,
    required this.position,
    required this.createdAt,
    required this.updatedAt,
    this.trashedAt,
    this.purged = false,
    this.baseBodyRev,
  });

  factory NoteIn.fromJson(Map<String, Object?> j) => NoteIn(
    id: _str(j, 'id'),
    folderId: _str(j, 'folder_id'),
    title: _str(j, 'title'),
    body: _str(j, 'body'),
    done: _bool(j, 'done'),
    pinned: _bool(j, 'pinned'),
    position: _int(j, 'position'),
    createdAt: _time(j['created_at']) ?? DateTime.utc(2000),
    updatedAt: _time(j['updated_at']) ?? DateTime.utc(2000),
    trashedAt: _time(j['trashed_at']),
    purged: _bool(j, 'purged'),
    baseBodyRev: switch (j['base_body_rev']) {
      final int i => i,
      _ => null,
    },
  );

  final String id;
  final String folderId;
  final String title;
  final String body;
  final bool done;
  final bool pinned;
  final int position;
  final DateTime createdAt;
  final DateTime updatedAt;
  final DateTime? trashedAt;
  final bool purged;
  final int? baseBodyRev;

  Map<String, Object?> toJson() => {
    'id': id,
    'folder_id': folderId,
    'title': title,
    'body': body,
    'done': done,
    'pinned': pinned,
    'position': position,
    'created_at': _iso(createdAt),
    'updated_at': _iso(updatedAt),
    'trashed_at': _iso(trashedAt),
    'purged': purged,
    'base_body_rev': baseBodyRev,
  };
}

/// `note_new`: one note made in one call (the assistant, J6) – idempotent
/// by [id]; no [folderId] (or an unknown one): the default folder.
@immutable
class NoteNew {
  const NoteNew({
    required this.id,
    required this.body,
    this.title = '',
    this.folderId,
    this.createdAt,
  });

  factory NoteNew.fromJson(Map<String, Object?> j) => NoteNew(
    id: _str(j, 'id'),
    body: _str(j, 'body'),
    title: _str(j, 'title'),
    folderId: j['folder_id'] as String?,
    createdAt: _time(j['created_at']),
  );

  final String id;
  final String body;
  final String title;
  final String? folderId;
  final DateTime? createdAt;

  Map<String, Object?> toJson() => {
    'id': id,
    'body': body,
    'title': title,
    'folder_id': folderId,
    'created_at': _iso(createdAt),
  };
}
