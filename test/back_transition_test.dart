import 'dart:async';

import 'package:delve/haptics/probe.dart';
import 'package:delve/theme/delve_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/harness.dart';

/// H5a-2 (N1034): Android's page transition keeps its shape when a back
/// gesture starts and ends – no page is moved under its route's GlobalKey
/// (activated again) – and still follows the gesture as Android's own
/// (Flutter's `PredictiveBackPageTransitionsBuilder`).
void main() {
  /// One of Android's back-gesture calls, as the engine sends it
  /// (BackGestureFragment on the phone).
  Future<void> gesture(
    WidgetTester t,
    String method, [
    double? progress,
    int edge = 0,
  ]) async {
    final message = const StandardMethodCodec().encodeMethodCall(
      MethodCall(
        method,
        progress == null
            ? null
            : <String, Object?>{
                'touchOffset': <double>[edge == 0 ? 4 : 796, 300],
                'progress': progress,
                'swipeEdge': edge,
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

  Future<void> start(WidgetTester t, {int edge = 0}) =>
      gesture(t, 'startBackGesture', 0, edge);
  Future<void> drag(WidgetTester t, double p, {int edge = 0}) =>
      gesture(t, 'updateBackGestureProgress', p, edge);

  const below = Key('below');
  const top = Key('top');

  /// Two pages, each logging when its element is activated again.
  Future<GlobalKey<NavigatorState>> pages(
    WidgetTester t,
    List<String> moves, {
    PageTransitionsBuilder? builder,
    bool canPop = true,
    VoidCallback? refused,
  }) async {
    final nav = GlobalKey<NavigatorState>();
    final theme = buildDelveTheme();
    await t.pumpWidget(
      MaterialApp(
        navigatorKey: nav,
        theme: builder == null
            ? theme
            : theme.copyWith(
                pageTransitionsTheme: PageTransitionsTheme(
                  builders: {TargetPlatform.android: builder},
                ),
              ),
        home: _Moves(
          log: moves,
          label: 'below',
          child: const Scaffold(body: Text('below', key: below)),
        ),
      ),
    );
    unawaited(
      nav.currentState!.push(
        MaterialPageRoute<void>(
          builder: (_) => PopScope<void>(
            canPop: canPop,
            onPopInvokedWithResult: (didPop, _) {
              if (!didPop) refused?.call();
            },
            child: _Moves(
              log: moves,
              label: 'top',
              child: const Scaffold(body: SizedBox.expand(key: top)),
            ),
          ),
        ),
      ),
    );
    await t.pumpAndSettle();
    expect(moves, isEmpty);
    return nav;
  }

  double opacityOf(WidgetTester t, Finder f) => t
      .widget<Opacity>(
        find.ancestor(of: f, matching: find.byType(Opacity)).first,
      )
      .opacity;

  testWidgets('Flutter\'s own builder moves both pages as a gesture starts '
      '(why: N1034)', (t) async {
    final moves = <String>[];
    await pages(
      t,
      moves,
      builder: const PredictiveBackPageTransitionsBuilder(),
    );
    await start(t);
    await drag(t, 0.3);
    expect(moves, containsAll(['top', 'below']));
    await gesture(t, 'cancelBackGesture');
    await t.pumpAndSettle();
  });

  testWidgets('the page follows the gesture as Android\'s own, nothing is '
      'moved, and released past it leaves', (t) async {
    final moves = <String>[];
    await pages(t, moves);
    expect(t.getRect(find.byKey(top)), const Rect.fromLTWH(0, 0, 800, 600));

    await start(t);
    await drag(t, 0.5);
    // 0.95 about the centre, 16 dp toward the finger's edge (800 / 20 − 8,
    // half way)
    expect(
      t.getRect(find.byKey(top)),
      rectMoreOrLessEquals(const Rect.fromLTWH(35.2, 15, 760, 570)),
    );
    // the page below waits where it is, whole
    expect(t.getTopLeft(find.byKey(below)), Offset.zero);
    expect(opacityOf(t, find.byKey(top)), 1);
    expect(moves, isEmpty);

    await gesture(t, 'commitBackGesture');
    await t.pump(const Duration(milliseconds: 100));
    final leaving = opacityOf(t, find.byKey(top));
    expect(leaving, inExclusiveRange(0, 1));
    expect(t.getRect(find.byKey(top)).left, greaterThan(35.2));
    await t.pumpAndSettle();
    expect(find.byKey(top), findsNothing);
    expect(t.getTopLeft(find.byKey(below)), Offset.zero);
    expect(moves, isEmpty);
  });

  testWidgets('released short, the page springs back whole; from the right '
      'edge it leans left', (t) async {
    final moves = <String>[];
    await pages(t, moves);
    await start(t, edge: 1);
    await drag(t, 0.5, edge: 1);
    // 0.95 about the centre, 16 dp toward the right edge's finger
    expect(t.getRect(find.byKey(top)).left, moreOrLessEquals(4.8));
    await gesture(t, 'cancelBackGesture');
    await t.pump(const Duration(milliseconds: 60));
    expect(t.getRect(find.byKey(top)).width, inExclusiveRange(760, 800));
    await t.pumpAndSettle();
    expect(t.getRect(find.byKey(top)), const Rect.fromLTWH(0, 0, 800, 600));
    expect(moves, isEmpty);

    // a second gesture after it starts clean
    await start(t);
    await drag(t, 0.5);
    expect(
      t.getRect(find.byKey(top)),
      rectMoreOrLessEquals(const Rect.fromLTWH(35.2, 15, 760, 570)),
    );
    await gesture(t, 'cancelBackGesture');
    await t.pumpAndSettle();
    expect(moves, isEmpty);
  });

  testWidgets('from the right edge it leans left and still leaves to the '
      'right, as a button\'s pop does (H5a-2b)', (t) async {
    final moves = <String>[];
    await pages(t, moves);
    await start(t, edge: 1);
    await drag(t, 0.5, edge: 1);
    expect(t.getRect(find.byKey(top)).left, moreOrLessEquals(4.8));
    await gesture(t, 'commitBackGesture');
    await t.pump(const Duration(milliseconds: 100));
    // past where it leaned and past its own place: to the right
    expect(t.getRect(find.byKey(top)).left, greaterThan(20));
    await t.pumpAndSettle();
    expect(find.byKey(top), findsNothing);
    expect(moves, isEmpty);
  });

  testWidgets('a back right after a tap – the page still opening – is '
      'followed too, and both ends move nothing (H5a-2b)', (t) async {
    final moves = <String>[];
    final nav = await pages(t, moves);
    nav.currentState!.pop();
    await t.pumpAndSettle();
    unawaited(
      nav.currentState!.push(
        MaterialPageRoute<void>(
          builder: (_) => _Moves(
            log: moves,
            label: 'top',
            child: const Scaffold(body: SizedBox.expand(key: top)),
          ),
        ),
      ),
    );
    await t.pump();
    await t.pump(const Duration(milliseconds: 300));
    // still opening (450 ms)
    expect(t.getTopLeft(find.byKey(top)).dx, greaterThan(0));
    await start(t);
    await drag(t, 0.5);
    expect(
      t.getRect(find.byKey(top)),
      rectMoreOrLessEquals(const Rect.fromLTWH(35.2, 15, 760, 570)),
    );
    // released short it settles open
    await gesture(t, 'cancelBackGesture');
    await t.pumpAndSettle();
    expect(t.getRect(find.byKey(top)), const Rect.fromLTWH(0, 0, 800, 600));
    expect(moves, isEmpty);

    // and again while opening, released past: it leaves
    nav.currentState!.pop();
    await t.pumpAndSettle();
    unawaited(
      nav.currentState!.push(
        MaterialPageRoute<void>(
          builder: (_) => const Scaffold(body: SizedBox.expand(key: top)),
        ),
      ),
    );
    await t.pump();
    await t.pump(const Duration(milliseconds: 200));
    await start(t);
    await drag(t, 0.3);
    expect(t.getRect(find.byKey(top)).width, lessThan(800));
    await gesture(t, 'commitBackGesture');
    await t.pumpAndSettle();
    expect(find.byKey(top), findsNothing);
    expect(moves, isEmpty);
  });

  testWidgets('a button or the router opens and closes with fade-forwards, '
      'and moves nothing', (t) async {
    final moves = <String>[];
    final nav = await pages(t, moves);
    nav.currentState!.pop();
    await t.pump();
    await t.pump(const Duration(milliseconds: 150));
    // the page slides toward the right as it fades
    expect(t.getTopLeft(find.byKey(top)).dx, greaterThan(0));
    await t.pumpAndSettle();
    expect(find.byKey(top), findsNothing);

    unawaited(
      nav.currentState!.push(
        MaterialPageRoute<void>(
          builder: (_) => const Scaffold(body: SizedBox.expand(key: top)),
        ),
      ),
    );
    await t.pump();
    await t.pump(const Duration(milliseconds: 100));
    expect(t.getTopLeft(find.byKey(top)).dx, greaterThan(0));
    await t.pumpAndSettle();
    expect(t.getTopLeft(find.byKey(top)), Offset.zero);
    expect(moves, isEmpty);
  });

  testWidgets('a page that holds back does not follow the gesture; its '
      'PopScope decides at the end', (t) async {
    final moves = <String>[];
    var refused = 0;
    await pages(t, moves, canPop: false, refused: () => refused++);
    await start(t);
    await drag(t, 0.5);
    expect(t.getRect(find.byKey(top)), const Rect.fromLTWH(0, 0, 800, 600));
    await gesture(t, 'commitBackGesture');
    await t.pumpAndSettle();
    expect(refused, 1);
    expect(find.byKey(top), findsOneWidget);
    expect(moves, isEmpty);
  });

  testWidgets('in the app: a back gesture over a More page leaves the shell '
      'and its tabs in place (no activate note)', (t) async {
    addTearDown(() {
      Probe.active = false;
      Probe.reset();
    });
    await pumpDelve(t);
    await t.tap(find.text('More'));
    await t.pumpAndSettle();
    await t.tap(find.text('System'));
    await t.pumpAndSettle();
    expect(find.byType(BackButton), findsOneWidget);

    Probe.reset();
    Probe.active = true;
    // released short, then past
    await start(t);
    await drag(t, 0.4);
    await gesture(t, 'cancelBackGesture');
    await t.pumpAndSettle();
    expect(find.byType(BackButton), findsOneWidget);
    await start(t);
    await drag(t, 0.6);
    await gesture(t, 'commitBackGesture');
    await t.pumpAndSettle();
    Probe.active = false;

    expect(find.byType(BackButton), findsNothing);
    expect(find.text('Settings'), findsOneWidget);
    final notes = <String>{
      for (final f in Probe.frames.values) ...f.notes.keys,
    };
    expect(notes.where((n) => n.endsWith('.activate')), isEmpty);
  });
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
