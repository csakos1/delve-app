import 'package:delve/api/models/notes.dart';
import 'package:delve/notes/note_text.dart';
import 'package:delve/notes/notes_database.dart';
import 'package:delve/notes/notes_repository.dart';
import 'package:delve/ui/widgets/note_flight.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/harness.dart';

// J5a-fix2 (#110): a tick does not move a task – a Checklist folder's open
// tasks go by when they were made, a card ticked in All keeps its place
// while the page is open – and the quick-add row sits as far under the
// chips as the cards do. N1138: a ticked task travels to Done in one
// motion (to its top when Done is open, into its row when closed), the
// cards it leaves glide together, and an unticked one travels back.

final DateTime t0 = DateTime.utc(2026, 12, 12, 9);

/// A repository on [db] whose clock moves a minute per write.
NotesRepository seeder(NotesDatabase db) {
  var minutes = 0;
  return NotesRepository(db, clock: () => t0.add(Duration(minutes: minutes++)));
}

NoteRow row(
  String id, {
  required DateTime made,
  required DateTime changed,
  bool done = false,
  String folder = 'todo',
}) => NoteRow(
  id: id,
  folderId: folder,
  title: id,
  body: '',
  done: done,
  pinned: false,
  position: 0,
  createdAt: made,
  updatedAt: changed,
  updatedBy: '',
  purged: false,
  pending: 0,
  edits: 0,
);

void main() {
  DateTime at(int minutes) => t0.add(Duration(minutes: minutes));

  test('a task list: the open tasks the newest made first, whatever changed '
      'last; done the newest change first', () {
    // as the notes come: the newest change first – b was just ticked
    final notes = [
      row('b', made: at(1), changed: at(9), done: true),
      row('d', made: at(2), changed: at(8), done: true),
      row('c', made: at(3), changed: at(5)),
      row('a', made: at(0), changed: at(4)),
    ];
    final s = taskSections(notes, folder: 'todo');
    expect(s.open.others.map((n) => n.id), ['c', 'a']);
    expect(s.done.map((n) => n.id), ['b', 'd']);
    // b resting after its tick: in its own place, not first
    final resting = taskSections(notes, folder: 'todo', ticking: {'b'});
    expect(resting.open.others.map((n) => n.id), ['c', 'b', 'a']);
  });

  test('the list: a held note keeps the time of its change before', () {
    final notes = [
      row('t', made: at(0), changed: at(9), folder: 'f'),
      row('x', made: at(1), changed: at(5), folder: 'f'),
      row('y', made: at(2), changed: at(3), folder: 'f'),
    ];
    expect(notesSections(notes).others.map((n) => n.id), ['t', 'x', 'y']);
    expect(notesSections(notes, held: {'t': at(2)}).others.map((n) => n.id), [
      'x',
      'y',
      't',
    ]);
  });

  testWidgets('J5b: a strike draws left → right and goes back', (t) async {
    Widget at(bool struck) => Directionality(
      textDirection: TextDirection.ltr,
      child: Align(
        alignment: Alignment.topLeft,
        child: StrikeReveal(
          struck: struck,
          line: const SizedBox(width: 100, height: 10),
          child: const SizedBox(width: 100, height: 10),
        ),
      ),
    );
    double drawn() => t
        .widget<ClipRect>(find.byType(ClipRect))
        .clipper!
        .getClip(const Size(100, 10))
        .width;
    await t.pumpWidget(at(false));
    expect(find.byType(ClipRect), findsNothing);
    await t.pumpWidget(at(true));
    await t.pump(const Duration(milliseconds: 60));
    expect(drawn(), inExclusiveRange(0, 100));
    await t.pumpAndSettle();
    expect(drawn(), 100);
    await t.pumpWidget(at(false));
    await t.pump(const Duration(milliseconds: 60));
    expect(drawn(), inExclusiveRange(0, 100));
    await t.pumpAndSettle();
    expect(find.byType(ClipRect), findsNothing);
  });

  group('the page', () {
    late String todo;
    late String sails;
    late String ropes;
    late String base;
    late String paint;

    /// [newer]: one more open task, the newest (left, first row).
    Future<TestEnv> openNotes(WidgetTester t, {bool newer = false}) async {
      final env = await pumpDelve(
        t,
        before: (env) async {
          final repo = seeder(env.notes);
          final lola = await repo.createFolder('Lola');
          todo = await repo.createFolder('To do', kind: NoteKind.checklist);
          await repo.createNote(folderId: lola, title: 'Festés');
          await repo.createNote(folderId: lola, title: 'Háló');
          sails = await repo.createNote(folderId: todo, title: 'Vitorla');
          ropes = await repo.createNote(folderId: todo, title: 'Kötelek');
          base = await repo.createNote(folderId: todo, title: 'Alj');
          await repo.editNote(base, done: true);
          if (newer) {
            paint = await repo.createNote(folderId: todo, title: 'Festék');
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
    Finder tick(String id) => find.descendant(
      of: card(id),
      matching: find.byKey(const Key('note.tick')),
    );

    testWidgets('a Checklist folder: a ticked task rests in its own place', (
      t,
    ) async {
      await openNotes(t);
      await t.tap(find.byKey(Key('notes.chip.$todo')));
      await t.pumpAndSettle();
      // the newest made first: Kötelek, then Vitorla
      final before = t.getTopLeft(card(sails));
      expect(before.dx, greaterThan(t.getTopLeft(card(ropes)).dx));
      await t.tap(tick(sails));
      await t.pump();
      await t.pump(const Duration(milliseconds: 200));
      expect(
        find.descendant(
          of: card(sails),
          matching: find.byKey(const Key('note.check.done')),
        ),
        findsOneWidget,
      );
      expect(t.getTopLeft(card(sails)), before);
      expect(t.getTopLeft(card(ropes)).dx, lessThan(before.dx));
      await t.pump(const Duration(milliseconds: 650));
      await t.pumpAndSettle();
      expect(card(sails), findsNothing);
      // unticked in Done: back in its own place
      await t.tap(find.byKey(const Key('notes.done')));
      await t.pumpAndSettle();
      await t.tap(tick(sails));
      await t.pumpAndSettle();
      expect(t.getTopLeft(card(sails)), before);
    });

    Finder flight(String id) => find.byKey(Key('notes.flight.$id'));
    double shown(WidgetTester t, String id) => t
        .widget<Opacity>(
          find.descendant(of: card(id), matching: find.byType(Opacity)).first,
        )
        .opacity;
    String doneCount(WidgetTester t) =>
        t.widget<Text>(find.byKey(const Key('notes.doneCount'))).data!;

    testWidgets('N1138: Done closed – the task flies into its row, the cards '
        'it leaves glide together', (t) async {
      await openNotes(t, newer: true);
      await t.tap(find.byKey(Key('notes.chip.$todo')));
      await t.pumpAndSettle();
      // the newest made first: Festék, Kötelek; Vitorla under Festék
      final first = t.getTopLeft(card(paint));
      final second = t.getTopLeft(card(ropes));
      expect(second.dx, greaterThan(first.dx));
      await t.tap(tick(paint));
      await t.pump();
      await t.pump(const Duration(milliseconds: 400));
      await t.pump();
      // on its way: off the grid, drawn over it
      expect(flight(paint), findsOneWidget);
      expect(card(paint), findsNothing);
      await t.pump(const Duration(milliseconds: 50));
      final mid = t.getTopLeft(card(ropes)).dx;
      expect(mid, lessThan(second.dx));
      expect(mid, greaterThan(first.dx));
      await t.pumpAndSettle();
      expect(flight(paint), findsNothing);
      expect(t.getTopLeft(card(ropes)), first);
      expect(doneCount(t), 'Done · 2');
    });

    testWidgets('N1138: Done open – the task lands at its top; unticked, it '
        'flies back to its place', (t) async {
      await openNotes(t, newer: true);
      await t.tap(find.byKey(Key('notes.chip.$todo')));
      await t.pumpAndSettle();
      final first = t.getTopLeft(card(paint));
      await t.tap(find.byKey(const Key('notes.done')));
      await t.pumpAndSettle();
      await t.tap(tick(paint));
      await t.pump();
      await t.pump(const Duration(milliseconds: 400));
      await t.pump();
      expect(flight(paint), findsOneWidget);
      // its card waits at the top of Done, not shown until it lands
      expect(shown(t, paint), 0);
      await t.pumpAndSettle();
      expect(flight(paint), findsNothing);
      expect(shown(t, paint), 1);
      final landed = t.getTopLeft(card(paint));
      expect(landed.dx, first.dx);
      expect(landed.dy, greaterThan(t.getTopLeft(card(sails)).dy));
      expect(t.getTopLeft(card(base)).dx, greaterThan(landed.dx));
      expect(doneCount(t), 'Done · 2');
      // unticked in Done: back up, into its own place
      await t.tap(tick(paint));
      await t.pump();
      await t.pump();
      expect(flight(paint), findsOneWidget);
      expect(shown(t, paint), 0);
      await t.pumpAndSettle();
      expect(flight(paint), findsNothing);
      expect(t.getTopLeft(card(paint)), first);
      expect(doneCount(t), 'Done · 1');
    });

    testWidgets('J5b: the quick-add row grows out of the new-note button', (
      t,
    ) async {
      await openNotes(t);
      await t.tap(find.byKey(Key('notes.chip.$todo')));
      await t.pumpAndSettle();
      double row() => t
          .widget<Opacity>(
            find
                .ancestor(
                  of: find.byKey(const Key('notes.quickAdd')),
                  matching: find.byType(Opacity),
                )
                .first,
          )
          .opacity;
      await t.tap(find.byKey(const Key('notes.new')));
      await t.pump();
      await t.pump();
      // on its way: its room opens, the row waits
      expect(row(), 0);
      await t.pumpAndSettle();
      expect(row(), 1);
    });

    testWidgets('All: a ticked task keeps its card where it was', (t) async {
      await openNotes(t);
      final before = t.getTopLeft(card(sails));
      await t.tap(tick(sails));
      await t.pumpAndSettle();
      expect(t.getTopLeft(card(sails)), before);
    });

    testWidgets('the quick-add row: as far under the chips as the cards, and '
        'the cards as far under it', (t) async {
      await openNotes(t);
      await t.tap(find.byKey(Key('notes.chip.$todo')));
      await t.pumpAndSettle();
      final chips = t.getBottomLeft(find.byKey(const Key('notes.chips'))).dy;
      final grid = find.byKey(const Key('notes.grid.others'));
      final gap = t.getTopLeft(grid).dy - chips;
      expect(gap, greaterThan(0));
      await t.tap(find.byKey(const Key('notes.new')));
      await t.pumpAndSettle();
      final quick = find.byKey(const Key('notes.quickAdd'));
      expect(t.getTopLeft(quick).dy - chips, closeTo(gap, 0.01));
      expect(
        t.getTopLeft(grid).dy - t.getBottomLeft(quick).dy,
        closeTo(gap, 0.01),
      );
    });
  });
}
