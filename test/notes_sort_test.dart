import 'package:delve/api/models/notes.dart';
import 'package:delve/notes/note_text.dart';
import 'package:delve/notes/notes_database.dart';
import 'package:delve/notes/notes_repository.dart';
import 'package:delve/ui/screens/notes_trash_screen.dart' show noteDaysLeft;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/harness.dart';

// J4b: the Notes in order – Select mode (Pin, Move, Delete, Undo), the Move
// to sheet, a Checklist folder (tasks, Done, the quick-add row), the Trash
// and the folder manager.

final DateTime t0 = DateTime.utc(2026, 12, 12, 9);

/// A repository on [db] whose clock moves a minute per write.
NotesRepository seeder(NotesDatabase db) {
  var minutes = 0;
  return NotesRepository(db, clock: () => t0.add(Duration(minutes: minutes++)));
}

/// Into the Trash from outside the page (as the computer would).
Future<void> trash(NotesDatabase db, String id) async {
  final repo = seeder(db);
  await repo.trashNote(id);
  repo.dispose();
}

void main() {
  group('the repository (J4b)', () {
    late NotesDatabase db;
    late NotesRepository repo;

    setUp(() {
      db = memoryNotesDb();
      repo = seeder(db);
    });

    tearDown(() async {
      repo.dispose();
      await db.close();
    });

    test('duplicate: the same folder, title and body; not pinned', () async {
      final f = await repo.createFolder('Lola');
      final a = await repo.createNote(
        folderId: f,
        title: 'Háló',
        body: '- [ ] izzó',
        pinned: true,
      );
      final b = await repo.duplicateNote(a);
      final copy = await db.note(b!);
      expect(copy!.folderId, f);
      expect(copy.title, 'Háló');
      expect(copy.body, '- [ ] izzó');
      expect(copy.pinned, isFalse);
      expect(copy.pending, NoteFields.all);
      expect(await repo.duplicateNote('gone'), isNull);
    });

    test(
      'reorder: positions in the order given, the default one too',
      () async {
        final lola = await repo.createFolder('Lola');
        final todo = await repo.createFolder('To do', kind: NoteKind.checklist);
        var names = [for (final f in await db.watchFolders().first) f.name];
        expect(names, ['Notes', 'Lola', 'To do']);
        await repo.reorderFolders([todo, kDefaultNoteFolderId, lola]);
        names = [for (final f in await db.watchFolders().first) f.name];
        expect(names, ['To do', 'Notes', 'Lola']);
        final moved = await db.folder(kDefaultNoteFolderId);
        expect(moved!.position, 1);
        expect(moved.pending & FolderFields.position, FolderFields.position);
        // the same order again: nothing is written
        final edits = (await db.folder(lola))!.edits;
        await repo.reorderFolders([todo, kDefaultNoteFolderId, lola]);
        expect((await db.folder(lola))!.edits, edits);
      },
    );

    test('the Trash: the last thrown away first; empty it', () async {
      final a = await repo.createNote(title: 'A');
      final b = await repo.createNote(title: 'B');
      await repo.createNote(title: 'C');
      await repo.trashNote(a);
      await repo.trashNote(b);
      expect(
        [for (final n in await db.watchTrash().first) n.title],
        ['B', 'A'],
      );
      expect(await db.watchLiveNotes().first, hasLength(1));
      expect(await repo.emptyTrash(), 2);
      expect(await db.watchTrash().first, isEmpty);
      // never uploaded: simply gone
      expect(await db.note(a), isNull);
      expect(await repo.emptyTrash(), 0);
    });

    test('a task list: open (pinned first), done; a tick still resting stays '
        'open', () {
      NoteRow task(String id, {bool done = false, bool pinned = false}) =>
          NoteRow(
            id: id,
            folderId: 'todo',
            title: id,
            body: '',
            done: done,
            pinned: pinned,
            position: 0,
            createdAt: t0,
            updatedAt: t0,
            updatedBy: '',
            purged: false,
            pending: 0,
            edits: 0,
          );
      final notes = [
        task('a'),
        task('b', done: true),
        task('c', pinned: true),
        task('d', done: true),
      ];
      final s = taskSections(notes, folder: 'todo');
      expect(s.open.pinned.map((n) => n.id), ['c']);
      expect(s.open.others.map((n) => n.id), ['a']);
      expect(s.done.map((n) => n.id), ['b', 'd']);
      final resting = taskSections(notes, folder: 'todo', ticking: {'b'});
      expect(resting.open.others.map((n) => n.id), ['a', 'b']);
      expect(resting.done.map((n) => n.id), ['d']);
      expect(noteItemCount('x\n- [ ] a\n- [x] b\n- [x] c'), (2, 3));
    });

    test('days left in the Trash: rounded up, 0 on the last day', () {
      final at = DateTime(2026, 12, 1, 10);
      expect(noteDaysLeft(at, at), 30);
      expect(noteDaysLeft(at, at.add(const Duration(days: 3, hours: 1))), 27);
      expect(noteDaysLeft(at, at.add(const Duration(days: 30))), 0);
      expect(noteDaysLeft(at, at.add(const Duration(days: 40))), 0);
    });
  });

  group('the page', () {
    late String lola;
    late String todo;
    late String paint;
    late String net;
    late String shopping;
    late String sails;
    late String ropes;
    late String old;

    Future<TestEnv> openNotes(WidgetTester t, {bool trash = false}) async {
      final env = await pumpDelve(
        t,
        before: (env) async {
          final repo = seeder(env.notes);
          lola = await repo.createFolder('Lola');
          todo = await repo.createFolder('To do', kind: NoteKind.checklist);
          paint = await repo.createNote(folderId: lola, title: 'Festés');
          net = await repo.createNote(folderId: lola, title: 'Háló');
          shopping = await repo.createNote(title: 'Bevásárló', pinned: true);
          sails = await repo.createNote(folderId: todo, title: 'Vitorla');
          ropes = await repo.createNote(
            folderId: todo,
            title: 'Kötelek',
            body: '- [x] fő\n- [ ] orr',
          );
          final done = await repo.createNote(folderId: todo, title: 'Alj');
          await repo.editNote(done, done: true);
          if (trash) {
            old = await repo.createNote(title: 'Régi');
            await repo.trashNote(old);
          }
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
    Future<void> menu(WidgetTester t, String item) async {
      await t.tap(find.byKey(const Key('notes.menu')));
      await t.pumpAndSettle();
      await t.tap(find.byKey(Key('notes.menu.$item')));
      await t.pumpAndSettle();
    }

    String count(WidgetTester t) =>
        t.widget<Text>(find.byKey(const Key('notes.select.count'))).data!;

    testWidgets('Select: the bar, toggles, Delete to the Trash and Undo', (
      t,
    ) async {
      final env = await openNotes(t);
      await menu(t, 'select');
      expect(find.byKey(const Key('notes.selectBar')), findsOneWidget);
      expect(count(t), '0 selected');
      // the new-note button leaves; the cards have their boxes
      expect(
        find.descendant(
          of: card(net),
          matching: find.byKey(const Key('note.select.off')),
        ),
        findsOneWidget,
      );
      await t.tap(card(net));
      await t.tap(card(paint));
      await t.pumpAndSettle();
      expect(count(t), '2 selected');
      expect(
        find.descendant(
          of: card(net),
          matching: find.byKey(const Key('note.select.on')),
        ),
        findsOneWidget,
      );
      await t.tap(find.byKey(const Key('notes.select.delete')));
      await t.pumpAndSettle();
      expect(find.byKey(const Key('notes.selectBar')), findsNothing);
      expect(card(net), findsNothing);
      expect(find.text('2 notes moved to Trash'), findsOneWidget);
      final trashed = await t.runAsync(() => env.notes.note(net));
      expect(trashed!.trashedAt, isNotNull);
      await t.tap(find.byKey(const Key('notes.undo')));
      await t.pumpAndSettle();
      expect(card(net), findsOneWidget);
      expect(card(paint), findsOneWidget);
    });

    // J5b-3: a long press opens the card's menu; its Select starts Select
    // mode with that card
    Future<void> selectFromMenu(WidgetTester t, String id) async {
      await t.longPress(card(id));
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('notePress.select')));
      await t.pumpAndSettle();
    }

    testWidgets("Select from a card's menu; Pin pins them all", (t) async {
      final env = await openNotes(t);
      await selectFromMenu(t, net);
      expect(count(t), '1 selected');
      await t.tap(card(paint));
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('notes.select.pin')));
      await t.pumpAndSettle();
      final a = await t.runAsync(() => env.notes.note(net));
      final b = await t.runAsync(() => env.notes.note(paint));
      expect((a!.pinned, b!.pinned), (true, true));
      // Back ends Select mode, it does not leave the page
      await selectFromMenu(t, net);
      await t.binding.handlePopRoute();
      await t.pumpAndSettle();
      expect(find.byKey(const Key('notes.selectBar')), findsNothing);
      expect(find.byKey(const Key('notes.search')), findsOneWidget);
    });

    testWidgets('Move: the sheet, the current folder, Undo', (t) async {
      final env = await openNotes(t);
      await menu(t, 'select');
      await t.tap(card(shopping));
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('notes.select.move')));
      await t.pumpAndSettle();
      expect(find.byKey(const Key('notes.moveTo')), findsOneWidget);
      // the default folder is where it is
      expect(find.text('current'), findsOneWidget);
      await t.tap(find.byKey(Key('notes.moveTo.$lola')));
      await t.pumpAndSettle();
      expect(find.text('Moved to Lola'), findsOneWidget);
      var note = await t.runAsync(() => env.notes.note(shopping));
      expect(note!.folderId, lola);
      await t.tap(find.byKey(const Key('notes.undo')));
      await t.pumpAndSettle();
      note = await t.runAsync(() => env.notes.note(shopping));
      expect(note!.folderId, kDefaultNoteFolderId);
    });

    testWidgets('a Checklist folder: tasks, Done · N, a tick rests and '
        'leaves', (t) async {
      final env = await openNotes(t);
      await t.tap(find.byKey(Key('notes.chip.$todo')));
      await t.pumpAndSettle();
      // the tasks: round checks; the items as 1/2
      expect(
        find.descendant(
          of: card(sails),
          matching: find.byKey(const Key('note.tick')),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(of: card(ropes), matching: find.text('1/2')),
        findsOneWidget,
      );
      String done() =>
          t.widget<Text>(find.byKey(const Key('notes.doneCount'))).data!;
      expect(done(), 'Done · 1');
      await t.tap(
        find.descendant(
          of: card(sails),
          matching: find.byKey(const Key('note.tick')),
        ),
      );
      await t.pump();
      // ticked, resting where it was
      expect(
        find.descendant(
          of: card(sails),
          matching: find.byKey(const Key('note.check.done')),
        ),
        findsOneWidget,
      );
      await t.pump(const Duration(milliseconds: 400));
      await t.pump(const Duration(milliseconds: 450));
      await t.pumpAndSettle();
      expect(card(sails), findsNothing);
      expect(done(), 'Done · 2');
      final note = await t.runAsync(() => env.notes.note(sails));
      expect(note!.done, isTrue);
      // Done opens: the done tasks; unticking brings one back
      await t.tap(find.byKey(const Key('notes.done')));
      await t.pumpAndSettle();
      expect(card(sails), findsOneWidget);
      await t.tap(
        find.descendant(
          of: card(sails),
          matching: find.byKey(const Key('note.tick')),
        ),
      );
      await t.pumpAndSettle();
      expect(done(), 'Done · 1');
    });

    testWidgets("a Checklist folder's new-note button: the quick-add row", (
      t,
    ) async {
      final env = await openNotes(t);
      await t.tap(find.byKey(Key('notes.chip.$todo')));
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('notes.new')));
      await t.pumpAndSettle();
      expect(find.byKey(const Key('notes.quickAdd')), findsOneWidget);
      // no editor: the row is here
      expect(find.byKey(const Key('noteEditor.blocks')), findsNothing);
      await t.enterText(
        find.byKey(const Key('notes.quickAddField')),
        ' Festék ',
      );
      await t.testTextInput.receiveAction(TextInputAction.done);
      await t.pumpAndSettle();
      final notes = await t.runAsync(() => env.notes.watchLiveNotes().first);
      final made = notes!.where((n) => n.title == 'Festék').single;
      expect(made.folderId, todo);
      expect(card(made.id), findsOneWidget);
      // it stays open for the next; an empty Enter closes it
      expect(find.byKey(const Key('notes.quickAdd')), findsOneWidget);
      await t.testTextInput.receiveAction(TextInputAction.done);
      await t.pumpAndSettle();
      expect(find.byKey(const Key('notes.quickAdd')), findsNothing);
    });

    testWidgets('the Trash: dimmed cards with their days, Restore, Delete for '
        'good, Empty', (t) async {
      final env = await openNotes(t, trash: true);
      await menu(t, 'trash');
      expect(find.byKey(const Key('notes.trash')), findsOneWidget);
      expect(card(old), findsOneWidget);
      expect(
        find.descendant(
          of: card(old),
          matching: find.byKey(const Key('note.foot')),
        ),
        findsOneWidget,
      );
      await t.tap(card(old));
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('notes.trash.restore')));
      await t.pumpAndSettle();
      expect(card(old), findsNothing);
      expect(find.byKey(const Key('notes.trash.nothing')), findsOneWidget);
      var note = await t.runAsync(() => env.notes.note(old));
      expect(note!.trashedAt, isNull);

      // into the Trash again, then for good
      await t.runAsync(() => trash(env.notes, old));
      await t.pumpAndSettle();
      await t.tap(card(old));
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('notes.trash.delete')));
      await t.pumpAndSettle();
      note = await t.runAsync(() => env.notes.note(old));
      expect(note, isNull);

      // Empty: asks, then everything goes
      await t.runAsync(() => trash(env.notes, paint));
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('notes.trash.empty')));
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('notes.emptyTrashConfirm')));
      await t.pumpAndSettle();
      expect(await t.runAsync(() => env.notes.note(paint)), isNull);
      expect(find.byKey(const Key('notes.trash.nothing')), findsOneWidget);
    });

    testWidgets('the folders: counts, rename, type, delete into the default '
        'one', (t) async {
      final env = await openNotes(t);
      await menu(t, 'folders');
      expect(find.byKey(const Key('notes.folders')), findsOneWidget);
      expect(
        t.widget<Text>(find.byKey(Key('notes.folder.count.$lola'))).data,
        '2',
      );
      expect(find.text('default'), findsOneWidget);
      // the default folder cannot be deleted
      await t.tap(
        find.byKey(const Key('notes.folder.menu.$kDefaultNoteFolderId')),
      );
      await t.pumpAndSettle();
      expect(find.byKey(const Key('notes.folder.delete')), findsNothing);
      await t.tapAt(const Offset(10, 10));
      await t.pumpAndSettle();

      // rename
      await t.tap(find.byKey(Key('notes.folder.menu.$lola')));
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('notes.folder.rename')));
      await t.pumpAndSettle();
      await t.enterText(find.byKey(const Key('notes.renameField')), 'Lola  2');
      await t.tap(find.byKey(const Key('notes.renameSave')));
      await t.pumpAndSettle();
      var folder = await t.runAsync(() => env.notes.folder(lola));
      expect(folder!.name, 'Lola 2');

      // the type
      await t.tap(find.byKey(Key('notes.folder.menu.$lola')));
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('notes.folder.kind')));
      await t.pumpAndSettle();
      folder = await t.runAsync(() => env.notes.folder(lola));
      expect(folder!.kind, 'checklist');

      // delete: its notes go to the default folder
      await t.tap(find.byKey(Key('notes.folder.menu.$lola')));
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('notes.folder.delete')));
      await t.pumpAndSettle();
      expect(find.text('Move 2 notes to Notes'), findsOneWidget);
      await t.tap(find.byKey(const Key('notes.deleteFolderConfirm')));
      await t.pumpAndSettle();
      expect(await t.runAsync(() => env.notes.folder(lola)), isNull);
      final moved = await t.runAsync(() => env.notes.note(net));
      expect(moved!.folderId, kDefaultNoteFolderId);
      expect(find.byKey(Key('notes.folder.menu.$lola')), findsNothing);
    });
  });
}
