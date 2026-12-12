import 'package:delve/api/models/notes.dart';
import 'package:delve/app/router.dart';
import 'package:delve/l10n/app_localizations.dart';
import 'package:delve/notes/note_text.dart';
import 'package:delve/notes/notes_database.dart';
import 'package:delve/notes/notes_repository.dart';
import 'package:delve/ui/widgets/more_tiles.dart';
import 'package:delve/ui/widgets/notes_masonry.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/harness.dart';

// J4a: the Notes list – what a card reads out of a body, the search, the
// grid, More's tile, the page, a new note and the temporary editor.

final l = lookupAppLocalizations(const Locale('en'));
final DateTime t0 = DateTime.utc(2026, 12, 12, 9);

NoteRow row({
  String id = 'n1',
  String folder = kDefaultNoteFolderId,
  String title = '',
  String body = '',
  bool pinned = false,
  bool done = false,
  String by = '',
  DateTime? at,
}) => NoteRow(
  id: id,
  folderId: folder,
  title: title,
  body: body,
  done: done,
  pinned: pinned,
  position: 0,
  createdAt: at ?? t0,
  updatedAt: at ?? t0,
  updatedBy: by,
  purged: false,
  pending: 0,
  edits: 0,
);

NoteFolderRow folderRow(
  String id, {
  String name = 'Lola',
  NoteKind kind = NoteKind.notes,
}) => NoteFolderRow(
  id: id,
  name: name,
  kind: kind.wire,
  position: 1,
  isDefault: id == kDefaultNoteFolderId,
  updatedAt: t0,
  updatedBy: '',
  deleted: false,
  pending: 0,
  edits: 0,
);

/// A repository on [db] whose clock moves a minute per write: the newest
/// change is the last one made.
NotesRepository seeder(NotesDatabase db) {
  var minutes = 0;
  return NotesRepository(db, clock: () => t0.add(Duration(minutes: minutes++)));
}

void main() {
  group('what a card reads out of a body (2488.)', () {
    test('text lines, open items, checked items', () {
      final d = NoteDigest.of(
        '\nMilk first\n- [ ] eggs\n- [x] bread\n  - [X] jam\n\n- [ ] butter\n',
      );
      expect(d.text, ['Milk first']);
      expect(d.open, ['eggs', 'butter']);
      expect(d.checked, 2);
      expect(NoteDigest.of('').isEmpty, isTrue);
      expect(NoteLine.of('- [ ]'), const NoteLine.item(''));
      expect(NoteLine.of('-[ ] no'), const NoteLine.text('-[ ] no'));
    });

    test("a note's name: its title, its first text line, its first item", () {
      expect(noteName(row(title: ' Bevásárló ')), 'Bevásárló');
      expect(noteName(row(body: '\n  \nFirst line\nsecond')), 'First line');
      expect(noteName(row(body: '- [ ] tej')), 'tej');
      expect(noteName(row()), '');
    });

    test('what is open: a task until done, else the unchecked items', () {
      final shopping = row(body: '- [ ] tej\n- [x] kenyér\n- [ ] vaj');
      expect(openInNote(shopping, checklist: false), 2);
      expect(openInNote(shopping, checklist: true), 1);
      expect(openInNote(row(done: true), checklist: true), 0);
    });
  });

  group('the search (2493.)', () {
    test('accent- and case-insensitive, one character for one', () {
      const s = 'Háló Halogén ŐSZ';
      expect(foldNoteText(s), 'halo halogen osz');
      expect(foldNoteText(s).length, s.length);
      expect(noteSearchWords('  Háló   tej '), ['halo', 'tej']);
      expect(noteSearchWords('   '), isEmpty);
    });

    test('every word, in the title, the body or the folder name', () {
      final n = row(title: 'Háló', body: 'a halogén izzó');
      expect(noteMatches(n, ['halo']), isTrue);
      expect(noteMatches(n, ['halo', 'izzo']), isTrue);
      expect(noteMatches(n, ['halo', 'tej']), isFalse);
      expect(noteMatches(n, ['lola']), isFalse);
      expect(noteMatches(n, ['lola'], folder: 'Lola'), isTrue);
    });

    test('the marks: every place, joined where they overlap', () {
      expect(noteMarks('Háló és halogén', ['halo']), [(0, 4), (8, 12)]);
      expect(noteMarks('halogén', ['halo', 'log']), [(0, 5)]);
      expect(noteMarks('tej', const []), isEmpty);
    });

    test('a hit beyond the ninth line: the text starts there', () {
      final lines = [for (var i = 0; i < 12; i++) 'line $i'];
      expect(noteHitLine(lines, ['line 10']), 10);
      expect(noteHitLine(lines, ['line 3']), isNull);
      expect(noteHitLine(lines, const []), isNull);
    });
  });

  group('the sections and More', () {
    final lola = folderRow('f-lola');
    final todo = folderRow('f-todo', name: 'To do', kind: NoteKind.checklist);
    final folders = {lola.id: lola, todo.id: todo};
    final notes = [
      row(id: 'a', title: 'Háló', folder: lola.id, pinned: true),
      row(id: 'b', body: '- [ ] tej\n- [ ] vaj'),
      row(id: 'c', title: 'Festék', folder: todo.id),
      row(id: 'd', title: 'Kész', folder: todo.id, done: true),
    ];

    test('pinned first, then the others; a folder; the words', () {
      final all = notesSections(notes, folders: folders);
      expect(all.pinned.map((n) => n.id), ['a']);
      expect(all.others.map((n) => n.id), ['b', 'c', 'd']);
      expect(notesSections(notes, folder: todo.id).others.map((n) => n.id), [
        'c',
        'd',
      ]);
      // the folder's name is searched too
      final hits = notesSections(notes, words: ['lola'], folders: folders);
      expect(hits.length, 1);
      expect(hits.pinned.single.id, 'a');
    });

    test("More's line: notes · open tasks; else the last note's name", () {
      final o = NotesOverview.of(notes, folders);
      // b: 2 open items, c: 1 open task, d: done
      expect(o, const NotesOverview(notes: 4, open: 3, last: 'Háló'));
      expect(notesLine(l, o), const MoreLine('4 notes · 3 open tasks'));
      expect(
        notesLine(l, const NotesOverview(notes: 1, last: 'Bevásárló')),
        const MoreLine('Bevásárló'),
      );
      expect(
        notesLine(l, const NotesOverview(notes: 2)),
        const MoreLine('2 notes'),
      );
      // no note: the description
      expect(notesLine(l, const NotesOverview()), isNull);
      expect(notesLine(l, null), isNull);
    });

    test('the routes', () {
      expect(Routes.notes, '/more/notes');
      expect(Routes.note('x-1'), '/more/notes/x-1');
      expect(Routes.newNote(), '/more/notes/new');
      expect(Routes.newNote(folder: 'f-1'), '/more/notes/new?folder=f-1');
    });
  });

  group('the grid (N1103)', () {
    testWidgets('each card to the shortest column, the left of equals', (
      t,
    ) async {
      await t.pumpWidget(
        Directionality(
          textDirection: TextDirection.ltr,
          child: Align(
            alignment: Alignment.topLeft,
            child: SizedBox(
              width: 208,
              child: NotesMasonry(
                children: [
                  for (final (i, h) in [100.0, 50.0, 30.0, 80.0].indexed)
                    SizedBox(key: Key('c$i'), height: h),
                ],
              ),
            ),
          ),
        ),
      );
      Rect at(int i) => t.getRect(find.byKey(Key('c$i')));
      // two columns of 100 with 8 between
      expect(at(0), const Rect.fromLTWH(0, 0, 100, 100));
      expect(at(1), const Rect.fromLTWH(108, 0, 100, 50));
      expect(at(2), const Rect.fromLTWH(108, 58, 100, 30));
      expect(at(3), const Rect.fromLTWH(108, 96, 100, 80));
      expect(t.getSize(find.byType(NotesMasonry)), const Size(208, 176));
    });
  });

  group('the page', () {
    late String shopping;
    late String net;
    late String paint;

    Future<TestEnv> openNotes(WidgetTester t, {bool seed = true}) async {
      final env = await pumpDelve(
        t,
        before: (env) async {
          if (!seed) return;
          final repo = seeder(env.notes);
          final lola = await repo.createFolder('Lola');
          paint = await repo.createNote(
            folderId: lola,
            title: 'Festés',
            body: 'Az alj a tavaszi indulás előtt.',
          );
          net = await repo.createNote(
            folderId: lola,
            title: 'Háló',
            body: 'A halogén izzó kell a fedélzetre.',
          );
          shopping = await repo.createNote(
            title: 'Bevásárló',
            body: '- [ ] tej\n- [x] kenyér\n- [ ] vaj',
            pinned: true,
          );
          repo.dispose();
        },
      );
      await t.tap(find.text('More'));
      await t.pumpAndSettle();
      return env;
    }

    Finder card(String id) => find.byKey(ValueKey('note.$id'));

    testWidgets("More's Notes tile: under the strip, its line, it opens the "
        'page', (t) async {
      await openNotes(t);
      final tile = find.byKey(const Key('more.tile.notes'));
      expect(tile, findsOneWidget);
      expect(
        t
            .widget<Text>(
              find.descendant(
                of: find.byKey(const Key('more.line.notes')),
                matching: find.byType(Text),
              ),
            )
            .data,
        '3 notes · 2 open tasks',
      );
      // full width, 10 under the strip
      final rect = t.getRect(tile);
      expect(rect.left, 14);
      expect(rect.width, 448 - 28);
      final strip = t.getRect(find.byKey(const Key('more.power')));
      expect(rect.top - strip.bottom, closeTo(10, 0.01));
      await t.tap(tile);
      await t.pumpAndSettle();
      expect(find.byKey(const Key('subPage.bar')), findsOneWidget);
      expect(find.byKey(const Key('notes.search')), findsOneWidget);
    });

    testWidgets('pinned first, then the others, in two staggered columns', (
      t,
    ) async {
      await openNotes(t);
      await t.tap(find.byKey(const Key('more.tile.notes')));
      await t.pumpAndSettle();
      expect(find.byKey(const Key('notes.section.pinned')), findsOneWidget);
      expect(find.byKey(const Key('notes.section.others')), findsOneWidget);
      // the shopping list: its open items with boxes, the checked one counted
      expect(
        find.descendant(
          of: card(shopping),
          matching: find.byKey(const Key('note.box')),
        ),
        findsNWidgets(2),
      );
      expect(
        find.descendant(of: card(shopping), matching: find.text('+ 1 checked')),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: card(shopping),
          matching: find.byKey(const Key('note.pin')),
        ),
        findsOneWidget,
      );
      // Others: the newest change first – Háló left, Festés right
      final a = t.getRect(card(net));
      final b = t.getRect(card(paint));
      expect(a.left, 8);
      expect(a.width, (448 - 16 - 8) / 2);
      expect(b.left, 8 + a.width + 8);
      expect(b.top, a.top);
      expect(t.getRect(card(shopping)).bottom, lessThan(a.top));
      // the outline: 1 dp outline, radius 12, no fill
      final material = t.widget<Material>(
        find.descendant(of: card(net), matching: find.byType(Material)).first,
      );
      final shape = material.shape! as RoundedRectangleBorder;
      expect(shape.borderRadius, BorderRadius.circular(12));
      expect(shape.side.width, 1);
      expect(material.type, MaterialType.transparency);
    });

    testWidgets('search: accents and case do not matter, the scope chip, no '
        'results', (t) async {
      await openNotes(t);
      await t.tap(find.byKey(const Key('more.tile.notes')));
      await t.pumpAndSettle();
      await t.enterText(find.byKey(const Key('notes.search')), 'halo');
      await t.pumpAndSettle();
      expect(card(net), findsOneWidget);
      expect(card(paint), findsNothing);
      expect(card(shopping), findsNothing);
      expect(
        t.widget<Text>(find.byKey(const Key('notes.searchCount'))).data,
        '1 note',
      );
      // on All there is no wider scope
      expect(find.byKey(const Key('notes.allFolders')), findsNothing);

      // in the default folder: nothing; Search all folders finds it
      await t.tap(find.byKey(const Key('notes.chip.$kDefaultNoteFolderId')));
      await t.pumpAndSettle();
      expect(find.byKey(const Key('notes.noResults')), findsOneWidget);
      expect(find.text('Nothing in Notes matches'), findsOneWidget);
      await t.tap(find.byKey(const Key('notes.searchAll')));
      await t.pumpAndSettle();
      expect(card(net), findsOneWidget);

      // close: the chip's notes again, the scope back to the chip
      await t.tap(find.byKey(const Key('notes.searchClose')));
      await t.pumpAndSettle();
      expect(card(shopping), findsOneWidget);
      expect(card(net), findsNothing);
      await t.enterText(find.byKey(const Key('notes.search')), 'halo');
      await t.pumpAndSettle();
      expect(find.byKey(const Key('notes.noResults')), findsOneWidget);
    });

    testWidgets('a chip shows its folder; an empty one says so', (t) async {
      await openNotes(t);
      await t.tap(find.byKey(const Key('more.tile.notes')));
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('notes.chip.$kDefaultNoteFolderId')));
      await t.pumpAndSettle();
      expect(card(shopping), findsOneWidget);
      expect(card(net), findsNothing);
      // only a pinned note: no Others label
      expect(find.byKey(const Key('notes.section.pinned')), findsOneWidget);
      expect(find.byKey(const Key('notes.section.others')), findsNothing);
    });

    testWidgets('no notes at all: the empty state', (t) async {
      await openNotes(t, seed: false);
      expect(
        find.descendant(
          of: find.byKey(const Key('more.line.notes')),
          matching: find.text('Text and checklists, on the phone first'),
        ),
        findsOneWidget,
      );
      await t.tap(find.byKey(const Key('more.tile.notes')));
      await t.pumpAndSettle();
      expect(find.byKey(const Key('notes.empty')), findsOneWidget);
      expect(find.byKey(const Key('notes.new')), findsOneWidget);
    });

    testWidgets('the new-note button: a note with its first letters, its '
        'card after (N1124)', (t) async {
      final env = await openNotes(t, seed: false);
      await t.tap(find.byKey(const Key('more.tile.notes')));
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('notes.new')));
      await t.pumpAndSettle();
      // J5a: the body's first block
      expect(find.byKey(const Key('noteEditor.text.0')), findsOneWidget);
      await t.enterText(find.byKey(const Key('noteEditor.text.0')), 'Kenyér');
      await t.pump(const Duration(milliseconds: 600));
      await t.pumpAndSettle();
      final notes = await t.runAsync(() => env.notes.watchLiveNotes().first);
      expect(notes!.single.body, 'Kenyér');
      expect(notes.single.folderId, kDefaultNoteFolderId);
      // made here: everything waits for the upload
      expect(notes.single.pending, NoteFields.all);
      await t.pageBack();
      await t.pumpAndSettle();
      expect(card(notes.single.id), findsOneWidget);
    });

    testWidgets('a new note left empty is not kept', (t) async {
      final env = await openNotes(t, seed: false);
      await t.tap(find.byKey(const Key('more.tile.notes')));
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('notes.new')));
      await t.pumpAndSettle();
      await t.pageBack();
      await t.pumpAndSettle();
      final notes = await t.runAsync(() => env.notes.watchLiveNotes().first);
      expect(notes, isEmpty);
      expect(find.byKey(const Key('notes.empty')), findsOneWidget);
    });

    testWidgets('a card opens its note; what is typed is kept on the way out', (
      t,
    ) async {
      final env = await openNotes(t);
      await t.tap(find.byKey(const Key('more.tile.notes')));
      await t.pumpAndSettle();
      await t.tap(card(net));
      await t.pumpAndSettle();
      // J5a: a block's field starts with its zero-width mark
      expect(find.textContaining('A halogén izzó kell'), findsOneWidget);
      await t.enterText(find.byKey(const Key('noteEditor.title')), 'Háló 2');
      // back at once: the write goes as the page leaves
      await t.pageBack();
      await t.pumpAndSettle();
      final note = await t.runAsync(() => env.notes.note(net));
      expect(note!.title, 'Háló 2');
      expect(note.pending & NoteFields.title, NoteFields.title);
      expect(
        find.descendant(of: card(net), matching: find.text('Háló 2')),
        findsOneWidget,
      );
    });

    testWidgets('pin in the editor: the card goes to Pinned', (t) async {
      final env = await openNotes(t);
      await t.tap(find.byKey(const Key('more.tile.notes')));
      await t.pumpAndSettle();
      await t.tap(card(paint));
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('noteEditor.pin')));
      await t.pumpAndSettle();
      await t.pageBack();
      await t.pumpAndSettle();
      final note = await t.runAsync(() => env.notes.note(paint));
      expect(note!.pinned, isTrue);
      expect(
        t.getRect(card(paint)).top,
        lessThan(t.getRect(find.byKey(const Key('notes.section.others'))).top),
      );
    });

    testWidgets('the chips’ +: a new folder, its type, and its chip chosen', (
      t,
    ) async {
      final env = await openNotes(t);
      await t.tap(find.byKey(const Key('more.tile.notes')));
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('notes.chip.add')));
      await t.pumpAndSettle();
      expect(find.byKey(const Key('notes.newFolder')), findsOneWidget);
      // no name: Create does nothing
      expect(
        t
            .widget<FilledButton>(find.byKey(const Key('notes.folderCreate')))
            .onPressed,
        isNull,
      );
      await t.enterText(
        find.byKey(const Key('notes.folderName')),
        '  To   do ',
      );
      await t.tap(find.byKey(const Key('notes.type.checklist')));
      await t.pump();
      await t.tap(find.byKey(const Key('notes.folderCreate')));
      await t.pumpAndSettle();
      final folders = await t.runAsync(() => env.notes.watchFolders().first);
      final todo = folders!.singleWhere((f) => f.name == 'To do');
      expect(todo.kind, 'checklist');
      // its chip is chosen: an empty folder
      expect(find.byKey(const Key('notes.emptyFolder')), findsOneWidget);
      expect(find.text('Tap + to add the first task.'), findsOneWidget);
    });
  });
}
