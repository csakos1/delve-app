import 'package:delve/app/platform.dart';
import 'package:delve/data/db/database.dart' show OutboxRow;
import 'package:delve/haptics/haptics.dart';
import 'package:delve/l10n/app_localizations.dart';
import 'package:delve/terminal/secrets.dart';
import 'package:delve/terminal/terminal_providers.dart';
import 'package:delve/theme/delve_theme.dart';
import 'package:delve/ui/chat/arrival.dart';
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
/// Stop's press, "↓ N new"; what comes below unfolds, the outbox line's
/// quiet (H2b-1c). (The run's end: chat_screen_test.)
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

    testWidgets('the chat moves under the flight (a run unfolds below): the '
        'words follow their bubble and it shows exactly where they are', (
      t,
    ) async {
      final below = ValueNotifier<double>(0);
      await t.pumpWidget(
        app(
          StatefulBuilder(
            builder: (context, setState) => Column(
              children: [
                Expanded(
                  child: ValueListenableBuilder<double>(
                    valueListenable: below,
                    builder: (context, h, _) => ListView(
                      reverse: true,
                      padding: const EdgeInsets.all(16),
                      children: [
                        SizedBox(height: h),
                        for (final s in sent.reversed) UserBubble(text: s),
                      ],
                    ),
                  ),
                ),
                Composer(
                  onSend: (text) async => setState(() => sent.add(text)),
                ),
              ],
            ),
          ),
        ),
      );
      await type(t, 'moved');
      await t.tap(find.byKey(const Key('composer.send')));
      await t.pump();
      await t.pump(const Duration(milliseconds: 16));
      await t.pump(const Duration(milliseconds: 60));
      final before = t.getRect(find.byType(SendLanding));

      // the run comes below: the bubble is laid out 120 dp higher at once
      below.value = 120;
      await t.pump(const Duration(milliseconds: 16));
      final bubble = t.getRect(find.byType(SendLanding));
      expect(bubble.top, moreOrLessEquals(before.top - 120, epsilon: 0.5));
      expect(opacity(t), 0);

      // the way follows it, frame by frame, without a jump
      var last = t.getRect(flight);
      for (var i = 0; i < 12; i++) {
        await t.pump(const Duration(milliseconds: 16));
        if (flight.evaluate().isEmpty) break;
        final now = t.getRect(flight);
        expect(now.top, lessThanOrEqualTo(last.top + 0.5), reason: 'up only');
        last = now;
      }
      expect(
        last.top,
        moreOrLessEquals(bubble.top, epsilon: 10),
        reason: 'near the bubble where it is now, not 120 dp below',
      );

      await t.pumpAndSettle();
      expect(flight, findsNothing);
      expect(opacity(t), 1);
      // the bubble shows where the words were at the end (no jump)
      expect(
        t.getRect(find.byType(SendLanding)).top,
        moreOrLessEquals(last.top, epsilon: 10),
      );
    });

    testWidgets('a bubble that replaces it mid-flight (the server\'s message '
        'for the outbox entry) is where the words land', (t) async {
      final swapped = ValueNotifier(false);
      await t.pumpWidget(
        app(
          StatefulBuilder(
            builder: (context, setState) => Column(
              children: [
                Expanded(
                  child: ValueListenableBuilder<bool>(
                    valueListenable: swapped,
                    builder: (context, swap, _) => ListView(
                      reverse: true,
                      padding: const EdgeInsets.all(16),
                      children: [
                        for (final s in sent.reversed)
                          UserBubble(
                            key: ValueKey(swap ? 'msg.$s' : 'outbox.$s'),
                            text: s,
                          ),
                      ],
                    ),
                  ),
                ),
                Composer(
                  onSend: (text) async => setState(() => sent.add(text)),
                ),
              ],
            ),
          ),
        ),
      );
      await type(t, 'swap');
      await t.tap(find.byKey(const Key('composer.send')));
      await t.pump();
      await t.pump(const Duration(milliseconds: 16));
      await t.pump(const Duration(milliseconds: 60));
      swapped.value = true;
      await t.pump(const Duration(milliseconds: 16));
      expect(flight, findsOneWidget);
      expect(opacity(t), 0, reason: 'the new bubble waits for the flight');
      await t.pumpAndSettle();
      expect(flight, findsNothing);
      expect(opacity(t), 1);
      expect(find.text('swap'), findsOneWidget);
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

    testWidgets('away, an approval that begins to wait says so at once: '
        'attention and "Approval needed"; answered, the pill goes; near the '
        'newest end the pill says nothing (the card does)', (t) async {
      // (waiting, began to wait with this build)
      final asks = ValueNotifier<(Set<String>, Set<String>)>(({}, {}));
      await t.pumpWidget(
        app(
          ValueListenableBuilder<(Set<String>, Set<String>)>(
            valueListenable: asks,
            builder: (context, a, _) => NewBelow(
              controller: list,
              count: 40,
              waiting: a.$1,
              arrivedWaiting: a.$2,
              child: ListView.builder(
                controller: list,
                reverse: true,
                itemCount: 40,
                itemBuilder: (context, i) =>
                    SizedBox(height: 60, child: Text('row $i')),
              ),
            ),
          ),
        ),
      );
      final asking = find.byKey(const Key('chat.approvalBelow'));
      list.jumpTo(800);
      await t.pumpAndSettle();
      await gap(t);
      fake.played.clear();

      asks.value = ({'apr_1'}, {'apr_1'});
      await t.pump();
      expect(fake.names, ['quickRise 0.60 + click 1.00 + click 1.00']);
      await t.pumpAndSettle();
      expect(asking, findsOneWidget);
      expect(find.text('Approval needed'), findsOneWidget);
      expect(pill, findsNothing);

      asks.value = ({'apr_1'}, {});
      await t.pumpAndSettle();
      expect(asking, findsOneWidget, reason: 'still waiting');

      asks.value = ({}, {});
      await t.pumpAndSettle();
      expect(asking, findsNothing, reason: 'answered');

      list.jumpTo(0);
      await t.pumpAndSettle();
      await gap(t);
      fake.played.clear();
      asks.value = ({'apr_2'}, {'apr_2'});
      await t.pumpAndSettle();
      expect(fake.names, isEmpty);
      expect(asking, findsNothing);
    });
  });
  group('Arrival', () {
    late ValueNotifier<List<String>> items;
    late ArrivalWatch watch;
    setUp(() {
      items = ValueNotifier(['a']);
      watch = ArrivalWatch();
    });

    /// A chat list as the screens build it: reversed, keyed, the gap above
    /// an item its own.
    Widget list() => ValueListenableBuilder<List<String>>(
      valueListenable: items,
      builder: (context, list, _) {
        final keys = [for (final s in list) ValueKey('item.$s')];
        final arrived = watch.update(keys);
        return ListView.builder(
          reverse: true,
          itemCount: list.length,
          itemBuilder: (_, i) {
            final at = list.length - 1 - i;
            final key = keys[at];
            return Arrival(
              key: Arrival.keyOf(key),
              arrive: arrived.contains(key),
              gap: at == 0 ? 0 : 12,
              child: SizedBox(key: key, height: 100, child: Text(list[at])),
            );
          },
          findChildIndexCallback: (k) {
            for (var i = 0; i < keys.length; i++) {
              if (Arrival.keyOf(keys[keys.length - 1 - i]) == k) return i;
            }
            return null;
          },
        );
      },
    );

    double room(WidgetTester t, String item) => t
        .getSize(
          find.byKey(
            Arrival.keyOf(ValueKey('item.$item')),
            skipOffstage: false,
          ),
        )
        .height;

    double top(WidgetTester t, String item) =>
        t.getRect(find.byKey(ValueKey('item.$item'))).top;

    testWidgets('what is there at first is just there; what comes below '
        'opens its room on the spring and the chat above glides up', (t) async {
      await t.pumpWidget(app(list()));
      expect(room(t, 'a'), 100);
      final start = top(t, 'a');

      items.value = ['a', 'b'];
      await t.pump();
      expect(room(t, 'b'), lessThan(5));
      expect(top(t, 'a'), moreOrLessEquals(start, epsilon: 5));

      var last = top(t, 'a');
      var steps = 0;
      while (room(t, 'b') < 112 - 0.01 && steps++ < 40) {
        await t.pump(const Duration(milliseconds: 16));
        final now = top(t, 'a');
        expect(now, lessThanOrEqualTo(last + 0.01), reason: 'up only');
        expect(last - now, lessThan(30), reason: 'no jump');
        last = now;
      }
      await t.pumpAndSettle();
      expect(room(t, 'b'), 112, reason: 'the item and the gap above it');
      expect(top(t, 'a'), moreOrLessEquals(start - 112, epsilon: 0.01));
    });

    testWidgets('the item keeps its place when another comes below it', (
      t,
    ) async {
      await t.pumpWidget(app(list()));
      items.value = ['a', 'b'];
      await t.pump();
      await t.pump(const Duration(milliseconds: 100));
      final opening = room(t, 'b');
      items.value = ['a', 'b', 'c'];
      await t.pump();
      expect(room(t, 'b'), greaterThanOrEqualTo(opening), reason: 'goes on');
      await t.pumpAndSettle();
      expect(room(t, 'b'), 112);
      expect(room(t, 'c'), 112);
    });

    testWidgets('reduced motion: it is just there', (t) async {
      await t.pumpWidget(app(list(), reduced: true));
      items.value = ['a', 'b'];
      await t.pump();
      expect(room(t, 'b'), 112);
    });
  });

  group('Outbox line', () {
    OutboxRow row(String state) => OutboxRow(
      clientMsgId: 'cm_1',
      body: 'hi',
      createdAt: DateTime.utc(2026, 12, 6),
      state: state,
      attempts: 1,
      attachments: const [],
    );

    Widget bubble(ValueNotifier<OutboxRow> r) => ListView(
      children: [
        ValueListenableBuilder<OutboxRow>(
          valueListenable: r,
          builder: (context, value, _) =>
              OutboxBubble(row: value, onRetry: () {}, onDiscard: () {}),
        ),
      ],
    );

    testWidgets('sending says nothing at first, only once it takes a while; '
        'the bubble keeps its height until then', (t) async {
      final r = ValueNotifier(row('sending'));
      await t.pumpWidget(app(bubble(r)));
      final plain = t.getSize(find.byType(OutboxBubble)).height;
      expect(find.text('Sending…'), findsNothing);
      await t.pump(const Duration(milliseconds: 400));
      expect(find.text('Sending…'), findsNothing);
      expect(t.getSize(find.byType(OutboxBubble)).height, plain);
      await t.pump(const Duration(milliseconds: 500));
      await t.pumpAndSettle();
      expect(find.text('Sending…'), findsOneWidget);
      expect(t.getSize(find.byType(OutboxBubble)).height, greaterThan(plain));

      // acknowledged: the line closes
      r.value = row('sent');
      await t.pumpAndSettle();
      expect(find.text('Sending…'), findsNothing);
      expect(t.getSize(find.byType(OutboxBubble)).height, plain);
    });

    testWidgets('waiting for the connection and not sent show at once', (
      t,
    ) async {
      final r = ValueNotifier(row('pending'));
      await t.pumpWidget(app(bubble(r)));
      expect(find.text('Waiting for the connection'), findsOneWidget);
      r.value = row('failed');
      await t.pump();
      expect(find.text('Retry'), findsOneWidget);
    });
  });
}
