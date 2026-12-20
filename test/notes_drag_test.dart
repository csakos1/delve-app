import 'package:delve/api/models/notes.dart';
import 'package:delve/notes/notes_database.dart';
import 'package:delve/notes/notes_repository.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/harness.dart';

// J8b-1b: a card dragged on the Notes grid – lifted (the menu docked), a
// move of 10 dp drags it: the menu goes, the card follows the finger, onto
// another card it takes its place and the cards make room; let go, it
// lands in its place and only its place is written (2697.). Onto a pinned
// card it is pinned; with no pinned card a zone opens to drop it in
// (N1170). Near the list's edge the list scrolls. Not while searching.

final DateTime t0 = DateTime.utc(2026, 12, 15, 21);

/// A repository on [db] whose clock moves a minute per write.
NotesRepository seeder(NotesDatabase db) {
  var minutes = 0;
  return NotesRepository(db, clock: () => t0.add(Duration(minutes: minutes++)));
}

void main() {
  late String todo;
  late String lola;
  late String paint;
  late String net;
  late String shopping;
  late String sails;
  late String ropes;

  /// All (the newest made first): Bevásárló · Háló / Festés · …, the tasks
  /// last (To do: Vitorla · Kötelek); [pinned]: Bevásárló pinned; [more]: so
  /// many more notes before the tasks.
  Future<TestEnv> openNotes(
    WidgetTester t, {
    bool pinned = false,
    bool pinLola = false,
    int more = 0,
  }) async {
    final env = await pumpDelve(
      t,
      before: (env) async {
        final repo = seeder(env.notes);
        lola = await repo.createFolder('Lola');
        todo = await repo.createFolder('To do', kind: NoteKind.checklist);
        ropes = await repo.createNote(folderId: todo, title: 'Kötelek');
        sails = await repo.createNote(folderId: todo, title: 'Vitorla');
        for (var i = 0; i < more; i++) {
          await repo.createNote(title: 'Régi $i', body: 'egy\nkettő\nhárom');
        }
        paint = await repo.createNote(
          folderId: lola,
          title: 'Festés',
          pinned: pinLola,
        );
        net = await repo.createNote(
          folderId: lola,
          title: 'Háló',
          pinned: pinLola,
        );
        shopping = await repo.createNote(title: 'Bevásárló', pinned: pinned);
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
  final menu = find.byKey(const Key('notePress.menu'));
  final lifted = find.byKey(const Key('notes.dragCard'));

  /// Holds [of] until its menu shows; the finger stays down.
  Future<TestGesture> lift(WidgetTester t, Finder of) async {
    final g = await t.startGesture(t.getCenter(of));
    await t.pump();
    await t.pump(const Duration(milliseconds: 460));
    expect(menu, findsOneWidget);
    return g;
  }

  /// Lifts [of] and moves past the slop: it is dragged.
  Future<TestGesture> pickUp(WidgetTester t, Finder of) async {
    final g = await lift(t, of);
    await g.moveBy(const Offset(0, -14));
    await t.pump();
    await t.pump(const Duration(milliseconds: 300));
    expect(lifted, findsOneWidget);
    return g;
  }

  Future<NoteRow> row(WidgetTester t, TestEnv env, String id) async =>
      (await t.runAsync(() => env.notes.note(id)))!;

  testWidgets('lifted and moved: the menu goes, the card follows the finger; '
      'let go where it began – it lands, nothing written', (t) async {
    final env = await openNotes(t);
    final start = t.getRect(card(net));
    final g = await pickUp(t, card(net));
    expect(menu, findsNothing);
    final a = t.getRect(lifted);
    await g.moveBy(const Offset(10, 12));
    await t.pump();
    final b = t.getRect(lifted);
    expect(b.left - a.left, moreOrLessEquals(10, epsilon: 0.01));
    expect(b.top - a.top, moreOrLessEquals(12, epsilon: 0.01));
    // back over its own place, let go
    await g.moveBy(const Offset(-10, -12));
    await t.pump();
    await g.up();
    await t.pumpAndSettle();
    expect(lifted, findsNothing);
    expect(t.getRect(card(net)), start);
    expect((await row(t, env, net)).edits, 1);
  });

  testWidgets('onto another card: it takes its place, the cards make room; '
      'let go: it lands there, only its place written', (t) async {
    final env = await openNotes(t);
    // All: Bevásárló, Háló (the first row), Festés, …
    final right = t.getTopLeft(card(net));
    final g = await pickUp(t, card(paint));
    await t.pumpAndSettle();
    final first = t.getTopLeft(card(shopping));
    expect(t.getTopLeft(card(net)).dy, first.dy);
    await g.moveTo(t.getCenter(card(net)));
    await t.pump();
    await t.pumpAndSettle();
    // Festés took Háló's place: Háló went on, to the left column
    expect(t.getTopLeft(card(net)).dx, first.dx);
    expect(t.getTopLeft(card(net)).dy, greaterThan(first.dy));
    await g.up();
    await t.pumpAndSettle();
    expect(lifted, findsNothing);
    expect(t.getTopLeft(card(paint)), right);
    // between Bevásárló (-5120) and Háló (-4096)
    expect((await row(t, env, paint)).position, -4608);
    expect((await row(t, env, net)).edits, 1);
    // the notes stand so: the page keeps it
    await t.pumpAndSettle();
    expect(t.getTopLeft(card(paint)), right);
  });

  double zoneShown(WidgetTester t) =>
      t.widget<Opacity>(find.byKey(const Key('notes.zone'))).opacity;

  testWidgets('no pinned card: a zone comes over the top of the list while a '
      'card is dragged – nothing under it moves; dropped on it, the card is '
      'pinned; the zone goes', (t) async {
    final env = await openNotes(t);
    final before = t.getTopLeft(card(net));
    expect(find.byKey(const Key('notes.zone')), findsNothing);
    final g = await pickUp(t, card(paint));
    await t.pumpAndSettle();
    expect(zoneShown(t), 1);
    final zone = find.text('Drop here to pin');
    expect(zone, findsOneWidget);
    expect(t.getTopLeft(card(net)), before);
    // on its way up, then onto it
    await g.moveBy(const Offset(0, -4));
    await t.pump();
    await g.moveTo(t.getCenter(zone));
    await t.pump();
    await t.pumpAndSettle();
    expect(find.byKey(const Key('notes.section.pinned')), findsOneWidget);
    expect(zoneShown(t), 0);
    await g.up();
    await t.pumpAndSettle();
    expect((await row(t, env, paint)).pinned, isTrue);
    expect(find.byKey(const Key('notes.zone')), findsNothing);
  });

  testWidgets('the zone stands in the search field\'s box – clear of the chips '
      'under it (fix4)', (t) async {
    await openNotes(t);
    final search = t.getRect(find.byKey(const Key('notes.searchBox')));
    final chips = t.getRect(find.byKey(const Key('notes.chips')));
    final g = await pickUp(t, card(paint));
    await t.pumpAndSettle();
    final zone = t.getRect(find.byKey(const Key('notes.zone')));
    expect(zone.left, moreOrLessEquals(search.left, epsilon: 0.5));
    expect(zone.right, moreOrLessEquals(search.right, epsilon: 0.5));
    expect(zone.top, moreOrLessEquals(search.top, epsilon: 0.5));
    expect(zone.bottom, moreOrLessEquals(search.bottom, epsilon: 0.5));
    expect(zone.bottom, lessThan(chips.top));
    await g.up();
    await t.pumpAndSettle();
  });

  testWidgets('a card as short as a line moved slowly down past a tall one: '
      'the cards go over to the other column once – they do not shake '
      '(fix4)', (t) async {
    late String short;
    late String first;
    late String second;
    await pumpDelve(
      t,
      before: (env) async {
        final repo = seeder(env.notes);
        const long = 'egy\nkettő\nhárom\nnégy\nöt\nhat\nhét';
        await repo.createNote(title: 'Harmadik', body: long);
        second = await repo.createNote(title: 'Második', body: long);
        first = await repo.createNote(title: 'Első', body: long);
        short = await repo.createNote(title: 'Rövid');
        repo.dispose();
      },
    );
    await t.tap(find.text('More'));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('more.tile.notes')));
    await t.pumpAndSettle();
    // Rövid · Első / Második under Rövid · Harmadik under Első
    final left = t.getTopLeft(card(short)).dx;
    expect(t.getTopLeft(card(first)).dx, greaterThan(left));
    final below = t.getRect(card(second));
    expect(below.left, left);
    final g = await pickUp(t, card(short));
    await t.pumpAndSettle();
    double firstAt() => t.getTopLeft(card(first)).dx;
    var was = firstAt();
    var flips = 0;
    Future<void> step(Offset by) async {
      await g.moveBy(by);
      await t.pump();
      await t.pumpAndSettle();
      final x = firstAt();
      if (x != was) flips++;
      was = x;
    }

    // down over Második in small steps, past the middle of its place
    for (
      var i = 0;
      i < 60 && t.getCenter(lifted).dy < below.center.dy + 8;
      i++
    ) {
      await step(const Offset(0, 6));
    }
    expect(t.getCenter(lifted).dy, greaterThanOrEqualTo(below.center.dy + 8));
    // and a few small moves where it stands
    for (var i = 0; i < 6; i++) {
      await step(Offset(0, i.isEven ? 2 : -2));
    }
    // Rövid went after Második: Első over to the left column, once
    expect(flips, 1);
    expect(firstAt(), left);
    await g.up();
    await t.pumpAndSettle();
    expect(lifted, findsNothing);
  });

  testWidgets('a two-line card moved down its own column: it goes to the '
      'place nearest it there, though the cards before it change columns '
      '(J8b-2-fix2)', (t) async {
    late String two;
    late String tall;
    late String short;
    late String fifth;
    final env = await pumpDelve(
      t,
      before: (env) async {
        final repo = seeder(env.notes);
        const three = 'egy\nkettő\nhárom';
        await repo.createNote(title: 'Hetedik', body: three);
        await repo.createNote(title: 'Hatodik', body: three);
        fifth = await repo.createNote(title: 'Ötödik', body: three);
        await repo.createNote(title: 'Negyedik', body: three);
        short = await repo.createNote(title: 'Rövid');
        tall = await repo.createNote(title: 'Második', body: three);
        two = await repo.createNote(title: 'Két sor', body: 'egy');
        repo.dispose();
      },
    );
    await t.tap(find.text('More'));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('more.tile.notes')));
    await t.pumpAndSettle();
    // Két sor · Második / Rövid under Két sor
    final left = t.getTopLeft(card(two)).dx;
    final first = t.getTopLeft(card(two)).dy;
    expect(t.getTopLeft(card(short)).dx, left);
    expect(t.getTopLeft(card(tall)).dx, greaterThan(left));
    // as far down as the tall card and a gap: the left column's next place
    final down = t.getRect(card(tall)).height + 8;
    final g = await pickUp(t, card(two));
    await t.pumpAndSettle();
    final from = t.getCenter(lifted).dy;
    for (var i = 0; i < 60 && t.getCenter(lifted).dy < from + down; i++) {
      await g.moveBy(const Offset(0, 6));
      await t.pump();
      await t.pumpAndSettle();
    }
    // its place (in the grid – the card over the page has its key too): the
    // left column, under the first row
    final place = find.descendant(
      of: find.byKey(const Key('notes.list')),
      matching: card(two),
    );
    expect(t.getTopLeft(place).dx, left);
    expect(t.getTopLeft(place).dy, greaterThan(first));
    await g.up();
    await t.pumpAndSettle();
    final at = (await row(t, env, two)).position;
    expect(at, greaterThan((await row(t, env, short)).position));
    expect(at, lessThan((await row(t, env, fifth)).position));
  });

  testWidgets('every card of the folder pinned: “Drop here to unpin”; '
      'dropped on it, unpinned', (t) async {
    final env = await openNotes(t, pinLola: true);
    await t.tap(find.byKey(Key('notes.chip.$lola')));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('notes.section.others')), findsNothing);
    final g = await pickUp(t, card(net));
    await t.pumpAndSettle();
    final zone = find.text('Drop here to unpin');
    expect(zone, findsOneWidget);
    await g.moveBy(const Offset(0, -4));
    await t.pump();
    await g.moveTo(t.getCenter(zone));
    await t.pump();
    await t.pumpAndSettle();
    expect(find.byKey(const Key('notes.section.others')), findsOneWidget);
    await g.up();
    await t.pumpAndSettle();
    expect((await row(t, env, net)).pinned, isFalse);
    expect((await row(t, env, paint)).pinned, isTrue);
  });

  testWidgets('onto a pinned card: pinned, before it; then onto another '
      'card: unpinned', (t) async {
    final env = await openNotes(t, pinned: true);
    final g = await pickUp(t, card(net));
    await g.moveTo(t.getCenter(card(shopping)));
    await t.pump();
    await t.pumpAndSettle();
    await g.up();
    await t.pumpAndSettle();
    final pinnedNet = await row(t, env, net);
    expect(pinnedNet.pinned, isTrue);
    expect(
      pinnedNet.position,
      lessThan((await row(t, env, shopping)).position),
    );
    final h = await pickUp(t, card(net));
    await h.moveTo(t.getCenter(card(sails)));
    await t.pump();
    await t.pumpAndSettle();
    await h.up();
    await t.pumpAndSettle();
    expect((await row(t, env, net)).pinned, isFalse);
  });

  testWidgets('near the bottom edge the list scrolls on its own', (t) async {
    await openNotes(t, more: 20);
    final list = find.byKey(const Key('notes.list'));
    double offset() => t
        .state<ScrollableState>(
          find.descendant(of: list, matching: find.byType(Scrollable)).first,
        )
        .position
        .pixels;
    final area = t.getRect(list);
    expect(offset(), 0);
    final g = await pickUp(t, card(net));
    await g.moveTo(Offset(area.center.dx, area.bottom - 16));
    for (var i = 0; i < 20; i++) {
      await t.pump(const Duration(milliseconds: 16));
    }
    expect(offset(), greaterThan(0));
    await g.up();
    await t.pumpAndSettle();
    expect(lifted, findsNothing);
  });

  testWidgets('a checklist folder: an open task onto another', (t) async {
    final env = await openNotes(t);
    await t.tap(find.byKey(Key('notes.chip.$todo')));
    await t.pumpAndSettle();
    // the newest made first: Vitorla, Kötelek
    final g = await pickUp(t, card(ropes));
    await g.moveTo(t.getCenter(card(sails)));
    await t.pump();
    await t.pumpAndSettle();
    await g.up();
    await t.pumpAndSettle();
    expect(
      (await row(t, env, ropes)).position,
      lessThan((await row(t, env, sails)).position),
    );
    expect(
      t.getTopLeft(card(ropes)).dx,
      lessThan(t.getTopLeft(card(sails)).dx),
    );
  });

  // ---- J8b-2: onto a folder's chip

  final chipTarget = find.byKey(const Key('notes.chipTarget'));
  Finder chip(String id) => find.byKey(Key('notes.chip.$id'));

  testWidgets('onto a folder chip: it lifts with “→ Lola” over it, the card '
      'goes small; let go: it flies in, the note goes on top of Lola, the '
      'page stays; Undo gives its folder and place back', (t) async {
    final env = await openNotes(t);
    final was = await row(t, env, shopping);
    final width = t.getRect(card(net)).width;
    final g = await pickUp(t, card(shopping));
    await g.moveTo(t.getCenter(chip(lola)));
    await t.pump();
    await t.pumpAndSettle();
    expect(chipTarget, findsOneWidget);
    expect(find.text('→ Lola'), findsOneWidget);
    expect(t.getRect(lifted).width, lessThan(width * 0.7));
    await g.up();
    await t.pumpAndSettle();
    expect(lifted, findsNothing);
    expect(chipTarget, findsNothing);
    final moved = await row(t, env, shopping);
    expect(moved.folderId, lola);
    for (final id in [net, paint, sails, ropes]) {
      expect(moved.position, lessThan((await row(t, env, id)).position));
    }
    // All stays: the card is on top of it
    expect(card(net), findsOneWidget);
    expect(find.text('Moved to Lola'), findsOneWidget);
    await t.tap(find.byKey(const Key('notes.undo')));
    await t.pumpAndSettle();
    final back = await row(t, env, shopping);
    expect(back.folderId, was.folderId);
    expect(back.position, was.position);
  });

  testWidgets('All and the page\'s own folder are no chips to drop on – let go '
      'there, nothing is written', (t) async {
    final env = await openNotes(t);
    await t.tap(chip(lola));
    await t.pumpAndSettle();
    final g = await pickUp(t, card(net));
    await g.moveTo(t.getCenter(chip(lola)));
    await t.pump();
    await t.pumpAndSettle();
    expect(chipTarget, findsNothing);
    await g.moveTo(t.getCenter(find.byKey(const Key('notes.chip.all'))));
    await t.pump();
    await t.pumpAndSettle();
    expect(chipTarget, findsNothing);
    await g.up();
    await t.pumpAndSettle();
    final n = await row(t, env, net);
    expect(n.folderId, lola);
    expect(n.edits, 1);
  });

  testWidgets('a list scrolled away: while a card is dragged the list\'s top '
      'comes down over it – onto a chip from far below', (t) async {
    final env = await openNotes(t, more: 20);
    final list = find.byKey(const Key('notes.list'));
    double offset() => t
        .state<ScrollableState>(
          find.descendant(of: list, matching: find.byType(Scrollable)).first,
        )
        .position
        .pixels;
    await t.drag(list, const Offset(0, -600));
    await t.pumpAndSettle();
    expect(offset(), greaterThan(300));
    final top = t.getRect(list).top;
    // the card nearest the top: lifted under the list's top coming down, it
    // does not scroll the list by itself
    final g = await pickUp(t, find.textContaining('Régi').hitTestable().first);
    await t.pumpAndSettle();
    expect(offset(), greaterThan(300));
    final search = t.getRect(find.byKey(const Key('notes.searchBox')));
    expect(search.top, moreOrLessEquals(top + 4, epsilon: 0.5));
    await g.moveTo(t.getCenter(chip(lola)));
    await t.pump();
    await t.pumpAndSettle();
    expect(chipTarget, findsOneWidget);
    await g.up();
    await t.pumpAndSettle();
    final inLola = (await t.runAsync(
      env.notes.liveNotesNow,
    ))!.where((n) => n.folderId == lola);
    expect(inLola.length, 3);
    // the list stays where it was; its top went back into it
    expect(offset(), greaterThan(300));
  });

  testWidgets('the finger at the end of the chip row: the row scrolls on its '
      'own', (t) async {
    late String note;
    await pumpDelve(
      t,
      before: (env) async {
        final repo = seeder(env.notes);
        for (var i = 0; i < 8; i++) {
          await repo.createFolder('Hosszú mappa $i');
        }
        note = await repo.createNote(title: 'Egy jegyzet');
        repo.dispose();
      },
    );
    await t.tap(find.text('More'));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('more.tile.notes')));
    await t.pumpAndSettle();
    final chips = find.byKey(const Key('notes.chips'));
    double chipOffset() => t
        .state<ScrollableState>(
          find.descendant(of: chips, matching: find.byType(Scrollable)),
        )
        .position
        .pixels;
    expect(chipOffset(), 0);
    final strip = t.getRect(chips);
    final g = await pickUp(t, card(note));
    await g.moveTo(Offset(strip.right - 8, strip.center.dy));
    for (var i = 0; i < 20; i++) {
      await t.pump(const Duration(milliseconds: 16));
    }
    expect(chipOffset(), greaterThan(0));
    await g.up();
    await t.pumpAndSettle();
  });

  testWidgets('while searching: no drag – the menu stays', (t) async {
    await openNotes(t);
    await t.enterText(find.byKey(const Key('notes.search')), 'Háló');
    await t.pumpAndSettle();
    final g = await lift(t, card(net));
    await g.moveBy(const Offset(0, 30));
    await t.pump();
    await t.pump(const Duration(milliseconds: 300));
    expect(lifted, findsNothing);
    expect(menu, findsOneWidget);
    await g.up();
    await t.pumpAndSettle();
  });
}
