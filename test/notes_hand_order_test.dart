import 'package:delve/api/models/notes.dart';
import 'package:delve/notes/note_text.dart';
import 'package:delve/notes/notes_database.dart';
import 'package:delve/notes/notes_repository.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/harness.dart';

// J8b-1a: the hand-made order – one order for All and the folders: a new
// note on top, an edit moves nothing; a note without a place (the agent's,
// before J8b all of them) gets one on top, in the order the lists showed
// it; a note dropped between two cards takes a place between theirs, and
// only its own place is written (its time a second on, not to now).

final DateTime t0 = DateTime.utc(2026, 12, 15, 18);

DateTime at(int minutes) => t0.add(Duration(minutes: minutes));

NoteRow row(
  String id, {
  int position = 0,
  DateTime? made,
  DateTime? changed,
  String folder = kDefaultNoteFolderId,
  bool pinned = false,
}) => NoteRow(
  id: id,
  folderId: folder,
  title: id,
  body: '',
  done: false,
  pinned: pinned,
  position: position,
  createdAt: made ?? t0,
  updatedAt: changed ?? t0,
  updatedBy: 'pixel',
  purged: false,
  pending: 0,
  edits: 0,
);

void main() {
  test('byHand: those without a place first, as they come; then by place; '
      'equal places the newest made first', () {
    final notes = [
      row('a', position: -3072),
      row('b'),
      row('c', position: -1024),
      row('d', position: -2048, made: at(0)),
      row('e', position: -2048, made: at(1)),
      row('f'),
    ];
    expect(byHand(notes).map((n) => n.id), ['b', 'f', 'a', 'e', 'd', 'c']);
  });

  group('the repository', () {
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
            '0193b5c0-0000-7000-8000-${(++ids).toString().padLeft(12, '0')}',
      );
    });

    tearDown(() async {
      repo.dispose();
      await db.close();
    });

    Future<List<String>> listed({String? folder}) async {
      final s = notesSections(await db.liveNotesNow(), folder: folder);
      return [
        for (final n in [...s.pinned, ...s.others]) n.id,
      ];
    }

    Future<String> make(String title, {String? folder}) async {
      final id = await repo.createNote(title: title, folderId: folder);
      now = now.add(const Duration(minutes: 1));
      return id;
    }

    test('a new note goes on top; an edit moves nothing', () async {
      final a = await make('A');
      final b = await make('B');
      final c = await make('C');
      expect(await listed(), [c, b, a]);
      expect(
        [
          for (final id in [a, b, c]) (await db.note(id))!.position,
        ],
        [-1024, -2048, -3072],
      );
      expect((await db.note(c))!.edits, 1);
      await repo.editNote(a, body: 'changed');
      expect((await db.note(a))!.updatedAt.toUtc(), now);
      expect(await listed(), [c, b, a]);
    });

    test('the notes without a place: on top, as the lists showed them – a '
        "checklist folder's tasks the newest made first; their time a second "
        'on', () async {
      final todo = await repo.createFolder('To do', kind: NoteKind.checklist);
      final placed = await make('Placed');
      for (final r in [
        row('x', changed: at(5)),
        row('y', folder: todo, made: at(1), changed: at(4)),
        row('z', folder: todo, made: at(2), changed: at(3)),
        row('w', changed: at(2)),
      ]) {
        await db.into(db.notes).insert(r);
      }
      // before: those without a place first, the newest change first
      expect(await listed(), ['x', 'y', 'z', 'w', placed]);
      final open = taskSections(await db.liveNotesNow(), folder: todo);
      expect(open.open.others.map((n) => n.id), ['z', 'y']);

      await repo.placeNotes();
      expect(await listed(), ['x', 'z', 'y', 'w', placed]);
      final after = taskSections(await db.liveNotesNow(), folder: todo);
      expect(after.open.others.map((n) => n.id), ['z', 'y']);
      final x = (await db.note('x'))!;
      expect(x.position, lessThan(-1024));
      expect(x.updatedAt.toUtc(), at(5).add(const Duration(seconds: 1)));
      expect(x.pending & NoteFields.position, NoteFields.position);
      expect((x.edits, x.updatedBy), (1, ''));
      final p = (await db.note(placed))!;
      expect((p.position, p.edits), (-1024, 1));
      // nothing more to place: nothing written
      await repo.placeNotes();
      expect((await db.note('x'))!.edits, 1);
    });

    test('a drop between two cards: only its place is written, between '
        'theirs; the top, the end', () async {
      final a = await make('A');
      final b = await make('B');
      final c = await make('C');
      final d = await make('D');
      expect(await listed(), [d, c, b, a]);
      final was = (await db.note(a))!;
      final others = {
        for (final id in [b, c, d]) id: (await db.note(id))!.edits,
      };

      await repo.reorderNote(a, after: d, before: c);
      expect(await listed(), [d, a, c, b]);
      final moved = (await db.note(a))!;
      expect(moved.position, -3584);
      expect(
        moved.updatedAt.toUtc(),
        was.updatedAt.toUtc().add(const Duration(seconds: 1)),
      );
      expect(moved.pending & NoteFields.position, NoteFields.position);
      expect(moved.pinned, isFalse);
      for (final e in others.entries) {
        expect((await db.note(e.key))!.edits, e.value);
      }

      await repo.reorderNote(d, after: b);
      expect(await listed(), [a, c, b, d]);
      await repo.reorderNote(b, before: a);
      expect(await listed(), [b, a, c, d]);
    });

    test(
      'no room between two: every note placed anew, in the same order',
      () async {
        for (final r in [
          row('p1', position: -3),
          row('p2', position: -2),
          row('p3', position: -1),
        ]) {
          await db.into(db.notes).insert(r);
        }
        expect(await listed(), ['p1', 'p2', 'p3']);
        await repo.reorderNote('p3', after: 'p1', before: 'p2');
        expect(await listed(), ['p1', 'p3', 'p2']);
        expect((await db.note('p1'))!.position, -3072);
        expect((await db.note('p2'))!.position, -2048);
        expect((await db.note('p3'))!.position, -2560);
      },
    );

    test('dropped among the pinned: pinned – an edit, its time now; and out '
        'again', () async {
      final a = await make('A');
      final b = await make('B');
      await repo.reorderNote(a, before: b, pinned: true);
      final pinned = (await db.note(a))!;
      expect(pinned.pinned, isTrue);
      expect(pinned.updatedAt.toUtc(), now);
      expect(pinned.pending & NoteFields.pinned, NoteFields.pinned);
      final s = notesSections(await db.liveNotesNow());
      expect(s.pinned.map((n) => n.id), [a]);
      expect(s.others.map((n) => n.id), [b]);
      await repo.reorderNote(a, after: b, pinned: false);
      expect((await db.note(a))!.pinned, isFalse);
      expect(await listed(), [b, a]);
    });

    test('in a folder: between its own cards, wherever the others stand in '
        'All; never on 0 (no place)', () async {
      final lola = await repo.createFolder('Lola');
      final l1 = await make('L1', folder: lola);
      final n1 = await make('N1');
      final l2 = await make('L2', folder: lola);
      expect(await listed(), [l2, n1, l1]);
      expect(await listed(folder: lola), [l2, l1]);
      // to the end of Lola: after L1 (-1024), not on 0
      await repo.reorderNote(l2, after: l1);
      expect((await db.note(l2))!.position, -1);
      expect(await listed(folder: lola), [l1, l2]);
      expect(await listed(), [n1, l1, l2]);
    });
  });

  group('the page', () {
    late String paint;
    late String net;

    Future<TestEnv> openNotes(WidgetTester t) async {
      final env = await pumpDelve(
        t,
        before: (env) async {
          var minutes = 0;
          final repo = NotesRepository(
            env.notes,
            clock: () => t0.add(Duration(minutes: minutes++)),
          );
          final lola = await repo.createFolder('Lola');
          paint = await repo.createNote(folderId: lola, title: 'Festés');
          net = await repo.createNote(folderId: lola, title: 'Háló');
          // the agent's: no place yet, an older change
          await env.notes
              .into(env.notes.notes)
              .insert(row('agent', made: at(-60), changed: at(-60)));
          repo.dispose();
        },
      );
      await t.tap(find.text('More'));
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('more.tile.notes')));
      await t.pumpAndSettle();
      return env;
    }

    Finder card(String id) => find.byKey(ValueKey('note.$id'));

    testWidgets('a note without a place is first and gets its place; an '
        'edit moves no card', (t) async {
      final env = await openNotes(t);
      final agent = t.getTopLeft(card('agent'));
      expect(agent.dx, 8);
      expect(t.getTopLeft(card(net)).dy, agent.dy);
      final placed = await t.runAsync(() => env.notes.note('agent'));
      expect(placed!.position, isNot(0));
      await t.pumpAndSettle();
      expect(t.getTopLeft(card('agent')), agent);

      final before = {
        for (final id in [paint, net]) id: t.getTopLeft(card(id)),
      };
      await t.runAsync(() async {
        final repo = NotesRepository(
          env.notes,
          clock: () => t0.add(const Duration(hours: 1)),
        );
        await repo.editNote(paint, body: 'Az alj a tavaszi indulás előtt.');
        repo.dispose();
      });
      await t.pumpAndSettle();
      for (final e in before.entries) {
        expect(t.getTopLeft(card(e.key)), e.value);
      }
    });
  });
}
