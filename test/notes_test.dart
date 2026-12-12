import 'dart:convert';
import 'dart:io';

import 'package:delve/api/models/models.dart';
import 'package:delve/api/rest_client.dart';
import 'package:delve/app/power.dart';
import 'package:delve/l10n/app_localizations.dart';
import 'package:delve/notes/notes_database.dart';
import 'package:delve/notes/notes_mailbox.dart';
import 'package:delve/notes/notes_providers.dart';
import 'package:delve/notes/notes_repository.dart';
import 'package:delve/notes/notes_sync.dart';
import 'package:delve/theme/delve_power.dart';
import 'package:delve/ui/screens/settings_screen.dart' show notesSyncLine;
import 'package:delve/ui/widgets/power_strip.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/fake_server.dart';
import 'support/harness.dart';

// J3: the notes on the phone – the local writes, the sync with the server
// (download, upload, the server's answer merged with what changed here),
// the assistant's mailbox, the strip's time on (N1115) and Settings' line.

final DateTime t0 = DateTime.utc(2026, 12, 12, 10);
const String folderA = '0193b5a0-7c2e-7d41-9e8a-3f6b2c1d4e5f';
const String noteX = '0193b5a1-2b3c-7d4e-8f50-61728394a5b6';
const String noteY = '0193b5a2-3c4d-7e5f-9a61-728394a5b6c7';

NoteFolderWire defaultFolder({int seq = 1, String name = 'Notes'}) =>
    NoteFolderWire(
      id: kDefaultNoteFolderId,
      name: name,
      isDefault: true,
      seq: seq,
      updatedAt: DateTime.utc(2000),
    );

NoteFolderWire folderWire(
  String id, {
  String name = 'Boat',
  int seq = 2,
  bool deleted = false,
  NoteKind kind = NoteKind.notes,
}) => NoteFolderWire(
  id: id,
  name: name,
  kind: kind,
  position: 1,
  seq: seq,
  updatedAt: t0,
  by: 'pixel',
  deleted: deleted,
);

NoteWire noteWire(
  String id, {
  String folder = kDefaultNoteFolderId,
  String title = 'A',
  String body = 'b',
  int rev = 1,
  int bodyRev = 1,
  int seq = 3,
  bool pinned = false,
  bool purged = false,
  String by = 'pixel',
  DateTime? at,
}) => NoteWire(
  id: id,
  folderId: folder,
  title: title,
  body: body,
  pinned: pinned,
  rev: rev,
  bodyRev: bodyRev,
  seq: seq,
  createdAt: t0,
  updatedAt: at ?? t0,
  by: by,
  purged: purged,
);

void main() {
  final l = lookupAppLocalizations(const Locale('en'));
  late NotesDatabase db;
  late NotesRepository repo;
  var now = t0;
  var ids = 0;

  setUp(() {
    db = memoryNotesDb();
    now = t0;
    ids = 0;
    repo = NotesRepository(
      db,
      clock: () => now,
      newId: () =>
          '0193b5b0-0000-7000-8000-${(++ids).toString().padLeft(12, '0')}',
    );
  });

  tearDown(() async {
    repo.dispose();
    await db.close();
  });

  group('the phone writes its notes (2486.)', () {
    test('the default folder is there from the start', () async {
      final f = (await db.folder(kDefaultNoteFolderId))!;
      expect((f.name, f.isDefault, f.pending, f.rev), ('Notes', true, 0, null));
    });

    test('a new note: everything pending, in the default folder', () async {
      final changes = <void>[];
      repo.changes.listen(changes.add);
      final id = await repo.createNote(title: '  Two\nlines ', body: 'milk');
      final n = (await db.note(id))!;
      expect(
        (n.folderId, n.title, n.body),
        (kDefaultNoteFolderId, 'Two lines', 'milk'),
      );
      expect(
        (n.pending, n.edits, n.rev, n.bodyRev),
        (NoteFields.all, 1, null, null),
      );
      expect(n.updatedAt.toUtc(), t0);
      await pumpEventQueue();
      expect(changes, hasLength(1));
    });

    test('an edit marks only what changed', () async {
      await db.applyChanges(
        NotesChanges(notes: [noteWire(noteX)], seq: 3),
        full: false,
      );
      now = t0.add(const Duration(minutes: 1));
      await repo.editNote(noteX, title: 'A', body: 'b', pinned: true);
      final n = (await db.note(noteX))!;
      expect((n.pending, n.edits, n.pinned), (NoteFields.pinned, 1, true));
      expect(n.updatedAt.toUtc(), now);
      await repo.editNote(noteX, pinned: true); // nothing new
      expect((await db.note(noteX))!.edits, 1);
    });

    test('a move to a folder that is gone goes to the default one', () async {
      final f = await repo.createFolder('Boat');
      final id = await repo.createNote(folderId: f, body: 'x');
      await repo.deleteFolder(f);
      // the folder was never on the server: simply gone
      expect(await db.folder(f), isNull);
      final n = (await db.note(id))!;
      expect(n.folderId, kDefaultNoteFolderId);
      await repo.moveNote(id, folderA);
      expect((await db.note(id))!.folderId, kDefaultNoteFolderId);
    });

    test(
      'a folder the server has is kept as deleted until the upload',
      () async {
        await db.applyChanges(
          NotesChanges(
            folders: [folderWire(folderA)],
            notes: [noteWire(noteX, folder: folderA)],
            seq: 3,
          ),
          full: false,
        );
        await repo.deleteFolder(folderA);
        final f = (await db.folder(folderA))!;
        expect((f.deleted, f.pending), (true, FolderFields.deleted));
        final n = (await db.note(noteX))!;
        expect(
          (n.folderId, n.pending),
          (kDefaultNoteFolderId, NoteFields.folder),
        );
        await repo.deleteFolder(kDefaultNoteFolderId); // never
        expect((await db.folder(kDefaultNoteFolderId))!.deleted, isFalse);
      },
    );

    test('Trash, back, and gone for good', () async {
      final id = await repo.createNote(body: 'x');
      await repo.trashNote(id);
      expect((await db.note(id))!.trashedAt!.toUtc(), t0);
      await repo.restoreNote(id);
      expect((await db.note(id))!.trashedAt, isNull);
      // never on the server: gone at once
      await repo.purgeNote(id);
      expect(await db.note(id), isNull);
      // the server's note: emptied, the upload says so
      await db.applyChanges(
        NotesChanges(notes: [noteWire(noteX)], seq: 3),
        full: false,
      );
      await repo.purgeNote(noteX);
      final n = (await db.note(noteX))!;
      expect(
        (n.purged, n.title, n.body, n.pending),
        (true, '', '', NoteFields.purge),
      );
    });

    test('limits: the body, a folder without a name', () async {
      expect(
        () => repo.createNote(body: 'x' * (kNoteBodyMaxBytes + 1)),
        throwsA(isA<NoteTooLarge>()),
      );
      expect(
        () => repo.createFolder('   '),
        throwsA(isA<NoteFolderNameEmpty>()),
      );
      final f = await repo.createFolder('x' * 100, kind: NoteKind.checklist);
      final row = (await db.folder(f))!;
      expect((row.name.length, row.kind, row.position), (80, 'checklist', 1));
    });
  });

  group("the server's rows (2487.)", () {
    test(
      'a download onto a row changed here keeps only what changed here',
      () async {
        await db.applyChanges(
          NotesChanges(notes: [noteWire(noteX)], seq: 3),
          full: false,
        );
        await repo.editNote(noteX, pinned: true);
        await db.applyChanges(
          NotesChanges(
            notes: [
              noteWire(
                noteX,
                title: 'A2',
                body: 'b2',
                rev: 2,
                bodyRev: 2,
                seq: 4,
                by: 'agent',
              ),
            ],
            seq: 4,
          ),
          full: false,
        );
        final n = (await db.note(noteX))!;
        expect((n.title, n.body, n.bodyRev, n.rev), ('A2', 'b2', 2, 2));
        // the local write's time: a second after the server's (whole seconds)
        expect(
          (n.pinned, n.pending, n.updatedAt.toUtc()),
          (true, NoteFields.pinned, t0.add(const Duration(seconds: 1))),
        );
        // what goes up: the server's body with its revision – no conflict copy
        final up = NotesSync.noteIn(n);
        expect((up.body, up.baseBodyRev, up.pinned), ('b2', 2, true));
        expect(await db.cursor(), 4);
      },
    );

    test(
      'a body changed here stays, with the revision it started from',
      () async {
        await db.applyChanges(
          NotesChanges(notes: [noteWire(noteX)], seq: 3),
          full: false,
        );
        await repo.editNote(noteX, body: 'mine');
        await db.applyChanges(
          NotesChanges(
            notes: [
              noteWire(noteX, body: 'theirs', rev: 2, bodyRev: 2, seq: 4),
            ],
            seq: 4,
          ),
          full: false,
        );
        final n = (await db.note(noteX))!;
        expect((n.body, n.bodyRev, n.pending), ('mine', 1, NoteFields.body));
      },
    );

    test("an upload's answer: taken, unless written to meanwhile", () async {
      await db.applyChanges(
        NotesChanges(notes: [noteWire(noteX)], seq: 3),
        full: false,
      );
      await repo.editNote(noteX, body: 'b + mine');
      final sent = {noteX: SentRow((await db.note(noteX))!.edits, 'b + mine')};
      await repo.editNote(noteX, body: 'b + mine + more');
      await db.applyUpload(
        NotesUpload(
          notes: [
            noteWire(noteX, body: 'b + mine', rev: 2, bodyRev: 2, seq: 5),
          ],
          seq: 5,
        ),
        sent,
      );
      var n = (await db.note(noteX))!;
      // the body sent was taken: what came after starts from it
      expect(
        (n.body, n.bodyRev, n.rev, n.pending),
        ('b + mine + more', 2, 2, NoteFields.body),
      );
      // the next answer, nothing written meanwhile: the server's row
      await db.applyUpload(
        NotesUpload(
          notes: [
            noteWire(
              noteX,
              body: 'b + mine + more',
              rev: 3,
              bodyRev: 3,
              seq: 6,
            ),
          ],
          seq: 6,
        ),
        {noteX: SentRow(n.edits, n.body)},
      );
      n = (await db.note(noteX))!;
      expect((n.body, n.bodyRev, n.pending), ('b + mine + more', 3, 0));
    });

    test('a conflict copy comes in as a note of its own', () async {
      await db.applyChanges(
        NotesChanges(notes: [noteWire(noteX)], seq: 3),
        full: false,
      );
      await repo.editNote(noteX, body: 'mine');
      final n = (await db.note(noteX))!;
      await db.applyUpload(
        NotesUpload(
          notes: [
            noteWire(noteX, body: 'theirs', rev: 2, bodyRev: 2, seq: 6),
            noteWire(
              noteY,
              title: 'A (conflict · pixel 11:00)',
              body: 'mine',
              seq: 5,
            ),
          ],
          conflicts: [noteY],
          seq: 6,
        ),
        {noteX: SentRow(n.edits, 'mine')},
      );
      expect((await db.note(noteX))!.body, 'theirs');
      final copy = (await db.note(noteY))!;
      expect((copy.body, copy.pending), ('mine', 0));
      expect(copy.title, startsWith('A (conflict'));
    });

    test(
      'purged and deleted on the server: gone here, the notes rehomed',
      () async {
        await db.applyChanges(
          NotesChanges(
            folders: [folderWire(folderA)],
            notes: [
              noteWire(noteX, folder: folderA),
              noteWire(noteY, seq: 4),
            ],
            seq: 4,
          ),
          full: false,
        );
        await db.applyChanges(
          NotesChanges(
            folders: [folderWire(folderA, deleted: true, seq: 5)],
            notes: [noteWire(noteY, purged: true, seq: 6)],
            seq: 6,
          ),
          full: false,
        );
        expect(await db.folder(folderA), isNull);
        expect(await db.note(noteY), isNull);
        expect((await db.note(noteX))!.folderId, kDefaultNoteFolderId);
      },
    );

    test(
      'everything again (reset): what is not in it goes, unless changed here',
      () async {
        await db.applyChanges(
          NotesChanges(
            folders: [folderWire(folderA)],
            notes: [
              noteWire(noteX, folder: folderA),
              noteWire(noteY, seq: 4),
            ],
            seq: 4,
          ),
          full: false,
        );
        await repo.editNote(noteX, title: 'kept');
        final mine = await repo.createNote(body: 'new here');
        final n = await db.applyChanges(
          NotesChanges(folders: [defaultFolder(seq: 9)], seq: 9, reset: true),
          full: true,
        );
        expect(n, greaterThanOrEqualTo(3)); // the default folder came, two went
        expect(await db.note(noteY), isNull);
        expect(await db.folder(folderA), isNull);
        final kept = (await db.note(noteX))!;
        expect((kept.title, kept.folderId), ('kept', kDefaultNoteFolderId));
        expect(await db.note(mine), isNotNull);
        expect((await db.folder(kDefaultNoteFolderId))!.seq, 9);
      },
    );
  });

  group('one sync with the server', () {
    late FakeServer server;
    late DelveApi api;
    final uploads = <Map<String, Object?>>[];

    setUp(() {
      server = FakeServer();
      api = DelveApi(
        server: testServer,
        token: 'dlv_test-token',
        adapter: server,
      );
      uploads.clear();
      // the server: one note of its own; it takes what is uploaded at rev 1
      server.on('GET', '/api/v1/notes/changes', (r) {
        final since = int.parse('${r.queryParameters['since']}');
        if (since == 0) {
          return FakeReply(
            200,
            NotesChanges(
              folders: [defaultFolder()],
              notes: [noteWire(noteX, seq: 2)],
              seq: 2,
            ).toJson(),
          );
        }
        return FakeReply(
          200,
          NotesChanges(seq: since < 3 ? 3 : since).toJson(),
        );
      });
      server.on('POST', '/api/v1/notes/changes', (r) {
        final body = r.data! as Map<String, Object?>;
        uploads.add(body);
        final notes = [
          for (final n in body['notes']! as List<Object?>)
            NoteWire.fromJson({
              ...(n! as Map<String, Object?>),
              'rev': 1,
              'body_rev': 1,
              'seq': 3,
              'by': 'pixel',
            }),
        ];
        return FakeReply(200, NotesUpload(notes: notes, seq: 3).toJson());
      });
    });

    tearDown(() => api.close());

    test(
      "the first: everything down, the phone's own up, the cursor past both",
      () async {
        final mine = await repo.createNote(body: 'written offline');
        final report = await NotesSync(
          db: db,
          api: api,
          server: testServer,
          clock: () => now,
        ).run();
        expect(
          (report.full, report.up, report.notes, report.conflicts),
          (true, 1, 2, 0),
        );
        expect(report.logText, 'all again · ↓2 ↑1 · 2 notes');
        final sentNote =
            (uploads.single['notes']! as List<Object?>).single!
                as Map<String, Object?>;
        expect(sentNote['id'], mine);
        expect(sentNote['base_body_rev'], isNull);
        expect(sentNote['updated_at'], endsWith('Z'));
        expect(uploads.single.keys.toSet(), {'folders', 'notes'});
        final m = (await db.note(mine))!;
        expect((m.pending, m.rev, m.bodyRev), (0, 1, 1));
        expect(await db.note(noteX), isNotNull);
        expect(await db.cursor(), 3);
        expect(await db.meta(NotesMetaKeys.server), testServer.origin);
        expect(await db.meta(NotesMetaKeys.syncedAt), t0.toIso8601String());
        final sinces = [
          for (final r in server.requests)
            if (r.uri.path == '/api/v1/notes/changes' && r.method == 'GET')
              r.queryParameters['since'],
        ];
        expect(sinces, ['0', '2']); // the second from where the first left off
      },
    );

    test(
      'nothing to do: one download, no upload, not worth a log line',
      () async {
        await db.setMeta(NotesMetaKeys.server, testServer.origin);
        await db.setMeta(NotesMetaKeys.cursor, '3');
        final report = await NotesSync(
          db: db,
          api: api,
          server: testServer,
        ).run();
        expect((report.eventful, report.up, report.down), (false, 0, 0));
        expect(uploads, isEmpty);
      },
    );

    test('another server: everything starts over there', () async {
      await db.applyChanges(
        NotesChanges(notes: [noteWire(noteY, seq: 7)], seq: 7),
        full: false,
      );
      await db.setMeta(NotesMetaKeys.server, 'https://old.example.ts.net');
      await NotesSync(db: db, api: api, server: testServer).run();
      final sent = (uploads.single['notes']! as List<Object?>)
          .cast<Map<String, Object?>>();
      expect(sent.single['id'], noteY);
      expect(sent.single['base_body_rev'], isNull);
      expect(await db.meta(NotesMetaKeys.server), testServer.origin);
    });

    test('the server unreachable: the sync throws, nothing is lost', () async {
      final id = await repo.createNote(body: 'x');
      server.unreachable = true;
      await expectLater(
        NotesSync(db: db, api: api, server: testServer).run(),
        throwsA(isA<Object>()),
      );
      expect((await db.note(id))!.pending, NoteFields.all);
    });
  });

  group("the assistant's mailbox (2499.)", () {
    test(
      "its notes come in once; one it sent is the server's already",
      () async {
        final at = t0.subtract(const Duration(minutes: 3));
        expect(
          await repo.ingest(
            MailboxNote(
              id: noteX,
              body: 'bread',
              folderId: folderA,
              createdAt: at,
              sent: true,
            ),
          ),
          isTrue,
        );
        final n = (await db.note(noteX))!;
        // the folder is not here (yet): the default one
        expect(
          (n.folderId, n.pending, n.rev, n.bodyRev),
          (kDefaultNoteFolderId, 0, 1, 1),
        );
        expect(n.createdAt.toUtc(), at);
        expect(
          await repo.ingest(const MailboxNote(id: noteX, body: 'again')),
          isFalse,
        );
        await repo.ingest(const MailboxNote(id: noteY, body: 'offline'));
        expect((await db.note(noteY))!.pending, NoteFields.all);
      },
    );

    test('the file format: anything else is not a note', () {
      final ok = MailboxNote.fromJson({
        'v': 1,
        'id': noteX.toUpperCase(),
        'body': 'milk',
        'folder_id': '../../etc',
        'sent': true,
      })!;
      expect((ok.id, ok.folderId, ok.sent, ok.title), (noteX, null, true, ''));
      expect(MailboxNote.fromJson({'v': 2, 'id': noteX, 'body': 'x'}), isNull);
      expect(
        MailboxNote.fromJson({'v': 1, 'id': 'x/../y', 'body': 'x'}),
        isNull,
      );
      expect(MailboxNote.fromJson('nope'), isNull);
      final back = MailboxNote.fromJson(jsonDecode(jsonEncode(ok.toJson())));
      expect(back!.id, noteX);
    });

    test('the pills: the default folder, then the latest used', () async {
      final boat = await repo.createFolder('Boat');
      final shop = await repo.createFolder(
        'Shopping',
        kind: NoteKind.checklist,
      );
      await repo.createFolder('Unused');
      now = t0.add(const Duration(minutes: 1));
      await repo.createNote(folderId: boat, body: 'x');
      now = t0.add(const Duration(minutes: 2));
      await repo.createNote(folderId: shop, body: 'y');
      final snap = FolderSnapshot.of(await db.watchFolderUse().first);
      expect(snap.folders.map((f) => f.name), [
        'Notes',
        'Shopping',
        'Boat',
        'Unused',
      ]);
      expect(snap.folders[1].kind, NoteKind.checklist);
      expect(
        FolderSnapshot.fromJson(jsonDecode(jsonEncode(snap.toJson()))),
        snap,
      );
    });

    test('files: written whole, read back, taken away', () async {
      final dir = await Directory.systemTemp.createTemp('notes-mailbox');
      addTearDown(() => dir.delete(recursive: true));
      final box = FileNotesMailbox(() async => dir);
      expect(await box.inbox(), isEmpty);
      await box.put(MailboxNote(id: noteY, body: 'b', createdAt: t0));
      await box.put(
        MailboxNote(
          id: noteX,
          body: 'a',
          createdAt: t0.subtract(const Duration(minutes: 1)),
        ),
      );
      File(
        '${dir.path}/${FileNotesMailbox.inboxFolder}/junk.json',
      ).writeAsStringSync('{');
      expect((await box.inbox()).map((n) => n.id), [noteX, noteY]);
      expect(
        File(
          '${dir.path}/${FileNotesMailbox.inboxFolder}/junk.json',
        ).existsSync(),
        isFalse,
      );
      await box.remove(noteX);
      expect((await box.inbox()).single.id, noteY);
      expect(await box.readFolders(), isNull);
      const snap = FolderSnapshot([
        FolderPill(
          id: kDefaultNoteFolderId,
          name: 'Notes',
          kind: NoteKind.notes,
          isDefault: true,
        ),
      ]);
      await box.writeFolders(snap);
      expect(await box.readFolders(), snap);
      expect(
        dir.listSync().whereType<File>().map((f) => f.path.split('/').last),
        [FileNotesMailbox.foldersFile],
      );
    });

    test('the main app takes the mailbox in and writes the pills', () async {
      final env = TestEnv(credentials: pairedCredentials());
      addTearDown(env.dispose);
      await env.notesMailbox.put(
        const MailboxNote(id: noteX, body: 'from the assistant'),
      );
      final c = env.container();
      c.read(notesSyncProvider);
      await c.read(notesSyncProvider.notifier).takeMailbox();
      expect((await env.notes.note(noteX))!.body, 'from the assistant');
      expect(env.notesMailbox.notes, isEmpty);
      await Future<void>.delayed(
        kNotesSnapshotDelay + const Duration(milliseconds: 300),
      );
      expect(env.notesMailbox.folders!.folders.first.isDefault, isTrue);
    });
  });

  group("the strip's time on (N1115)", () {
    test('minutes, hours, days', () {
      expect(uptimeText(l, Duration.zero), '1 min');
      expect(uptimeText(l, const Duration(minutes: 12)), '12 min');
      expect(
        uptimeText(l, const Duration(hours: 3, minutes: 12)),
        '3 h 12 min',
      );
      expect(uptimeText(l, const Duration(hours: 3)), '3 h');
      expect(
        uptimeText(l, const Duration(days: 2, hours: 4, minutes: 9)),
        '2 d 4 h',
      );
      expect(uptimeText(l, const Duration(days: 2, minutes: 5)), '2 d');
    });

    test('“On · 3 h 12 min” once the boot is known; “On” without it', () {
      final at = DateTime(2026, 12, 12, 11);
      PowerView on({DateTime? bootedAt, bool justNow = false}) => PowerView(
        shown: true,
        reading: const PowerReading(DelvePowerState.on),
        bootedAt: bootedAt,
        justNow: justNow,
      );
      expect(
        powerLineText(
          l,
          on(bootedAt: at.subtract(const Duration(hours: 3, minutes: 12))),
          at,
        ),
        'On · 3 h 12 min',
      );
      expect(powerLineText(l, on(), at), 'On');
      expect(
        powerLineText(l, on(bootedAt: at, justNow: true), at),
        'On · just now',
      );
    });
  });

  group('Settings → Notes (N1123)', () {
    final at = DateTime(2026, 12, 12, 11, 42);
    test('how many, what waits, when it last synced', () {
      expect(
        notesSyncLine(
          l,
          const NotesTally(notes: 4, waiting: 1),
          syncedAt: at,
          failedAt: null,
          supported: true,
          now: at,
        ),
        '4 notes · 1 to upload · synced 11:42',
      );
      expect(
        notesSyncLine(
          l,
          const NotesTally(notes: 1),
          syncedAt: null,
          failedAt: null,
          supported: true,
          now: at,
        ),
        '1 note · not synced yet',
      );
      expect(
        notesSyncLine(
          l,
          const NotesTally(notes: 2),
          syncedAt: at.subtract(const Duration(hours: 1)),
          failedAt: at,
          supported: true,
          now: at,
        ),
        "2 notes · didn't sync 11:42",
      );
      expect(
        notesSyncLine(
          l,
          const NotesTally(notes: 2),
          syncedAt: null,
          failedAt: null,
          supported: false,
          now: at,
        ),
        startsWith('2 notes · on this phone only'),
      );
    });
  });
}
