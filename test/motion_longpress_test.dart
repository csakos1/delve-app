import 'dart:math' as math;

import 'package:delve/app/platform.dart';
import 'package:delve/haptics/haptics.dart';
import 'package:delve/l10n/app_localizations.dart';
import 'package:delve/terminal/secrets.dart';
import 'package:delve/terminal/terminal_providers.dart';
import 'package:delve/theme/delve_theme.dart';
import 'package:delve/ui/chat/chat_items.dart';
import 'package:delve/ui/chat/markdown.dart';
import 'package:delve/ui/chat/message_press.dart';
import 'package:delve/ui/widgets/page_scaffolds.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/haptics_fakes.dart';

/// H2b-3: the long press on a message (M2 · B “Lift and dock”) – the charge,
/// the fire, the lift, the docked menu (Copy, Copy as Markdown, Quote); the
/// plain text of Copy. (In the chats: chat_screen_test, general_ui_test.)
void main() {
  late FakeHaptics fake;
  String? copied;
  String? quoted;

  setUp(() {
    copied = null;
    quoted = null;
  });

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

  /// The platform's clipboard: what is copied lands in [copied].
  void clipboard(WidgetTester t) {
    t.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async {
        if (call.method == 'Clipboard.setData') {
          copied = (call.arguments as Map)['text'] as String?;
        }
        return null;
      },
    );
    addTearDown(
      () => t.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        null,
      ),
    );
  }

  /// Real time between two haptics (the 35 ms gap drops a second one).
  Future<void> gap(WidgetTester t) =>
      t.runAsync(() => Future<void>.delayed(Haptics.minGap * 2));

  const question = 'Why is the GPU fan loud at idle?';
  const answer =
      'The **curve** has a floor of `40 %`.\n\n- below 50 °C\n- at night';

  /// A phone chat: the answer at the foot, the question above it; [top]: the
  /// question first, at the top of the list.
  /// [remember]: a project's chat.
  Widget chat({
    bool top = false,
    bool scope = true,
    bool shown = true,
    ValueChanged<String>? remember,
  }) {
    final list = ListView(
      reverse: !top,
      padding: const EdgeInsets.all(16),
      children: [
        if (top && shown) const UserBubble(text: question),
        const SizedBox(height: 12),
        const MessagePress(
          key: Key('answer'),
          source: answer,
          child: DelveMarkdown(data: answer),
        ),
        const SizedBox(height: 12),
        if (!top && shown) const UserBubble(text: question),
      ],
    );
    return scope
        ? MessageMenuScope(
            onQuote: (q) => quoted = q,
            onRemember: remember,
            child: list,
          )
        : list;
  }

  final menu = find.byKey(const Key('msgPress.menu'));
  final bubble = find.ancestor(
    of: find.text(question),
    matching: find.byType(MessagePress),
  );
  final reply = find.byKey(const Key('answer'));

  double scale(WidgetTester t, Finder of) => t
      .widget<Transform>(
        find.descendant(of: of, matching: find.byType(Transform)).first,
      )
      .transform
      .storage[0]; // x (getMaxScaleOnAxis counts z's 1)

  /// The lift of a message of [box]: 1.02, at most 8 dp larger.
  double lifted(Rect box) =>
      1 + math.min(MessagePress.lift, MessagePress.maxLift / box.longestSide);

  /// Holds [of] until its menu shows, lets go; the haptics cleared.
  Future<void> hold(WidgetTester t, Finder of) async {
    final g = await t.startGesture(t.getCenter(of));
    await t.pump();
    await t.pump(const Duration(milliseconds: 200));
    await gap(t);
    await t.pump(const Duration(milliseconds: 300));
    await g.up();
    await t.pumpAndSettle();
    expect(menu, findsOneWidget);
    await gap(t);
    fake.played.clear();
  }

  group('MessagePress', () {
    testWidgets('a hold: the charge from 100 ms and the bubble gives; at '
        '450 ms it fires, lifts to 1.02 and its menu docks above it', (
      t,
    ) async {
      await t.pumpWidget(app(chat()));
      await gap(t);
      fake.played.clear();
      final g = await t.startGesture(t.getCenter(find.text(question)));
      await t.pump();
      await t.pump(const Duration(milliseconds: 80));
      expect(fake.names, isEmpty, reason: 'nothing before 100 ms');
      expect(scale(t, bubble), 1);

      await t.pump(const Duration(milliseconds: 40)); // 120 ms
      expect(fake.names, ['slowRise 0.35']);
      await gap(t);
      await t.pump(const Duration(milliseconds: 200)); // 320 ms
      final mid = scale(t, bubble);
      expect(mid, lessThan(1));
      expect(mid, greaterThan(0.955));
      await t.pump(const Duration(milliseconds: 120)); // 440 ms
      expect(scale(t, bubble), lessThan(mid));
      expect(scale(t, bubble), greaterThanOrEqualTo(0.955 - 1e-6));
      expect(menu, findsNothing);

      await t.pump(const Duration(milliseconds: 20)); // 460 ms: it fired
      expect(fake.names, ['slowRise 0.35', 'click 1.00']);
      expect(menu, findsOneWidget);
      await g.up();
      await t.pumpAndSettle();
      final b = t.getRect(bubble);
      final lift = lifted(b);
      expect(lift, greaterThan(1));
      expect(scale(t, bubble), moreOrLessEquals(lift, epsilon: 1e-6));
      expect(fake.cancels, 0);

      final m = t.getRect(menu);
      expect(m.width, greaterThanOrEqualTo(MessagePress.menuWidth));
      // N983: the user's own words – Copy and Quote, two rows
      expect(m.height, MessagePress.menuHeightOf(markdown: false));
      expect(m.height, 2 * MessagePress.menuPad + 2 * MessagePress.menuRow);
      expect(find.byKey(const Key('msgPress.copy')), findsOneWidget);
      expect(find.byKey(const Key('msgPress.quote')), findsOneWidget);
      expect(find.byKey(const Key('msgPress.markdown')), findsNothing);
      expect(find.byKey(const Key('msgPress.select')), findsNothing);
      // 8 dp above the lifted bubble, its end edge on the bubble's
      final grow = (lift - 1) / 2;
      expect(
        m.bottom,
        moreOrLessEquals(b.top - 8 - grow * b.height, epsilon: 0.5),
      );
      expect(m.right, moreOrLessEquals(b.right + grow * b.width, epsilon: 0.5));
    });

    testWidgets('let go before it fires: the charge stops, no fire, it comes '
        'back', (t) async {
      await t.pumpWidget(app(chat()));
      await gap(t);
      fake.played.clear();
      final g = await t.startGesture(t.getCenter(find.text(question)));
      await t.pump();
      await t.pump(const Duration(milliseconds: 250));
      expect(fake.names, ['slowRise 0.35']);
      expect(scale(t, bubble), lessThan(1));
      await g.up();
      await t.pump();
      expect(fake.cancels, 1);
      await t.pumpAndSettle();
      expect(scale(t, bubble), moreOrLessEquals(1, epsilon: 1e-6));
      expect(menu, findsNothing);
      expect(fake.names, ['slowRise 0.35']);
    });

    testWidgets('a tap never gives, nothing plays', (t) async {
      await t.pumpWidget(app(chat()));
      await gap(t);
      fake.played.clear();
      await t.tap(find.text(question));
      await t.pump(const Duration(milliseconds: 50));
      expect(fake.names, isEmpty);
      expect(fake.cancels, 0);
      expect(scale(t, bubble), 1);
    });

    testWidgets('moved 10 dp: it lets go, and holding on does nothing', (
      t,
    ) async {
      await t.pumpWidget(app(chat()));
      await gap(t);
      fake.played.clear();
      final g = await t.startGesture(t.getCenter(find.text(question)));
      await t.pump();
      await t.pump(const Duration(milliseconds: 200));
      await g.moveBy(const Offset(0, 12));
      await t.pump();
      expect(fake.cancels, 1);
      await t.pump(const Duration(milliseconds: 400));
      expect(menu, findsNothing);
      expect(fake.names, ['slowRise 0.35']);
      await g.up();
      await t.pumpAndSettle();
      expect(scale(t, bubble), moreOrLessEquals(1, epsilon: 1e-6));
    });

    testWidgets('Copy: the words without their Markdown; a copy, the check, '
        'and the menu goes', (t) async {
      clipboard(t);
      await t.pumpWidget(app(chat()));
      await hold(t, reply);
      await t.tap(find.byKey(const Key('msgPress.copy')));
      await t.pump();
      expect(
        copied,
        'The curve has a floor of 40 %.\n\n• below 50 °C\n• at night',
      );
      expect(fake.names, ['tick 0.60 + tick 0.40']);
      expect(
        find.descendant(
          of: find.byKey(const Key('msgPress.copy')),
          matching: find.byIcon(DelveIcons.check),
        ),
        findsOneWidget,
      );
      await t.pump(const Duration(milliseconds: 400));
      expect(menu, findsOneWidget, reason: 'the check shows a while');
      await t.pumpAndSettle();
      expect(menu, findsNothing);
      expect(scale(t, reply), moreOrLessEquals(1, epsilon: 1e-6));
    });

    testWidgets('Copy as Markdown: the text as written', (t) async {
      clipboard(t);
      await t.pumpWidget(app(chat()));
      await hold(t, reply);
      await t.tap(find.byKey(const Key('msgPress.markdown')));
      await t.pump();
      expect(copied, answer);
      expect(fake.names, ['tick 0.60 + tick 0.40']);
      await t.pumpAndSettle();
      expect(menu, findsNothing);
    });

    testWidgets('an answer\'s menu: Copy, Copy as Markdown, Select text, '
        'Quote, in that order', (t) async {
      await t.pumpWidget(app(chat()));
      await hold(t, reply);
      final rows = [
        for (final a in ['copy', 'markdown', 'select', 'quote'])
          t.getRect(find.byKey(Key('msgPress.$a'))).top,
      ];
      expect(rows, orderedEquals([...rows]..sort()));
      expect(t.getRect(menu).height, MessagePress.menuHeightOf(markdown: true));
      expect(MessagePress.actionsOf(markdown: true), [
        MessageAction.copy,
        MessageAction.markdown,
        MessageAction.select,
        MessageAction.quote,
      ]);
      expect(MessagePress.actionsOf(markdown: false), [
        MessageAction.copy,
        MessageAction.quote,
      ]);
      // PR2b-1: only in a project's chat
      expect(find.byKey(const Key('msgPress.remember')), findsNothing);
    });

    testWidgets('PR2b-1: in a project\'s chat Add to project memory is last; '
        'it takes the plain words and the menu goes at once', (t) async {
      String? remembered;
      await t.pumpWidget(app(chat(remember: (text) => remembered = text)));
      await hold(t, reply);
      final last = find.byKey(const Key('msgPress.remember'));
      expect(
        t.getRect(last).top,
        greaterThan(t.getRect(find.byKey(const Key('msgPress.quote'))).top),
      );
      expect(
        t.getRect(menu).height,
        MessagePress.menuHeightOf(markdown: true, remember: true),
      );
      expect(
        MessagePress.actionsOf(markdown: false, remember: true).last,
        MessageAction.remember,
      );
      await t.tap(last);
      await t.pumpAndSettle();
      expect(menu, findsNothing);
      expect(
        remembered,
        'The curve has a floor of 40 %.\n\n• below 50 °C\n• at night',
      );
    });

    testWidgets('N982 Select text: the menu goes at once, the answer opens in '
        'a sheet, in one selection area; no haptic of its own', (t) async {
      await t.pumpWidget(app(chat()));
      await hold(t, reply);
      await t.tap(find.byKey(const Key('msgPress.select')));
      await t.pumpAndSettle();
      expect(menu, findsNothing);
      expect(fake.names, isEmpty);
      final sheet = find.byKey(const Key('msgPress.selectSheet'));
      expect(sheet, findsOneWidget);
      expect(
        find.descendant(of: sheet, matching: find.text('Select text')),
        findsOneWidget,
      );
      final area = find.byKey(const Key('msgPress.selectArea'));
      expect(find.byType(SelectionArea), findsWidgets);
      expect(
        find.descendant(of: area, matching: find.byType(DelveMarkdown)),
        findsOneWidget,
      );
      expect(scale(t, reply), moreOrLessEquals(1, epsilon: 1e-6));
    });

    testWidgets('the user\'s Copy: the words as they are', (t) async {
      clipboard(t);
      await t.pumpWidget(app(chat()));
      await hold(t, bubble);
      await t.tap(find.byKey(const Key('msgPress.copy')));
      await t.pump();
      expect(copied, question);
      await t.pumpAndSettle();
    });

    testWidgets('Quote: "> …" to the composer at once, with a segment', (
      t,
    ) async {
      await t.pumpWidget(app(chat()));
      await hold(t, reply);
      await t.tap(find.byKey(const Key('msgPress.quote')));
      await t.pump();
      expect(
        quoted,
        '> The **curve** has a floor of `40 %`.\n>\n> - below 50 °C\n'
        '> - at night',
      );
      expect(fake.names, ['tick 0.80']);
      await t.pumpAndSettle();
      expect(menu, findsNothing);
    });

    testWidgets('a tap outside closes it, silently; the message settles', (
      t,
    ) async {
      await t.pumpWidget(app(chat()));
      await hold(t, bubble);
      expect(
        scale(t, bubble),
        moreOrLessEquals(lifted(t.getRect(bubble)), epsilon: 1e-6),
      );
      await t.tapAt(const Offset(4, 4));
      await t.pumpAndSettle();
      expect(menu, findsNothing);
      expect(scale(t, bubble), moreOrLessEquals(1, epsilon: 1e-6));
      expect(fake.names, isEmpty);
    });

    testWidgets('no room above it: the menu docks below', (t) async {
      await t.pumpWidget(app(chat(top: true)));
      await hold(t, bubble);
      final b = t.getRect(bubble);
      final m = t.getRect(menu);
      final grow = (lifted(b) - 1) / 2;
      expect(
        m.top,
        moreOrLessEquals(b.bottom + 8 + grow * b.height, epsilon: 0.5),
      );
      expect(m.right, moreOrLessEquals(b.right + grow * b.width, epsilon: 0.5));
    });

    testWidgets('taller than the list: the menu over it, above the finger', (
      t,
    ) async {
      await t.pumpWidget(
        app(
          MessageMenuScope(
            onQuote: (_) {},
            child: ListView(
              children: const [
                MessagePress(
                  key: Key('tall'),
                  source: 'x',
                  child: SizedBox(height: 1200, width: 300),
                ),
              ],
            ),
          ),
        ),
      );
      final g = await t.startGesture(const Offset(100, 400));
      await t.pump();
      await t.pump(const Duration(milliseconds: 200));
      await gap(t);
      await t.pump(const Duration(milliseconds: 300));
      await g.up();
      await t.pumpAndSettle();
      final m = t.getRect(menu);
      expect(
        m.top,
        moreOrLessEquals(
          400 -
              MessagePress.overFinger -
              MessagePress.menuHeightOf(markdown: true),
          epsilon: 1,
        ),
      );
      // the lift stays small: 8 dp at most on 1200
      expect(
        scale(t, find.byKey(const Key('tall'))),
        moreOrLessEquals(1 + 8 / 1200, epsilon: 1e-6),
      );
    });

    testWidgets('reduced motion: no give and no growth; the charge, the fire '
        'and the menu stay', (t) async {
      await t.pumpWidget(app(chat(), reduced: true));
      await gap(t);
      fake.played.clear();
      final g = await t.startGesture(t.getCenter(find.text(question)));
      await t.pump();
      await t.pump(const Duration(milliseconds: 300));
      expect(fake.names, ['slowRise 0.35']);
      expect(scale(t, bubble), 1);
      await gap(t);
      await t.pump(const Duration(milliseconds: 200));
      expect(fake.names, ['slowRise 0.35', 'click 1.00']);
      await g.up();
      await t.pumpAndSettle();
      expect(menu, findsOneWidget);
      expect(scale(t, bubble), 1);
      await t.tapAt(const Offset(4, 4));
      await t.pumpAndSettle();
      expect(menu, findsNothing);
    });

    testWidgets('its message goes: the menu goes with it', (t) async {
      final shown = ValueNotifier(true);
      addTearDown(shown.dispose);
      await t.pumpWidget(
        app(
          ValueListenableBuilder<bool>(
            valueListenable: shown,
            builder: (_, on, _) => chat(shown: on),
          ),
        ),
      );
      await hold(t, bubble);
      shown.value = false;
      await t.pump();
      await t.pumpAndSettle();
      expect(menu, findsNothing);
      expect(t.takeException(), isNull);
    });

    testWidgets('no chat scope (the quick reply): a long press copies at '
        'once', (t) async {
      clipboard(t);
      await t.pumpWidget(app(chat(scope: false)));
      await t.longPress(find.text(question));
      await t.pump();
      expect(copied, question);
      expect(find.text('Copied'), findsOneWidget);
      expect(menu, findsNothing);
    });
  });

  group('plainText', () {
    test('the words without their marks', () {
      expect(
        plainText(
          '# Title\n\nSome *em* and **strong**, a [link](https://x.y) and '
          '`code`.',
        ),
        'Title\n\nSome em and strong, a link and code.',
      );
    });

    test('lists: numbered from their start, nested ones indented', () {
      expect(
        plainText('3. one\n4. two\n   - a\n   - b'),
        '3. one\n4. two\n   • a\n   • b',
      );
    });

    test('a quote, a code block as it is, a table by tabs', () {
      expect(
        plainText(
          '> quoted\n\n```dart\nfinal x = 1;\n```\n\n| a | b |\n|---|---|\n'
          '| 1 | 2 |',
        ),
        'quoted\n\nfinal x = 1;\n\na\tb\n1\t2',
      );
    });

    test('quoteOf: every line after "> ", an empty one ">"', () {
      expect(quoteOf(' a\n\nb \n'), '> a\n>\n> b');
    });

    test('insertQuote: after what is typed, the caret at the end', () {
      final field = TextEditingController(text: 'hi ');
      addTearDown(field.dispose);
      insertQuote(field, '> q');
      expect(field.text, 'hi\n\n> q\n\n');
      expect(field.selection.baseOffset, field.text.length);
      field.clear();
      insertQuote(field, '> q');
      expect(field.text, '> q\n\n');
    });
  });
}
