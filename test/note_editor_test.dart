import 'package:delve/l10n/app_localizations.dart';
import 'package:delve/notes/note_blocks.dart';
import 'package:delve/notes/notes_database.dart';
import 'package:delve/notes/notes_repository.dart';
import 'package:delve/theme/delve_notes.dart';
import 'package:delve/theme/delve_theme.dart';
import 'package:delve/ui/widgets/note_blocks_editor.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/harness.dart';

// J5a: the note editor – the body as blocks (text, items, “N checked”),
// Enter and Backspace in them, the keyboard bar's ☐, the folder pill, the ⋮
// menu, a conflict copy's banner and a note that changes elsewhere.

final DateTime t0 = DateTime.utc(2026, 12, 12, 9);
const String zw = kBlockMark;

NotesRepository seeder(NotesDatabase db) {
  var minutes = 0;
  return NotesRepository(db, clock: () => t0.add(Duration(minutes: minutes++)));
}

void main() {
  group('a body as blocks (2489.)', () {
    test(
      'text blocks, items, the checked apart; written back in that order',
      () {
        final b = parseNoteBlocks('Bevásárló\n\n- [ ] tej\n- [x] kenyér\nmég');
        expect(b.open, const [
          NoteBlock.text('Bevásárló\n'),
          NoteBlock.item('tej'),
          NoteBlock.text('még'),
        ]);
        expect(b.checked, const [NoteBlock.item('kenyér', checked: true)]);
        expect(
          serializeNoteBlocks(b.open, b.checked),
          'Bevásárló\n\n- [ ] tej\nmég\n- [x] kenyér',
        );
        // an empty body is one empty text block; an empty item stays one
        expect(parseNoteBlocks('').open, const [NoteBlock.text('')]);
        expect(serializeNoteBlocks(const [NoteBlock.text('')], const []), '');
        expect(
          serializeNoteBlocks(const [NoteBlock.item('')], const []),
          '- [ ]',
        );
      },
    );

    test("a conflict copy's title", () {
      expect(noteConflict('Háló (conflict · pixel 14:32)'), (
        base: 'Háló',
        by: 'pixel',
        at: '14:32',
      ));
      expect(noteConflict('Háló'), isNull);
    });
  });

  group('the block editor', () {
    late List<String> bodies;

    Future<GlobalKey<NoteBlocksEditorState>> pump(
      WidgetTester t,
      String body,
    ) async {
      bodies = [];
      final key = GlobalKey<NoteBlocksEditorState>();
      await t.pumpWidget(
        MaterialApp(
          theme: buildDelveTheme(),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(
            body: NoteBlocksEditor(key: key, body: body, onChanged: bodies.add),
          ),
        ),
      );
      await t.pump();
      return key;
    }

    Finder item(int id) => find.byKey(Key('noteEditor.item.$id'));
    Finder text(int id) => find.byKey(Key('noteEditor.text.$id'));

    testWidgets('the blocks; the checked ones behind “N checked”', (t) async {
      await pump(t, 'Bevásárló\n- [ ] tej\n- [x] kenyér');
      expect(text(0), findsOneWidget);
      expect(item(1), findsOneWidget);
      // checked: collapsed by default
      expect(item(2), findsNothing);
      expect(
        t.widget<Text>(find.byKey(const Key('noteEditor.checkedCount'))).data,
        '1 checked',
      );
      await t.tap(find.byKey(const Key('noteEditor.checked')));
      await t.pump();
      expect(item(2), findsOneWidget);
    });

    testWidgets('Enter in an item makes the next; in an empty one, text', (
      t,
    ) async {
      final key = await pump(t, 'Bevásárló\n- [ ] tej');
      await t.enterText(item(1), '${zw}tej\nvaj');
      await t.pump();
      expect(key.currentState!.body, 'Bevásárló\n- [ ] tej\n- [ ] vaj');
      expect(item(2), findsOneWidget);
      // Enter at the end: an empty item; Enter in it: text again
      await t.enterText(item(2), '${zw}vaj\n');
      await t.pump();
      expect(item(3), findsOneWidget);
      await t.enterText(item(3), '$zw\n');
      await t.pump();
      expect(item(3), findsNothing);
      expect(text(3), findsOneWidget);
      expect(key.currentState!.body, 'Bevásárló\n- [ ] tej\n- [ ] vaj');
      expect(bodies.last, key.currentState!.body);
    });

    testWidgets('Enter, then Backspace: the same field keeps the focus and '
        'the keyboard (#110)', (t) async {
      final key = await pump(t, 'Bevásárló\n- [ ] tej');
      EditableTextState field(Finder f) => t.state<EditableTextState>(
        find.descendant(of: f, matching: find.byType(EditableText)),
      );
      await t.enterText(item(1), '${zw}tej\n');
      await t.pump();
      await t.pump();
      expect(item(2), findsOneWidget);
      final before = field(item(2));
      expect(before.widget.focusNode.hasFocus, isTrue);
      // Backspace in the new, empty item: it turns into text – in the same
      // field, still focused, the keyboard still connected
      await t.enterText(item(2), '');
      await t.pump();
      await t.pump();
      expect(item(2), findsNothing);
      expect(text(2), findsOneWidget);
      final after = field(text(2));
      expect(after, same(before));
      expect(after.widget.focusNode.hasFocus, isTrue);
      expect(t.testTextInput.hasAnyClients, isTrue);
      expect(after.widget.controller.selection.baseOffset, 1);
      expect(key.currentState!.body, 'Bevásárló\n- [ ] tej');
    });

    testWidgets('Backspace at the start of an item: text, joined above', (
      t,
    ) async {
      final key = await pump(t, 'Bevásárló\n- [ ] tej\n- [ ] vaj');
      // the mark went: only the text is left
      await t.enterText(item(1), 'tej');
      await t.pump();
      expect(key.currentState!.body, 'Bevásárló\ntej\n- [ ] vaj');
      expect(item(1), findsNothing);
      // the text under an item: its first line joins the item
      final key2 = await pump(t, '- [ ] tej\nés vaj\nmég');
      await t.enterText(text(1), 'és vaj\nmég');
      await t.pump();
      expect(key2.currentState!.body, '- [ ] tejés vaj\nmég');
    });

    testWidgets('a box checks its item: it rests, then goes under “N '
        'checked”; a checked one comes back', (t) async {
      final key = await pump(t, 'Bevásárló\n- [ ] tej\n- [x] kenyér');
      await t.tap(find.byKey(const Key('noteEditor.box.1')));
      await t.pump();
      // resting where it was, already checked in the body
      expect(item(1), findsOneWidget);
      expect(key.currentState!.body, 'Bevásárló\n- [x] tej\n- [x] kenyér');
      await t.pump(const Duration(milliseconds: 400));
      await t.pump();
      // on its way into the closed row: counted already
      expect(
        t.widget<Text>(find.byKey(const Key('noteEditor.checkedCount'))).data,
        '2 checked',
      );
      await t.pumpAndSettle();
      expect(item(1), findsNothing);
      // the newest first
      expect(key.currentState!.body, 'Bevásárló\n- [x] tej\n- [x] kenyér');
      await t.tap(find.byKey(const Key('noteEditor.checked')));
      await t.pump();
      await t.tap(find.byKey(const Key('noteEditor.box.2')));
      await t.pump();
      expect(key.currentState!.body, 'Bevásárló\n- [ ] kenyér\n- [x] tej');
    });

    testWidgets('J5b: with the checked ones open, a checked item lands at '
        'their top; taken back, it flies to the end of the open part', (
      t,
    ) async {
      final key = await pump(
        t,
        'Bevásárló\n- [ ] tej\n- [ ] vaj\n- [x] kenyér',
      );
      await t.tap(find.byKey(const Key('noteEditor.checked')));
      await t.pump();
      final open = t.getTopLeft(item(1));
      await t.tap(find.byKey(const Key('noteEditor.box.1')));
      await t.pump();
      await t.pump(const Duration(milliseconds: 400));
      await t.pump();
      await t.pump(const Duration(milliseconds: 40));
      // vaj closes up into tej's place as tej goes
      final vaj = t.getTopLeft(item(2)).dy;
      expect(vaj, greaterThan(open.dy));
      await t.pumpAndSettle();
      expect(t.getTopLeft(item(2)).dy, open.dy);
      // tej at the top of the checked ones, over kenyér
      expect(t.getTopLeft(item(1)).dy, lessThan(t.getTopLeft(item(3)).dy));
      expect(
        key.currentState!.body,
        'Bevásárló\n- [ ] vaj\n- [x] tej\n- [x] kenyér',
      );
      // taken back: the end of the open part
      await t.tap(find.byKey(const Key('noteEditor.box.1')));
      await t.pump();
      expect(
        key.currentState!.body,
        'Bevásárló\n- [ ] vaj\n- [ ] tej\n- [x] kenyér',
      );
      await t.pumpAndSettle();
      expect(t.getTopLeft(item(1)).dy, greaterThan(t.getTopLeft(item(2)).dy));
      expect(t.getTopLeft(item(1)).dy, lessThan(t.getTopLeft(item(3)).dy));
    });

    testWidgets('N1142: an item dragged from between two texts – the room '
        'between them closes, then they are one', (t) async {
      final key = await pump(t, 'Első\n- [ ] tej\nMásodik');
      double gap() => t.getTopLeft(text(2)).dy - t.getBottomLeft(text(0)).dy;
      // tej to the end (onReorder's indices: past the last)
      key.currentState!.debugReorder(1, 3);
      await t.pump();
      // the body is right at once; on the screen still two texts, apart
      expect(key.currentState!.body, 'Első\nMásodik\n- [ ] tej');
      expect(bodies.last, key.currentState!.body);
      expect(text(2), findsOneWidget);
      final start = gap();
      expect(start, closeTo(DelveNotes.paragraphGap, 0.5));
      await t.pump(const Duration(milliseconds: 40));
      expect(gap(), inExclusiveRange(0, start));
      await t.pumpAndSettle();
      // one text, the lower one's line where it came up to
      expect(text(2), findsNothing);
      final field = t.widget<TextField>(
        find.descendant(of: text(0), matching: find.byType(TextField)),
      );
      expect(field.controller!.text, '${zw}Első\nMásodik');
      expect(key.currentState!.body, 'Első\nMásodik\n- [ ] tej');
      expect(
        t.getTopLeft(item(1)).dy,
        greaterThan(t.getBottomLeft(text(0)).dy),
      );
    });

    testWidgets("the keyboard bar's ☐: the caret's line becomes an item and "
        'back', (t) async {
      final key = await pump(t, 'a\nb\nc');
      await t.tap(text(0));
      await t.pump();
      t.testTextInput.updateEditingValue(
        const TextEditingValue(
          text: '${zw}a\nb\nc',
          selection: TextSelection.collapsed(offset: 4),
        ),
      );
      await t.pump();
      key.currentState!.toggleItem();
      await t.pump();
      expect(key.currentState!.body, 'a\n- [ ] b\nc');
      key.currentState!.toggleItem();
      await t.pump();
      expect(key.currentState!.body, 'a\nb\nc');
    });
  });

  group('the page', () {
    late String lola;
    late String net;
    late String copy;

    Future<TestEnv> openNote(WidgetTester t, String Function() id) async {
      final env = await pumpDelve(
        t,
        before: (env) async {
          final repo = seeder(env.notes);
          lola = await repo.createFolder('Lola');
          net = await repo.createNote(
            title: 'Háló',
            body: 'A halogén izzó\n- [ ] kötél\n- [x] fedél',
          );
          copy = await repo.createNote(
            title: 'Háló (conflict · pixel 14:32)',
            body: 'A halogén izzó.',
          );
          repo.dispose();
        },
      );
      await t.tap(find.text('More'));
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('more.tile.notes')));
      await t.pumpAndSettle();
      await t.tap(find.byKey(ValueKey('note.${id()}')));
      await t.pumpAndSettle();
      return env;
    }

    testWidgets('the blocks, the folder pill moves the note', (t) async {
      final env = await openNote(t, () => net);
      expect(find.textContaining('A halogén izzó'), findsOneWidget);
      expect(find.byKey(const Key('noteEditor.checked')), findsOneWidget);
      expect(
        find.descendant(
          of: find.byKey(const Key('noteEditor.folder')),
          matching: find.text('Notes'),
        ),
        findsOneWidget,
      );
      await t.tap(find.byKey(const Key('noteEditor.folder')));
      await t.pumpAndSettle();
      await t.tap(find.byKey(Key('notes.moveTo.$lola')));
      await t.pumpAndSettle();
      final note = await t.runAsync(() => env.notes.note(net));
      expect(note!.folderId, lola);
      expect(
        find.descendant(
          of: find.byKey(const Key('noteEditor.folder')),
          matching: find.text('Lola'),
        ),
        findsOneWidget,
      );
    });

    testWidgets('⋮ → Delete: back to the list, into the Trash, Undo', (
      t,
    ) async {
      final env = await openNote(t, () => net);
      await t.tap(find.byKey(const Key('noteEditor.menu')));
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('noteEditor.menu.delete')));
      await t.pumpAndSettle();
      expect(find.byKey(const Key('notes.search')), findsOneWidget);
      expect(find.text('1 note moved to Trash'), findsOneWidget);
      var note = await t.runAsync(() => env.notes.note(net));
      expect(note!.trashedAt, isNotNull);
      await t.tap(find.byKey(const Key('notes.undo')));
      await t.pumpAndSettle();
      note = await t.runAsync(() => env.notes.note(net));
      expect(note!.trashedAt, isNull);
    });

    testWidgets('a conflict copy says so over its title; a renamed '
        'original is not named (#110)', (t) async {
      final env = await openNote(t, () => copy);
      expect(find.byKey(const Key('noteEditor.conflict')), findsOneWidget);
      expect(find.textContaining("This copy is pixel's"), findsOneWidget);
      expect(find.textContaining('the other is ‘Háló’'), findsOneWidget);
      await t.runAsync(() async {
        final repo = seeder(env.notes);
        await repo.editNote(net, title: 'Háló1');
        repo.dispose();
      });
      await t.pumpAndSettle();
      expect(find.textContaining('Háló’'), findsNothing);
      expect(
        find.textContaining('the other one is the original note'),
        findsOneWidget,
      );
    });

    testWidgets('a note that changes elsewhere: the page follows it', (
      t,
    ) async {
      final env = await openNote(t, () => net);
      await t.runAsync(() async {
        final repo = seeder(env.notes);
        await repo.editNote(
          net,
          body: 'A halogén izzó\n- [ ] kötél\n- [ ] olaj',
        );
        repo.dispose();
      });
      await t.pumpAndSettle();
      expect(find.textContaining('olaj'), findsOneWidget);
    });

    testWidgets('the keyboard bar rides the keyboard; ☐ makes an item', (
      t,
    ) async {
      final env = await openNote(t, () => net);
      addTearDown(t.view.resetViewInsets);
      await t.tap(find.textContaining('A halogén izzó'));
      await t.pump();
      t.view.viewInsets = const FakeViewPadding(bottom: 900);
      await t.pumpAndSettle();
      expect(find.byKey(const Key('noteEditor.keyboardBar')), findsOneWidget);
      await t.tap(find.byKey(const Key('noteEditor.bar.item')));
      await t.pump();
      await t.pump(const Duration(milliseconds: 600));
      await t.pumpAndSettle();
      final note = await t.runAsync(() => env.notes.note(net));
      expect(note!.body, '- [ ] A halogén izzó\n- [ ] kötél\n- [x] fedél');
    });
  });
}
