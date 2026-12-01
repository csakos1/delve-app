import 'package:delve/app/launch.dart';
import 'package:delve/data/db/database.dart';
import 'package:delve/data/db/store.dart';
import 'package:delve/quick/quick_app.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'chat_screen_test.dart' show FakeChatActions, conversation, message;
import 'support/harness.dart';

/// The window's heights as Quick ask asked for them.
class FakeQuickWindow implements QuickWindow {
  final heights = <double>[];

  @override
  Future<double> maxHeight() async => 600;

  @override
  void resize(double height) => heights.add(height);
}

void main() {
  test('the arguments: --quick, --open-chat <id>', () {
    expect(isQuickLaunch(['--quick']), isTrue);
    expect(isQuickLaunch(const []), isFalse);
    expect(openChatArg(['--open-chat', 'c_9']), 'c_9');
    expect(openChatArg(['--quick', '--open-chat', ' c_9 ']), 'c_9');
    expect(openChatArg(['--open-chat']), isNull);
    expect(openChatArg(['--open-chat', '']), isNull);
    expect(openChatArg(['--open-chat', '--quick']), isNull);
    expect(openChatArg(const []), isNull);
  });

  group('Quick ask', () {
    late FakeChatActions fake;
    late FakeQuickWindow window;
    late List<String> continued;
    late int closed;

    setUp(() {
      fake = FakeChatActions();
      window = FakeQuickWindow();
      continued = [];
      closed = 0;
    });

    Future<TestEnv> open(WidgetTester t, {bool paired = true}) async {
      final env = TestEnv(
        credentials: paired ? pairedCredentials() : null,
        actions: fake,
      );
      fake.db = env.db;
      addTearDown(env.dispose);
      // the window as the runner sizes it: the palette's width
      setWindowSize(t, const Size(660, 600));
      await t.pumpWidget(
        env.app(
          QuickApp(
            onClose: () => closed++,
            onContinue: (id) async => continued.add(id),
            window: window,
          ),
        ),
      );
      await t.pumpAndSettle();
      return env;
    }

    Future<void> type(WidgetTester t, String text) async {
      await t.enterText(find.byKey(const Key('quick.field')), text);
      await t.pump();
      await t.sendKeyEvent(LogicalKeyboardKey.enter);
      await t.pumpAndSettle();
    }

    testWidgets('only the field at first; a question starts a new chat, the '
        'window grows with it; Continue in Delve hands it over', (t) async {
      final env = await open(t);
      expect(find.text('Ask the agent'), findsOneWidget);
      expect(find.byKey(const Key('quick.list')), findsNothing);
      expect(find.byKey(const Key('quick.continue')), findsNothing);
      // the field's height, nothing under it
      expect(window.heights.last, inInclusiveRange(52, 60));
      final field = t.widget<TextField>(find.byKey(const Key('quick.field')));
      expect(field.focusNode!.hasFocus, isTrue);

      await type(t, 'why is the fan loud?');
      expect(fake.calls, ['send why is the fan loud? null']);
      expect(find.text('why is the fan loud?'), findsOneWidget);
      expect(window.heights.last, greaterThan(60));
      // the field is empty again for a follow-up
      expect(
        t
            .widget<TextField>(find.byKey(const Key('quick.field')))
            .controller!
            .text,
        isEmpty,
      );

      // the server makes the chat of it, then the answer
      final db = env.db;
      await db.putConversation(conversation('c_q', title: null));
      await db
          .into(db.messages)
          .insert(
            message(
              9,
              'user',
              'why is the fan loud?',
              conversationId: 'c_q',
              clientMsgId: 'cm_1',
              runId: 'r_q',
            ),
          );
      await db.forgetOutbox('cm_1');
      await t.pumpAndSettle();
      expect(fake.calls, contains('open c_q'));
      expect(find.byKey(const ValueKey('msg.9')), findsOneWidget);
      final before = window.heights.last;
      await db
          .into(db.runs)
          .insert(
            RunsCompanion.insert(
              runId: 'r_q',
              conversationId: 'c_q',
              status: 'completed',
            ),
          );
      await db
          .into(db.messages)
          .insert(
            message(
              10,
              'assistant',
              'GPU 1 runs at 91 °C.',
              conversationId: 'c_q',
              runId: 'r_q',
            ),
          );
      await t.pumpAndSettle();
      expect(find.textContaining('GPU 1 runs at 91 °C.'), findsOneWidget);
      expect(window.heights.last, greaterThan(before));
      expect(window.heights.every((h) => h <= 600), isTrue);

      // a follow-up goes to the same chat
      await type(t, 'and now?');
      expect(fake.calls.last, 'send and now? c_q');

      await t.tap(find.byKey(const Key('quick.continue')));
      await t.pump();
      expect(continued, ['c_q']);
      expect(t.takeException(), isNull);
    });

    testWidgets('Ctrl+O continues once there is a chat', (t) async {
      final env = await open(t);
      await t.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
      await t.sendKeyEvent(LogicalKeyboardKey.keyO);
      await t.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
      expect(continued, isEmpty);
      await type(t, 'hi');
      final db = env.db;
      await db.putConversation(conversation('c_q', title: null));
      await db
          .into(db.messages)
          .insert(
            message(
              9,
              'user',
              'hi',
              conversationId: 'c_q',
              clientMsgId: 'cm_1',
            ),
          );
      await db.forgetOutbox('cm_1');
      await t.pumpAndSettle();
      await t.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
      await t.sendKeyEvent(LogicalKeyboardKey.keyO);
      await t.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
      expect(continued, ['c_q']);
    });

    testWidgets('Thinking is off; on, the new chat thinks', (t) async {
      await open(t);
      await t.tap(find.byKey(const Key('quick.thinking')));
      await t.pumpAndSettle();
      await type(t, 'think about it');
      expect(fake.calls, ['send think about it null thinking']);
    });

    testWidgets('Shift+Enter is a new line, an empty field sends nothing', (
      t,
    ) async {
      await open(t);
      await t.sendKeyEvent(LogicalKeyboardKey.enter);
      await t.pumpAndSettle();
      expect(fake.calls, isEmpty);
      await t.enterText(find.byKey(const Key('quick.field')), 'one');
      await t.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
      await t.sendKeyEvent(LogicalKeyboardKey.enter);
      await t.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
      await t.pumpAndSettle();
      expect(fake.calls, isEmpty);
    });

    testWidgets('Esc closes it', (t) async {
      await open(t);
      await t.sendKeyEvent(LogicalKeyboardKey.escape);
      await t.pump();
      expect(closed, 1);
    });

    testWidgets('not paired: it says so, nothing to send; Esc closes', (
      t,
    ) async {
      await open(t, paired: false);
      expect(
        find.text(
          'This computer is not paired yet - open Delve and pair it first.',
        ),
        findsOneWidget,
      );
      expect(
        t.widget<TextField>(find.byKey(const Key('quick.field'))).enabled,
        isFalse,
      );
      await t.sendKeyEvent(LogicalKeyboardKey.escape);
      await t.pump();
      expect(closed, 1);
    });
  });
}
