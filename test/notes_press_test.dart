import 'dart:math' as math;

import 'package:delve/api/models/notes.dart';
import 'package:delve/notes/notes_database.dart';
import 'package:delve/notes/notes_repository.dart';
import 'package:delve/ui/chat/message_press.dart' show MessagePress;
import 'package:delve/ui/general/general_widgets.dart' show DelveFilterChip;
import 'package:delve/ui/widgets/note_press.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/harness.dart';

// J5b-3: the Notes page's gestures – a long press on a card lifts it and
// docks its menu (M2 · B: Move to…, Pin, Duplicate, Select, Delete;
// N1130), a sideways swipe on the notes goes to the next or the previous
// chip with the page following the finger (N1139), and the chips' one fill
// swims to the chosen chip (N1140). J8a: a tap on a chip runs the pages
// over as a swipe does, every page between on the way, in the time one
// page takes.

final DateTime t0 = DateTime.utc(2026, 12, 13, 9);

/// A repository on [db] whose clock moves a minute per write.
NotesRepository seeder(NotesDatabase db) {
  var minutes = 0;
  return NotesRepository(db, clock: () => t0.add(Duration(minutes: minutes++)));
}

void main() {
  late String lola;
  late String todo;
  late String paint;
  late String net;
  late String shopping;

  // the chips: All · Notes · Lola · To do · +
  Future<TestEnv> openNotes(WidgetTester t) async {
    final env = await pumpDelve(
      t,
      before: (env) async {
        final repo = seeder(env.notes);
        lola = await repo.createFolder('Lola');
        todo = await repo.createFolder('To do', kind: NoteKind.checklist);
        paint = await repo.createNote(folderId: lola, title: 'Festés');
        net = await repo.createNote(folderId: lola, title: 'Háló');
        shopping = await repo.createNote(title: 'Bevásárló');
        await repo.createNote(folderId: todo, title: 'Vitorla');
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
  Finder chip(String? id) => find.byKey(Key('notes.chip.${id ?? 'all'}'));
  Finder page(String? id) => find.byKey(ValueKey('notes.page.${id ?? ''}'));
  bool chosen(WidgetTester t, String? id) =>
      t.widget<DelveFilterChip>(chip(id)).selected;
  double fillOn(WidgetTester t, String? id) =>
      t.widget<DelveFilterChip>(chip(id)).emphasis!;
  String count(WidgetTester t) =>
      t.widget<Text>(find.byKey(const Key('notes.select.count'))).data!;

  /// Holds [of] until its menu shows, lets go.
  Future<void> hold(WidgetTester t, Finder of) async {
    final g = await t.startGesture(t.getCenter(of));
    await t.pump();
    await t.pump(const Duration(milliseconds: 460));
    expect(menu, findsOneWidget);
    await g.up();
    await t.pumpAndSettle();
  }

  /// A swipe under the chips by [dx] (past the slop first), let go
  /// without a fling.
  Future<void> swipe(WidgetTester t, double dx) async {
    final from = dx < 0 ? 400.0 : 48.0;
    final g = await t.startGesture(Offset(from, 700));
    await g.moveBy(Offset(dx.sign * 20, 0));
    await t.pump();
    await g.moveBy(Offset(dx - dx.sign * 20, 0));
    await t.pump();
    await g.up();
    await t.pumpAndSettle();
  }

  group('N1130: the card menu', () {
    testWidgets('a long press lifts the card and docks its menu at its outer '
        'edge; Pin pins, the menu goes; then it says Unpin', (t) async {
      final env = await openNotes(t);
      await hold(t, card(net));
      final b = t.getRect(card(net));
      final m = t.getRect(menu);
      expect(m.height, NotePress.menuHeight);
      for (final a in NoteAction.values) {
        expect(find.byKey(Key('notePress.${a.name}')), findsOneWidget);
      }
      expect(find.text('Move to…'), findsOneWidget);
      // above or below the card, never over a short one
      expect(m.overlaps(b), isFalse);
      // at the card's outer edge (the lifted card is a touch wider)
      final grow = math.min(
        MessagePress.lift,
        MessagePress.maxLift / b.longestSide,
      );
      final right = b.center.dx > 224;
      if (right) {
        expect(
          m.right,
          moreOrLessEquals(b.right + grow * b.width / 2, epsilon: 1),
        );
      } else {
        expect(
          m.left,
          moreOrLessEquals(b.left - grow * b.width / 2, epsilon: 1),
        );
      }
      await t.tap(find.byKey(const Key('notePress.pin')));
      await t.pumpAndSettle();
      expect(menu, findsNothing);
      final note = await t.runAsync(() => env.notes.note(net));
      expect(note!.pinned, isTrue);
      await hold(t, card(net));
      expect(find.text('Unpin'), findsOneWidget);
      // a tap outside closes it
      await t.tapAt(const Offset(224, 980));
      await t.pumpAndSettle();
      expect(menu, findsNothing);
    });

    testWidgets('a quick tap still opens the note; let go early, no menu', (
      t,
    ) async {
      await openNotes(t);
      final g = await t.startGesture(t.getCenter(card(paint)));
      await t.pump(const Duration(milliseconds: 300));
      await g.up();
      await t.pumpAndSettle();
      expect(menu, findsNothing);
      // the editor opened
      expect(find.byKey(const Key('noteEditor.title')), findsOneWidget);
    });

    testWidgets('Select: Select mode with that card; there a long press '
        'toggles, no menu', (t) async {
      await openNotes(t);
      await hold(t, card(net));
      await t.tap(find.byKey(const Key('notePress.select')));
      await t.pumpAndSettle();
      expect(menu, findsNothing);
      expect(count(t), '1 selected');
      expect(
        find.descendant(
          of: card(net),
          matching: find.byKey(const Key('note.select.on')),
        ),
        findsOneWidget,
      );
      await t.longPress(card(paint));
      await t.pumpAndSettle();
      expect(menu, findsNothing);
      expect(count(t), '2 selected');
      await t.binding.handlePopRoute();
      await t.pumpAndSettle();
      expect(find.byKey(const Key('notes.selectBar')), findsNothing);
    });

    testWidgets('Delete with an Undo; Duplicate', (t) async {
      final env = await openNotes(t);
      await hold(t, card(net));
      await t.tap(find.byKey(const Key('notePress.delete')));
      await t.pumpAndSettle();
      expect(card(net), findsNothing);
      expect(find.text('1 note moved to Trash'), findsOneWidget);
      final trashed = await t.runAsync(() => env.notes.note(net));
      expect(trashed!.trashedAt, isNotNull);
      await t.tap(find.byKey(const Key('notes.undo')));
      await t.pumpAndSettle();
      expect(card(net), findsOneWidget);

      await hold(t, card(paint));
      await t.tap(find.byKey(const Key('notePress.duplicate')));
      await t.pumpAndSettle();
      expect(find.text('1 note duplicated'), findsOneWidget);
      expect(find.text('Festés'), findsNWidgets(2));
    });

    // N1144 (DS 38: “the cards leave as rows do”)
    testWidgets('a deleted card slides out to the left and fades, then it '
        'goes; the Trash after the slide', (t) async {
      final env = await openNotes(t);
      await hold(t, card(net));
      await t.tap(find.byKey(const Key('notePress.delete')));
      await t.pump();
      await t.pump(const Duration(milliseconds: 120));
      final slide = t.widget<FractionalTranslation>(
        find
            .descendant(
              of: card(net),
              matching: find.byType(FractionalTranslation),
            )
            .first,
      );
      expect(slide.translation.dx, inExclusiveRange(-1, 0));
      final fade = t.widget<Opacity>(
        find.descendant(of: card(net), matching: find.byType(Opacity)).first,
      );
      expect(fade.opacity, inExclusiveRange(0, 1));
      // still a note while it slides
      final sliding = await t.runAsync(() => env.notes.note(net));
      expect(sliding!.trashedAt, isNull);
      await t.pumpAndSettle();
      expect(card(net), findsNothing);
      expect(find.text('1 note moved to Trash'), findsOneWidget);
      final trashed = await t.runAsync(() => env.notes.note(net));
      expect(trashed!.trashedAt, isNotNull);
      // Undo: the card is back as it was
      await t.tap(find.byKey(const Key('notes.undo')));
      await t.pumpAndSettle();
      expect(card(net), findsOneWidget);
      final back = t.widget<FractionalTranslation>(
        find
            .descendant(
              of: card(net),
              matching: find.byType(FractionalTranslation),
            )
            .first,
      );
      expect(back.translation, Offset.zero);
    });

    testWidgets('Move to…: the sheet, then Moved to with an Undo', (t) async {
      final env = await openNotes(t);
      await hold(t, card(shopping));
      await t.tap(find.byKey(const Key('notePress.move')));
      await t.pumpAndSettle();
      expect(find.byKey(const Key('notes.moveTo')), findsOneWidget);
      await t.tap(find.byKey(Key('notes.moveTo.$lola')));
      await t.pumpAndSettle();
      expect(find.text('Moved to Lola'), findsOneWidget);
      final note = await t.runAsync(() => env.notes.note(shopping));
      expect(note!.folderId, lola);
    });
  });

  group('N1139: the swipe', () {
    testWidgets('the page follows the finger, the next folder beside it; let '
        'go past a third, it goes over; back the other way', (t) async {
      await openNotes(t);
      final g = await t.startGesture(const Offset(400, 700));
      await g.moveBy(const Offset(-20, 0));
      await t.pump();
      await g.moveBy(const Offset(-160, 0));
      await t.pump();
      // All moved left, Notes came in beside it, 16 dp apart
      final all = t.getTopLeft(page(null)).dx;
      expect(all, lessThan(-100));
      expect(page(kDefaultNoteFolderId), findsOneWidget);
      expect(
        t.getTopLeft(page(kDefaultNoteFolderId)).dx,
        moreOrLessEquals(all + 448 + 16, epsilon: 0.5),
      );
      // N1140: the fill follows – leaving All, onto Notes
      expect(fillOn(t, null), lessThan(1));
      expect(fillOn(t, kDefaultNoteFolderId), greaterThan(0));
      expect(chosen(t, null), isTrue);
      await g.moveBy(const Offset(-20, 0));
      await t.pump();
      await g.up();
      await t.pumpAndSettle();
      expect(chosen(t, kDefaultNoteFolderId), isTrue);
      expect(fillOn(t, kDefaultNoteFolderId), 1);
      expect(fillOn(t, null), 0);
      // the neighbours went; the page stands where it should
      expect(page(null), findsNothing);
      expect(page(lola), findsNothing);
      expect(t.getTopLeft(page(kDefaultNoteFolderId)).dx, 0);
      expect(card(shopping), findsOneWidget);
      await swipe(t, -200);
      expect(chosen(t, lola), isTrue);
      expect(card(net), findsOneWidget);
      expect(card(shopping), findsNothing);
      await swipe(t, 200);
      expect(chosen(t, kDefaultNoteFolderId), isTrue);
    });

    testWidgets('a short swipe springs back; a fling goes over', (t) async {
      await openNotes(t);
      await swipe(t, -80);
      expect(chosen(t, null), isTrue);
      expect(t.getTopLeft(page(null)).dx, 0);
      await t.flingFrom(const Offset(400, 700), const Offset(-80, 0), 1500);
      await t.pumpAndSettle();
      expect(chosen(t, kDefaultNoteFolderId), isTrue);
    });

    testWidgets('past All and past the last chip: a rubber band, it stays', (
      t,
    ) async {
      await openNotes(t);
      final g = await t.startGesture(const Offset(48, 700));
      await g.moveBy(const Offset(20, 0));
      await t.pump();
      await g.moveBy(const Offset(180, 0));
      await t.pump();
      final band = t.getTopLeft(page(null)).dx;
      expect(band, greaterThan(20));
      expect(band, lessThan(120));
      await g.up();
      await t.pumpAndSettle();
      expect(chosen(t, null), isTrue);
      expect(t.getTopLeft(page(null)).dx, 0);
      // the last chip: To do (a Checklist folder – its tasks swipe too)
      await t.tap(chip(todo));
      await t.pumpAndSettle();
      await swipe(t, -250);
      expect(chosen(t, todo), isTrue);
      await swipe(t, 250);
      expect(chosen(t, lola), isTrue);
    });

    testWidgets('not while searching, nor in Select mode', (t) async {
      await openNotes(t);
      await t.tap(find.byKey(const Key('notes.search')));
      await t.pump();
      await swipe(t, -250);
      expect(chosen(t, null), isTrue);
      await t.tap(find.byKey(const Key('notes.searchClose')));
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('notes.menu')));
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('notes.menu.select')));
      await t.pumpAndSettle();
      await swipe(t, -250);
      expect(chosen(t, null), isTrue);
      expect(find.byKey(const Key('notes.selectBar')), findsOneWidget);
    });
  });

  group('N1140: the fill', () {
    testWidgets('a tap: the fill swims over on the bouncy spring (the '
        'pages run over: J8a)', (t) async {
      await openNotes(t);
      expect(fillOn(t, null), 1);
      await t.tap(chip(lola));
      await t.pump();
      await t.pump(const Duration(milliseconds: 40));
      // on its way: not yet on Lola
      expect(fillOn(t, lola), lessThan(1));
      expect(chosen(t, lola), isTrue);
      await t.pumpAndSettle();
      expect(fillOn(t, lola), 1);
      expect(fillOn(t, null), 0);
      expect(fillOn(t, kDefaultNoteFolderId), 0);
      expect(card(net), findsOneWidget);
      expect(card(shopping), findsNothing);
    });
  });

  group('J8a: a tap runs the pages', () {
    testWidgets('the next chip: the page goes out as a swipe takes it, the '
        'next one comes in beside it; back the other way', (t) async {
      await openNotes(t);
      await t.tap(chip(kDefaultNoteFolderId));
      await t.pump();
      await t.pump(const Duration(milliseconds: 40));
      expect(chosen(t, kDefaultNoteFolderId), isTrue);
      // All on its way out to the left, Notes coming in, 16 dp apart
      final all = t.getTopLeft(page(null)).dx;
      expect(all, inExclusiveRange(-448, 0));
      expect(
        t.getTopLeft(page(kDefaultNoteFolderId)).dx,
        moreOrLessEquals(all + 448 + 16, epsilon: 0.5),
      );
      await t.pumpAndSettle();
      expect(page(null), findsNothing);
      expect(page(lola), findsNothing);
      expect(t.getTopLeft(page(kDefaultNoteFolderId)).dx, 0);
      expect(card(shopping), findsOneWidget);
      // back to All: Notes goes out to the right
      await t.tap(chip(null));
      await t.pump();
      await t.pump(const Duration(milliseconds: 40));
      expect(t.getTopLeft(page(kDefaultNoteFolderId)).dx, greaterThan(0));
      expect(t.getTopLeft(page(null)).dx, lessThan(0));
      await t.pumpAndSettle();
      expect(page(kDefaultNoteFolderId), findsNothing);
      expect(t.getTopLeft(page(null)).dx, 0);
    });

    testWidgets('a far chip: every page between passes on the way, only '
        'those in view built; in the time the next chip takes', (t) async {
      await openNotes(t);
      // All → To do: three pages over
      await t.tap(chip(todo));
      await t.pump();
      await t.pump(const Duration(milliseconds: 40));
      expect(chosen(t, todo), isTrue);
      // Notes and Lola on the screen, All gone by, To do still to come
      expect(page(kDefaultNoteFolderId), findsOneWidget);
      expect(page(lola), findsOneWidget);
      expect(page(null), findsNothing);
      expect(t.getTopLeft(page(todo)).dx, greaterThan(448));
      await t.pumpAndSettle();
      expect(page(lola), findsNothing);
      expect(page(kDefaultNoteFolderId), findsNothing);
      expect(t.getTopLeft(page(todo)).dx, 0);
      expect(fillOn(t, todo), 1);

      // the frames to 90 % of the way: the same three pages back as one
      Future<int> framesOf(String? to, int pages) async {
        await t.tap(chip(to));
        await t.pump();
        for (var f = 1; f <= 60; f++) {
          await t.pump(const Duration(milliseconds: 8));
          if (t.getTopLeft(page(to)).dx.abs() <= 0.1 * pages * (448 + 16)) {
            return f;
          }
        }
        return -1;
      }

      final far = await framesOf(null, 3);
      await t.pumpAndSettle();
      final near = await framesOf(kDefaultNoteFolderId, 1);
      await t.pumpAndSettle();
      expect(far, greaterThan(1));
      expect((near - far).abs(), lessThanOrEqualTo(1));
    });

    testWidgets('a second tap on the way: the pages go on from where they '
        'stand', (t) async {
      await openNotes(t);
      await t.tap(chip(todo));
      await t.pump();
      await t.pump(const Duration(milliseconds: 40));
      final x = t.getTopLeft(page(lola)).dx;
      await t.tap(chip(kDefaultNoteFolderId));
      await t.pump();
      expect(chosen(t, kDefaultNoteFolderId), isTrue);
      expect(t.getTopLeft(page(lola)).dx, moreOrLessEquals(x, epsilon: 1));
      await t.pumpAndSettle();
      expect(page(lola), findsNothing);
      expect(t.getTopLeft(page(kDefaultNoteFolderId)).dx, 0);
      expect(card(shopping), findsOneWidget);
    });

    testWidgets('at once while searching and in Select mode', (t) async {
      await openNotes(t);
      await t.enterText(find.byKey(const Key('notes.search')), 'Festés');
      await t.pump();
      await t.tap(chip(lola));
      await t.pump();
      expect(chosen(t, lola), isTrue);
      expect(page(null), findsNothing);
      expect(t.getTopLeft(page(lola)).dx, 0);
      await t.tap(find.byKey(const Key('notes.searchClose')));
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('notes.menu')));
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('notes.menu.select')));
      await t.pumpAndSettle();
      await t.tap(chip(null));
      await t.pump();
      expect(chosen(t, null), isTrue);
      expect(page(lola), findsNothing);
      expect(t.getTopLeft(page(null)).dx, 0);
      expect(find.byKey(const Key('notes.selectBar')), findsOneWidget);
    });

    testWidgets('reduced motion: at once', (t) async {
      t.platformDispatcher.accessibilityFeaturesTestValue =
          const FakeAccessibilityFeatures(disableAnimations: true);
      addTearDown(t.platformDispatcher.clearAccessibilityFeaturesTestValue);
      await openNotes(t);
      await t.tap(chip(todo));
      await t.pump();
      expect(chosen(t, todo), isTrue);
      expect(page(null), findsNothing);
      expect(page(lola), findsNothing);
      expect(t.getTopLeft(page(todo)).dx, 0);
    });
  });
}
