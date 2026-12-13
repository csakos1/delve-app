import 'package:delve/api/models/notes.dart';
import 'package:delve/app/platform.dart';
import 'package:delve/l10n/app_localizations.dart';
import 'package:delve/notes/notes_database.dart';
import 'package:delve/notes/notes_repository.dart';
import 'package:delve/ui/desktop/notes_area.dart';
import 'package:delve/ui/desktop/shortcut_sheet.dart';
import 'package:delve/ui/screens/connection_log_screen.dart';
import 'package:delve/ui/screens/note_editor_screen.dart';
import 'package:delve/ui/screens/notes_folders_screen.dart';
import 'package:delve/ui/screens/notes_screen.dart';
import 'package:delve/ui/screens/notes_trash_screen.dart';
import 'package:delve/ui/widgets/note_card.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/harness.dart';

// J7a: Notes in the desktop layout (Components → Notes → “Desktop
// (Workbench)”, 38-27) – the rail item, the list pane (search, chips, one
// column of dense cards, the open note marked), the editor in the content
// (pane header, reading column), a new note, Folders and Trash, the keys.
// J7b: Ctrl+N, Ctrl+Shift+C, the right click, Select mode (Ctrl / Shift
// click, Ctrl+A, Esc), Del, the status bar's segment, Move to as a dialog.

final _linux = PlatformCaps.linux(host: 'archlinux');
const _frame = Size(1440, 900);
final DateTime t0 = DateTime.utc(2026, 12, 12, 9);

Future<void> _ctrl(WidgetTester t, LogicalKeyboardKey key) async {
  await t.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
  await t.sendKeyEvent(key);
  await t.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
  await t.pumpAndSettle();
}

/// [key] with Ctrl (and Shift) held.
Future<void> _chord(
  WidgetTester t,
  LogicalKeyboardKey key, {
  bool shift = false,
}) async {
  await t.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
  if (shift) await t.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
  await t.sendKeyEvent(key);
  if (shift) await t.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
  await t.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
  await t.pumpAndSettle();
}

/// A click on [target] with [modifier] held.
Future<void> _clickWith(
  WidgetTester t,
  LogicalKeyboardKey modifier,
  Finder target,
) async {
  await t.sendKeyDownEvent(modifier);
  await t.tap(target);
  await t.sendKeyUpEvent(modifier);
  await t.pumpAndSettle();
}

NotesRepository seeder(NotesDatabase db) {
  var minutes = 0;
  return NotesRepository(db, clock: () => t0.add(Duration(minutes: minutes++)));
}

void main() {
  group('where a Notes location goes', () {
    test('the page in the content, the note marked in the list', () {
      expect(notesPageOf('/more/notes'), isNull);
      expect(notesPageOf('/more/notes/abc'), 'abc');
      expect(notesPageOf('/more/notes/new?folder=f&n=1'), 'new');
      expect(notesPageOf('/more/watches/x'), isNull);
      expect(openNoteOf(null, 'm'), isNull);
      expect(openNoteOf('folders', 'm'), isNull);
      expect(openNoteOf('trash', null), isNull);
      expect(openNoteOf('new', null), isNull);
      expect(openNoteOf('new', 'm'), 'm');
      expect(openNoteOf('abc', 'm'), 'abc');
      final at = Uri.parse(desktopNewNoteLocation('f'));
      expect(at.path, '/more/notes/new');
      expect(at.queryParameters['folder'], 'f');
      expect(at.queryParameters['n'], isNotEmpty);
      expect(Uri.parse(desktopNewNoteLocation(null)).queryParameters.keys, [
        'n',
      ]);
    });

    test("J7b: the shortcut sheet has the Notes' keys", () {
      final l = lookupAppLocalizations(const Locale('en'));
      final lines = [
        for (final column in shortcutColumns(l, tools: false))
          for (final group in column)
            if (group.title == l.notesTitle) ...group.lines,
      ];
      expect(
        [for (final line in lines) (line.label, line.keys.join(' '))],
        [
          (l.notesNew, 'Ctrl+N'),
          (l.notesBarItem, 'Ctrl+Shift+C'),
          (l.shortcutsNoteSelect, 'Ctrl+Click'),
          (l.shortcutsNoteRange, 'Shift+Click'),
          (l.shortcutsSelectAll, 'Ctrl+A'),
          (l.shortcutsTrash, 'Del'),
        ],
      );
    });
  });

  group('Notes in the Workbench (J7a)', () {
    late String lola;
    late String todo;
    late String paint;
    late String net;
    late String shopping;

    Future<TestEnv> openNotes(WidgetTester t) async {
      final env = await pumpDelve(
        t,
        caps: _linux,
        window: _frame,
        before: (env) async {
          final repo = seeder(env.notes);
          lola = await repo.createFolder('Lola');
          todo = await repo.createFolder('Teendők', kind: NoteKind.checklist);
          paint = await repo.createNote(
            folderId: lola,
            title: 'Festés',
            body: 'Az alj a tavaszi indulás előtt.',
          );
          net = await repo.createNote(
            folderId: lola,
            title: 'Háló',
            body: [
              'A halogén izzó kell a fedélzetre.',
              'Második sor.',
              'Harmadik sor.',
              'Negyedik sor.',
              'Ötödik sor.',
              'Hatodik sor.',
              'Hetedik sor.',
            ].join('\n'),
          );
          shopping = await repo.createNote(
            title: 'Bevásárló',
            body: '- [ ] tej\n- [x] kenyér\n- [ ] vaj',
            pinned: true,
          );
          repo.dispose();
        },
      );
      await t.tap(find.byKey(const Key('rail.notes')));
      await t.pumpAndSettle();
      return env;
    }

    Finder card(String id) => find.byKey(ValueKey('note.$id'));

    bool open(WidgetTester t, String id) => t
        .widget<NoteCardShell>(
          find.descendant(of: card(id), matching: find.byType(NoteCardShell)),
        )
        .open;

    testWidgets('the rail: Notes after the Dashboard; the list pane and the '
        'placeholder; no button; the search 36, the chips 28', (t) async {
      await openNotes(t);
      final dashboard = t.getRect(find.byKey(const Key('rail.dashboard')));
      final notes = t.getRect(find.byKey(const Key('rail.notes')));
      final news = t.getRect(find.byKey(const Key('rail.news')));
      expect(notes.top, greaterThan(dashboard.top));
      expect(notes.top, lessThan(news.top));
      expect(find.byType(NotesScreen), findsOneWidget);
      expect(find.byKey(const Key('notes.placeholder')), findsOneWidget);
      expect(find.byKey(const Key('notes.new')), findsOneWidget);
      expect(find.byKey(const Key('notes.menu')), findsOneWidget);
      expect(find.byType(FloatingActionButton), findsNothing);
      expect(find.byKey(const Key('subPage.bar')), findsNothing);
      expect(t.getSize(find.byKey(const Key('notes.searchBox'))).height, 36);
      expect(find.byKey(const Key('notes.searchKey')), findsOneWidget);
      expect(t.getSize(find.byKey(const Key('notes.chip.all'))).height, 28);
      expect(t.getSize(find.byKey(Key('notes.chip.$todo'))).height, 28);
      expect(find.byKey(const Key('notes.section.pinned')), findsOneWidget);
    });

    testWidgets('the cards in one column, 12 from the sides, at most four '
        'lines of text at 13 / 18', (t) async {
      await openNotes(t);
      final list = t.getRect(find.byKey(const Key('pane.list')));
      final a = t.getRect(card(net));
      final b = t.getRect(card(paint));
      expect(a.left, b.left);
      expect(a.width, b.width);
      expect(a.left - list.left, 12);
      expect(b.top, greaterThan(a.bottom));
      final preview = find.descendant(
        of: card(net),
        matching: find.byKey(const Key('note.preview')),
      );
      expect(t.widget<Text>(preview).maxLines, 4);
      expect(t.getSize(preview).height, closeTo(4 * 18, 0.5));
    });

    testWidgets('a card opens its note in the content: the list stays, the '
        'card is marked; the pane header, the reading column', (t) async {
      await openNotes(t);
      await t.tap(card(net));
      await t.pumpAndSettle();
      expect(find.byType(NotesScreen), findsOneWidget);
      expect(find.byKey(ValueKey('noteEditor.$net')), findsOneWidget);
      expect(find.byKey(const Key('noteEditor.deskBar')), findsOneWidget);
      expect(find.byKey(const Key('noteEditor.folder')), findsOneWidget);
      expect(find.byKey(const Key('noteEditor.pin')), findsOneWidget);
      expect(find.byKey(const Key('noteEditor.menu')), findsOneWidget);
      expect(find.byType(BackButton), findsNothing);
      expect(find.byKey(const Key('subPage.bar')), findsNothing);
      expect(find.byKey(const Key('noteEditor.keyboardBar')), findsNothing);
      expect(open(t, net), isTrue);
      expect(open(t, paint), isFalse);
      // made here, the sync off: it waits for the upload
      expect(
        t.widget<Text>(find.byKey(const Key('noteEditor.status'))).data,
        endsWith('· not synced yet'),
      );
      // the title in the 720 reading column, in the middle of the content
      final content = t.getRect(find.byKey(const Key('pane.content')));
      final title = t.getRect(find.byKey(const Key('noteEditor.title')));
      expect(title.width, closeTo(720, 1));
      expect(title.center.dx, closeTo(content.center.dx, 2));

      // another card: another note, the mark moves
      await t.tap(card(paint));
      await t.pumpAndSettle();
      expect(find.byKey(ValueKey('noteEditor.$paint')), findsOneWidget);
      expect(find.byKey(ValueKey('noteEditor.$net')), findsNothing);
      expect(open(t, paint), isTrue);
      expect(open(t, net), isFalse);
    });

    testWidgets('⋯ → Delete in the content: back to the placeholder, into '
        'the Trash, Undo', (t) async {
      final env = await openNotes(t);
      await t.tap(card(net));
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('noteEditor.menu')));
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('noteEditor.menu.delete')));
      await t.pumpAndSettle();
      expect(find.byType(NoteEditorScreen), findsNothing);
      expect(find.byKey(const Key('notes.placeholder')), findsOneWidget);
      expect(card(net), findsNothing);
      expect(find.text('1 note moved to Trash'), findsOneWidget);
      var note = await t.runAsync(() => env.notes.note(net));
      expect(note!.trashedAt, isNotNull);
      await t.tap(find.byKey(const Key('notes.undo')));
      await t.pumpAndSettle();
      note = await t.runAsync(() => env.notes.note(net));
      expect(note!.trashedAt, isNull);
      expect(card(net), findsOneWidget);
    });

    testWidgets('J / K step through the notes: the pinned first, then the '
        'newest', (t) async {
      await openNotes(t);
      await t.sendKeyEvent(LogicalKeyboardKey.keyJ);
      await t.pumpAndSettle();
      expect(find.byKey(ValueKey('noteEditor.$shopping')), findsOneWidget);
      await t.sendKeyEvent(LogicalKeyboardKey.keyJ);
      await t.pumpAndSettle();
      expect(find.byKey(ValueKey('noteEditor.$net')), findsOneWidget);
      await t.sendKeyEvent(LogicalKeyboardKey.keyK);
      await t.pumpAndSettle();
      expect(find.byKey(ValueKey('noteEditor.$shopping')), findsOneWidget);
    });

    testWidgets('+ opens a new note in the content; its first letters make '
        'it and mark its card; + again is a fresh page', (t) async {
      final env = await openNotes(t);
      await t.tap(find.byKey(const Key('notes.new')));
      await t.pumpAndSettle();
      expect(find.byType(NoteEditorScreen), findsOneWidget);
      expect(find.byType(NotesScreen), findsOneWidget);
      await t.enterText(find.byKey(const Key('noteEditor.text.0')), 'Kenyér');
      await t.pump(const Duration(milliseconds: 600));
      await t.pumpAndSettle();
      final notes = await t.runAsync(() => env.notes.watchLiveNotes().first);
      final made = notes!.where((n) => n.body == 'Kenyér').single;
      expect(made.folderId, kDefaultNoteFolderId);
      expect(card(made.id), findsOneWidget);
      expect(open(t, made.id), isTrue);
      expect(find.byKey(const Key('noteEditor.status')), findsOneWidget);

      await t.tap(find.byKey(const Key('notes.new')));
      await t.pumpAndSettle();
      expect(find.byType(NoteEditorScreen), findsOneWidget);
      expect(find.byKey(const Key('noteEditor.status')), findsNothing);
      expect(open(t, made.id), isFalse);
      expect(card(made.id), findsOneWidget);
    });

    testWidgets('⋯ → Folders and Trash open in the content; their back leads '
        'to the notes', (t) async {
      await openNotes(t);
      await t.tap(find.byKey(const Key('notes.menu')));
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('notes.menu.folders')));
      await t.pumpAndSettle();
      expect(find.byType(NotesFoldersScreen), findsOneWidget);
      expect(find.byType(NotesScreen), findsOneWidget);
      expect(find.byKey(const Key('notes.folders.add')), findsOneWidget);
      expect(find.byKey(const Key('subPage.bar')), findsNothing);
      await t.tap(find.byKey(const Key('page.back')));
      await t.pumpAndSettle();
      expect(find.byType(NotesFoldersScreen), findsNothing);
      expect(find.byKey(const Key('notes.placeholder')), findsOneWidget);

      await t.tap(find.byKey(const Key('notes.menu')));
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('notes.menu.trash')));
      await t.pumpAndSettle();
      expect(find.byType(NotesTrashScreen), findsOneWidget);
      expect(find.byKey(const Key('notes.trash.empty')), findsOneWidget);
      await t.tap(find.byKey(const Key('page.back')));
      await t.pumpAndSettle();
      expect(find.byType(NotesTrashScreen), findsNothing);
      expect(find.byKey(const Key('notes.placeholder')), findsOneWidget);
    });

    testWidgets('Ctrl+F: the search takes the focus; Esc clears it', (t) async {
      await openNotes(t);
      await _ctrl(t, LogicalKeyboardKey.keyF);
      final field = find.byKey(const Key('notes.search'));
      expect(t.widget<TextField>(field).focusNode!.hasFocus, isTrue);
      await t.enterText(field, 'halo');
      await t.pumpAndSettle();
      expect(card(net), findsOneWidget);
      expect(card(paint), findsNothing);
      expect(find.byKey(const Key('notes.searchClose')), findsOneWidget);
      await t.sendKeyEvent(LogicalKeyboardKey.escape);
      await t.pumpAndSettle();
      expect(t.widget<TextField>(field).controller!.text, isEmpty);
      expect(t.widget<TextField>(field).focusNode!.hasFocus, isFalse);
      expect(card(paint), findsOneWidget);
    });

    testWidgets('a Checklist folder: + opens the quick-add row; Enter adds a '
        'task, Esc closes the row', (t) async {
      final env = await openNotes(t);
      await t.tap(find.byKey(Key('notes.chip.$todo')));
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('notes.new')));
      await t.pumpAndSettle();
      expect(find.byKey(const Key('notes.quickAdd')), findsOneWidget);
      expect(find.byType(NoteEditorScreen), findsNothing);
      await t.enterText(find.byKey(const Key('notes.quickAddField')), 'Tej');
      await t.testTextInput.receiveAction(TextInputAction.done);
      await t.pumpAndSettle();
      final notes = await t.runAsync(() => env.notes.watchLiveNotes().first);
      final task = notes!.where((n) => n.title == 'Tej').single;
      expect(task.folderId, todo);
      expect(
        find.descendant(of: card(task.id), matching: find.byType(TaskCheck)),
        findsOneWidget,
      );
      expect(
        t
            .getSize(
              find.descendant(
                of: card(task.id),
                matching: find.byKey(const Key('note.check')),
              ),
            )
            .width,
        20,
      );
      await t.sendKeyEvent(LogicalKeyboardKey.escape);
      await t.pumpAndSettle();
      expect(find.byKey(const Key('notes.quickAdd')), findsNothing);
    });

    testWidgets('J7b: Ctrl+N is a new note in Notes – in a Checklist folder '
        'the quick-add row', (t) async {
      await openNotes(t);
      await _chord(t, LogicalKeyboardKey.keyN);
      expect(find.byType(NoteEditorScreen), findsOneWidget);
      expect(find.byType(NotesScreen), findsOneWidget);
      expect(find.byKey(const Key('noteEditor.deskBar')), findsOneWidget);
      await t.tap(find.byKey(Key('notes.chip.$todo')));
      await t.pumpAndSettle();
      await _chord(t, LogicalKeyboardKey.keyN);
      expect(find.byKey(const Key('notes.quickAdd')), findsOneWidget);
    });

    testWidgets('J7b: Ctrl+Shift+C in the editor makes the line an item', (
      t,
    ) async {
      final env = await openNotes(t);
      await t.tap(card(paint));
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('noteEditor.text.0')));
      await t.pump();
      await _chord(t, LogicalKeyboardKey.keyC, shift: true);
      await t.pump(const Duration(milliseconds: 600));
      await t.pumpAndSettle();
      final note = await t.runAsync(() => env.notes.note(paint));
      expect(note!.body, '- [ ] Az alj a tavaszi indulás előtt.');
    });

    testWidgets("J7b: a right click is the card's menu – Pin, Delete", (
      t,
    ) async {
      final env = await openNotes(t);
      await t.tap(card(paint), buttons: kSecondaryMouseButton);
      await t.pumpAndSettle();
      for (final a in ['move', 'pin', 'duplicate', 'select', 'delete']) {
        expect(find.byKey(Key('notes.cardMenu.$a')), findsOneWidget);
      }
      // the right click does not open the note
      expect(find.byType(NoteEditorScreen), findsNothing);
      await t.tap(find.byKey(const Key('notes.cardMenu.pin')));
      await t.pumpAndSettle();
      var note = await t.runAsync(() => env.notes.note(paint));
      expect(note!.pinned, isTrue);

      await t.tap(card(paint), buttons: kSecondaryMouseButton);
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('notes.cardMenu.delete')));
      await t.pumpAndSettle();
      note = await t.runAsync(() => env.notes.note(paint));
      expect(note!.trashedAt, isNotNull);
      expect(card(paint), findsNothing);
      expect(find.text('1 note moved to Trash'), findsOneWidget);
    });

    testWidgets('J7b: Ctrl+click picks a card, Shift+click the cards up to '
        'one; the bar over the header; Ctrl+A; Esc ends it', (t) async {
      await openNotes(t);
      String count() =>
          t.widget<Text>(find.byKey(const Key('notes.select.count'))).data!;
      await _clickWith(t, LogicalKeyboardKey.controlLeft, card(shopping));
      expect(find.byType(NoteEditorScreen), findsNothing);
      expect(find.byKey(const Key('notes.selectBar')), findsOneWidget);
      expect(t.getSize(find.byKey(const Key('notes.selectBar'))).height, 48);
      expect(count(), '1 selected');
      // shown: Bevásárló (pinned), Háló, Festés
      await _clickWith(t, LogicalKeyboardKey.shiftLeft, card(paint));
      expect(count(), '3 selected');
      await _clickWith(t, LogicalKeyboardKey.controlLeft, card(net));
      expect(count(), '2 selected');
      await t.sendKeyEvent(LogicalKeyboardKey.escape);
      await t.pumpAndSettle();
      expect(find.byKey(const Key('notes.selectBar')), findsNothing);

      await _clickWith(t, LogicalKeyboardKey.controlLeft, card(net));
      await _chord(t, LogicalKeyboardKey.keyA);
      expect(count(), '3 selected');
      await t.tap(find.byKey(const Key('notes.select.close')));
      await t.pumpAndSettle();
      expect(find.byKey(const Key('notes.selectBar')), findsNothing);
    });

    testWidgets('J7b: Del sends the open note to the Trash; in Select mode '
        'the picked ones', (t) async {
      final env = await openNotes(t);
      await t.tap(card(net));
      await t.pumpAndSettle();
      await t.sendKeyEvent(LogicalKeyboardKey.delete);
      await t.pumpAndSettle();
      expect(find.byType(NoteEditorScreen), findsNothing);
      expect(find.byKey(const Key('notes.placeholder')), findsOneWidget);
      expect(card(net), findsNothing);
      expect(find.text('1 note moved to Trash'), findsOneWidget);
      var note = await t.runAsync(() => env.notes.note(net));
      expect(note!.trashedAt, isNotNull);

      await _clickWith(t, LogicalKeyboardKey.controlLeft, card(paint));
      await _clickWith(t, LogicalKeyboardKey.controlLeft, card(shopping));
      await t.sendKeyEvent(LogicalKeyboardKey.delete);
      await t.pumpAndSettle();
      expect(find.text('2 notes moved to Trash'), findsOneWidget);
      note = await t.runAsync(() => env.notes.note(shopping));
      expect(note!.trashedAt, isNotNull);
      expect(find.byKey(const Key('notes.selectBar')), findsNothing);
    });

    testWidgets("J7b: the status bar's notes segment – only in Notes; a click "
        'with no sync opens the Connection log', (t) async {
      await openNotes(t);
      final segment = find.byKey(const Key('status.notes'));
      expect(segment, findsOneWidget);
      expect(
        t
            .widget<Text>(
              find.descendant(of: segment, matching: find.byType(Text)),
            )
            .data,
        startsWith('3 notes'),
      );
      await t.tap(find.byKey(const Key('rail.dashboard')));
      await t.pumpAndSettle();
      expect(segment, findsNothing);
      await t.tap(find.byKey(const Key('rail.notes')));
      await t.pumpAndSettle();
      await t.tap(segment);
      await t.pumpAndSettle();
      expect(find.byType(ConnectionLogScreen), findsOneWidget);
    });

    testWidgets('J7b (N1156): Move to is a dialog on the desktop', (t) async {
      final env = await openNotes(t);
      await t.tap(card(net));
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('noteEditor.folder')));
      await t.pumpAndSettle();
      expect(find.byKey(const Key('desktop.dialog')), findsOneWidget);
      expect(find.byType(BottomSheet), findsNothing);
      await t.tap(find.byKey(const Key('notes.moveTo.$kDefaultNoteFolderId')));
      await t.pumpAndSettle();
      expect(find.byKey(const Key('desktop.dialog')), findsNothing);
      final note = await t.runAsync(() => env.notes.note(net));
      expect(note!.folderId, kDefaultNoteFolderId);
    });
  });
}
