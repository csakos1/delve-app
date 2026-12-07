import 'dart:async';

import 'package:delve/haptics/probe.dart';
import 'package:delve/theme/delve_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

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
    VoidCallback? belowTap,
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
          child: Scaffold(
            body: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: belowTap,
              child: const SizedBox.expand(
                child: Align(
                  alignment: Alignment.topLeft,
                  child: Text('below', key: below),
                ),
              ),
            ),
          ),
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

  testWidgets('released past, the page under holds still and takes a tap '
      'at once – not after the page has left (H5a-5)', (t) async {
    final moves = <String>[];
    var taps = 0;
    final navigator = await pages(t, moves, belowTap: () => taps++);
    await start(t);
    await drag(t, 0.6);
    await gesture(t, 'commitBackGesture');
    await t.pump(const Duration(milliseconds: 50));
    // still leaving; the page under stays where it waited, whole
    expect(find.byKey(top), findsOneWidget);
    expect(t.getTopLeft(find.byKey(below)), Offset.zero);
    // the middle: under the leaving page, through it
    await t.tapAt(const Offset(400, 300));
    await t.pump();
    expect(taps, 1);
    await t.pump(const Duration(milliseconds: 100));
    expect(t.getTopLeft(find.byKey(below)), Offset.zero);
    await t.pumpAndSettle();
    expect(find.byKey(top), findsNothing);
    expect(t.getTopLeft(find.byKey(below)), Offset.zero);
    expect(moves, isEmpty);

    // the next gesture starts clean (the flag and the hold are gone)
    unawaited(
      navigator.currentState!.push(
        MaterialPageRoute<void>(
          builder: (_) => const Scaffold(body: SizedBox.expand(key: top)),
        ),
      ),
    );
    await t.pumpAndSettle();
    await start(t);
    await drag(t, 0.5);
    expect(
      t.getRect(find.byKey(top)),
      rectMoreOrLessEquals(const Rect.fromLTWH(35.2, 15, 760, 570)),
    );
    await gesture(t, 'cancelBackGesture');
    await t.pumpAndSettle();
  });

  testWidgets('a tap while a page leaves by a button reaches the page under '
      '(H5a-5: the fade-forwards part lets it through)', (t) async {
    final moves = <String>[];
    var taps = 0;
    final navigator = await pages(t, moves, belowTap: () => taps++);
    navigator.currentState!.pop();
    await t.pump();
    await t.pump(const Duration(milliseconds: 60));
    expect(find.byKey(top), findsOneWidget);
    await t.tapAt(const Offset(400, 300));
    await t.pump();
    expect(taps, 1);
    await t.pumpAndSettle();
    expect(find.byKey(top), findsNothing);
  });

  /// How much of [f] shows: its opacities, all the way up.
  double visibility(WidgetTester t, Finder f) {
    var shown = 1.0;
    RenderObject? o = t.renderObject(f);
    while (o != null) {
      if (o is RenderOpacity) shown *= o.opacity;
      if (o is RenderAnimatedOpacity) shown *= o.opacity.value;
      o = o.parent;
    }
    return shown;
  }

  const next = Key('next');
  Route<void> nextPage() => MaterialPageRoute<void>(
    builder: (_) => const Scaffold(body: SizedBox.expand(key: next)),
  );
  Route<void> topPage() => MaterialPageRoute<void>(
    builder: (_) => const Scaffold(body: SizedBox.expand(key: top)),
  );

  testWidgets('a page opened while the last one still leaves opens as any '
      'page does – the page under fades out at once, the leaving one with '
      'it (H5a-5, H5a-5d: it opened hazy)', (t) async {
    const at = <int>[16, 50, 100, 150, 250, 350];
    final moves = <String>[];
    final navigator = await pages(t, moves);

    // what it should look like: a page opening over the page under at rest
    navigator.currentState!.pop();
    await t.pumpAndSettle();
    unawaited(navigator.currentState!.push(nextPage()));
    await t.pump();
    final usual = <(double, double, double)>[];
    var last = 0;
    for (final ms in at) {
      await t.pump(Duration(milliseconds: ms - last));
      last = ms;
      usual.add((
        visibility(t, find.byKey(below)),
        t.getTopLeft(find.byKey(below)).dx,
        t.getTopLeft(find.byKey(next)).dx,
      ));
    }
    await t.pumpAndSettle();
    // the page under fades out in the first quarter
    expect(usual[3].$1, lessThan(0.01));

    // the same right after a back gesture let go
    navigator.currentState!.pop();
    await t.pumpAndSettle();
    unawaited(navigator.currentState!.push(topPage()));
    await t.pumpAndSettle();
    await start(t);
    await drag(t, 0.6);
    await gesture(t, 'commitBackGesture');
    await t.pump(const Duration(milliseconds: 50));
    expect(visibility(t, find.byKey(top)), inExclusiveRange(0, 1));
    unawaited(navigator.currentState!.push(nextPage()));
    await t.pump();
    last = 0;
    for (var i = 0; i < at.length; i++) {
      await t.pump(Duration(milliseconds: at[i] - last));
      last = at[i];
      final why = 'at ${at[i]} ms';
      expect(
        visibility(t, find.byKey(below)),
        moreOrLessEquals(usual[i].$1, epsilon: 0.01),
        reason: why,
      );
      expect(
        t.getTopLeft(find.byKey(below)).dx,
        moreOrLessEquals(usual[i].$2, epsilon: 0.5),
        reason: why,
      );
      expect(
        t.getTopLeft(find.byKey(next)).dx,
        moreOrLessEquals(usual[i].$3, epsilon: 0.5),
        reason: why,
      );
      // the leaving page goes with the page under
      if (at[i] >= 150 && find.byKey(top).evaluate().isNotEmpty) {
        expect(visibility(t, find.byKey(top)), lessThan(0.01), reason: why);
      }
    }
    await t.pumpAndSettle();
    expect(find.byKey(top), findsNothing);
    expect(t.getTopLeft(find.byKey(next)), Offset.zero);
    expect(visibility(t, find.byKey(next)), 1);
    expect(moves, isEmpty);

    // and the page under comes back as usual when it closes
    navigator.currentState!.pop();
    await t.pumpAndSettle();
    expect(visibility(t, find.byKey(below)), 1);
    expect(t.getTopLeft(find.byKey(below)), Offset.zero);
  });

  testWidgets('a page opened while the last one leaves by a button: the '
      'page under, coming back, fades out from where it is in the first '
      'quarter (H5a-5d)', (t) async {
    final moves = <String>[];
    final navigator = await pages(t, moves);
    navigator.currentState!.pop();
    await t.pump();
    await t.pump(const Duration(milliseconds: 200));
    var last = visibility(t, find.byKey(below));
    // coming back, part way
    expect(last, inExclusiveRange(0, 1));
    unawaited(navigator.currentState!.push(nextPage()));
    await t.pump();
    var ms = 0;
    for (final step in const <int>[16, 50, 100]) {
      await t.pump(Duration(milliseconds: step - ms));
      ms = step;
      final now = visibility(t, find.byKey(below));
      expect(now, lessThanOrEqualTo(last + 1e-6), reason: 'at $step ms');
      last = now;
    }
    await t.pump(const Duration(milliseconds: 50));
    expect(visibility(t, find.byKey(below)), lessThan(0.01));
    await t.pumpAndSettle();
    expect(find.byKey(top), findsNothing);
    expect(t.getTopLeft(find.byKey(next)), Offset.zero);
    navigator.currentState!.pop();
    await t.pumpAndSettle();
    expect(visibility(t, find.byKey(below)), 1);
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

  testWidgets('in the app: right after a back gesture over a More page, a '
      'More tile opens at once (H5a-5)', (t) async {
    await pumpDelve(t);
    await t.tap(find.text('More'));
    await t.pumpAndSettle();
    await t.tap(find.text('System'));
    await t.pumpAndSettle();
    expect(find.byType(BackButton), findsOneWidget);

    await start(t);
    await drag(t, 0.6);
    await gesture(t, 'commitBackGesture');
    await t.pump(const Duration(milliseconds: 60));
    final root = t.state<NavigatorState>(find.byType(Navigator).first);
    expect(root.userGestureInProgress, isFalse, reason: 'the flag cleared');

    // where the tap lands, while System still leaves
    final tile = find.text('Settings');
    expect(tile, findsOneWidget);
    final hit = t.hitTestOnBinding(t.getCenter(tile));
    final target = t.renderObject(tile);
    final front = hit.path.isEmpty ? null : hit.path.first.target;
    expect(
      hit.path.any((e) => e.target == target),
      isTrue,
      reason:
          'the tap lands on: '
          '${front is RenderObject ? front.debugCreator : front}',
    );

    await t.tap(tile);
    await t.pumpAndSettle();
    // Settings opened over More (not lost while System left)
    final at = GoRouter.of(
      t.element(find.byType(Navigator).first),
    ).routerDelegate.currentConfiguration.uri;
    expect(find.byType(BackButton), findsOneWidget, reason: 'at $at');
    expect(find.text('Settings'), findsWidgets);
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
