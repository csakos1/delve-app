import 'package:delve/app/platform.dart';
import 'package:delve/haptics/haptics.dart';
import 'package:delve/l10n/app_localizations.dart';
import 'package:delve/terminal/secrets.dart';
import 'package:delve/terminal/terminal_providers.dart';
import 'package:delve/theme/delve_theme.dart';
import 'package:delve/ui/chat/chat_items.dart';
import 'package:delve/ui/chat/composer.dart';
import 'package:delve/ui/chat/markdown.dart';
import 'package:delve/ui/chat/new_below.dart';
import 'package:delve/ui/chat/send_flight.dart';
import 'package:delve/ui/chat/streaming_text.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/haptics_fakes.dart';

/// H2b-1: the chat's motion – the stream's reveal and caret, Send's flight,
/// Stop's press, "↓ N new". (The run's end: chat_screen_test.)
void main() {
  late FakeHaptics fake;

  Widget app(Widget child, {bool reduced = false}) {
    fake = FakeHaptics();
    return ProviderScope(
      overrides: [
        hapticsPlatformProvider.overrideWithValue(fake),
        terminalStoreProvider.overrideWithValue(MemorySecretStore()),
        platformCapsProvider.overrideWithValue(PlatformCaps.android),
      ],
      child: MaterialApp(
        theme: buildDelveTheme(),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        builder: reduced
            ? (context, child) => MediaQuery(
                data: MediaQuery.of(context).copyWith(disableAnimations: true),
                child: child!,
              )
            : null,
        home: Scaffold(body: child),
      ),
    );
  }

  /// Real time between two haptics (the 35 ms gap drops a second one).
  Future<void> gap(WidgetTester t) =>
      t.runAsync(() => Future<void>.delayed(Haptics.minGap * 2));

  group('StreamingText', () {
    late ValueNotifier<String> data;
    setUp(() => data = ValueNotifier('Hello'));

    Widget stream() => Padding(
      padding: const EdgeInsets.all(16),
      child: ValueListenableBuilder<String>(
        valueListenable: data,
        builder: (context, text, _) => StreamingText(data: text),
      ),
    );

    String shown(WidgetTester t) =>
        t.widget<DelveMarkdown>(find.byType(DelveMarkdown)).data;

    test('never cuts an emoji in half', () {
      const text = 'a😀b'; // the emoji is two code units: 1 and 2
      expect(StreamingText.cut(text, 0), 0);
      expect(StreamingText.cut(text, 1.9), 1);
      expect(StreamingText.cut(text, 2.5), 1);
      expect(StreamingText.cut(text, 3), 3);
      expect(StreamingText.cut(text, -4), 0);
      expect(StreamingText.cut(text, 99), 4);
    });

    testWidgets('what is there shows at once; what comes is revealed at an '
        'even pace, the caret after it', (t) async {
      await t.pumpWidget(app(stream()));
      await t.pump();
      expect(shown(t), 'Hello');
      final caret = find.byKey(const Key('stream.caret'));
      expect(caret, findsOneWidget);
      final first = t.getRect(caret);

      data.value = 'Hello world';
      await t.pump();
      await t.pump(const Duration(milliseconds: 16));
      final part = shown(t);
      expect(part.length, inInclusiveRange(5, 10));
      expect('Hello world'.startsWith(part), isTrue);

      await t.pumpAndSettle();
      expect(shown(t), 'Hello world');
      final last = t.getRect(caret);
      expect(last.left, greaterThan(first.left));
      expect(last.height, StreamingText.caretHeight);
      expect(last.width, StreamingText.caretWidth);
    });

    testWidgets('a long burst catches up within about a second', (t) async {
      await t.pumpWidget(app(stream()));
      data.value = 'Hello${' and more' * 30}';
      await t.pump();
      await t.pump(const Duration(milliseconds: 100));
      expect(shown(t).length, lessThan(data.value.length));
      await t.pump(const Duration(milliseconds: 500));
      await t.pump(const Duration(milliseconds: 500));
      expect(shown(t), data.value);
    });

    testWidgets('not a continuation: all of it at once', (t) async {
      await t.pumpWidget(app(stream()));
      data.value = 'Something else entirely';
      await t.pump();
      expect(shown(t), 'Something else entirely');
    });

    testWidgets('reduced motion: the text as it comes, the caret stays', (
      t,
    ) async {
      await t.pumpWidget(app(stream(), reduced: true));
      data.value = 'Hello, and more';
      await t.pump();
      expect(shown(t), 'Hello, and more');
      await t.pump();
      expect(find.byKey(const Key('stream.caret')), findsOneWidget);
    });
  });

  group('Send', () {
    late List<String> sent;
    setUp(() => sent = []);

    /// A chat: the bubbles (newest at the bottom), then the composer;
    /// [lands] false: no bubble comes for what is sent.
    Widget chat({bool lands = true}) => StatefulBuilder(
      builder: (context, setState) => Column(
        children: [
          Expanded(
            child: ListView(
              reverse: true,
              padding: const EdgeInsets.all(16),
              children: [
                for (final s in sent.reversed)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: UserBubble(text: s),
                  ),
              ],
            ),
          ),
          Composer(
            onSend: (text) async {
              if (lands) setState(() => sent.add(text));
            },
          ),
        ],
      ),
    );

    Future<void> type(WidgetTester t, String text) async {
      await t.enterText(find.byKey(const Key('composer.field')), text);
      await t.pump();
      await gap(t);
      fake.played.clear();
    }

    double opacity(WidgetTester t) => t
        .widget<Opacity>(
          find
              .descendant(
                of: find.byType(SendLanding),
                matching: find.byType(Opacity),
              )
              .first,
        )
        .opacity;

    final flight = find.byKey(const Key('send.flight'));

    testWidgets('a click, and the words travel to their bubble; it shows as '
        'they land', (t) async {
      await t.pumpWidget(app(chat()));
      await type(t, ' hello ');
      final field = t.getRect(find.byKey(const Key('composer.field')));
      await t.tap(find.byKey(const Key('composer.send')));
      await t.pump();
      expect(fake.names, ['click 0.60']);
      expect(flight, findsOneWidget);
      expect(opacity(t), 0, reason: 'the bubble waits for the flight');
      final start = t.getRect(flight);
      expect(start.top, moreOrLessEquals(field.top - 4, epsilon: 24));

      await t.pump(const Duration(milliseconds: 16));
      await t.pump(const Duration(milliseconds: 120));
      expect(flight, findsOneWidget);
      expect(t.getRect(flight).top, lessThan(start.top), reason: 'it rises');
      expect(opacity(t), 0);

      await t.pumpAndSettle();
      expect(flight, findsNothing);
      expect(opacity(t), 1);
      expect(find.text('hello'), findsOneWidget);
      expect(sent, ['hello']);
    });

    testWidgets('no bubble comes: the flight goes after its wait', (t) async {
      await t.pumpWidget(app(chat(lands: false)));
      await type(t, 'lost');
      await t.tap(find.byKey(const Key('composer.send')));
      await t.pump();
      expect(flight, findsOneWidget);
      await t.pump(const Duration(milliseconds: 300));
      expect(flight, findsOneWidget);
      await t.pump(SendFlight.wait);
      expect(flight, findsNothing);
    });

    testWidgets('the composer goes mid-flight (the share sheet closes): the '
        'flight goes, the bubble shows', (t) async {
      final on = ValueNotifier(true);
      await t.pumpWidget(
        app(
          ValueListenableBuilder<bool>(
            valueListenable: on,
            builder: (context, v, _) => StatefulBuilder(
              builder: (context, setState) => Column(
                children: [
                  Expanded(
                    child: ListView(
                      reverse: true,
                      children: [
                        for (final s in sent.reversed) UserBubble(text: s),
                      ],
                    ),
                  ),
                  if (v)
                    Composer(
                      onSend: (text) async => setState(() => sent.add(text)),
                    ),
                ],
              ),
            ),
          ),
        ),
      );
      await type(t, 'gone');
      await t.tap(find.byKey(const Key('composer.send')));
      await t.pump();
      expect(flight, findsOneWidget);
      expect(opacity(t), 0);
      on.value = false;
      await t.pump();
      await t.pump();
      expect(flight, findsNothing);
      expect(SendFlight.flies('gone'), isFalse);
      expect(opacity(t), 1);
    });

    testWidgets('reduced motion: the click, the bubble just appears', (
      t,
    ) async {
      await t.pumpWidget(app(chat(), reduced: true));
      await type(t, 'hello');
      await t.tap(find.byKey(const Key('composer.send')));
      await t.pump();
      expect(fake.names, ['click 0.60']);
      expect(flight, findsNothing);
      await t.pump();
      expect(opacity(t), 1);
    });
  });

  group('Stop', () {
    late int stops;
    setUp(() => stops = 0);

    Widget composer() => Column(
      children: [
        const Spacer(),
        Composer(onSend: (_) async {}, onStop: () => stops++),
      ],
    );

    double scale(WidgetTester t) => t
        .widget<Transform>(
          find
              .descendant(
                of: find.byKey(const ValueKey('composer.stopPress')),
                matching: find.byType(Transform),
              )
              .first,
        )
        .transform
        .storage[0]; // x (getMaxScaleOnAxis counts z's 1)

    testWidgets('a thud; the disc presses in to 0.88 and comes back', (
      t,
    ) async {
      await t.pumpWidget(app(composer()));
      await gap(t);
      fake.played.clear();
      await t.tap(find.byKey(const Key('composer.stop')));
      await t.pump();
      expect(stops, 1);
      expect(fake.names, ['thud 0.70']);
      await t.pump(const Duration(milliseconds: 45));
      expect(scale(t), lessThan(0.97));
      expect(scale(t), greaterThanOrEqualTo(0.88 - 1e-6));
      await t.pumpAndSettle();
      expect(scale(t), moreOrLessEquals(1, epsilon: 1e-6));
    });

    testWidgets('reduced motion: the thud, no movement', (t) async {
      await t.pumpWidget(app(composer(), reduced: true));
      await gap(t);
      fake.played.clear();
      await t.tap(find.byKey(const Key('composer.stop')));
      await t.pump();
      await t.pump(const Duration(milliseconds: 45));
      expect(fake.names, ['thud 0.70']);
      expect(scale(t), 1);
    });
  });

  group('NewBelow', () {
    late ScrollController list;
    late ValueNotifier<int> rows;

    setUp(() {
      list = ScrollController();
      rows = ValueNotifier(40);
    });
    tearDown(() => list.dispose());

    Widget chat() => ValueListenableBuilder<int>(
      valueListenable: rows,
      builder: (context, count, _) => NewBelow(
        controller: list,
        count: count,
        child: ListView.builder(
          controller: list,
          reverse: true,
          itemCount: count,
          itemBuilder: (context, i) =>
              SizedBox(height: 60, child: Text('row ${count - 1 - i}')),
        ),
      ),
    );

    final pill = find.byKey(const Key('chat.newBelow'));

    testWidgets('away from the newest end, new rows bring up "↓ N new"; a '
        'tap brings the list down and lands with a snap', (t) async {
      await t.pumpWidget(app(chat()));
      list.jumpTo(800);
      await t.pumpAndSettle();
      expect(pill, findsNothing, reason: 'nothing new yet');

      rows.value = 41;
      await t.pumpAndSettle();
      rows.value = 43;
      await t.pumpAndSettle();
      expect(pill, findsOneWidget);
      expect(find.text('3 new'), findsOneWidget);
      expect(list.offset, 800, reason: 'the list stays where it was read');

      await gap(t);
      fake.played.clear();
      await t.tap(pill);
      await t.pump();
      expect(fake.names, isEmpty, reason: 'nothing on the pill itself');
      await t.pumpAndSettle();
      expect(list.offset, 0);
      // 800 of 1600 dp: a half-strong snap (0.5 + 0.5 × 0.5)
      expect(fake.names, ['lowTick 0.75']);
      expect(pill, findsNothing);
    });

    testWidgets('at the newest end new rows come without the pill; back down '
        'by hand, it goes', (t) async {
      await t.pumpWidget(app(chat()));
      rows.value = 41;
      await t.pumpAndSettle();
      expect(pill, findsNothing);

      list.jumpTo(600);
      await t.pump();
      rows.value = 42;
      await t.pumpAndSettle();
      expect(find.text('1 new'), findsOneWidget);

      await gap(t);
      fake.played.clear();
      list.jumpTo(0);
      await t.pumpAndSettle();
      expect(pill, findsNothing);
      expect(fake.names, isEmpty);

      // away again: it counts from nothing
      list.jumpTo(600);
      await t.pump();
      rows.value = 44;
      await t.pumpAndSettle();
      expect(find.text('2 new'), findsOneWidget);
    });

    testWidgets('reduced motion: the list jumps, the snap stays', (t) async {
      await t.pumpWidget(app(chat(), reduced: true));
      list.jumpTo(1600);
      await t.pump();
      rows.value = 41;
      await t.pump();
      expect(pill, findsOneWidget);
      await gap(t);
      fake.played.clear();
      await t.tap(pill);
      await t.pump();
      expect(list.offset, 0);
      expect(fake.names, ['lowTick 1.00']);
    });
  });
}
