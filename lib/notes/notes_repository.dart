import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;

import 'package:drift/drift.dart';
import 'package:uuid/uuid.dart';

import '../api/models/notes.dart';
import 'note_text.dart' show byHand, byNewestMade;
import 'notes_database.dart';
import 'notes_mailbox.dart';

/// A note's body may be this long (J1: the server refuses more).
const int kNoteBodyMaxBytes = 100 * 1024;

/// A folder's name, a note's title: the server's limits (characters).
const int kNoteFolderNameMax = 80;
const int kNoteTitleMax = 200;

/// The body is longer than [kNoteBodyMaxBytes].
class NoteTooLarge implements Exception {
  const NoteTooLarge();

  @override
  String toString() => 'NoteTooLarge';
}

/// A folder needs a name.
class NoteFolderNameEmpty implements Exception {
  const NoteFolderNameEmpty();

  @override
  String toString() => 'NoteFolderNameEmpty';
}

/// The phone's own writes to its notes (J3, 2486.): every one is done here
/// at once, marks what it changed as pending ([NoteFields], [FolderFields])
/// and is uploaded later by the sync. [changes] fires after each write (the
/// sync uploads a moment later).
class NotesRepository {
  NotesRepository(
    this.db, {
    DateTime Function()? clock,
    String Function()? newId,
  }) : _clock = clock ?? DateTime.now,
       _newId = newId ?? _uuid.v7;

  final NotesDatabase db;
  final DateTime Function() _clock;
  final String Function() _newId;
  static const _uuid = Uuid();

  final _changes = StreamController<void>.broadcast();

  /// A local write happened.
  Stream<void> get changes => _changes.stream;

  void dispose() => unawaited(_changes.close());

  DateTime _now() => _clock().toUtc();

  /// A write's time: now, but at least a second after the row's last one –
  /// the database keeps whole seconds, the server finer ones, and the last
  /// write wins (2547.).
  DateTime _after(DateTime previous) {
    final next = previous.toUtc().add(const Duration(seconds: 1));
    final now = _now();
    return now.isAfter(next) ? now : next;
  }

  void _changed() {
    if (!_changes.isClosed) _changes.add(null);
  }

  static void _fits(String body) {
    if (utf8.encode(body).length > kNoteBodyMaxBytes) {
      throw const NoteTooLarge();
    }
  }

  static String _line(String text, int max) {
    final one = text.replaceAll(RegExp(r'\s+'), ' ').trim();
    return one.length > max ? one.substring(0, max) : one;
  }

  static int _position(int p) => p.clamp(-1000000, 1000000);

  /// A live folder of that id, else the default one.
  Future<String> _liveFolder(String? id) async {
    if (id == null) return kDefaultNoteFolderId;
    final f = await db.folder(id);
    return f == null || f.deleted ? kDefaultNoteFolderId : f.id;
  }

  // ---- notes

  /// A new note in [folderId] (none or a gone one: the default folder), on
  /// top of the hand-made order (J8b); returns its id (UUIDv7).
  Future<String> createNote({
    String? folderId,
    String title = '',
    String body = '',
    bool pinned = false,
  }) async {
    _fits(body);
    final id = _newId();
    final now = _now();
    await db.transaction(() async {
      var top = await _top();
      if (top == null) {
        await _renumber(await db.liveNotesNow());
        top = await _top() ?? 0;
      }
      await db
          .into(db.notes)
          .insert(
            NotesCompanion.insert(
              id: id,
              folderId: await _liveFolder(folderId),
              title: Value(_line(title, kNoteTitleMax)),
              body: Value(body),
              pinned: Value(pinned),
              position: Value(top),
              createdAt: now,
              updatedAt: now,
              pending: const Value(NoteFields.all),
              edits: const Value(1),
            ),
          );
    });
    _changed();
    return id;
  }

  /// Changes what is given of note [id]; what did not change is not
  /// pending. A note in the Trash may be edited too.
  Future<void> editNote(
    String id, {
    String? title,
    String? body,
    bool? done,
    bool? pinned,
    int? position,
  }) async {
    if (body != null) _fits(body);
    final changed = await db.transaction(() async {
      final n = await db.note(id);
      if (n == null || n.purged) return false;
      final t = title == null ? null : _line(title, kNoteTitleMax);
      final p = position == null ? null : _position(position);
      var mask = 0;
      if (t != null && t != n.title) mask |= NoteFields.title;
      if (body != null && body != n.body) mask |= NoteFields.body;
      if (done != null && done != n.done) mask |= NoteFields.done;
      if (pinned != null && pinned != n.pinned) mask |= NoteFields.pinned;
      if (p != null && p != n.position) mask |= NoteFields.position;
      if (mask == 0) return false;
      await _writeNote(
        n,
        mask,
        NotesCompanion(
          title: t == null ? const Value.absent() : Value(t),
          body: body == null ? const Value.absent() : Value(body),
          done: done == null ? const Value.absent() : Value(done),
          pinned: pinned == null ? const Value.absent() : Value(pinned),
          position: p == null ? const Value.absent() : Value(p),
        ),
      );
      return true;
    });
    if (changed) _changed();
  }

  /// Note [id] into folder [folderId] (a gone one: the default folder).
  Future<void> moveNote(String id, String folderId) async {
    final changed = await db.transaction(() async {
      final n = await db.note(id);
      if (n == null || n.purged) return false;
      final to = await _liveFolder(folderId);
      if (to == n.folderId) return false;
      await _writeNote(
        n,
        NoteFields.folder,
        NotesCompanion(folderId: Value(to)),
      );
      return true;
    });
    if (changed) _changed();
  }

  /// J8b-2: note [id] into folder [folderId] (a gone one: the default
  /// folder) on top of the hand-made order – a card dropped on a folder's
  /// chip goes on top of that folder ([position]: at that place instead –
  /// the drop's Undo). The folder and the place in one write, an edit.
  Future<void> moveNoteTo(String id, String folderId, {int? position}) async {
    final changed = await db.transaction(() async {
      final n = await db.note(id);
      if (n == null || n.purged) return false;
      final to = await _liveFolder(folderId);
      var at = position == null ? await _top() : _position(position);
      if (at == null) {
        await _renumber(await db.liveNotesNow());
        at = await _top() ?? 0;
      }
      final fresh = (await db.note(id))!;
      var mask = 0;
      if (to != fresh.folderId) mask |= NoteFields.folder;
      if (at != fresh.position) mask |= NoteFields.position;
      if (mask == 0) return false;
      await _writeNote(
        fresh,
        mask,
        NotesCompanion(folderId: Value(to), position: Value(at)),
      );
      return true;
    });
    if (changed) _changed();
  }

  /// Into the Trash (kept 30 days, then gone everywhere – the server's
  /// cleanup).
  Future<void> trashNote(String id) => _trash(id, true);

  /// Out of the Trash.
  Future<void> restoreNote(String id) => _trash(id, false);

  Future<void> _trash(String id, bool trashed) async {
    final changed = await db.transaction(() async {
      final n = await db.note(id);
      if (n == null || n.purged || (n.trashedAt != null) == trashed) {
        return false;
      }
      await _writeNote(
        n,
        NoteFields.trash,
        NotesCompanion(trashedAt: Value(trashed ? _now() : null)),
      );
      return true;
    });
    if (changed) _changed();
  }

  /// Gone for good. A note the server has not seen simply goes; else its
  /// title and body are emptied and the upload tells the server.
  Future<void> purgeNote(String id) async {
    final changed = await db.transaction(() async {
      final n = await db.note(id);
      if (n == null || n.purged) return false;
      if (n.rev == null) {
        await (db.delete(db.notes)..where((t) => t.id.equals(id))).go();
        return true;
      }
      await _writeNote(
        n,
        NoteFields.purge,
        NotesCompanion(
          purged: const Value(true),
          title: const Value(''),
          body: const Value(''),
          trashedAt: Value(n.trashedAt ?? _now()),
        ),
      );
      return true;
    });
    if (changed) _changed();
  }

  /// A copy of note [id] in its folder (not pinned, not done); returns the
  /// copy's id, null when the note is gone.
  Future<String?> duplicateNote(String id) async {
    final n = await db.note(id);
    if (n == null || n.purged) return null;
    return createNote(folderId: n.folderId, title: n.title, body: n.body);
  }

  /// Everything in the Trash gone for good (one write per note, one change).
  Future<int> emptyTrash() async {
    final gone = await db.transaction(() async {
      final trashed = await (db.select(
        db.notes,
      )..where((t) => t.trashedAt.isNotNull() & t.purged.equals(false))).get();
      for (final n in trashed) {
        if (n.rev == null) {
          await (db.delete(db.notes)..where((t) => t.id.equals(n.id))).go();
        } else {
          await _writeNote(
            n,
            NoteFields.purge,
            const NotesCompanion(
              purged: Value(true),
              title: Value(''),
              body: Value(''),
            ),
          );
        }
      }
      return trashed.length;
    });
    if (gone > 0) _changed();
    return gone;
  }

  // ---- the hand-made order (J8b)

  /// The step between two places in the hand-made order: the newest made on
  /// top, every place below 0 (0 is no place), [placeStep] apart until a
  /// drag lands between two.
  static const int placeStep = 1024;

  /// The farthest a place goes (the wire's limit, [_position]).
  static const int _placeMax = 1000000;

  /// Gives every live note without a place one, on top of the placed ones,
  /// in the order the lists show them (see [_place]) – the page calls it when
  /// such a note is there.
  Future<void> placeNotes() async {
    final changed = await db.transaction(_place);
    if (changed) _changed();
  }

  /// Note [id] between the notes [after] and [before] in the hand-made order
  /// (the cards on either side of where it was dropped; null: none that
  /// side – the top, the end). [pinned]: dropped among the pinned or among
  /// the others. Only its place is written, unless it was pinned or unpinned
  /// too; there is room made when there is none between the two (every
  /// live note placed anew, in the same order).
  Future<void> reorderNote(
    String id, {
    String? after,
    String? before,
    bool? pinned,
  }) async {
    final changed = await db.transaction(() async {
      var wrote = await _place();
      final n = await db.note(id);
      if (n == null || n.purged || n.trashedAt != null) return wrote;
      Future<int?> where() async {
        final p = after == null ? null : (await db.note(after))?.position;
        final q = before == null ? null : (await db.note(before))?.position;
        return _between(p, q);
      }

      var to = await where();
      if (to == null) {
        await _renumber(await db.liveNotesNow());
        wrote = true;
        to = await where();
        if (to == null) return wrote;
      }
      final fresh = (await db.note(id))!;
      if (pinned != null && pinned != fresh.pinned) {
        await _writeNote(
          fresh,
          NoteFields.pinned | (to == fresh.position ? 0 : NoteFields.position),
          NotesCompanion(pinned: Value(pinned), position: Value(to)),
        );
        return true;
      }
      if (to == fresh.position) return wrote;
      await _placeNote(fresh, to);
      return true;
    });
    if (changed) _changed();
  }

  /// The place on top of every placed live note – a new note's; null when
  /// there is no room left there (then [_renumber] first).
  Future<int?> _top() async {
    final first = await db.firstPlace();
    if (first == null) return -placeStep;
    final at = first - placeStep;
    if (at < -_placeMax) return null;
    return at == 0 ? -1 : at;
  }

  /// A place between [p] and [q] (null: no bound that side) – never 0 (no
  /// place); null when there is no room between them.
  static int? _between(int? p, int? q) {
    int at;
    if (p == null) {
      at = (q ?? 0) - placeStep;
    } else if (q == null) {
      at = p + placeStep;
    } else {
      if (q - p < 2) return null;
      at = p + (q - p) ~/ 2;
    }
    if (at == 0) {
      // 0 is no place: the next one inward
      bool fits(int x) => (p == null || p < x) && (q == null || x < q);
      if (fits(-1)) {
        at = -1;
      } else if (fits(1)) {
        at = 1;
      } else {
        return null;
      }
    }
    return at.abs() > _placeMax ? null : at;
  }

  /// Every live note without a place (0 – made by the agent, by an older
  /// app; before J8b all of them) gets one on top of the placed ones, in the
  /// order the lists show them: the newest change first, a checklist
  /// folder's tasks the newest made first among their places (#110) – so
  /// nothing moves. Returns whether any was written.
  Future<bool> _place() async {
    final live = await db.liveNotesNow();
    if (!live.any((n) => n.position == 0)) return false;
    final order = byHand(_placingOrder(live, await _checklists()));
    final none = [
      for (final n in order)
        if (n.position == 0) n,
    ];
    final first = await db.firstPlace() ?? 0;
    if (first - placeStep * none.length < -_placeMax) {
      await _renumber(live);
      return true;
    }
    for (var k = 0; k < none.length; k++) {
      final at = first - placeStep * (none.length - k);
      await _placeNote(none[k], at == 0 ? -1 : at);
    }
    return true;
  }

  /// Every live note in [live] a place anew, in the order the lists show
  /// them: [placeStep] apart (closer when there are many), the last at
  /// -step. A note already in its place is not written.
  Future<void> _renumber(List<NoteRow> live) async {
    final order = byHand(_placingOrder(live, await _checklists()));
    final n = order.length;
    final step = math.max(1, math.min(placeStep, _placeMax ~/ (n + 1)));
    for (var k = 0; k < n; k++) {
      final at = -step * (n - k);
      if (order[k].position != at) await _placeNote(order[k], at);
    }
  }

  /// The checklist folders' ids.
  Future<Set<String>> _checklists() async => {
    for (final f in await db.select(db.noteFolders).get())
      if (NoteKind.of(f.kind) == NoteKind.checklist) f.id,
  };

  /// [live] (the newest change first) as the lists show the notes without a
  /// place: a checklist folder's tasks the newest made first among their
  /// places (#110).
  static List<NoteRow> _placingOrder(
    List<NoteRow> live,
    Set<String> checklists,
  ) {
    final order = List<NoteRow>.of(live);
    final slots = <String, List<int>>{};
    for (var i = 0; i < order.length; i++) {
      final n = order[i];
      if (n.position == 0 && checklists.contains(n.folderId)) {
        (slots[n.folderId] ??= []).add(i);
      }
    }
    for (final at in slots.values) {
      final made = byNewestMade([for (final i in at) order[i]]);
      for (var k = 0; k < at.length; k++) {
        order[at[k]] = made[k];
      }
    }
    return order;
  }

  /// Only note [n]'s place: its time a second on – the server's rows keep
  /// finer times than ours, and the last write wins (2547.) – so the order
  /// is no edit (the time shown stays, to the minute).
  Future<void> _placeNote(NoteRow n, int position) =>
      (db.update(db.notes)..where((t) => t.id.equals(n.id))).write(
        NotesCompanion(
          position: Value(_position(position)),
          updatedAt: Value(n.updatedAt.toUtc().add(const Duration(seconds: 1))),
          updatedBy: const Value(''),
          pending: Value(n.pending | NoteFields.position),
          edits: Value(n.edits + 1),
        ),
      );

  Future<void> _writeNote(NoteRow n, int mask, NotesCompanion values) =>
      (db.update(db.notes)..where((t) => t.id.equals(n.id))).write(
        values.copyWith(
          updatedAt: Value(_after(n.updatedAt)),
          updatedBy: const Value(''),
          pending: Value(n.pending | mask),
          edits: Value(n.edits + 1),
        ),
      );

  // ---- folders

  /// A new folder at the end; returns its id (UUIDv7).
  Future<String> createFolder(
    String name, {
    NoteKind kind = NoteKind.notes,
  }) async {
    final clean = _line(name, kNoteFolderNameMax);
    if (clean.isEmpty) throw const NoteFolderNameEmpty();
    final id = _newId();
    await db.transaction(() async {
      final last = db.noteFolders.position.max();
      final row =
          await (db.selectOnly(db.noteFolders)
                ..addColumns([last])
                ..where(db.noteFolders.deleted.equals(false)))
              .getSingle();
      await db
          .into(db.noteFolders)
          .insert(
            NoteFoldersCompanion.insert(
              id: id,
              name: clean,
              kind: Value(kind.wire),
              position: Value(_position((row.read(last) ?? 0) + 1)),
              updatedAt: _now(),
              pending: const Value(FolderFields.all),
              edits: const Value(1),
            ),
          );
    });
    _changed();
    return id;
  }

  /// A new name (the default folder too).
  Future<void> renameFolder(String id, String name) async {
    final clean = _line(name, kNoteFolderNameMax);
    if (clean.isEmpty) throw const NoteFolderNameEmpty();
    await _editFolder(
      id,
      (f) => f.name == clean
          ? null
          : (FolderFields.name, NoteFoldersCompanion(name: Value(clean))),
    );
  }

  /// Plain notes or tasks; a task's tick is kept when it turns plain.
  Future<void> setFolderKind(String id, NoteKind kind) => _editFolder(
    id,
    (f) => f.kind == kind.wire
        ? null
        : (FolderFields.kind, NoteFoldersCompanion(kind: Value(kind.wire))),
  );

  /// Where it stands among the folders.
  Future<void> moveFolder(String id, int position) {
    final p = _position(position);
    return _editFolder(
      id,
      (f) => f.position == p
          ? null
          : (FolderFields.position, NoteFoldersCompanion(position: Value(p))),
    );
  }

  /// The folders in the order of [ids] (positions 0, 1, …); a folder whose
  /// place did not change is not written.
  Future<void> reorderFolders(List<String> ids) async {
    final changed = await db.transaction(() async {
      var any = false;
      for (var i = 0; i < ids.length; i++) {
        final f = await db.folder(ids[i]);
        if (f == null || f.deleted || f.position == i) continue;
        await (db.update(
          db.noteFolders,
        )..where((t) => t.id.equals(f.id))).write(
          NoteFoldersCompanion(
            position: Value(_position(i)),
            updatedAt: Value(_after(f.updatedAt)),
            updatedBy: const Value(''),
            pending: Value(f.pending | FolderFields.position),
            edits: Value(f.edits + 1),
          ),
        );
        any = true;
      }
      return any;
    });
    if (changed) _changed();
  }

  Future<void> _editFolder(
    String id,
    (int, NoteFoldersCompanion)? Function(NoteFolderRow f) change,
  ) async {
    final changed = await db.transaction(() async {
      final f = await db.folder(id);
      if (f == null || f.deleted) return false;
      final c = change(f);
      if (c == null) return false;
      final (mask, values) = c;
      await (db.update(db.noteFolders)..where((t) => t.id.equals(id))).write(
        values.copyWith(
          updatedAt: Value(_after(f.updatedAt)),
          updatedBy: const Value(''),
          pending: Value(f.pending | mask),
          edits: Value(f.edits + 1),
        ),
      );
      return true;
    });
    if (changed) _changed();
  }

  /// Deletes folder [id] (never the default one): its notes, the Trash's
  /// too, go to the default folder.
  Future<void> deleteFolder(String id) async {
    final changed = await db.transaction(() async {
      final f = await db.folder(id);
      if (f == null || f.deleted || f.isDefault) return false;
      final moving = await (db.select(
        db.notes,
      )..where((t) => t.folderId.equals(id))).get();
      for (final n in moving) {
        await (db.update(db.notes)..where((t) => t.id.equals(n.id))).write(
          NotesCompanion(
            folderId: const Value(kDefaultNoteFolderId),
            updatedAt: Value(_after(n.updatedAt)),
            updatedBy: const Value(''),
            pending: Value(n.pending | NoteFields.folder),
            edits: Value(n.edits + 1),
          ),
        );
      }
      if (f.rev == null) {
        await (db.delete(db.noteFolders)..where((t) => t.id.equals(id))).go();
      } else {
        await (db.update(db.noteFolders)..where((t) => t.id.equals(id))).write(
          NoteFoldersCompanion(
            deleted: const Value(true),
            updatedAt: Value(_after(f.updatedAt)),
            updatedBy: const Value(''),
            pending: Value(f.pending | FolderFields.deleted),
            edits: Value(f.edits + 1),
          ),
        );
      }
      return true;
    });
    if (changed) _changed();
  }

  // ---- the assistant's notes (J6 writes them, 2499.)

  /// A note from the assistant's mailbox: kept as it was saved (its id, its
  /// time); `false` when it is here already. One the assistant could also
  /// hand to the server ([MailboxNote.sent]) is the server's already: only
  /// what changes from here on is pending.
  Future<bool> ingest(MailboxNote m) async {
    final made = await db.transaction(() async {
      if (await db.note(m.id) != null) return false;
      final body = utf8.encode(m.body).length > kNoteBodyMaxBytes
          ? utf8.decode(
              utf8.encode(m.body).sublist(0, kNoteBodyMaxBytes),
              allowMalformed: true,
            )
          : m.body;
      final at = (m.createdAt ?? _now()).toUtc();
      await db
          .into(db.notes)
          .insert(
            NotesCompanion.insert(
              id: m.id,
              folderId: await _liveFolder(m.folderId),
              title: Value(_line(m.title, kNoteTitleMax)),
              body: Value(body),
              createdAt: at,
              updatedAt: at,
              rev: Value(m.sent ? 1 : null),
              bodyRev: Value(m.sent ? 1 : null),
              pending: Value(m.sent ? 0 : NoteFields.all),
            ),
          );
      return true;
    });
    if (made) _changed();
    return made;
  }
}
