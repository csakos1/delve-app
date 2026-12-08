import 'dart:async';

import 'package:delve/app/layout.dart';
import 'package:delve/theme/delve_theme.dart';
import 'package:delve/ui/screens/chat_screen.dart';
import 'package:delve/ui/screens/file_preview_screen.dart';
import 'package:delve/ui/screens/system_screen.dart';
import 'package:delve/ui/widgets/files_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import 'chat_screen_test.dart' show FakeChatActions, seedFinished, seedRunning;
import 'files_screen_test.dart' show frames, openFiles;
import 'support/harness.dart';
import 'watches_test.dart' show fourWatches;

/// H5a-6 (DS 36 M6 · A; Ákos 12-08, 2311–2314): a page opened from a
/// [ContainerSource] grows out of it and goes back into it – by a button
/// the same spring played back from where it is; after a back gesture,
/// which is followed as on any page, from where the finger let go; when the
/// source is not on screen, it leaves as any page. All by values: nothing
/// is moved (activated again) at either end. H5a-8: a source's icon grows
/// with the window; a page can move to another source; a file's preview, a
/// Now card's chat and New watch's chat in the app. H5b-1: a quiet row's
/// chat.
void main() {
  Future<void> gesture(WidgetTester t, String method, [double? p]) async {
    final message = const StandardMethodCodec().encodeMethodCall(
      MethodCall(
        method,
        p == null
            ? null
            : <String, Object?>{
                'touchOffset': <double>[4, 300],
                'progress': p,
                'swipeEdge': 0,
              },
      ),
    );
    await t.binding.defaultBinaryMessenger.handlePlatformMessage(
      'flutter/backgesture',
      message,
      (_) {},
    );
    await t.pump();
  }

  Future<void> start(WidgetTester t) => gesture(t, 'startBackGesture', 0);
  Future<void> drag(WidgetTester t, double p) =>
      gesture(t, 'updateBackGestureProgress', p);

  const tile = Key('tile');
  const top = Key('top');
  const tileRect = Rect.fromLTWH(40, 320, 200, 80);
  // H5a-7: a source with a title, and a page with one in its bar
  const titled = Key('titled');
  const titledBody = Key('titledBody');
  const tileTitle = Key('tileTitle');
  const barTitle = Key('barTitle');
  // H5a-8: a 40 dp source with an icon; the tile moved (a new one)
  const iconTile = Key('iconTile');
  const glyph = Key('glyph');
  const movedRect = Rect.fromLTWH(40, 440, 200, 80);

  /// A quiet row's pressed shape (H5b-1: its chat grows out of it): the row
  /// less 4 on the sides, 2 above and below.
  Rect pressed(Rect row) =>
      Rect.fromLTRB(row.left + 4, row.top + 2, row.right - 4, row.bottom - 2);

  /// A screen with one source (shown while [shown]; with [moved], a new
  /// one at [movedRect]) and a page that opens from it; both log a move
  /// (an activate).
  Future<GoRouter> app(
    WidgetTester t,
    List<String> moves, {
    ValueNotifier<bool>? shown,
    ValueNotifier<bool>? moved,
  }) async {
    final visible = shown ?? ValueNotifier(true);
    if (shown == null) addTearDown(visible.dispose);
    final elsewhere = moved ?? ValueNotifier(false);
    if (moved == null) addTearDown(elsewhere.dispose);
    final router = GoRouter(
      routes: [
        GoRoute(
          path: '/',
          builder: (_, _) => _Moves(
            log: moves,
            label: 'home',
            child: _Home(shown: visible, moved: elsewhere),
          ),
          routes: [
            GoRoute(
              path: 'page',
              pageBuilder: (_, state) => DelvePage<void>(
                key: state.pageKey,
                origin: ContainerOrigins.claim(state.pageKey, state.uri),
                child: _Moves(
                  log: moves,
                  label: 'top',
                  child: const Scaffold(body: SizedBox.expand(key: top)),
                ),
              ),
            ),
            GoRoute(
              path: 'titled',
              pageBuilder: (_, state) => DelvePage<void>(
                key: state.pageKey,
                origin: ContainerOrigins.claim(state.pageKey, state.uri),
                child: _Moves(
                  log: moves,
                  label: 'titled',
                  child: Scaffold(
                    appBar: AppBar(
                      title: const ContainerTitle(
                        child: Text('Weather', key: barTitle),
                      ),
                    ),
                    body: const SizedBox.expand(key: titledBody),
                  ),
                ),
              ),
            ),
          ],
        ),
      ],
    );
    addTearDown(router.dispose);
    await t.pumpWidget(
      MaterialApp.router(theme: buildDelveTheme(), routerConfig: router),
    );
    return router;
  }

  RenderContainerFrame frameOf(WidgetTester t, Finder f) =>
      t.renderObject<RenderContainerFrame>(
        find.ancestor(of: f, matching: find.byType(ContainerFrame)).first,
      );

  /// The page's window on the screen (global), or null when it is whole.
  Rect? windowOf(WidgetTester t) {
    final frame = frameOf(t, find.byKey(top));
    final window = frame.debugWindow;
    return window == null
        ? null
        : MatrixUtils.transformRect(frame.getTransformTo(null), window);
  }

  NavigatorState navigator(WidgetTester t) =>
      t.state<NavigatorState>(find.byType(Navigator).first);

  Future<void> open(WidgetTester t) async {
    await t.tap(find.byKey(tile));
    await t.pump();
  }

  testWidgets('a page opened from a source grows out of it, and a button '
      'takes it back into it (2312)', (t) async {
    final moves = <String>[];
    await app(t, moves);
    await open(t);
    // the push's first frame (the page offstage for the heroes, its
    // animation's proxy held at 1): the screen behind stays whole (H5a-6b:
    // it went to 0.97 for that one frame)
    expect(t.getRect(find.byKey(tile)), tileRect);
    await t.pump(const Duration(milliseconds: 16));
    expect(
      t.getRect(find.byKey(tile)).width,
      greaterThan(200 * (1 - 0.03 * 0.1)),
    );
    final first = windowOf(t)!;
    // it starts in the source: much smaller than the screen, on the tile
    expect(first.width, lessThan(300));
    expect(first.overlaps(tileRect), isTrue);
    expect(frameOf(t, find.byKey(top)).debugContent, 0);

    await t.pump(const Duration(milliseconds: 84));
    final mid = windowOf(t)!;
    expect(mid.width, inExclusiveRange(first.width, 800));
    // the screen behind goes back: smaller, toward 0.97
    final behind = t.getRect(find.byKey(tile));
    expect(behind.width, inExclusiveRange(200 * 0.969, 200));

    await t.pumpAndSettle();
    expect(windowOf(t), isNull);
    expect(t.getRect(find.byKey(top)), const Rect.fromLTWH(0, 0, 800, 600));
    expect(frameOf(t, find.byKey(top)).debugContent, 1);

    navigator(t).pop();
    await t.pump();
    await t.pump(const Duration(milliseconds: 100));
    final back = windowOf(t)!;
    expect(back.width, inExclusiveRange(200, 800));
    // played back on the spring, fast at first: more than half way by now
    // (~358 dp wide; linear it would be ~570, the opening's curve ~760)
    expect(back.width, lessThan(520));
    await t.pump(const Duration(milliseconds: 120));
    expect(windowOf(t)!, rectMoreOrLessEquals(tileRect, epsilon: 8));

    await t.pumpAndSettle();
    expect(find.byKey(top), findsNothing);
    expect(t.getRect(find.byKey(tile)), tileRect);
    expect(moves, isEmpty);
  });

  testWidgets('turned round mid-way it goes back from where it is', (t) async {
    final moves = <String>[];
    await app(t, moves);
    await open(t);
    await t.pump(const Duration(milliseconds: 80));
    final before = windowOf(t)!.width;
    navigator(t).pop();
    await t.pump();
    final after = windowOf(t)!.width;
    // no jump: within a frame's way
    expect((after - before).abs(), lessThan(0.15 * (800 - 200)));
    await t.pump(const Duration(milliseconds: 60));
    expect(windowOf(t)!.width, lessThan(after));
    await t.pumpAndSettle();
    expect(find.byKey(top), findsNothing);
    expect(moves, isEmpty);
  });

  testWidgets('a back gesture is followed as on any page (the screen behind '
      'whole), and released past, the page goes into its source from where '
      'the finger let go (2311)', (t) async {
    final moves = <String>[];
    await app(t, moves);
    await open(t);
    await t.pumpAndSettle();

    await start(t);
    await drag(t, 0.5);
    // as Android's own: 0.95 about the centre, toward the finger's edge
    expect(
      t.getRect(find.byKey(top)),
      rectMoreOrLessEquals(const Rect.fromLTWH(35.2, 15, 760, 570)),
    );
    expect(windowOf(t), isNull);
    // the screen behind waits whole
    expect(t.getRect(find.byKey(tile)), tileRect);

    await gesture(t, 'commitBackGesture');
    await t.pump(const Duration(milliseconds: 16));
    final start16 = windowOf(t)!;
    // it starts where it was let go
    expect(start16.width, greaterThan(600));
    await t.pump(const Duration(milliseconds: 204));
    expect(windowOf(t)!, rectMoreOrLessEquals(tileRect, epsilon: 8));
    // the screen behind stays whole all the way
    expect(t.getRect(find.byKey(tile)), tileRect);

    await t.pumpAndSettle();
    expect(find.byKey(top), findsNothing);
    expect(moves, isEmpty);
  });

  testWidgets('released short it springs back whole; a button then still '
      'takes it into its source', (t) async {
    final moves = <String>[];
    await app(t, moves);
    await open(t);
    await t.pumpAndSettle();
    await start(t);
    await drag(t, 0.4);
    await gesture(t, 'cancelBackGesture');
    await t.pumpAndSettle();
    expect(t.getRect(find.byKey(top)), const Rect.fromLTWH(0, 0, 800, 600));
    expect(windowOf(t), isNull);

    navigator(t).pop();
    await t.pump();
    await t.pump(const Duration(milliseconds: 220));
    expect(windowOf(t)!, rectMoreOrLessEquals(tileRect, epsilon: 8));
    await t.pumpAndSettle();
    expect(find.byKey(top), findsNothing);
    expect(moves, isEmpty);
  });

  testWidgets('its source gone, it leaves as any page – by a button and '
      'after a gesture (2313)', (t) async {
    final moves = <String>[];
    final shown = ValueNotifier(true);
    addTearDown(shown.dispose);
    await app(t, moves, shown: shown);
    await open(t);
    await t.pumpAndSettle();
    shown.value = false;
    await t.pump();

    navigator(t).pop();
    await t.pump();
    await t.pump(const Duration(milliseconds: 150));
    expect(windowOf(t), isNull);
    // fade-forwards: it slides toward the right as it fades
    expect(t.getTopLeft(find.byKey(top)).dx, greaterThan(0));
    await t.pumpAndSettle();
    expect(find.byKey(top), findsNothing);

    // after a gesture: to the right, as any page
    shown.value = true;
    await t.pump();
    await open(t);
    await t.pumpAndSettle();
    shown.value = false;
    await t.pump();
    await start(t);
    await drag(t, 0.5);
    await gesture(t, 'commitBackGesture');
    await t.pump(const Duration(milliseconds: 100));
    expect(windowOf(t), isNull);
    expect(t.getRect(find.byKey(top)).left, greaterThan(35.2));
    await t.pumpAndSettle();
    expect(find.byKey(top), findsNothing);
    expect(moves, isEmpty);
  });

  testWidgets('opened from anywhere else it opens as any page', (t) async {
    final moves = <String>[];
    final router = await app(t, moves);
    unawaited(router.push('/page'));
    await t.pump();
    await t.pump(const Duration(milliseconds: 100));
    expect(windowOf(t), isNull);
    // fade-forwards: it comes in from the right
    expect(t.getTopLeft(find.byKey(top)).dx, greaterThan(0));
    await t.pumpAndSettle();
    expect(t.getRect(find.byKey(top)), const Rect.fromLTWH(0, 0, 800, 600));
    navigator(t).pop();
    await t.pumpAndSettle();
    expect(moves, isEmpty);
  });

  testWidgets('the title flies from the tile into the bar and back – by a '
      'button and after a gesture (H5a-7)', (t) async {
    final moves = <String>[];
    await app(t, moves);
    final source = t.getTopLeft(find.byKey(tileTitle));
    RenderObject titleOf(Key text) => t.renderObject(
      find
          .ancestor(
            of: find.byKey(text, skipOffstage: false),
            matching: find.byType(ContainerTitle, skipOffstage: false),
          )
          .first,
    );

    await t.tap(find.byKey(titled));
    await t.pump();
    // the push's first frame (the page offstage for the heroes): nothing
    // flies, the tile's title shows
    expect(ContainerTitle.hidden(titleOf(tileTitle)), isFalse);
    await t.pump(const Duration(milliseconds: 16));
    final frame = frameOf(t, find.byKey(titledBody));
    // it starts on the tile's title, in the tile's face; both hide (the
    // spring is ~16 ms in, ~6 dp on its way: a ticker started in a frame
    // counts from it)
    expect(frame.debugTitleAt!, offsetMoreOrLessEquals(source, epsilon: 10));
    expect(frame.debugTitleFace, 0);
    expect(ContainerTitle.hidden(titleOf(tileTitle)), isTrue);
    expect(ContainerTitle.hidden(titleOf(barTitle)), isTrue);

    await t.pump(const Duration(milliseconds: 44));
    final bar = t.getTopLeft(find.byKey(barTitle));
    final mid = frame.debugTitleAt!;
    expect(mid.dy, inExclusiveRange(bar.dy, source.dy));
    expect(frame.debugTitleFace, inExclusiveRange(0, 1));

    await t.pumpAndSettle();
    expect(frame.debugTitleAt, isNull);
    expect(ContainerTitle.hidden(titleOf(barTitle)), isFalse);

    // a button: back into the tile's title
    navigator(t).pop();
    await t.pump();
    await t.pump(const Duration(milliseconds: 100));
    expect(ContainerTitle.hidden(titleOf(barTitle)), isTrue);
    await t.pump(const Duration(milliseconds: 120));
    expect(frame.debugTitleAt!, offsetMoreOrLessEquals(source, epsilon: 4));
    await t.pumpAndSettle();
    expect(ContainerTitle.hidden(titleOf(tileTitle)), isFalse);

    // a gesture: nothing flies while the finger leads; let go, from the bar's
    // title where the page was let go, into the tile's
    await t.tap(find.byKey(titled));
    await t.pumpAndSettle();
    final again = frameOf(t, find.byKey(titledBody));
    await start(t);
    await drag(t, 0.5);
    expect(again.debugTitleAt, isNull);
    expect(ContainerTitle.hidden(titleOf(barTitle)), isFalse);
    final barThen = t.getTopLeft(find.byKey(barTitle));
    await gesture(t, 'commitBackGesture');
    await t.pump(const Duration(milliseconds: 16));
    Offset onScreen() => MatrixUtils.transformPoint(
      again.getTransformTo(null),
      again.debugTitleAt!,
    );
    expect(onScreen(), offsetMoreOrLessEquals(barThen, epsilon: 10));
    await t.pump(const Duration(milliseconds: 204));
    expect(onScreen(), offsetMoreOrLessEquals(source, epsilon: 4));
    await t.pumpAndSettle();
    expect(ContainerTitle.hidden(titleOf(tileTitle)), isFalse);
    expect(moves, isEmpty);
  });

  testWidgets("a source's icon grows with the window and gives way to the "
      'page; going back it comes back into the source (H5a-8)', (t) async {
    final moves = <String>[];
    await app(t, moves);
    final home = t.getCenter(find.byKey(glyph));
    RenderObject glyphOf() => t.renderObject(
      find
          .ancestor(
            of: find.byKey(glyph, skipOffstage: false),
            matching: find.byType(ContainerGlyph, skipOffstage: false),
          )
          .first,
    );

    await t.tap(find.byKey(iconTile));
    await t.pump();
    // the push's first frame (the page offstage): the icon shows in place
    expect(ContainerGlyph.hidden(glyphOf()), isFalse);
    await t.pump(const Duration(milliseconds: 16));
    final frame = frameOf(t, find.byKey(top));
    // drawn by the page where it was, its own hidden; whole, a bit larger
    expect(ContainerGlyph.hidden(glyphOf()), isTrue);
    expect(frame.debugGlyphAt!, offsetMoreOrLessEquals(home, epsilon: 10));
    expect(frame.debugGlyphSize, inInclusiveRange(24, 36));
    expect(frame.debugGlyphAlpha, 1);
    // no title: nothing flies
    expect(frame.debugTitleAt, isNull);

    await t.pump(const Duration(milliseconds: 44));
    // on its way: in the window's middle, larger
    final window = frame.debugWindow!;
    expect(
      frame.debugGlyphAt!,
      offsetMoreOrLessEquals(window.center, epsilon: 1),
    );
    expect(frame.debugGlyphSize, inExclusiveRange(36, 72));
    await t.pump(const Duration(milliseconds: 40));
    // the content comes in (~77 % at 100 ms): the icon gives way
    expect(frame.debugGlyphAlpha, inExclusiveRange(0, 1));
    expect(frame.debugContent, inExclusiveRange(0, 1));

    await t.pumpAndSettle();
    expect(frame.debugGlyphAt, isNull);
    expect(ContainerGlyph.hidden(glyphOf()), isFalse);

    // a button: back into the source, the icon with it
    navigator(t).pop();
    await t.pump();
    await t.pump(const Duration(milliseconds: 100));
    expect(ContainerGlyph.hidden(glyphOf()), isTrue);
    await t.pump(const Duration(milliseconds: 120));
    expect(frame.debugGlyphAt!, offsetMoreOrLessEquals(home, epsilon: 4));
    expect(frame.debugGlyphSize, moreOrLessEquals(24, epsilon: 2));
    await t.pumpAndSettle();
    expect(ContainerGlyph.hidden(glyphOf()), isFalse);
    expect(t.getCenter(find.byKey(glyph)), home);
    expect(moves, isEmpty);
  });

  testWidgets('moved to another source, a page goes back into that one; '
      'one not on screen, as any page (H5a-8, 2313)', (t) async {
    final moves = <String>[];
    await app(t, moves);
    await open(t);
    await t.pumpAndSettle();
    DelvePageRoute.retarget(t.element(find.byKey(top)), 'titled');
    navigator(t).pop();
    await t.pump();
    await t.pump(const Duration(milliseconds: 220));
    expect(
      windowOf(t)!,
      rectMoreOrLessEquals(const Rect.fromLTWH(40, 100, 200, 80), epsilon: 8),
    );
    await t.pumpAndSettle();
    expect(find.byKey(top), findsNothing);

    await open(t);
    await t.pumpAndSettle();
    DelvePageRoute.retarget(t.element(find.byKey(top)), 'nowhere');
    navigator(t).pop();
    await t.pump();
    await t.pump(const Duration(milliseconds: 150));
    expect(windowOf(t), isNull);
    // fade-forwards: it slides toward the right as it fades
    expect(t.getTopLeft(find.byKey(top)).dx, greaterThan(0));
    await t.pumpAndSettle();
    expect(find.byKey(top), findsNothing);
    expect(moves, isEmpty);
  });

  testWidgets('a source built while the page covered it (not laid out yet) '
      'still takes the page back – laid out as the way back starts '
      '(H5a-8, 2334)', (t) async {
    final moves = <String>[];
    final moved = ValueNotifier(false);
    addTearDown(moved.dispose);
    await app(t, moves, moved: moved);
    await open(t);
    await t.pumpAndSettle();
    // the screen behind is covered (offstage): the new tile is built there,
    // not laid out
    moved.value = true;
    await t.pump();
    expect(find.byKey(tile, skipOffstage: false), findsOneWidget);
    expect(find.byKey(tile), findsNothing);

    navigator(t).pop();
    await t.pump();
    await t.pump(const Duration(milliseconds: 220));
    expect(windowOf(t)!, rectMoreOrLessEquals(movedRect, epsilon: 8));
    await t.pumpAndSettle();
    expect(t.getRect(find.byKey(tile)), movedRect);
    expect(moves, isEmpty);
  });

  testWidgets("in the app: a file's preview grows out of its icon tile, and "
      "after paging goes back into the shown image's row (H5a-8, 2332–2333)", (
    t,
  ) async {
    await openFiles(t);
    for (final row in ['Documents', 'hajos', 'evkonyv']) {
      await t.tap(find.byKey(Key('files.row.$row')));
      await frames(t);
    }
    Finder tileOf(String name) => find.descendant(
      of: find.byKey(Key('files.row.$name')),
      matching: find.byType(FileTile),
    );
    final cover = t.getRect(tileOf('borito.png'));
    // the next image's row (the list is covered once the preview is open)
    final back = t.getRect(tileOf('hatlap.png'));
    await t.tap(find.byKey(const Key('files.row.borito.png')));
    await t.pump();
    await t.pump(const Duration(milliseconds: 16));
    final frame = frameOf(t, find.byType(FilePreviewScreen));
    // the window opens from the 40 dp tile, the icon grows in its middle
    final window = frame.debugWindow!;
    expect(window.width, inExclusiveRange(40, 120));
    expect(window.overlaps(cover), isTrue);
    expect(
      frame.debugGlyphAt!,
      offsetMoreOrLessEquals(window.center, epsilon: 2),
    );
    expect(frame.debugGlyphSize, inInclusiveRange(24, 36));
    // the name does not fly (2332)
    expect(frame.debugTitleAt, isNull);
    await frames(t, 20);
    expect(frame.debugWindow, isNull);

    // paged to the next image: back goes into its row
    await t.fling(
      find.byKey(const Key('preview.pages')),
      const Offset(-400, 0),
      1500,
    );
    await frames(t, 20);
    await t.tap(find.byType(BackButton));
    await t.pump();
    await t.pump(const Duration(milliseconds: 220));
    expect(frame.debugWindow!, rectMoreOrLessEquals(back, epsilon: 8));
    await frames(t, 20);
    expect(find.byType(FilePreviewScreen), findsNothing);
  });

  testWidgets('in the app: a Now card opens its chat as a container, its '
      'title flying to the bar; the run ends meanwhile – back goes into '
      'its row under Recent (H5a-8, 2334)', (t) async {
    final fake = FakeChatActions();
    final env = await pumpDelve(
      t,
      actions: fake,
      before: (env) async {
        fake.db = env.db;
        await seedRunning(env);
      },
    );
    final card = find.byKey(const Key('chats.card'));
    expect(card, findsOneWidget);
    await t.tap(card);
    await t.pump();
    await t.pump(const Duration(milliseconds: 16));
    final frame = frameOf(t, find.byType(ChatScreen));
    expect(frame.debugWindow, isNotNull);
    expect(frame.debugTitleAt, isNotNull);
    for (var i = 0; i < 5; i++) {
      await t.pump(const Duration(milliseconds: 100));
    }
    expect(frame.debugWindow, isNull);

    // the run ends while the chat is open: it moves to Recent
    await (env.db.delete(
      env.db.runs,
    )..where((r) => r.conversationId.equals('c_1'))).go();
    for (var i = 0; i < 5; i++) {
      await t.pump(const Duration(milliseconds: 100));
    }
    await t.tap(find.byType(BackButton));
    await t.pump();
    await t.pump(const Duration(milliseconds: 240));
    final row = find.ancestor(
      of: find.text('Kernel check'),
      matching: find.byKey(const Key('chats.quiet')),
    );
    expect(row, findsOneWidget);
    // H5b-1: into the row's pressed shape
    expect(
      frame.debugWindow!,
      rectMoreOrLessEquals(pressed(t.getRect(row)), epsilon: 6),
    );
    // the title lands on the row's
    final title = find.descendant(of: row, matching: find.text('Kernel check'));
    expect(
      frame.debugTitleAt!,
      offsetMoreOrLessEquals(t.getTopLeft(title), epsilon: 6),
    );
    for (var i = 0; i < 5; i++) {
      await t.pump(const Duration(milliseconds: 100));
    }
    expect(find.byType(ChatScreen), findsNothing);
  });

  testWidgets('in the app: a quiet row opens its chat as a container from '
      'its pressed shape, its title flying to the bar, and back into it '
      '(H5b-1)', (t) async {
    final fake = FakeChatActions();
    await pumpDelve(
      t,
      actions: fake,
      before: (env) async {
        fake.db = env.db;
        await seedFinished(env);
      },
    );
    expect(find.byKey(const Key('chats.card')), findsNothing);
    final row = find.ancestor(
      of: find.text('Kernel check'),
      matching: find.byKey(const Key('chats.quiet')),
    );
    final shape = pressed(t.getRect(row));
    final title = t.getTopLeft(find.text('Kernel check'));
    await t.tap(row);
    await t.pump();
    await t.pump(const Duration(milliseconds: 16));
    final frame = frameOf(t, find.byType(ChatScreen));
    // it starts as the pressed shape, the title on the row's
    expect(frame.debugWindow!.overlaps(shape), isTrue);
    expect(frame.debugWindow!.height, lessThan(200));
    expect(frame.debugTitleAt!, offsetMoreOrLessEquals(title, epsilon: 16));
    await t.pumpAndSettle();
    expect(frame.debugWindow, isNull);

    await t.tap(find.byType(BackButton));
    await t.pump();
    await t.pump(const Duration(milliseconds: 240));
    expect(frame.debugWindow!, rectMoreOrLessEquals(shape, epsilon: 6));
    expect(frame.debugTitleAt!, offsetMoreOrLessEquals(title, epsilon: 6));
    await t.pumpAndSettle();
    expect(find.byType(ChatScreen), findsNothing);
    expect(t.getTopLeft(find.text('Kernel check')), title);
  });

  testWidgets("in the app: the bar's New chat opens the new chat as a "
      'container, and back goes into the button (12-08)', (t) async {
    final fake = FakeChatActions();
    await pumpDelve(
      t,
      actions: fake,
      before: (env) async {
        fake.db = env.db;
        await seedFinished(env);
      },
    );
    final newChat = find.byKey(const Key('nav.newChat'));
    final button = t.getRect(newChat);
    await t.tap(newChat);
    await t.pump();
    await t.pump(const Duration(milliseconds: 16));
    final frame = frameOf(t, find.byType(ChatScreen));
    expect(frame.debugWindow!.overlaps(button), isTrue);
    expect(frame.debugWindow!.width, lessThan(150));
    // no title to fly: the button has none
    expect(frame.debugTitleAt, isNull);
    await t.pumpAndSettle();
    expect(frame.debugWindow, isNull);

    await t.tap(find.byType(BackButton));
    await t.pump();
    // near the bottom: at 220 ms the last 1 % is still ~9 dp
    await t.pump(const Duration(milliseconds: 240));
    expect(frame.debugWindow!, rectMoreOrLessEquals(button, epsilon: 6));
    await t.pumpAndSettle();
    expect(find.byType(ChatScreen), findsNothing);
    expect(t.getRect(newChat), button);
  });

  testWidgets("in the app: New watch's chat grows out of the button and "
      'goes back into it (H5a-8, 2335)', (t) async {
    final env = await pumpDelve(
      t,
      before: (env) async =>
          env.server.json('GET', '/api/v1/watches', {'data': fourWatches()}),
    );
    env.server.json('GET', '/api/v1/watches/rtx-4070-super-180k/items', {
      'data': <Object?>[],
      'next_before': null,
    });
    await t.tap(find.text('More'));
    await t.pumpAndSettle();
    await t.tap(find.text('Watches'));
    await t.pumpAndSettle();
    final fab = find.byKey(const Key('watches.new'));
    final button = t.getRect(fab);
    await t.tap(fab);
    await t.pump();
    await t.pump(const Duration(milliseconds: 16));
    final frame = frameOf(t, find.byType(ChatScreen));
    expect(frame.debugWindow!.overlaps(button), isTrue);
    // no title to fly: the button's label is not the bar's
    expect(frame.debugTitleAt, isNull);
    await t.pumpAndSettle();
    expect(frame.debugWindow, isNull);
    expect(find.byKey(const Key('chat.watchHint')), findsOneWidget);

    await t.tap(find.byType(BackButton));
    await t.pump();
    await t.pump(const Duration(milliseconds: 240));
    // near the bottom: at 220 ms the last 1 % is still ~9 dp
    expect(frame.debugWindow!, rectMoreOrLessEquals(button, epsilon: 8));
    await t.pumpAndSettle();
    expect(find.byType(ChatScreen), findsNothing);
    expect(t.getRect(fab), button);
  });

  testWidgets('in the app: a More tile opens its page as a container, and '
      'the back arrow takes it back', (t) async {
    await pumpDelve(t);
    await t.tap(find.text('More'));
    await t.pumpAndSettle();
    await t.tap(find.text('System'));
    await t.pump();
    await t.pump(const Duration(milliseconds: 16));
    final frame = frameOf(t, find.byType(SystemScreen));
    expect(frame.debugWindow, isNotNull);
    // H5a-7: the tile's title flies to the page's bar
    expect(frame.debugTitleAt, isNotNull);
    await t.pumpAndSettle();
    expect(frame.debugWindow, isNull);

    await t.tap(find.byType(BackButton));
    await t.pump();
    await t.pump(const Duration(milliseconds: 60));
    expect(frameOf(t, find.byType(SystemScreen)).debugWindow, isNotNull);
    await t.pumpAndSettle();
    expect(find.byType(BackButton), findsNothing);
    expect(find.text('Settings'), findsOneWidget);
  });
}

/// One source (40, 320, 200 × 80) while [shown] – with [moved], a new one
/// at (40, 440); a tap opens `/page` from it. H5a-7: a source with a title;
/// H5a-8: a 40 dp source with an icon (400, 340).
class _Home extends StatelessWidget {
  const _Home({required this.shown, required this.moved});

  final ValueNotifier<bool> shown;
  final ValueNotifier<bool> moved;

  @override
  Widget build(BuildContext context) => Scaffold(
    body: ListenableBuilder(
      listenable: Listenable.merge([shown, moved]),
      builder: (context, _) => Stack(
        children: [
          // H5a-8: a source with an icon
          Positioned(
            left: 400,
            top: 340,
            width: 40,
            height: 40,
            child: ContainerSource(
              id: 'icons',
              radius: 10,
              color: const Color(0xFF28292D),
              child: GestureDetector(
                key: const Key('iconTile'),
                behavior: HitTestBehavior.opaque,
                onTap: () => context.open('/page', from: 'icons'),
                child: const Center(
                  child: ContainerGlyph(
                    child: Icon(Icons.image, key: Key('glyph'), size: 24),
                  ),
                ),
              ),
            ),
          ),
          // H5a-7: a source with a title
          Positioned(
            left: 40,
            top: 100,
            width: 200,
            height: 80,
            child: ContainerSource(
              id: 'titled',
              radius: 16,
              color: const Color(0xFF18191B),
              child: GestureDetector(
                key: const Key('titled'),
                behavior: HitTestBehavior.opaque,
                onTap: () => context.open('/titled', from: 'titled'),
                child: const Padding(
                  padding: EdgeInsets.all(12),
                  child: Align(
                    alignment: Alignment.topLeft,
                    child: ContainerTitle(
                      child: Text(
                        'Weather',
                        key: Key('tileTitle'),
                        style: TextStyle(
                          fontSize: 14,
                          height: 20 / 14,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
          if (shown.value)
            Positioned(
              // a new tile where it moved (another element: built anew)
              key: ValueKey(moved.value),
              left: 40,
              top: moved.value ? 440 : 320,
              width: 200,
              height: 80,
              child: ContainerSource(
                id: 'tile',
                radius: 16,
                color: const Color(0xFF18191B),
                border: const Color(0xFF34363A),
                child: GestureDetector(
                  key: const Key('tile'),
                  behavior: HitTestBehavior.opaque,
                  onTap: () => context.open('/page', from: 'tile'),
                  child: const SizedBox.expand(),
                ),
              ),
            ),
        ],
      ),
    ),
  );
}

/// Logs [label] when its element is activated again (a GlobalKey move).
class _Moves extends StatefulWidget {
  const _Moves({required this.log, required this.label, required this.child});

  final List<String> log;
  final String label;
  final Widget child;

  @override
  State<_Moves> createState() => _MovesState();
}

class _MovesState extends State<_Moves> {
  @override
  void activate() {
    super.activate();
    widget.log.add(widget.label);
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
