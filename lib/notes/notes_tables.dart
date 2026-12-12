import 'package:drift/drift.dart';

// Notes (J3) live in their own database file, `delve_notes`: the phone keeps
// them and works with them without the computer; the backend is where the
// copies of the phone, the desktop app and the agent meet (J1). Unpairing and
// a refused token leave them alone, like the General chats.
//
// A row is the server's as last seen plus what was changed here and not yet
// uploaded: [pending] says which fields (a bitmask, [NoteFields] /
// [FolderFields]); 0: nothing to upload. [edits] counts the local writes, so
// an upload's answer can tell whether the row changed while it was away.

/// The fields of a note a local write can change ([Notes.pending]).
abstract final class NoteFields {
  static const int folder = 1;
  static const int title = 2;
  static const int done = 4;
  static const int pinned = 8;
  static const int position = 16;
  static const int trash = 32;
  static const int body = 64;
  static const int purge = 128;

  /// A note the server has not seen: everything.
  static const int all = 255;
}

/// The fields of a folder a local write can change ([NoteFolders.pending]).
abstract final class FolderFields {
  static const int name = 1;
  static const int kind = 2;
  static const int position = 4;
  static const int deleted = 8;

  /// A folder the server has not seen: everything.
  static const int all = 15;
}

@DataClassName('NoteFolderRow')
class NoteFolders extends Table {
  TextColumn get id => text()(); // uuid (v7 when made here)
  TextColumn get name => text()();

  /// `notes` or `checklist` (every note of it is a task).
  TextColumn get kind => text().withDefault(const Constant('notes'))();
  IntColumn get position => integer().withDefault(const Constant(0))();

  /// The one folder every client knows (`kDefaultNoteFolderId`): renamed,
  /// never deleted.
  BoolColumn get isDefault => boolean().withDefault(const Constant(false))();

  /// The server's revision and sequence number; null: the server has not
  /// seen it yet.
  IntColumn get rev => integer().nullable()();
  IntColumn get seq => integer().nullable()();
  DateTimeColumn get updatedAt => dateTime()();

  /// Who changed it last (a device's name, `agent`, `cleanup`; empty: here,
  /// not yet uploaded).
  TextColumn get updatedBy => text().withDefault(const Constant(''))();

  /// Deleted here and not yet uploaded (the server's tombstones are not
  /// kept).
  BoolColumn get deleted => boolean().withDefault(const Constant(false))();

  /// [FolderFields] changed here; 0: nothing to upload.
  IntColumn get pending => integer().withDefault(const Constant(0))();

  /// Local writes so far.
  IntColumn get edits => integer().withDefault(const Constant(0))();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

@DataClassName('NoteRow')
@TableIndex(name: 'notes_by_folder', columns: {#folderId})
class Notes extends Table {
  TextColumn get id => text()(); // uuid (v7 when made here)
  TextColumn get folderId => text()();
  TextColumn get title => text().withDefault(const Constant(''))();

  /// A Markdown subset: a `- [ ] ` / `- [x] ` line is an item.
  TextColumn get body => text().withDefault(const Constant(''))();

  /// A task's tick (in a checklist folder).
  BoolColumn get done => boolean().withDefault(const Constant(false))();
  BoolColumn get pinned => boolean().withDefault(const Constant(false))();
  IntColumn get position => integer().withDefault(const Constant(0))();

  /// The server's revision; null: the server has not seen it yet.
  IntColumn get rev => integer().nullable()();

  /// The server's body revision this body started from (an upload's
  /// `base_body_rev`); null: the server has not seen it.
  IntColumn get bodyRev => integer().nullable()();
  IntColumn get seq => integer().nullable()();
  DateTimeColumn get createdAt => dateTime()();
  DateTimeColumn get updatedAt => dateTime()();
  TextColumn get updatedBy => text().withDefault(const Constant(''))();

  /// In the Trash since then.
  DateTimeColumn get trashedAt => dateTime().nullable()();

  /// Deleted for good here, not yet uploaded (title and body are empty).
  BoolColumn get purged => boolean().withDefault(const Constant(false))();

  /// [NoteFields] changed here; 0: nothing to upload.
  IntColumn get pending => integer().withDefault(const Constant(0))();

  /// Local writes so far.
  IntColumn get edits => integer().withDefault(const Constant(0))();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

/// Small values: the sync cursor, the server it belongs to, the last sync.
@DataClassName('NotesMetaRow')
class NotesMeta extends Table {
  TextColumn get key => text()();
  TextColumn get value => text()();

  @override
  Set<Column<Object>> get primaryKey => {key};
}
