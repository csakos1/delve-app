import 'dart:math' as math;

import 'package:delve/api/models/models.dart';
import 'package:delve/data/db/store.dart';
import 'package:delve/haptics/haptics.dart';
import 'package:delve/notes/notes_database.dart';
import 'package:delve/notes/notes_repository.dart';
import 'package:delve/theme/delve_container.dart';
import 'package:delve/ui/widgets/note_card.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/harness.dart';
import 'support/ws_fixtures.dart';

// J5b-4: a note's card opens its editor as a container whose texts fly –
// the title, the text and the first open items (their boxes too), in the
// card's lines until 70 %, then the editor's (DS 38 (a)); the new-note
// button is gone by 30 %; back, the note closes into its card a little
// smaller and the card grows back (N1141); the round ink buttons click
// (N1147).

final DateTime t0 = DateTime.utc(2026, 12, 13, 9);

/// A repository on [db] whose clock moves a minute per write.
NotesRepository seeder(NotesDatabase db) {
  var minutes = 0;
  return NotesRepository(db, clock: () => t0.add(Duration(minutes: minutes++)));
}

void main() {
  late String net;
  late String list;

  Future<TestEnv> openNotes(WidgetTester t) async {
    final env = await pumpDelve(
      t,
      before: (env) async {
        final repo = seeder(env.notes);
        final lola = await repo.createFolder('Lola');
        net = await repo.createNote(
          folderId: lola,
          title: 'Háló',
          body: 'A halogén izzó kell\na 12 V-os',
        );
        list = await repo.createNote(
          title: 'Bevásárló',
          body: '- [ ] tej\n- [ ] vaj\n- [x] kenyér',
        );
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
  final editorTitle = find.byKey(const Key('noteEditor.title'));
  Finder cardTitle(String id) => find.descendant(
    of: card(id),
    matching: find.byKey(const Key('note.title')),
  );
  RenderContainerFrame frameOf(WidgetTester t, Finder f) =>
      t.renderObject<RenderContainerFrame>(
        find.ancestor(of: f, matching: find.byType(ContainerFrame)).first,
      );
  RenderObject textOf(WidgetTester t, Finder f) => t.renderObject(
    find.ancestor(of: f, matching: find.byType(ContainerText)).first,
  );

  /// Real time past the haptics' gap (a second one within it is dropped),
  /// then a clean record.
  Future<void> quiet(WidgetTester t, TestEnv env) async {
    await t.runAsync(() => Future<void>.delayed(Haptics.minGap * 2));
    env.haptics.played.clear();
  }

  testWidgets('a card opens its note: the title and the text fly from the '
      'card, hidden on both sides meanwhile; back, they fly into it', (
    t,
  ) async {
    await openNotes(t);
    final from = t.getTopLeft(cardTitle(net));
    await t.tap(card(net));
    await t.pump();
    await t.pump(const Duration(milliseconds: 16));
    final frame = frameOf(t, editorTitle);
    expect(
      frame.debugTextAt.keys,
      containsAll([kNoteTitleSlot, kNoteTextSlot]),
    );
    // it starts on the card's title, in the card's face (the spring is
    // ~16 ms in: ~6 % of a way of ~250 dp to the editor's title)
    final at = frame.debugTextAt[kNoteTitleSlot]!;
    final to = t.getTopLeft(editorTitle);
    expect((at - from).distance, lessThan(0.15 * (to - from).distance));
    expect(frame.debugTextFace, 0);
    expect(ContainerText.hidden(textOf(t, cardTitle(net))), isTrue);
    expect(ContainerText.hidden(textOf(t, editorTitle)), isTrue);

    await t.pumpAndSettle();
    expect(frame.debugTextAt, isEmpty);
    expect(ContainerText.hidden(textOf(t, editorTitle)), isFalse);
    expect(t.widget<TextField>(editorTitle).controller!.text, 'Háló');

    await t.pageBack();
    await t.pump();
    await t.pump(const Duration(milliseconds: 100));
    expect(ContainerText.hidden(textOf(t, editorTitle)), isTrue);
    expect(frame.debugTextAt.containsKey(kNoteTitleSlot), isTrue);
    await t.pumpAndSettle();
    expect(ContainerText.hidden(textOf(t, cardTitle(net))), isFalse);
  });

  testWidgets('a checklist card: its open items fly as rows; no text, '
      'nothing flies to the text of the editor', (t) async {
    await openNotes(t);
    await t.tap(card(list));
    await t.pump();
    await t.pump(const Duration(milliseconds: 16));
    final frame = frameOf(t, editorTitle);
    expect(
      frame.debugTextAt.keys,
      containsAll([kNoteTitleSlot, noteItemSlot(0), noteItemSlot(1)]),
    );
    expect(frame.debugTextAt.containsKey(kNoteTextSlot), isFalse);
    // the checked one is not on the card
    expect(frame.debugTextAt.containsKey(noteItemSlot(2)), isFalse);
    await t.pumpAndSettle();
    expect(frame.debugTextAt, isEmpty);
  });

  testWidgets('the new-note button is gone by 30 % of the way, back when '
      'the note goes', (t) async {
    await openNotes(t);
    double fab() => t
        .widget<Opacity>(
          find
              .ancestor(
                of: find.byKey(const Key('notes.new')),
                matching: find.byType(Opacity),
              )
              .first,
        )
        .opacity;
    expect(fab(), 1);
    await t.tap(card(net));
    await t.pump();
    await t.pump(const Duration(milliseconds: 100));
    expect(fab(), 0);
    await t.pumpAndSettle();
    await t.pageBack();
    await t.pumpAndSettle();
    expect(fab(), 1);
  });

  testWidgets('N1141: the note closes into the card a little smaller, and '
      'the card grows back once it has landed; no haptic', (t) async {
    final env = await openNotes(t);
    await t.tap(card(net));
    await t.pumpAndSettle();
    await quiet(t, env);
    double scale() => ContainerLanding.scaleOf(
      t.renderObject(
        find.descendant(
          of: find.byKey(ValueKey('note.$net'), skipOffstage: false),
          matching: find.byType(ContainerLanding, skipOffstage: false),
        ),
      ),
    );
    expect(scale(), 1);
    await t.pageBack();
    await t.pump();
    await t.pump(const Duration(milliseconds: 100));
    // on the way back the card gives with it
    final mid = scale();
    expect(mid, lessThan(1));
    expect(mid, greaterThan(ContainerLanding.give));
    final seen = [mid];
    for (var i = 0; i < 40; i++) {
      await t.pump(const Duration(milliseconds: 16));
      seen.add(scale());
    }
    // it gets to 0.96 as the window closes and never goes below it: no
    // second shrink after the landing, only the way back up
    final least = seen.reduce(math.min);
    expect(least, closeTo(ContainerLanding.give, 0.002));
    final low = seen.indexOf(least);
    for (var i = 1; i <= low; i++) {
      expect(seen[i], lessThanOrEqualTo(seen[i - 1] + 1e-9), reason: '$i');
    }
    expect(seen.last, greaterThan(least));
    await t.pumpAndSettle();
    expect(scale(), 1);
    expect(env.haptics.names, isEmpty);
  });

  group('N1147: the round ink buttons click', () {
    testWidgets("the Notes page's new-note button", (t) async {
      final env = await openNotes(t);
      await quiet(t, env);
      await t.tap(find.byKey(const Key('notes.new')));
      await t.pump();
      await t.pump(const Duration(milliseconds: 20));
      expect(env.haptics.names.first, 'click 0.60');
      await t.pumpAndSettle();
    });

    testWidgets("the bottom bar's New chat", (t) async {
      final env = await pumpDelve(
        t,
        before: (env) => env.db.putConversation(
          Conversation.fromJson(sample('conversation', {'id': 'c_1'})),
        ),
      );
      await quiet(t, env);
      await t.tap(find.byKey(const Key('nav.newChat')));
      await t.pump();
      await t.pump(const Duration(milliseconds: 20));
      expect(env.haptics.names.first, 'click 0.60');
      await t.pumpAndSettle();
    });
  });
}
