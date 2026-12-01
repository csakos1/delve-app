import 'dart:typed_data';

import 'package:delve/api/models/models.dart';
import 'package:delve/app/launch.dart';
import 'package:delve/assist/assist_app.dart';
import 'package:delve/assist/assist_screen.dart';
import 'package:delve/assist/assist_window.dart';
import 'package:delve/data/db/database.dart';
import 'package:delve/data/db/store.dart';
import 'package:delve/sync/connection_status.dart';
import 'package:delve/theme/delve_assistant.dart';
import 'package:drift/drift.dart' show Value;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'attachments_test.dart'
    show FakeAttachmentApi, FakePicker, FakePrep, png;
import 'chat_screen_test.dart'
    show FakeChatActions, conversation, message, seedApproval;
import 'support/fake_server.dart';
import 'support/harness.dart';

/// The assistant's activity as the surface sees it: closes, Continue in
/// Delve (with the chat or null), what the call saw of the screen
/// ([nextScreen]), a new call ([show]), the first frame on screen
/// ([displayed]).
class FakeAssistWindow implements AssistWindow {
  int closed = 0;
  final opened = <String?>[];
  AssistScreen? nextScreen;
  int screenAsked = 0;
  void Function()? _onShow;
  void Function()? _onDisplayed;

  @override
  Future<void> close() async => closed++;

  @override
  Future<void> openInDelve(String? chatId) async => opened.add(chatId);

  @override
  Future<AssistScreen?> screen() async {
    screenAsked++;
    return nextScreen;
  }

  @override
  void listen({
    required void Function() onShow,
    required void Function() onDisplayed,
  }) {
    _onShow = onShow;
    _onDisplayed = onDisplayed;
  }

  void show() => _onShow!();

  void displayed() => _onDisplayed!();
}

void main() {
  test('the argument: --assist', () {
    expect(isAssistLaunch(['--assist']), isTrue);
    expect(isAssistLaunch(const []), isFalse);
    expect(isAssistLaunch(['--quick']), isFalse);
  });

  group('Assistant', () {
    late FakeChatActions fake;
    late FakeAssistWindow window;

    setUp(() {
      fake = FakeChatActions();
      window = FakeAssistWindow();
    });

    Future<TestEnv> open(
      WidgetTester t, {
      bool paired = true,
      ConnectionStatus? status,
      bool display = true,
      AttachmentFakes? attachments,
      int? revision,
    }) async {
      final env = TestEnv(
        credentials: paired ? pairedCredentials() : null,
        actions: fake,
        status: status,
        attachments: attachments,
      );
      if (revision != null) {
        env.server.json('GET', '/api/v1/meta', {
          ...FakeServer.meta,
          'api_revision': revision,
        });
      }
      fake.db = env.db;
      addTearDown(env.dispose);
      // the Pixel 9 Pro XL in portrait
      setWindowSize(t, const Size(448, 998));
      await t.pumpWidget(env.app(AssistApp(window: window)));
      if (display) {
        window.displayed();
        await t.pumpAndSettle();
      }
      return env;
    }

    Finder pillBody() => find.byKey(const Key('assist.pill.body'));

    AssistScrimPainter scrim(WidgetTester t) =>
        t
                .widget<CustomPaint>(
                  find.byKey(const Key('assist.scrim.paint')),
                )
                .painter!
            as AssistScrimPainter;

    Finder field() => find.byKey(const Key('assist.field'));

    Future<void> ask(WidgetTester t, String text) async {
      await t.enterText(field(), text);
      await t.pump();
      expect(find.byKey(const Key('assist.action.send')), findsOneWidget);
      await t.tap(find.byKey(const Key('assist.action.send')));
      await t.pump();
      await t.pump(const Duration(milliseconds: 300));
    }

    /// The server makes chat [id] of the first question (`cm_1`).
    Future<void> serverMakes(
      TestEnv env,
      String id,
      String text, {
      String runId = 'r_q',
      List<Attachment> attachments = const [],
    }) async {
      final db = env.db;
      await db.putConversation(conversation(id, title: null));
      await db
          .into(db.messages)
          .insert(
            message(
              9,
              'user',
              text,
              conversationId: id,
              clientMsgId: 'cm_1',
              runId: runId,
            ).copyWith(attachments: Value(attachments)),
          );
      await db.forgetOutbox('cm_1');
    }

    testWidgets('only the pill at first, the microphone on its disc; typing '
        'turns it into Send; a question starts a new chat and the card '
        'grows with it; Continue in Delve hands it over', (t) async {
      final env = await open(t);
      expect(find.text('Ask the agent…'), findsOneWidget);
      expect(find.byKey(const Key('assist.card')), findsNothing);
      expect(find.byKey(const Key('assist.continue')), findsNothing);
      expect(find.byKey(const Key('assist.action.mic')), findsOneWidget);
      // the keyboard does not open by itself
      final f = t.widget<TextField>(field());
      expect(f.focusNode!.hasFocus, isFalse);

      await ask(t, 'why is the fan loud?');
      expect(fake.calls, ['send why is the fan loud? null']);
      expect(find.byKey(const Key('assist.card')), findsOneWidget);
      expect(find.text('why is the fan loud?'), findsOneWidget);
      // the field is empty again: the disc is the microphone again
      expect(t.widget<TextField>(field()).controller!.text, isEmpty);
      expect(find.byKey(const Key('assist.action.mic')), findsOneWidget);

      await serverMakes(env, 'c_q', 'why is the fan loud?');
      await t.pumpAndSettle();
      expect(fake.calls, contains('open c_q'));
      expect(find.byKey(const ValueKey('msg.9')), findsOneWidget);
      expect(find.text('Ask a follow-up…'), findsOneWidget);
      final db = env.db;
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
      expect(find.byKey(const Key('assist.copy')), findsOneWidget);

      // a follow-up goes to the same chat
      await ask(t, 'and now?');
      expect(fake.calls.last, 'send and now? c_q');

      await t.tap(find.byKey(const Key('assist.continue')));
      await t.pump();
      expect(window.opened, ['c_q']);
      expect(t.takeException(), isNull);
    });

    testWidgets('the microphone says the voice comes later', (t) async {
      await open(t);
      await t.tap(find.byKey(const Key('assist.action.mic')));
      await t.pump();
      expect(find.byKey(const Key('assist.note')), findsOneWidget);
      expect(find.textContaining('Voice is coming soon'), findsOneWidget);
      expect(fake.calls, isEmpty);
      // the note goes by itself
      await t.pump(const Duration(seconds: 5));
      await t.pumpAndSettle();
      expect(find.byKey(const Key('assist.note')), findsNothing);
    });

    testWidgets('Thinking is off; on, the new chat thinks', (t) async {
      await open(t);
      await t.tap(find.byKey(const Key('assist.thinking')));
      await t.pumpAndSettle();
      await ask(t, 'think about it');
      expect(fake.calls, ['send think about it null thinking']);
    });

    testWidgets('a tap on the scrim closes it after the closing motion; back '
        'does too', (t) async {
      await open(t);
      await t.tapAt(const Offset(224, 120));
      await t.pump();
      expect(window.closed, 0);
      await t.pumpAndSettle();
      expect(window.closed, 1);
    });

    testWidgets('back closes it', (t) async {
      await open(t);
      await t.binding.handlePopRoute();
      await t.pumpAndSettle();
      expect(window.closed, 1);
    });

    testWidgets('a short swipe down springs back; a long one closes it', (
      t,
    ) async {
      await open(t);
      await t.timedDrag(
        find.byKey(const Key('assist.add')),
        const Offset(0, 40),
        const Duration(milliseconds: 400),
      );
      await t.pumpAndSettle();
      expect(window.closed, 0);
      await t.timedDrag(
        find.byKey(const Key('assist.add')),
        const Offset(0, 220),
        const Duration(milliseconds: 400),
      );
      await t.pumpAndSettle();
      expect(window.closed, 1);
    });

    testWidgets('a step asking for approval: the chat\'s card, with the '
        'command in full, answered here', (t) async {
      final env = await open(t, status: liveStatus);
      await ask(t, 'Restart it');
      await seedApproval(env);
      final db = env.db;
      await (db.update(db.messages)..where((m) => m.id.equals(1))).write(
        const MessagesCompanion(clientMsgId: Value('cm_1')),
      );
      await db.forgetOutbox('cm_1');
      // the approval card ticks every second: no settling here
      for (var i = 0; i < 5; i++) {
        await t.pump(const Duration(milliseconds: 100));
      }
      expect(fake.calls, contains('open c_1'));
      expect(
        find.byKey(const ValueKey('assist.approval.apr_1')),
        findsOneWidget,
      );
      expect(find.textContaining('systemctl'), findsOneWidget);
      await t.tap(find.text('Allow once'));
      await t.pump();
      await t.pump(const Duration(milliseconds: 100));
      expect(fake.calls.last, 'answer apr_1 once');
    });

    testWidgets('steps are one line each', (t) async {
      final env = await open(t);
      await ask(t, 'how hot is it?');
      await serverMakes(env, 'c_q', 'how hot is it?');
      final db = env.db;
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
          .into(db.toolSteps)
          .insert(
            ToolStepsCompanion.insert(
              id: const Value(41),
              runId: 'r_q',
              tool: 'terminal',
              status: 'ok',
              preview: const Value('nvidia-smi --query-gpu=temperature.gpu'),
              durationS: const Value(0.4),
            ),
          );
      await db
          .into(db.messages)
          .insert(
            message(
              10,
              'assistant',
              '71 °C.',
              conversationId: 'c_q',
              runId: 'r_q',
            ),
          );
      await t.pumpAndSettle();
      expect(find.byKey(const ValueKey('assist.step.41')), findsOneWidget);
      expect(find.text('terminal'), findsOneWidget);
      expect(find.text('0.4 s'), findsOneWidget);
      expect(find.textContaining('71 °C.'), findsOneWidget);
    });

    testWidgets('a long answer stops at 65 % and scrolls; the handle extends '
        'the card, back returns it', (t) async {
      final env = await open(t);
      await ask(t, 'list them');
      await serverMakes(env, 'c_q', 'list them');
      final db = env.db;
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
              [
                for (var i = 1; i <= 60; i++) 'Line $i of the answer.',
              ].join('\n\n'),
              conversationId: 'c_q',
              runId: 'r_q',
            ),
          );
      await t.pumpAndSettle();
      final card = find.byKey(const Key('assist.card'));
      final at65 = t.getSize(card).height;
      expect(at65, lessThanOrEqualTo(0.65 * 998));
      expect(find.byKey(const Key('assist.handle')), findsOneWidget);

      await t.timedDrag(
        find.byKey(const Key('assist.handle')),
        const Offset(0, -400),
        const Duration(milliseconds: 300),
      );
      await t.pumpAndSettle();
      expect(t.getSize(card).height, greaterThan(at65 + 100));

      await t.binding.handlePopRoute();
      await t.pumpAndSettle();
      expect(t.getSize(card).height, closeTo(at65, 1));
      expect(window.closed, 0);
    });

    testWidgets('not paired: no pill, one card that opens Delve', (t) async {
      await open(t, paired: false);
      expect(field(), findsNothing);
      expect(find.byKey(const Key('assist.pair')), findsOneWidget);
      await t.tap(find.byKey(const Key('assist.pair.open')));
      await t.pump();
      expect(window.opened, [null]);
    });

    testWidgets('no connection: after a moment a note, and the pill is off', (
      t,
    ) async {
      await open(
        t,
        status: const ConnectionStatus(phase: ConnectionPhase.backoff),
      );
      // the socket may still be coming up
      expect(find.byKey(const Key('assist.noConnection')), findsNothing);
      expect(t.widget<TextField>(field()).enabled, isTrue);
      await t.pump(const Duration(seconds: 3));
      await t.pumpAndSettle();
      expect(find.byKey(const Key('assist.noConnection')), findsOneWidget);
      expect(t.widget<TextField>(field()).enabled, isFalse);
    });

    testWidgets('it opens once the window shows its first frame: the pill '
        'leftwards out of the microphone, the dim in from the right', (
      t,
    ) async {
      await open(t, display: false);
      // nothing moves while Android brings the window in
      await t.pump(const Duration(milliseconds: 200));
      expect(t.getSize(pillBody()).width, DelveAssistant.pillHeight);
      expect(scrim(t).sweep, 0);

      window.displayed();
      await t.pump();
      await t.pump(const Duration(milliseconds: 120));
      final full = 448 - 2 * DelveAssistant.sideMargin;
      final mid = t.getSize(pillBody()).width;
      expect(mid, greaterThan(DelveAssistant.pillHeight));
      expect(mid, lessThan(full));
      // its right edge stays by the microphone
      expect(
        t.getTopRight(pillBody()).dx,
        closeTo(448 - DelveAssistant.sideMargin, 0.5),
      );
      // nothing rises
      final bottom = t.getBottomLeft(pillBody()).dy;
      final s = scrim(t);
      expect(s.sweep, greaterThan(0));
      expect(s.sweep, lessThan(1));
      expect(s.alpha, DelveAssistant.scrimOpacity);

      await t.pumpAndSettle();
      expect(t.getSize(pillBody()).width, full);
      expect(t.getBottomLeft(pillBody()).dy, bottom);
      expect(scrim(t).sweep, 1);
      // a second first frame (after a picker) does not open it again
      window.displayed();
      await t.pump();
      expect(t.getSize(pillBody()).width, full);
    });

    testWidgets('no first frame reported: it opens anyway', (t) async {
      await open(t, display: false);
      await t.pump(DelveAssistant.openFallback);
      await t.pumpAndSettle();
      expect(t.getSize(pillBody()).width, 448 - 2 * DelveAssistant.sideMargin);
      expect(scrim(t).sweep, 1);
    });

    testWidgets('a streamed answer: the card\'s frame grows smoothly, its '
        'top and the question together (nothing cut at the top)', (t) async {
      final env = await open(t);
      await ask(t, 'why?');
      await serverMakes(env, 'c_q', 'why?');
      final db = env.db;
      await db
          .into(db.runs)
          .insert(
            RunsCompanion.insert(
              runId: 'r_q',
              conversationId: 'c_q',
              status: 'completed',
            ),
          );
      await t.pumpAndSettle();
      final card = find.byKey(const Key('assist.card'));
      final question = find.text('why?');
      final before = t.getSize(card).height;
      final gap = t.getTopLeft(question).dy - t.getTopLeft(card).dy;
      await db
          .into(db.messages)
          .insert(
            message(
              10,
              'assistant',
              'One.\n\nTwo.\n\nThree.\n\nFour.',
              conversationId: 'c_q',
              runId: 'r_q',
            ),
          );
      final heights = <double>[];
      for (var i = 0; i < 40; i++) {
        await t.pump(const Duration(milliseconds: 16));
        heights.add(t.getSize(card).height);
        expect(
          t.getTopLeft(question).dy - t.getTopLeft(card).dy,
          closeTo(gap, 0.5),
        );
      }
      final after = heights.last;
      expect(after, greaterThan(before + 40));
      // the frame passed through the heights between (it did not jump)
      expect(heights.where((h) => h > before + 1 && h < after - 1), isNotEmpty);
      for (var i = 1; i < heights.length; i++) {
        expect(heights[i], greaterThanOrEqualTo(heights[i - 1] - 0.01));
      }
    });

    testWidgets('an answer streaming past 65 %: the handle stays and the '
        'card keeps its height with every word', (t) async {
      final env = await open(t);
      await ask(t, 'list them');
      await serverMakes(env, 'c_q', 'list them');
      final db = env.db;
      await db
          .into(db.runs)
          .insert(
            RunsCompanion.insert(
              runId: 'r_q',
              conversationId: 'c_q',
              status: 'completed',
            ),
          );
      String answer(int lines) => [
        for (var i = 1; i <= lines; i++) 'Line $i of the answer.',
      ].join('\n\n');
      await db
          .into(db.messages)
          .insert(
            message(
              10,
              'assistant',
              answer(40),
              conversationId: 'c_q',
              runId: 'r_q',
            ),
          );
      await t.pumpAndSettle();
      final card = find.byKey(const Key('assist.card'));
      final handle = find.byKey(const Key('assist.handle'));
      expect(handle, findsOneWidget);
      final at65 = t.getSize(card).height;
      // each new paragraph is a new selectable text with a scrollable of
      // its own: its report must not take the handle away
      for (var lines = 41; lines <= 46; lines++) {
        await (db.update(db.messages)..where((m) => m.id.equals(10))).write(
          MessagesCompanion(content: Value(answer(lines))),
        );
        for (var i = 0; i < 6; i++) {
          await t.pump(const Duration(milliseconds: 16));
          expect(handle, findsOneWidget);
          expect(t.getSize(card).height, closeTo(at65, 0.5));
        }
      }
      expect(find.textContaining('Line 46 of the answer.'), findsOneWidget);
    });

    group('the screen (V1b)', () {
      AssistScreen firefox({String? text, Uint8List? jpeg}) => AssistScreen(
        state: 'ok',
        package: 'org.mozilla.firefox',
        app: 'Firefox',
        url: 'https://hardverapro.hu/apro/asus_rtx_3060.html',
        text: text ?? 'ASUS Dual RTX 3060 12 GB\n78 000 Ft\nMessage the seller',
        jpeg: jpeg ?? png,
      );

      AttachmentFakes fakes(FakeAttachmentApi api) =>
          AttachmentFakes(api: api, picker: FakePicker(), prep: FakePrep());

      Finder chip() => find.byKey(const Key('assist.screen'));
      Finder attached() => find.byKey(const Key('assist.screen.attached'));

      testWidgets('the chip names the app; nothing leaves until a tap '
          'attaches it – screen.md and the screenshot upload at once, go '
          'first with the question, then the chip goes, the bubble shows its '
          'tag and the keyboard goes down (N768)', (t) async {
        final api = FakeAttachmentApi();
        window.nextScreen = firefox();
        final env = await open(t, status: liveStatus, attachments: fakes(api));
        expect(window.screenAsked, 1);
        expect(chip(), findsOneWidget);
        expect(find.text('Screen · Firefox'), findsOneWidget);
        expect(api.uploads, isEmpty);

        await t.tap(chip());
        await t.pumpAndSettle();
        expect(attached(), findsOneWidget);
        expect(find.text('Firefox · hardverapro.hu'), findsOneWidget);
        expect(find.byKey(const Key('assist.screen.thumb')), findsOneWidget);
        expect(api.uploads.map((u) => (u.$1, u.$2, u.$3)), [
          ('file', 'screen.md', 'text/markdown'),
          ('image', 'screen.jpg', 'image/jpeg'),
        ]);
        // the screen alone can be sent: the disc is Send
        expect(find.byKey(const Key('assist.action.send')), findsOneWidget);

        await t.enterText(field(), 'is this a good price?');
        await t.pump();
        expect(t.widget<TextField>(field()).focusNode!.hasFocus, isTrue);
        await t.tap(find.byKey(const Key('assist.action.send')));
        await t.pumpAndSettle();
        final sent = RegExp(
          r'^send is this a good price\? null \[(att_\d),(att_\d)\]$',
        ).firstMatch(fake.calls.single);
        expect(sent, isNotNull, reason: fake.calls.single);
        expect(t.widget<TextField>(field()).focusNode!.hasFocus, isFalse);
        expect(chip(), findsNothing);
        expect(attached(), findsNothing);

        await serverMakes(
          env,
          'c_s',
          'is this a good price?',
          attachments: [
            Attachment(
              id: sent!.group(1)!,
              kind: 'file',
              mime: 'text/markdown',
              filename: 'screen.md',
              sizeBytes: 1,
            ),
            Attachment(
              id: sent.group(2)!,
              kind: 'image',
              mime: 'image/jpeg',
              filename: 'screen.jpg',
              sizeBytes: 1,
            ),
          ],
        );
        await t.pumpAndSettle();
        expect(find.byKey(const Key('assist.question.screen')), findsOneWidget);
        expect(
          find.descendant(
            of: find.byKey(const Key('assist.question.screen')),
            matching: find.text('Firefox · hardverapro.hu'),
          ),
          findsOneWidget,
        );
        // its files are the tag, not "2 attachments"
        expect(find.text('2 attachments'), findsNothing);

        // a follow-up does not send the screen again
        await ask(t, 'and the other one?');
        expect(fake.calls.last, 'send and the other one? c_s');
        expect(t.takeException(), isNull);
      });

      testWidgets('the menu: Text only sends screen.md alone and the chip '
          'says so; × takes it off', (t) async {
        final api = FakeAttachmentApi();
        window.nextScreen = firefox();
        await open(t, status: liveStatus, attachments: fakes(api));
        await t.tap(find.byKey(const Key('assist.screen.menu')));
        await t.pumpAndSettle();
        expect(
          find.byKey(const Key('assist.screen.menuSheet')),
          findsOneWidget,
        );
        expect(find.text('Text and screenshot'), findsOneWidget);
        expect(find.text('Fast · 53 characters'), findsOneWidget);
        await t.tap(find.byKey(const Key('assist.screen.menu.text')));
        await t.pumpAndSettle();
        expect(find.byKey(const Key('assist.screen.menuSheet')), findsNothing);
        expect(attached(), findsOneWidget);
        expect(find.text('Firefox · hardverapro.hu · text'), findsOneWidget);
        expect(find.byKey(const Key('assist.screen.thumb')), findsNothing);
        expect(api.uploads.map((u) => u.$2), ['screen.md']);

        await t.tap(find.byKey(const Key('assist.screen.remove')));
        await t.pumpAndSettle();
        expect(attached(), findsNothing);
        expect(chip(), findsOneWidget);
        // nothing to send now
        expect(find.byKey(const Key('assist.action.mic')), findsOneWidget);
      });

      testWidgets('a switch off, or an app that gives nothing: the chip is '
          'greyed with the reason and does not attach', (t) async {
        final api = FakeAttachmentApi();
        window.nextScreen = const AssistScreen(state: 'off');
        await open(t, status: liveStatus, attachments: fakes(api));
        expect(
          find.byKey(const Key('assist.screen.unavailable')),
          findsOneWidget,
        );
        expect(find.text('Screen · turned off in Settings'), findsOneWidget);
        await t.tap(find.byKey(const Key('assist.screen.unavailable')));
        await t.pumpAndSettle();
        expect(attached(), findsNothing);
        expect(api.uploads, isEmpty);

        // a new call over a secure window: neither text nor screenshot
        window.nextScreen = const AssistScreen(state: 'blocked', app: 'Bank');
        window.show();
        await t.pumpAndSettle();
        expect(find.text('Screen · not allowed by this app'), findsOneWidget);
      });

      testWidgets('a new call while it is up asks for its own screen; the '
          'attached one is let go', (t) async {
        final api = FakeAttachmentApi();
        window.nextScreen = firefox();
        await open(t, status: liveStatus, attachments: fakes(api));
        await t.tap(chip());
        await t.pumpAndSettle();
        expect(attached(), findsOneWidget);

        window.nextScreen = const AssistScreen(
          state: 'ok',
          package: 'com.google.android.gm',
          app: 'Gmail',
          text: 'Inbox',
        );
        window.show();
        await t.pumpAndSettle();
        expect(window.screenAsked, 2);
        expect(attached(), findsNothing);
        expect(find.text('Screen · Gmail'), findsOneWidget);
        expect(find.byKey(const Key('assist.action.mic')), findsOneWidget);
      });
    });

    group('the screen as the message context (V2b, API 29)', () {
      AssistScreen firefox() => AssistScreen(
        state: 'ok',
        package: 'org.mozilla.firefox',
        app: 'Firefox',
        url: 'https://hardverapro.hu/apro/asus_rtx_3060.html',
        text: 'ASUS Dual RTX 3060 12 GB\n78 000 Ft',
        jpeg: png,
      );

      testWidgets('the text goes as the context, only the screenshot is a '
          'file; the bubble tags it from the context', (t) async {
        final api = FakeAttachmentApi();
        window.nextScreen = firefox();
        final env = await open(
          t,
          status: liveStatus,
          revision: 29,
          attachments: AttachmentFakes(
            api: api,
            picker: FakePicker(),
            prep: FakePrep(),
          ),
        );
        await t.tap(find.byKey(const Key('assist.screen')));
        await t.pumpAndSettle();
        expect(api.uploads.map((u) => u.$2), ['screen.jpg']);
        await t.enterText(field(), 'jó ár ez?');
        await t.pump();
        await t.tap(find.byKey(const Key('assist.action.send')));
        await t.pumpAndSettle();
        expect(
          fake.calls.single,
          matches(RegExp(r'^send jó ár ez\? null \[att_\d\] screen:Firefox$')),
        );
        final row = await env.db.select(env.db.outbox).getSingle();
        expect(row.context!.text, 'ASUS Dual RTX 3060 12 GB\n78 000 Ft');
        expect(row.context!.site, 'hardverapro.hu');
        expect(row.context!.at, matches(RegExp(r'[+-]\d\d:\d\d$')));

        // the server's message: the tag from its context, the shot hidden
        await env.db.putConversation(conversation('c_s', title: null));
        await env.db
            .into(env.db.messages)
            .insert(
              message(
                9,
                'user',
                'jó ár ez?',
                conversationId: 'c_s',
                clientMsgId: 'cm_1',
                runId: 'r_q',
              ).copyWith(
                attachments: Value(row.attachments),
                context: Value(row.context),
              ),
            );
        await env.db.forgetOutbox('cm_1');
        await t.pumpAndSettle();
        expect(
          find.descendant(
            of: find.byKey(const Key('assist.question.screen')),
            matching: find.text('Firefox · hardverapro.hu'),
          ),
          findsOneWidget,
        );
        expect(find.text('1 attachment'), findsNothing);
      });

      testWidgets('Text only: nothing is uploaded, the context alone goes', (
        t,
      ) async {
        final api = FakeAttachmentApi();
        window.nextScreen = firefox();
        await open(
          t,
          status: liveStatus,
          revision: 29,
          attachments: AttachmentFakes(
            api: api,
            picker: FakePicker(),
            prep: FakePrep(),
          ),
        );
        await t.tap(find.byKey(const Key('assist.screen.menu')));
        await t.pumpAndSettle();
        await t.tap(find.byKey(const Key('assist.screen.menu.text')));
        await t.pumpAndSettle();
        expect(find.text('Firefox · hardverapro.hu · text'), findsOneWidget);
        expect(api.uploads, isEmpty);
        // the screen alone is a question
        await t.tap(find.byKey(const Key('assist.action.send')));
        await t.pumpAndSettle();
        expect(fake.calls.single, 'send  null screen:Firefox');
      });
    });

    test('screen.md: the app, the page, the time, what went, the text', () {
      final md = screenMarkdown(
        const AssistScreen(
          state: 'ok',
          package: 'org.mozilla.firefox',
          app: 'Firefox',
          url: 'https://hardverapro.hu/apro/x.html',
          text: 'ASUS Dual RTX 3060\n78 000 Ft',
          truncated: true,
        ),
        shot: false,
        at: DateTime(2026, 12, 1, 18, 40),
      );
      expect(md, contains('- app: Firefox (org.mozilla.firefox)'));
      expect(md, contains('- page: https://hardverapro.hu/apro/x.html'));
      expect(md, contains('- at: 2026-12-01 18:40'));
      expect(md, contains('- screenshot: not sent (text only)'));
      expect(md, contains('ASUS Dual RTX 3060\n78 000 Ft'));
      expect(md, contains('(cut at 28 characters)'));
      final noText = screenMarkdown(
        const AssistScreen(state: 'ok', app: 'Game'),
        shot: true,
        at: DateTime(2026, 12, 1),
      );
      expect(noText, contains('- screenshot: attached as an image'));
      expect(noText, contains('No text came from this app'));
    });

    test('the screen from the channel; which half can go', () {
      final s = AssistScreen.fromMap({
        'state': 'ok',
        'package': 'org.mozilla.firefox',
        'app': 'Firefox',
        'url': 'https://www.hardverapro.hu/x',
        'text': 'hello',
        'truncated': false,
        'jpeg': Uint8List.fromList([1, 2, 3]),
        'screenshot': false,
      })!;
      expect(s.site, 'hardverapro.hu');
      expect(s.hasShot, isTrue);
      expect(s.screenshotByDefault, isFalse);
      expect(s.unavailable(readsImages: true), isNull);
      expect(s.sendsShot(choice: true, readsImages: false), isFalse);
      expect(s.sendsShot(choice: false, readsImages: true), isFalse);
      expect(s.sendsShot(choice: true, readsImages: true), isTrue);

      const picture = AssistScreen(state: 'ok', text: ' ');
      expect(picture.unavailable(readsImages: true), ScreenUnavailable.blocked);
      final onlyShot = AssistScreen(state: 'ok', jpeg: png);
      expect(
        onlyShot.unavailable(readsImages: false),
        ScreenUnavailable.unreadable,
      );
      expect(onlyShot.sendsShot(choice: false, readsImages: true), isTrue);
      expect(
        AssistScreen.fromMap({
          'state': 'systemOff',
        })!.unavailable(readsImages: true),
        ScreenUnavailable.off,
      );
      expect(AssistScreen.fromMap(null), isNull);
    });

    testWidgets('a new call while it is up starts a new chat', (t) async {
      final env = await open(t);
      await ask(t, 'first');
      await serverMakes(env, 'c_q', 'first');
      await t.pumpAndSettle();
      expect(find.byKey(const Key('assist.continue')), findsOneWidget);
      window.show();
      await t.pumpAndSettle();
      expect(find.byKey(const Key('assist.card')), findsNothing);
      expect(find.byKey(const Key('assist.continue')), findsNothing);
      expect(find.text('Ask the agent…'), findsOneWidget);
      await ask(t, 'second');
      expect(fake.calls.last, 'send second null');
    });
  });
}

const liveStatus = ConnectionStatus(phase: ConnectionPhase.live);
