import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';

import '../api/models/notes.dart';
import 'notes_database.dart';

// The assistant runs in an engine of its own and never opens the notes
// database (2499.: one database, one engine). It and the main app talk
// through two kinds of file in the app's support folder:
//
//   notes-inbox/<id>.json   a note the assistant saved (J6 writes it, the
//                           main app takes it in at the start and on coming
//                           back, then deletes the file)
//   notes-folders.json      the folders for the assistant's pills (the main
//                           app writes it whenever they or their use change)
//
// Both are written to a `.tmp` file first and renamed, so a reader never
// sees half of one.

/// The files' format.
const int kNotesMailboxVersion = 1;

final RegExp _uuid = RegExp(r'^[0-9a-fA-F-]{36}$');

DateTime? _time(Object? v) =>
    v is String ? DateTime.tryParse(v)?.toUtc() : null;

/// A note the assistant saved (`notes-inbox/<id>.json`). [sent]: the
/// assistant also handed it to the server (`POST /api/v1/notes`).
@immutable
class MailboxNote {
  const MailboxNote({
    required this.id,
    required this.body,
    this.title = '',
    this.folderId,
    this.createdAt,
    this.sent = false,
  });

  /// Null for anything that is not one (a stray file, another version).
  static MailboxNote? fromJson(Object? j) {
    if (j is! Map<String, Object?>) return null;
    if (j['v'] != kNotesMailboxVersion) return null;
    final id = j['id'];
    final body = j['body'];
    if (id is! String || !_uuid.hasMatch(id) || body is! String) return null;
    final folder = j['folder_id'];
    final title = j['title'];
    return MailboxNote(
      id: id.toLowerCase(),
      body: body,
      title: title is String ? title : '',
      folderId: folder is String && _uuid.hasMatch(folder)
          ? folder.toLowerCase()
          : null,
      createdAt: _time(j['created_at']),
      sent: j['sent'] == true,
    );
  }

  final String id;
  final String body;
  final String title;
  final String? folderId;
  final DateTime? createdAt;
  final bool sent;

  Map<String, Object?> toJson() => {
    'v': kNotesMailboxVersion,
    'id': id,
    'title': title,
    'body': body,
    'folder_id': folderId,
    'created_at': createdAt?.toUtc().toIso8601String(),
    'sent': sent,
  };
}

/// One of the assistant's folder pills.
@immutable
class FolderPill {
  const FolderPill({
    required this.id,
    required this.name,
    required this.kind,
    this.isDefault = false,
    this.usedAt,
  });

  static FolderPill? fromJson(Object? j) {
    if (j is! Map<String, Object?>) return null;
    final id = j['id'];
    final name = j['name'];
    if (id is! String || name is! String) return null;
    return FolderPill(
      id: id,
      name: name,
      kind: NoteKind.of(j['kind'] as String?),
      isDefault: j['is_default'] == true,
      usedAt: _time(j['used_at']),
    );
  }

  final String id;
  final String name;
  final NoteKind kind;
  final bool isDefault;

  /// When a live note of the folder last changed (null: none).
  final DateTime? usedAt;

  Map<String, Object?> toJson() => {
    'id': id,
    'name': name,
    'kind': kind.wire,
    'is_default': isDefault,
    'used_at': usedAt?.toUtc().toIso8601String(),
  };

  @override
  bool operator ==(Object other) =>
      other is FolderPill &&
      other.id == id &&
      other.name == name &&
      other.kind == kind &&
      other.isDefault == isDefault &&
      other.usedAt == usedAt;

  @override
  int get hashCode => Object.hash(id, name, kind, isDefault, usedAt);
}

/// `notes-folders.json`: the default folder first, then the others by
/// their last use (2497.: the assistant shows the first six).
@immutable
class FolderSnapshot {
  const FolderSnapshot(this.folders);

  /// From the folders and their use: the default one, then the most
  /// recently used, then the rest by their place.
  factory FolderSnapshot.of(List<NoteFolderUse> uses) {
    final sorted = [...uses]
      ..sort((a, b) {
        if (a.folder.isDefault != b.folder.isDefault) {
          return a.folder.isDefault ? -1 : 1;
        }
        final ua = a.usedAt;
        final ub = b.usedAt;
        if (ua != null || ub != null) {
          if (ua == null) return 1;
          if (ub == null) return -1;
          final c = ub.compareTo(ua);
          if (c != 0) return c;
        }
        final p = a.folder.position.compareTo(b.folder.position);
        return p != 0 ? p : a.folder.name.compareTo(b.folder.name);
      });
    return FolderSnapshot([
      for (final u in sorted)
        FolderPill(
          id: u.folder.id,
          name: u.folder.name,
          kind: NoteKind.of(u.folder.kind),
          isDefault: u.folder.isDefault,
          usedAt: u.usedAt?.toUtc(),
        ),
    ]);
  }

  static FolderSnapshot? fromJson(Object? j) {
    if (j is! Map<String, Object?>) return null;
    if (j['v'] != kNotesMailboxVersion) return null;
    final list = j['folders'];
    if (list is! List<Object?>) return null;
    return FolderSnapshot([for (final f in list) ?FolderPill.fromJson(f)]);
  }

  final List<FolderPill> folders;

  Map<String, Object?> toJson() => {
    'v': kNotesMailboxVersion,
    'folders': [for (final f in folders) f.toJson()],
  };

  @override
  bool operator ==(Object other) =>
      other is FolderSnapshot && listEquals(other.folders, folders);

  @override
  int get hashCode => Object.hashAll(folders);
}

/// The two kinds of file. Tests use [MemoryNotesMailbox].
abstract interface class NotesMailbox {
  /// The notes waiting, oldest first. A file that is not one is deleted.
  Future<List<MailboxNote>> inbox();

  /// Done with note [id]: its file goes.
  Future<void> remove(String id);

  /// The assistant's side (J6): one note for the main app.
  Future<void> put(MailboxNote note);

  Future<void> writeFolders(FolderSnapshot snapshot);

  /// The assistant's side (J6); null before the main app wrote one.
  Future<FolderSnapshot?> readFolders();
}

/// The files in the app's support folder (the same folder for the main app
/// and the assistant: one app, one process).
class FileNotesMailbox implements NotesMailbox {
  FileNotesMailbox([Future<Directory> Function()? base])
    : _base = base ?? getApplicationSupportDirectory;

  final Future<Directory> Function() _base;

  static const inboxFolder = 'notes-inbox';
  static const foldersFile = 'notes-folders.json';

  Future<Directory> _inbox() async =>
      Directory('${(await _base()).path}/$inboxFolder');

  static Future<void> _write(File file, String text) async {
    await file.parent.create(recursive: true);
    final tmp = File('${file.path}.tmp');
    await tmp.writeAsString(text, flush: true);
    await tmp.rename(file.path);
  }

  @override
  Future<List<MailboxNote>> inbox() async {
    final dir = await _inbox();
    if (!await dir.exists()) return const [];
    final notes = <MailboxNote>[];
    await for (final entry in dir.list()) {
      if (entry is! File || !entry.path.endsWith('.json')) continue;
      MailboxNote? note;
      try {
        note = MailboxNote.fromJson(jsonDecode(await entry.readAsString()));
      } on Object {
        note = null;
      }
      if (note == null) {
        try {
          await entry.delete();
        } on FileSystemException {
          // gone already
        }
        continue;
      }
      notes.add(note);
    }
    notes.sort(
      (a, b) => (a.createdAt ?? DateTime.utc(2000)).compareTo(
        b.createdAt ?? DateTime.utc(2000),
      ),
    );
    return notes;
  }

  @override
  Future<void> remove(String id) async {
    if (!_uuid.hasMatch(id)) return;
    final file = File('${(await _inbox()).path}/$id.json');
    try {
      await file.delete();
    } on FileSystemException {
      // gone already
    }
  }

  @override
  Future<void> put(MailboxNote note) async {
    if (!_uuid.hasMatch(note.id)) throw ArgumentError.value(note.id, 'id');
    await _write(
      File('${(await _inbox()).path}/${note.id}.json'),
      jsonEncode(note.toJson()),
    );
  }

  @override
  Future<void> writeFolders(FolderSnapshot snapshot) async {
    await _write(
      File('${(await _base()).path}/$foldersFile'),
      jsonEncode(snapshot.toJson()),
    );
  }

  @override
  Future<FolderSnapshot?> readFolders() async {
    final file = File('${(await _base()).path}/$foldersFile');
    try {
      return FolderSnapshot.fromJson(jsonDecode(await file.readAsString()));
    } on Object {
      return null;
    }
  }
}

/// The mailbox in memory (tests).
class MemoryNotesMailbox implements NotesMailbox {
  final Map<String, MailboxNote> notes = {};
  FolderSnapshot? folders;
  int folderWrites = 0;

  @override
  Future<List<MailboxNote>> inbox() async => [...notes.values]
    ..sort(
      (a, b) => (a.createdAt ?? DateTime.utc(2000)).compareTo(
        b.createdAt ?? DateTime.utc(2000),
      ),
    );

  @override
  Future<void> remove(String id) async {
    notes.remove(id);
  }

  @override
  Future<void> put(MailboxNote note) async {
    notes[note.id] = note;
  }

  @override
  Future<void> writeFolders(FolderSnapshot snapshot) async {
    folders = snapshot;
    folderWrites++;
  }

  @override
  Future<FolderSnapshot?> readFolders() async => folders;
}
