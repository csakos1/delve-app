import 'dart:typed_data';

import 'package:delve/api/models/models.dart';
import 'package:delve/app/launch.dart';
import 'package:delve/app/router.dart' show Routes;
import 'package:delve/assist/assist_app.dart';
import 'package:delve/assist/assist_note_save.dart';
import 'package:delve/assist/assist_pill.dart';
import 'package:delve/assist/assist_screen.dart';
import 'package:delve/assist/assist_window.dart';
import 'package:delve/assist/assistant_settings.dart';
import 'package:delve/data/db/database.dart';
import 'package:delve/data/db/store.dart';
import 'package:delve/haptics/haptics.dart';
import 'package:delve/l10n/app_localizations.dart';
import 'package:delve/notes/notes_mailbox.dart';
import 'package:delve/sync/connection_status.dart';
import 'package:delve/theme/delve_assistant.dart';
import 'package:delve/theme/delve_theme.dart';
import 'package:delve/ui/widgets/page_scaffolds.dart' show DelveIcons;
import 'package:delve/voice/speech_output.dart';
import 'package:delve/voice/voice_input.dart';
import 'package:delve/voice/wav.dart';
import 'package:drift/drift.dart' show Value;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'attachments_test.dart'
    show FakeAttachmentApi, FakePicker, FakePrep, png;
import 'chat_screen_test.dart'
    show FakeChatActions, conversation, message, seedApproval;
import 'support/assistant_fakes.dart';
import 'support/fake_server.dart';
import 'support/harness.dart';
import 'support/voice_fakes.dart';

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
  void Function(int rotation)? _onDisplayed;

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
    required void Function(int rotation) onDisplayed,
  }) {
    _onShow = onShow;
    _onDisplayed = onDisplayed;
  }

  void show() => _onShow!();

  void displayed([int rotation = 0]) => _onDisplayed!(rotation);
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
      double? sttMaxS,
      bool? tts,
      FakeVoice? voice,
      FakeSpeech? speech,
      FakeAssistant? assistant,
      FolderSnapshot? folders,
    }) async {
      final env = TestEnv(
        credentials: paired ? pairedCredentials() : null,
        actions: fake,
        status: status,
        attachments: attachments,
        voice: voice,
        speech: speech,
        assistant: assistant,
      );
      if (revision != null) {
        env.server.json('GET', '/api/v1/meta', {
          ...FakeServer.meta,
          'api_revision': revision,
          'stt_max_s': ?sttMaxS,
          'tts': ?tts,
        });
      }
      fake.db = env.db;
      // J6: the folders' pills the main app wrote
      env.notesMailbox.folders = folders;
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
      // H4b (Ákos 12-07): no Copy on the meta line – the long press copies
      expect(find.byKey(const Key('assist.copy')), findsNothing);
      expect(find.byKey(const Key('assist.read')), findsOneWidget);
      // the meta line sits low: its words as far from the card's bottom
      // as from its side
      expect(
        t.getRect(find.byKey(const Key('assist.card'))).bottom -
            t.getCenter(find.byKey(const Key('assist.read'))).dy,
        closeTo(DelveTokens.hairline + DelveAssistant.cardPadding + 8, 0.5),
      );
      // … and its last button's icon as far from its right edge as from
      // its bottom
      expect(
        t.getRect(find.byKey(const Key('assist.card'))).right -
            t.getCenter(find.byKey(const Key('assist.read'))).dx,
        closeTo(
          DelveTokens.hairline +
              DelveAssistant.cardPadding +
              DelveAssistant.metaButton / 2 -
              DelveAssistant.metaButtonShift,
          0.5,
        ),
      );

      // a follow-up goes to the same chat
      await ask(t, 'and now?');
      expect(fake.calls.last, 'send and now? c_q');

      await t.tap(find.byKey(const Key('assist.continue')));
      await t.pump();
      expect(window.opened, ['c_q']);
      expect(t.takeException(), isNull);
    });

    group('the voice (V3a)', () {
      Finder disc(String name) => find.byKey(Key('assist.action.$name'));

      /// Real time between two haptics (the 35 ms gap drops a second one).
      Future<void> gap(WidgetTester t) =>
          t.runAsync(() => Future<void>.delayed(Haptics.minGap * 2));

      /// What `POST /stt` got (the WAV bodies, their content types).
      late List<Uint8List> heard;
      late List<String?> types;

      /// `POST /stt` answers [replies] in turn (a map: 200 with it; an int:
      /// that status with [code]).
      void stt(TestEnv env, List<Object> replies, {String code = ''}) {
        heard = [];
        types = [];
        var n = 0;
        env.server.on('POST', '/api/v1/stt', (r) {
          heard.add(r.data as Uint8List);
          types.add(r.contentType);
          final reply = replies[n < replies.length ? n : replies.length - 1];
          n++;
          return switch (reply) {
            final int status => FakeReply(status, FakeServer.detail(code)),
            _ => FakeReply(200, reply),
          };
        });
      }

      Map<String, Object?> said(String text) => {
        'text': text,
        'seconds': 2.1,
        'ms': 340,
      };

      /// The answer comes back (the request, the response, the frame).
      Future<void> settle(WidgetTester t) async {
        for (var i = 0; i < 6; i++) {
          await t.pump(const Duration(milliseconds: 10));
        }
      }

      testWidgets('the microphone listens: Listening…, the bars, the time '
          'and Stop in the pill; silence ends it, the recording goes as WAV, '
          'the text comes back and goes after 1 s', (t) async {
        final voice = FakeVoice();
        final env = await open(t, revision: 30, voice: voice);
        stt(env, [said('Mennyi most a Balaton vízállása Siófoknál?')]);

        await t.tap(disc('mic'));
        await t.pump();
        await t.pump(const Duration(milliseconds: 120));
        expect(voice.starts, [60.0]);
        // H4b: the voice breathes in
        expect(env.haptics.names, ['quickRise 0.40']);
        await gap(t);
        expect(find.byKey(const Key('assist.voice.listening')), findsOneWidget);
        expect(find.byKey(const Key('assist.voice.bars')), findsOneWidget);
        expect(find.text('0:00'), findsOneWidget);
        expect(disc('listening'), findsOneWidget);
        // the field, “+” and Thinking make room for it
        expect(field(), findsNothing);
        expect(find.byKey(const Key('assist.thinking')), findsNothing);

        voice
          ..silence(5)
          ..speak(15);
        await t.pump();
        expect(find.text('0:01'), findsOneWidget);
        expect(voice.recording, isTrue);

        voice.silence(); // 1.2 s of silence after speech
        await t.pump();
        expect(voice.recording, isFalse);
        expect(voice.stops, 1);
        // stopped by itself: it breathes out
        expect(env.haptics.names, ['quickRise 0.40', 'quickFall 0.40']);
        await settle(t);
        expect(heard, hasLength(1));
        expect(String.fromCharCodes(heard.single.sublist(0, 4)), 'RIFF');
        expect(heard.single.length, 44 + voice.samples.length);
        expect(types.single, startsWith('audio/wav'));

        // recognised: the text, the line, Sending… and Undo; nothing sent yet
        expect(find.byKey(const Key('assist.voice.text')), findsOneWidget);
        expect(
          find.text('Mennyi most a Balaton vízállása Siófoknál?'),
          findsOneWidget,
        );
        expect(find.text('Sending…'), findsOneWidget);
        expect(find.byKey(const Key('assist.voice.undo')), findsOneWidget);
        expect(fake.calls, isEmpty);

        await t.pump(const Duration(seconds: 1));
        await t.pumpAndSettle();
        expect(fake.calls, [
          'send Mennyi most a Balaton vízállása Siófoknál? null',
        ]);
        expect(find.byKey(const Key('assist.card')), findsOneWidget);
        expect(t.widget<TextField>(field()).controller!.text, isEmpty);
        expect(disc('mic'), findsOneWidget);
      });

      testWidgets('Stop ends it at once; Undo keeps the text in the field and '
          'sends nothing; a tap on the text keeps it too, with the keyboard', (
        t,
      ) async {
        final voice = FakeVoice();
        final env = await open(t, revision: 30, voice: voice);
        stt(env, [said('írd meg röviden')]);

        await t.tap(disc('mic'));
        await t.pump();
        voice
          ..silence(5)
          ..speak(8);
        await t.pump();
        await t.tap(disc('listening'));
        await t.pump();
        expect(voice.stops, 1);
        // Stop by hand: nothing (the finger knows)
        expect(env.haptics.names, ['quickRise 0.40']);
        await settle(t);
        await t.tap(find.byKey(const Key('assist.voice.undo')));
        await t.pump(const Duration(seconds: 2));
        await t.pumpAndSettle();
        expect(fake.calls, isEmpty);
        final f = t.widget<TextField>(field());
        expect(f.controller!.text, 'írd meg röviden');
        expect(f.focusNode!.hasFocus, isFalse);
        expect(disc('send'), findsOneWidget);

        // again, and a tap on the text: the field takes it with the focus
        f.controller!.clear();
        await t.pump();
        await t.tap(disc('mic'));
        await t.pump();
        voice.question();
        await t.pump();
        await settle(t);
        await t.tap(find.byKey(const Key('assist.voice.text')));
        await t.pump(const Duration(seconds: 2));
        await t.pumpAndSettle();
        expect(fake.calls, isEmpty);
        final g = t.widget<TextField>(field());
        expect(g.controller!.text, 'írd meg röviden');
        expect(g.focusNode!.hasFocus, isTrue);
      });

      testWidgets('Send what I said off: the text waits in the field', (
        t,
      ) async {
        final voice = FakeVoice();
        final env = await open(
          t,
          revision: 30,
          voice: voice,
          assistant: FakeAssistant(
            current: const AssistantSettings(sendWhatISaid: false),
          ),
        );
        stt(env, [said('kell-e újraindítani a gépet?')]);
        await t.tap(disc('mic'));
        await t.pump();
        voice.question();
        await t.pump();
        await settle(t);
        expect(find.byKey(const Key('assist.voice.recognised')), findsNothing);
        await t.pump(const Duration(seconds: 2));
        await t.pumpAndSettle();
        expect(fake.calls, isEmpty);
        expect(
          t.widget<TextField>(field()).controller!.text,
          'kell-e újraindítani a gépet?',
        );
        await t.tap(disc('send'));
        await t.pumpAndSettle();
        expect(fake.calls, ['send kell-e újraindítani a gépet? null']);
      });

      testWidgets('the first tap asks for the microphone; denied: a note for '
          'a moment and nothing records; denied for good: Open settings', (
        t,
      ) async {
        final voice = FakeVoice(
          state: MicPermission.denied,
          dialog: MicPermission.denied,
        );
        await open(t, revision: 30, voice: voice);
        await t.tap(disc('mic'));
        await t.pumpAndSettle();
        expect(voice.requested, 1);
        expect(voice.starts, isEmpty);
        expect(find.textContaining('needs the microphone'), findsOneWidget);
        await t.pump(const Duration(seconds: 5));
        await t.pumpAndSettle();
        expect(find.byKey(const Key('assist.note')), findsNothing);

        voice.dialog = MicPermission.blocked;
        await t.tap(disc('mic'));
        await t.pumpAndSettle();
        expect(voice.requested, 2);
        expect(find.byKey(const Key('assist.voice.note')), findsOneWidget);
        expect(find.textContaining("phone's settings"), findsOneWidget);
        await t.tap(find.byKey(const Key('assist.voice.settings')));
        await t.pumpAndSettle();
        expect(voice.settingsOpened, 1);
        expect(window.closed, 1);
      });

      testWidgets('allowed in the dialog: it listens at once', (t) async {
        final voice = FakeVoice(state: MicPermission.denied);
        await open(t, revision: 30, voice: voice);
        await t.tap(disc('mic'));
        await t.pump();
        expect(voice.requested, 1);
        expect(voice.starts, [60.0]);
        expect(find.byKey(const Key('assist.voice.listening')), findsOneWidget);
      });

      testWidgets('an older server: the microphone says it needs an update', (
        t,
      ) async {
        final voice = FakeVoice();
        await open(t, revision: 29, voice: voice);
        await t.tap(disc('mic'));
        await t.pump();
        expect(find.textContaining('needs a newer server'), findsOneWidget);
        expect(voice.starts, isEmpty);
        expect(voice.requested, 0);
      });

      testWidgets('the longest recording comes from /meta', (t) async {
        final voice = FakeVoice();
        final env = await open(t, revision: 30, sttMaxS: 30, voice: voice);
        stt(env, [said('a hosszú kérdés vége')]);
        await t.tap(disc('mic'));
        await t.pump();
        expect(voice.starts, [30.0]);
        await gap(t);
        // the recorder reached it by itself: the recording goes
        voice.end('limit');
        await t.pump();
        expect(voice.stops, 1);
        expect(env.haptics.names, ['quickRise 0.40', 'quickFall 0.40']);
        // the request ends before the test does (no timer left behind)
        await settle(t);
        expect(heard, hasLength(1));
        await t.pump(const Duration(seconds: 1));
        await t.pumpAndSettle();
        expect(fake.calls, ['send a hosszú kérdés vége null']);
      });

      testWidgets('speech recognition not running (503): a note with Retry, '
          'which sends the same recording again', (t) async {
        final voice = FakeVoice();
        final env = await open(t, revision: 30, voice: voice);
        stt(env, [503, said('mehet')], code: 'stt_unavailable');
        await t.tap(disc('mic'));
        await t.pump();
        voice.question();
        await t.pump();
        await settle(t);
        expect(find.byKey(const Key('assist.voice.note')), findsOneWidget);
        expect(
          find.textContaining("isn't running on the computer"),
          findsOneWidget,
        );
        // it stays until something else happens
        await t.pump(const Duration(seconds: 6));
        await t.pumpAndSettle();
        expect(find.byKey(const Key('assist.voice.note')), findsOneWidget);
        expect(disc('mic'), findsOneWidget);

        await t.tap(find.byKey(const Key('assist.voice.retry')));
        await t.pump();
        await settle(t);
        expect(heard, hasLength(2));
        expect(heard[1], heard[0]);
        expect(voice.starts, hasLength(1)); // nothing recorded again
        expect(find.byKey(const Key('assist.voice.note')), findsNothing);
        await t.pump(const Duration(seconds: 1));
        await t.pumpAndSettle();
        expect(fake.calls, ['send mehet null']);
      });

      testWidgets('nothing heard: it gives up after 6 s with a note, nothing '
          'goes to the computer; an empty text back says the same', (t) async {
        final voice = FakeVoice();
        final env = await open(t, revision: 30, voice: voice);
        stt(env, [said('  ')]);
        await t.tap(disc('mic'));
        await t.pump();
        await gap(t);
        voice.silence(100);
        await t.pump();
        expect(voice.recording, isFalse);
        expect(voice.cancels, 1);
        expect(env.haptics.names, ['quickRise 0.40', 'quickFall 0.40']);
        expect(find.textContaining("Didn't catch that"), findsOneWidget);
        expect(env.server.calls, isNot(contains('POST /api/v1/stt')));
        await t.pump(const Duration(seconds: 5));
        await t.pumpAndSettle();

        await t.tap(disc('mic'));
        await t.pump();
        voice.question();
        await t.pump();
        await settle(t);
        expect(heard, hasLength(1));
        expect(find.textContaining("Didn't catch that"), findsOneWidget);
        expect(find.byKey(const Key('assist.voice.recognised')), findsNothing);
        await t.pump(const Duration(seconds: 5));
        await t.pumpAndSettle();
        expect(fake.calls, isEmpty);
      });

      testWidgets('Listen when opened: it listens as it opens, only when the '
          'microphone is allowed already', (t) async {
        final voice = FakeVoice();
        await open(
          t,
          revision: 30,
          voice: voice,
          assistant: FakeAssistant(
            current: const AssistantSettings(listenWhenOpened: true),
          ),
        );
        expect(voice.starts, [60.0]);
        expect(find.byKey(const Key('assist.voice.listening')), findsOneWidget);
        expect(voice.requested, 0);
      });

      testWidgets('Listen when opened without the permission: it waits for a '
          'tap, no dialog by itself', (t) async {
        final voice = FakeVoice(state: MicPermission.denied);
        await open(
          t,
          revision: 30,
          voice: voice,
          assistant: FakeAssistant(
            current: const AssistantSettings(listenWhenOpened: true),
          ),
        );
        expect(voice.starts, isEmpty);
        expect(voice.requested, 0);
        expect(disc('mic'), findsOneWidget);
      });

      testWidgets('closing while it listens drops the recording; nothing goes '
          'to the computer', (t) async {
        final voice = FakeVoice();
        final env = await open(t, revision: 30, voice: voice);
        await t.tap(disc('mic'));
        await t.pump();
        voice
          ..silence(5)
          ..speak(5);
        await t.tapAt(const Offset(224, 120));
        await t.pumpAndSettle();
        expect(window.closed, 1);
        expect(voice.cancels, 1);
        expect(voice.recording, isFalse);
        expect(env.server.calls, isNot(contains('POST /api/v1/stt')));
      });

      testWidgets('the pill has its 1 dp outline from the start, not only '
          'with the focus', (t) async {
        final focus = FocusNode();
        addTearDown(focus.dispose);
        await t.pumpWidget(
          MaterialApp(
            theme: buildDelveTheme(),
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: Scaffold(
              body: Align(
                alignment: Alignment.bottomCenter,
                child: SizedBox(
                  width: 424,
                  child: AssistPill(
                    controller: TextEditingController(),
                    focus: focus,
                    enabled: true,
                    hint: 'Ask the agent…',
                    thinking: false,
                    onThinking: null,
                    onAdd: null,
                    action: AssistAction.mic,
                    onAction: () {},
                  ),
                ),
              ),
            ),
          ),
        );
        Color edge() =>
            ((t
                                .widget<DecoratedBox>(
                                  find.byKey(const Key('assist.pill.body')),
                                )
                                .decoration
                            as BoxDecoration)
                        .border!
                    as Border)
                .top
                .color;
        expect(focus.hasFocus, isFalse);
        expect(edge(), const Color(0xFF7A7D83));
        focus.requestFocus();
        await t.pump();
        expect(edge(), const Color(0xFF7A7D83));
      });

      testWidgets('the disc rolls (12-05): the first letter turns the '
          'microphone up and away and Send comes from below, shaded and a '
          'little smaller while it turns; an empty field rolls it back; Stop '
          'rolls too; with animations off it cross-fades', (t) async {
        final controller = TextEditingController();
        final focus = FocusNode();
        addTearDown(controller.dispose);
        addTearDown(focus.dispose);
        Widget pill(AssistAction action) => MaterialApp(
          theme: buildDelveTheme(),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(
            body: Align(
              alignment: Alignment.bottomCenter,
              child: SizedBox(
                width: 424,
                child: AssistPill(
                  controller: controller,
                  focus: focus,
                  enabled: true,
                  hint: 'Ask the agent…',
                  thinking: false,
                  onThinking: null,
                  onAdd: null,
                  action: action,
                  onAction: () {},
                ),
              ),
            ),
          ),
        );
        Finder disc(AssistAction a) =>
            find.byKey(Key('assist.action.${a.name}'));
        Finder face(IconData icon, AssistAction a) =>
            find.descendant(of: disc(a), matching: find.byIcon(icon));
        final shade = find.byKey(const Key('assist.action.shade'));

        await t.pumpWidget(pill(AssistAction.mic));
        expect(face(DelveIcons.mic, AssistAction.mic), findsOneWidget);
        expect(face(DelveIcons.send, AssistAction.mic), findsNothing);
        expect(shade, findsNothing);

        // half way: the microphone above the middle, Send below it
        await t.pumpWidget(pill(AssistAction.send));
        await t.pump(const Duration(milliseconds: 40));
        var middle = t.getCenter(disc(AssistAction.send));
        expect(
          t.getCenter(face(DelveIcons.mic, AssistAction.send)).dy,
          lessThan(middle.dy - 5),
        );
        expect(
          t.getCenter(face(DelveIcons.send, AssistAction.send)).dy,
          greaterThan(middle.dy + 5),
        );
        expect(shade, findsOneWidget);
        expect(
          t.getRect(disc(AssistAction.send)).width,
          lessThan(DelveAssistant.action - 1),
        );
        await t.pumpAndSettle();
        expect(face(DelveIcons.mic, AssistAction.send), findsNothing);
        expect(
          t.getCenter(face(DelveIcons.send, AssistAction.send)).dy,
          moreOrLessEquals(
            t.getCenter(disc(AssistAction.send)).dy,
            epsilon: 0.5,
          ),
        );
        expect(shade, findsNothing);
        expect(t.getRect(disc(AssistAction.send)).width, DelveAssistant.action);

        // back: Send goes down, the microphone comes from above
        await t.pumpWidget(pill(AssistAction.mic));
        await t.pump(const Duration(milliseconds: 40));
        middle = t.getCenter(disc(AssistAction.mic));
        expect(
          t.getCenter(face(DelveIcons.mic, AssistAction.mic)).dy,
          lessThan(middle.dy - 5),
        );
        expect(
          t.getCenter(face(DelveIcons.send, AssistAction.mic)).dy,
          greaterThan(middle.dy + 5),
        );
        await t.pumpAndSettle();
        expect(face(DelveIcons.send, AssistAction.mic), findsNothing);

        // Stop (a run is live) rolls the same way
        await t.pumpWidget(pill(AssistAction.stop));
        await t.pumpAndSettle();
        await t.pumpWidget(pill(AssistAction.send));
        await t.pump(const Duration(milliseconds: 40));
        expect(face(DelveIcons.stop, AssistAction.send), findsOneWidget);
        expect(shade, findsOneWidget);
        await t.pumpAndSettle();

        // animations off: no turn, a 100 ms cross-fade in place
        t.platformDispatcher.accessibilityFeaturesTestValue =
            const FakeAccessibilityFeatures(disableAnimations: true);
        addTearDown(t.platformDispatcher.clearAccessibilityFeaturesTestValue);
        await t.pumpWidget(pill(AssistAction.stop));
        await t.pump(const Duration(milliseconds: 50));
        middle = t.getCenter(disc(AssistAction.stop));
        for (final icon in [DelveIcons.stop, DelveIcons.send]) {
          expect(
            t.getCenter(face(icon, AssistAction.stop)).dy,
            moreOrLessEquals(middle.dy, epsilon: 0.5),
          );
        }
        expect(shade, findsNothing);
        await t.pump(const Duration(milliseconds: 60));
        expect(face(DelveIcons.send, AssistAction.stop), findsNothing);
      });

      testWidgets('the pill while the recording is on its way: '
          'Transcribing…, the bars flat, the disc neutral and inert; '
          'listening: the bars follow the newest levels', (t) async {
        var taps = 0;
        Widget pill(PillVoice voice, AssistAction action) => MaterialApp(
          theme: buildDelveTheme(),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(
            body: Align(
              alignment: Alignment.bottomCenter,
              child: SizedBox(
                width: 424,
                child: AssistPill(
                  controller: TextEditingController(),
                  focus: FocusNode(),
                  enabled: true,
                  hint: 'Ask the agent…',
                  thinking: false,
                  onThinking: null,
                  onAdd: null,
                  action: action,
                  onAction: () => taps++,
                  voice: voice,
                ),
              ),
            ),
          ),
        );
        VoiceBarsPainter bars() =>
            t
                    .widget<CustomPaint>(
                      find.descendant(
                        of: find.byKey(const Key('assist.voice.bars')),
                        matching: find.byType(CustomPaint),
                      ),
                    )
                    .painter!
                as VoiceBarsPainter;

        final levels = [for (var i = 0; i < 60; i++) i / 60];
        await t.pumpWidget(
          pill(
            PillListening(
              levels: levels,
              elapsed: const Duration(milliseconds: 4200),
            ),
            AssistAction.listening,
          ),
        );
        expect(find.text('Listening…'), findsOneWidget);
        expect(find.text('0:04'), findsOneWidget);
        expect(bars().lift, 1);
        expect(bars().levels, levels);
        await t.tap(find.byKey(const Key('assist.action.listening')));
        expect(taps, 1);

        await t.pumpWidget(
          pill(
            PillTranscribing(
              levels: levels,
              elapsed: const Duration(milliseconds: 4200),
            ),
            AssistAction.transcribing,
          ),
        );
        await t.pumpAndSettle();
        expect(find.text('Transcribing…'), findsOneWidget);
        expect(bars().lift, 0);
        await t.tap(find.byKey(const Key('assist.action.transcribing')));
        expect(taps, 1);
        expect(field(), findsNothing);
      });

      testWidgets('a new call while it listens: the recording is dropped and '
          'the new call starts clean', (t) async {
        final voice = FakeVoice();
        await open(t, revision: 30, voice: voice);
        await t.tap(disc('mic'));
        await t.pump();
        window.show();
        await t.pumpAndSettle();
        expect(voice.cancels, 1);
        expect(disc('mic'), findsOneWidget);
        expect(field(), findsOneWidget);
      });

      group('reading aloud (V3c)', () {
        /// What `POST /tts/prepare` and `POST /tts` were asked.
        late List<String> prepared;
        late List<String> spoken;

        /// The computer cuts every answer into [segments] and speaks each in
        /// 0.1 s (24 kHz) – from segment [busyFrom] on it is busy (503).
        void voiceOn(TestEnv env, List<String> segments, {int? busyFrom}) {
          prepared = [];
          spoken = [];
          env.server
            ..on('POST', '/api/v1/tts/prepare', (r) {
              prepared.add((r.data as Map<String, Object?>)['text']! as String);
              return FakeReply(200, {'segments': segments, 'cut': false});
            })
            ..on('POST', '/api/v1/tts', (r) {
              final text = (r.data as Map<String, Object?>)['text']! as String;
              spoken.add(text);
              final i = segments.indexOf(text);
              if (busyFrom != null && i >= busyFrom) {
                return FakeReply(503, FakeServer.detail('tts_busy'));
              }
              return FakeReply(200, wavOf(Uint8List(4800), rate: 24000));
            });
        }

        /// Requests, answers and frames of a reading step go through.
        Future<void> hear(WidgetTester t) async {
          for (var i = 0; i < 40; i++) {
            await t.pump(const Duration(milliseconds: 10));
          }
        }

        /// Reading: the meta line's button is Stop reading – there is no
        /// row under the answer (12-04).
        Finder reading() => find.byTooltip('Stop reading');

        /// The server makes the chat of [question] (`cm_1`) and its run
        /// ends with [answer] (message 10).
        Future<void> answerIn(
          WidgetTester t,
          TestEnv env,
          String question,
          String answer,
        ) async {
          await serverMakes(env, 'c_q', question);
          await t.pumpAndSettle();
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
                  answer,
                  conversationId: 'c_q',
                  runId: 'r_q',
                ),
              );
          await hear(t);
        }

        /// A spoken question goes after 1 s, and [answer] comes back.
        Future<void> spokenAnswer(
          WidgetTester t,
          TestEnv env,
          FakeVoice voice,
          String answer,
        ) async {
          stt(env, [said('Mennyi a vízállás?')]);
          await t.tap(disc('mic'));
          await t.pump();
          voice.question();
          await t.pump();
          await settle(t);
          await t.pump(const Duration(seconds: 1));
          await t.pumpAndSettle();
          expect(fake.calls, ['send Mennyi a vízállás? null']);
          await answerIn(t, env, 'Mennyi a vízállás?', answer);
        }

        String? speakAsked(TestEnv env) => env.server.requests
            .lastWhere((r) => r.uri.path == '/api/v1/stt')
            .uri
            .queryParameters['speak'];

        testWidgets('the answer to a spoken question is read with the '
            "computer's voice: the segments in order, the next one fetched "
            "while one plays; the meta line's button is Stop meanwhile, no "
            'row under the answer; the recording already woke the voice', (
          t,
        ) async {
          final voice = FakeVoice();
          final speech = FakeSpeech(hold: true);
          final env = await open(
            t,
            revision: 31,
            tts: true,
            voice: voice,
            speech: speech,
          );
          voiceOn(env, ['Első mondat.', 'Második mondat.']);
          await spokenAnswer(t, env, voice, 'A vízállás **118 cm**.');
          expect(speakAsked(env), '1');
          expect(prepared, ['A vízállás **118 cm**.']);
          expect(spoken, ['Első mondat.', 'Második mondat.']);
          expect(speech.log, ['begin', 'write 4800@24000']);
          expect(reading(), findsOneWidget);
          expect(find.byKey(const Key('assist.reading')), findsNothing);
          expect(find.text('Reading aloud'), findsNothing);

          speech.finish();
          await hear(t);
          expect(speech.log, hasLength(3));
          expect(speech.log.last, 'write 4800@24000');
          speech.finish();
          await hear(t);
          expect(speech.log.last, 'drain');
          speech.finish();
          await hear(t);
          expect(speech.log.last, 'end');
          expect(reading(), findsNothing);
          expect(find.byTooltip('Read aloud'), findsOneWidget);
          // read by itself once
          await t.pump(const Duration(seconds: 1));
          expect(speech.log.where((l) => l == 'begin'), hasLength(1));
          expect(t.takeException(), isNull);
        });

        testWidgets('a typed question stays quiet; its meta line reads it; '
            'the button again silences it', (t) async {
          final speech = FakeSpeech(hold: true);
          final env = await open(t, revision: 31, tts: true, speech: speech);
          voiceOn(env, ['Egy.', 'Kettő.']);
          await ask(t, 'mennyi?');
          await answerIn(t, env, 'mennyi?', 'Sok.');
          expect(speech.log, isEmpty);
          expect(reading(), findsNothing);

          await t.tap(find.byKey(const Key('assist.read')));
          await hear(t);
          expect(speech.log, ['begin', 'write 4800@24000']);
          expect(reading(), findsOneWidget);
          await t.tap(find.byKey(const Key('assist.read')));
          await hear(t);
          expect(speech.log.sublist(2), ['stop', 'end']);
          expect(reading(), findsNothing);

          await t.tap(find.byKey(const Key('assist.read')));
          await hear(t);
          expect(reading(), findsOneWidget);
          await t.tap(find.byKey(const Key('assist.read')));
          await hear(t);
          expect(reading(), findsNothing);
          expect(speech.log.where((l) => l == 'stop'), hasLength(2));
          expect(t.takeException(), isNull);
        });

        testWidgets('the computer is busy halfway: what was written is heard, '
            "then the phone's own voice reads the rest (nothing says so)", (
          t,
        ) async {
          final speech = FakeSpeech(hold: true);
          final env = await open(t, revision: 31, tts: true, speech: speech);
          voiceOn(env, ['Egy.', 'Kettő.', 'Három.'], busyFrom: 1);
          await ask(t, 'x');
          await answerIn(t, env, 'x', 'Egy. Kettő. Három.');
          await t.tap(find.byKey(const Key('assist.read')));
          await hear(t);
          expect(speech.log, ['begin', 'write 4800@24000']);
          expect(reading(), findsOneWidget);
          speech.finish();
          await hear(t);
          expect(speech.log.last, 'drain');
          speech.finish();
          await hear(t);
          expect(speech.log.last, 'say Kettő.');
          expect(reading(), findsOneWidget);
          expect(find.textContaining('phone voice'), findsNothing);
          speech.finish();
          await hear(t);
          expect(speech.log.last, 'say Három.');
          speech.finish();
          await hear(t);
          expect(speech.log.last, 'end');
          // busy once: not asked again
          expect(spoken, ['Egy.', 'Kettő.']);
          expect(reading(), findsNothing);
        });

        testWidgets("an older server (API 30): the phone's voice reads the "
            "app's own segments, nothing asks the computer to speak", (
          t,
        ) async {
          final voice = FakeVoice();
          final speech = FakeSpeech();
          final env = await open(t, revision: 30, voice: voice, speech: speech);
          voiceOn(env, ['never']);
          await spokenAnswer(t, env, voice, 'Első mondat. Második mondat.');
          expect(speakAsked(env), isNull);
          expect(prepared, isEmpty);
          expect(spoken, isEmpty);
          expect(speech.said, ['Első mondat.', 'Második mondat.']);
          expect(speech.log.last, 'end');
        });

        testWidgets('Read answers aloud off: the answer to a spoken question '
            'stays quiet and the recording does not wake the voice', (t) async {
          final voice = FakeVoice();
          final speech = FakeSpeech();
          final env = await open(
            t,
            revision: 31,
            tts: true,
            voice: voice,
            speech: speech,
            assistant: FakeAssistant(
              current: const AssistantSettings(
                isDefault: true,
                readAloud: false,
              ),
            ),
          );
          voiceOn(env, ['Egy.']);
          await spokenAnswer(t, env, voice, 'Egy.');
          expect(speakAsked(env), isNull);
          expect(speech.log, isEmpty);
          expect(find.byKey(const Key('assist.read')), findsOneWidget);
        });

        testWidgets('the microphone silences the reading and listens; a '
            'tap on the scrim silences it too', (t) async {
          final voice = FakeVoice();
          final speech = FakeSpeech(hold: true);
          final env = await open(
            t,
            revision: 31,
            tts: true,
            voice: voice,
            speech: speech,
          );
          voiceOn(env, ['Egy.', 'Kettő.']);
          await spokenAnswer(t, env, voice, 'Egy. Kettő.');
          expect(reading(), findsOneWidget);
          await t.tap(disc('mic'));
          await hear(t);
          expect(speech.log, contains('stop'));
          expect(reading(), findsNothing);
          expect(voice.starts, hasLength(2));
          expect(voice.recording, isTrue);
          voice
            ..silence(5)
            ..speak(8);
          await t.pump();
          await t.tap(disc('listening'));
          await settle(t);
          await t.tap(find.byKey(const Key('assist.voice.undo')));
          await t.pump();

          await t.tap(find.byKey(const Key('assist.read')));
          await hear(t);
          expect(reading(), findsOneWidget);
          await t.tapAt(const Offset(224, 120));
          await hear(t);
          expect(speech.log.where((l) => l == 'stop'), hasLength(2));
        });

        testWidgets('no voice anywhere: a note says so', (t) async {
          final voice = FakeVoice();
          final speech = FakeSpeech()..phone = SayResult.unavailable;
          final env = await open(
            t,
            revision: 31,
            tts: false,
            voice: voice,
            speech: speech,
          );
          voiceOn(env, ['Egy.']);
          await spokenAnswer(t, env, voice, 'Egy.');
          expect(speakAsked(env), isNull);
          expect(spoken, isEmpty);
          expect(
            find.text(
              "Can't read aloud - the computer's voice is off and the phone "
              'has no Hungarian voice.',
            ),
            findsOneWidget,
          );
          expect(reading(), findsNothing);
        });
      });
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

    testWidgets('a working run: the turning dots with its word and time '
        'under all of it, to its end; no line under a running step', (t) async {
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
              status: 'running',
              startedAt: Value(
                DateTime.now().toUtc().subtract(const Duration(seconds: 65)),
              ),
            ),
          );
      await db
          .into(db.toolSteps)
          .insert(
            ToolStepsCompanion.insert(
              id: const Value(41),
              runId: 'r_q',
              tool: 'terminal',
              status: 'running',
              preview: const Value('nvidia-smi'),
            ),
          );
      await db
          .into(db.messages)
          .insert(
            message(
              10,
              'assistant',
              'Reading the sensors.',
              conversationId: 'c_q',
              runId: 'r_q',
              status: 'streaming',
            ),
          );
      // the dots turn while the run goes: no settling here
      for (var i = 0; i < 10; i++) {
        await t.pump(const Duration(milliseconds: 100));
      }
      final pulse = find.byKey(const Key('assist.pulse'));
      expect(pulse, findsOneWidget);
      expect(find.byType(LinearProgressIndicator), findsNothing);
      expect(find.textContaining('waiting for the agent'), findsNothing);
      expect(
        [
          'Delving',
          'Digging in',
          'Pondering',
          'Mulling it over',
          'Connecting the dots',
          'Tinkering',
          'Brewing',
        ],
        contains(t.widget<Text>(find.byKey(const Key('run.pulse.label'))).data),
      );
      expect(
        t.widget<Text>(find.byKey(const Key('run.pulse.clock'))).data,
        matches(RegExp(r'^1m 0[5-9]s$')),
      );
      // the last part of the run, under the text
      expect(
        t.getTopLeft(pulse).dy,
        greaterThan(
          t.getTopLeft(find.textContaining('Reading the sensors.')).dy,
        ),
      );

      await (db.update(db.runs)..where((r) => r.runId.equals('r_q'))).write(
        const RunsCompanion(status: Value('completed')),
      );
      await (db.update(db.messages)..where((m) => m.id.equals(10))).write(
        const MessagesCompanion(
          content: Value('71 °C.'),
          status: Value('final'),
        ),
      );
      await t.pumpAndSettle();
      expect(pulse, findsNothing);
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

    testWidgets('no connection: after a moment a note; the field still takes '
        'text (J6)', (t) async {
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
      // J6: the field still takes text (Send held saves a note)
      expect(t.widget<TextField>(field()).enabled, isTrue);
    });

    testWidgets('it opens once the window shows its first frame: a disc at '
        'the power button jumps on an arc to the pill\'s left end, the pill '
        'opens rightwards out of it, the dim spreads from the button', (
      t,
    ) async {
      await open(t, display: false);
      Finder disc() => find.byKey(const Key('assist.disc'));
      double pillOpacity() => t
          .widget<Opacity>(
            find.ancestor(of: pillBody(), matching: find.byType(Opacity)).first,
          )
          .opacity;
      const size = Size(448, 998);
      final button = DelveAssistant.powerButton(size, 0);
      final start = DelveAssistant.discStart(size, 0);
      final inset = MediaQuery.of(t.element(pillBody())).viewPadding.bottom;
      final target = Offset(
        DelveAssistant.sideMargin + DelveAssistant.pillHeight / 2,
        998 - inset - DelveAssistant.sideMargin - DelveAssistant.pillHeight / 2,
      );
      // nothing shows while Android brings the window in
      await t.pump(const Duration(milliseconds: 200));
      expect(disc(), findsNothing);
      expect(pillOpacity(), 0);
      expect(scrim(t).alpha, 0);

      window.displayed();
      await t.pump();
      await t.pump(const Duration(milliseconds: 100));
      // it grows at the power button, a third of it on the screen
      expect(button.dx, 448);
      expect(t.getCenter(disc()).dx, closeTo(start.dx, 0.5));
      expect(t.getCenter(disc()).dy, closeTo(button.dy, 0.5));
      expect(start.dx, closeTo(448 + DelveAssistant.pillHeight / 6, 1e-9));
      expect(t.getSize(disc()).width, lessThan(DelveAssistant.pillHeight));
      expect(pillOpacity(), 0);
      var s = scrim(t);
      expect(s.alpha, greaterThan(0));
      expect(s.origin, button);
      expect(s.radius, lessThan(200));

      // jumped: off the edge, a little bigger
      await t.pump(const Duration(milliseconds: 100));
      expect(t.getCenter(disc()).dx, lessThan(start.dx - 50));
      expect(t.getSize(disc()).width, greaterThan(DelveAssistant.pillHeight));

      // on the way, bent above the straight line
      await t.pump(const Duration(milliseconds: 80));
      final mid = t.getCenter(disc());
      expect(mid.dx, inExclusiveRange(target.dx, start.dx));
      expect(mid.dy, inExclusiveRange(start.dy, target.dy));
      final chord =
          start.dy +
          (start.dx - mid.dx) / (start.dx - target.dx) * (target.dy - start.dy);
      expect(mid.dy, lessThan(chord - 50));
      // the dim's front has come with it
      s = scrim(t);
      expect(
        s.radius - DelveAssistant.scrimFeather / 2,
        greaterThan((mid - button).distance),
      );

      // landed: the pill opens rightwards out of it
      await t.pump(const Duration(milliseconds: 150));
      expect(disc(), findsNothing);
      expect(pillOpacity(), 1);
      final full = 448 - 2 * DelveAssistant.sideMargin;
      final opening = t.getSize(pillBody()).width;
      expect(opening, greaterThan(DelveAssistant.pillHeight));
      expect(opening, lessThan(full));
      // its left end where the disc is (still bouncing a little)
      expect(
        t.getTopLeft(pillBody()).dx,
        closeTo(DelveAssistant.sideMargin, 12),
      );

      await t.pumpAndSettle();
      expect(t.getSize(pillBody()).width, full);
      expect(t.getTopLeft(pillBody()).dx, DelveAssistant.sideMargin);
      expect(
        t.getBottomLeft(pillBody()).dy,
        998 - inset - DelveAssistant.sideMargin,
      );
      s = scrim(t);
      expect(s.radius, double.infinity);
      expect(s.alpha, DelveAssistant.scrimOpacity);
      // a second first frame (after a picker) does not open it again
      window.displayed();
      await t.pump();
      expect(disc(), findsNothing);
      expect(t.getSize(pillBody()).width, full);
    });

    testWidgets('extended, the handle stays even when all of the answer '
        'fits there, and brings the card back to 65 %', (t) async {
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
              answer(60),
              conversationId: 'c_q',
              runId: 'r_q',
            ),
          );
      await t.pumpAndSettle();
      final card = find.byKey(const Key('assist.card'));
      final handle = find.byKey(const Key('assist.handle'));
      final at65 = t.getSize(card).height;
      await t.timedDrag(
        handle,
        const Offset(0, -400),
        const Duration(milliseconds: 300),
      );
      await t.pumpAndSettle();
      final atTop = t.getSize(card).height;
      expect(atTop, greaterThan(at65 + 100));

      ScrollPosition scroll() => t
          .state<ScrollableState>(
            find
                .descendant(
                  of: find.byKey(const Key('assist.card.scroll')),
                  matching: find.byType(Scrollable),
                )
                .first,
          )
          .position;
      // fewer lines until all of the answer fits the extended card
      var lines = 60;
      while (scroll().maxScrollExtent > 0.5 && lines > 1) {
        lines--;
        await (db.update(db.messages)..where((m) => m.id.equals(10))).write(
          MessagesCompanion(content: Value(answer(lines))),
        );
        await t.pumpAndSettle();
      }
      expect(scroll().maxScrollExtent, lessThanOrEqualTo(0.5));
      // taller than the card at 65 %: it still fits only extended
      expect(t.getSize(card).height, greaterThan(at65 + 1));
      expect(handle, findsOneWidget);

      await t.timedDrag(
        handle,
        Offset(0, (atTop - at65) * 0.75),
        const Duration(milliseconds: 500),
      );
      await t.pumpAndSettle();
      expect(t.getSize(card).height, closeTo(at65, 1));
      expect(handle, findsOneWidget);
      expect(window.closed, 0);
    });

    testWidgets('no first frame reported: it opens anyway', (t) async {
      await open(t, display: false);
      await t.pump(DelveAssistant.openFallback);
      await t.pumpAndSettle();
      expect(t.getSize(pillBody()).width, 448 - 2 * DelveAssistant.sideMargin);
      expect(scrim(t).radius, double.infinity);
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

    group('J6: hold Send to save a note', () {
      const lola = '0190e1a2-0000-7000-8000-00000000000a';
      const shop = '0190e1a2-0000-7000-8000-00000000000b';
      const snapshot = FolderSnapshot([
        FolderPill(
          id: kDefaultNoteFolderId,
          name: 'Notes',
          kind: NoteKind.notes,
          isDefault: true,
        ),
        FolderPill(id: lola, name: 'Lola', kind: NoteKind.notes),
        FolderPill(id: shop, name: 'Bevásárló', kind: NoteKind.checklist),
      ]);

      Finder send() => find.byKey(const Key('assist.action.send'));
      Finder folder(String id) => find.byKey(ValueKey('assist.folder.$id'));
      String text(WidgetTester t) =>
          t.widget<TextField>(field()).controller!.text;

      /// Real time past the haptics' gap (a second one within it is
      /// dropped).
      Future<void> gap(WidgetTester t) =>
          t.runAsync(() => Future<void>.delayed(Haptics.minGap * 2));

      /// Types [words], holds Send until it fires and the pills are out.
      Future<TestGesture> hold(
        WidgetTester t,
        TestEnv env,
        String words,
      ) async {
        await t.enterText(field(), words);
        await t.pumpAndSettle();
        await gap(t);
        env.haptics.played.clear();
        final g = await t.startGesture(t.getCenter(send()));
        await t.pump(const Duration(milliseconds: 150));
        expect(env.haptics.names, ['slowRise 0.35']); // charge
        await gap(t);
        await t.pump(const Duration(milliseconds: 350));
        await t.pump();
        expect(env.haptics.names.last, 'click 1.00'); // fire
        await t.pump(const Duration(milliseconds: 500));
        return g;
      }

      testWidgets('the folders come out over the pill, the default one '
          'nearest; let go on one: saved there, the card; Undo puts the '
          'text back', (t) async {
        final env = await open(t, folders: snapshot);
        final g = await hold(t, env, 'tej, vaj');
        // the disc shows the note glyph; the pills in one column above it
        expect(find.byKey(const Key('assist.action.send')), findsOneWidget);
        final pill = t.getRect(pillBody());
        final notes = t.getRect(folder(kDefaultNoteFolderId));
        final l = t.getRect(folder(lola));
        expect(notes.bottom, closeTo(pill.top - DelveAssistant.folderGap, 1));
        expect(l.bottom, closeTo(notes.bottom - DelveAssistant.folderPitch, 1));
        final disc = t.getRect(send());
        expect(notes.right, closeTo(disc.right, 1));
        expect(l.right, closeTo(disc.right, 1));
        expect(folder(shop), findsOneWidget);
        // on Lola: a tick
        await gap(t);
        await g.moveTo(l.center);
        await t.pump();
        expect(env.haptics.names.last, 'tick 0.80');
        await gap(t);
        await g.up();
        await t.pumpAndSettle();
        final saved = env.notesMailbox.notes.values.single;
        expect(saved.folderId, lola);
        expect(saved.title, isEmpty);
        expect(saved.body, 'tej, vaj');
        expect(saved.sent, isFalse);
        expect(env.haptics.names.last, 'click 0.50 + click 1.00'); // confirm
        expect(text(t), isEmpty);
        expect(find.byKey(const Key('assist.action.mic')), findsOneWidget);
        expect(folder(lola), findsNothing);
        expect(find.text('Saved to Lola'), findsOneWidget);
        // the card in a row of its own, 10 above the pill, as wide as it
        // (J6b); the pill stays
        final card = t.getRect(find.byKey(const Key('assist.saved')));
        expect(card.bottom, closeTo(pill.top - DelveAssistant.gap, 1));
        expect(card.left, closeTo(pill.left, 1));
        expect(card.right, closeTo(pill.right, 1));
        expect(t.getRect(pillBody()), pill);
        await t.tap(find.byKey(const Key('assist.saved.undo')));
        await t.pumpAndSettle();
        expect(env.notesMailbox.notes, isEmpty);
        expect(text(t), 'tej, vaj');
        expect(find.byKey(const Key('assist.saved')), findsNothing);
      });

      // N1152 (DS 38 (e))
      testWidgets('the text flies into its pill: smaller, fading, the field '
          'already empty and the pill still lit; then the pills go back and '
          'the card comes', (t) async {
        final env = await open(t, folders: snapshot);
        final g = await hold(t, env, 'tej, vaj');
        final l = t.getRect(folder(lola));
        final from = t.getRect(find.text('tej, vaj'));
        await g.moveTo(l.center);
        await t.pump();
        await g.up();
        await t.pump();
        await t.pump();
        expect(find.byKey(const Key('assist.flight')), findsOneWidget);
        expect(text(t), isEmpty);
        await t.pump(DelveAssistant.flyIn ~/ 2);
        // half way: between the field and Lola, smaller; the pills still out
        final mid = t.getRect(find.text('tej, vaj'));
        expect(mid.center.dy, lessThan(from.center.dy));
        expect(mid.center.dy, greaterThan(l.center.dy));
        expect(mid.height, lessThan(from.height));
        expect(folder(lola), findsOneWidget);
        expect(find.byKey(const Key('assist.saved')), findsNothing);
        expect(env.notesMailbox.notes.values.single.folderId, lola);
        await t.pumpAndSettle();
        expect(find.byKey(const Key('assist.flight')), findsNothing);
        expect(find.text('tej, vaj'), findsNothing);
        expect(folder(lola), findsNothing);
        expect(find.text('Saved to Lola'), findsOneWidget);
        expect(find.byKey(const Key('assist.action.mic')), findsOneWidget);
      });

      // J6b (Ákos 12-13): over the chips it covered the Screen chip
      testWidgets('with the Screen chip there, the card stands in a row of '
          'its own above the chips; the chips and the pill stay', (t) async {
        window.nextScreen = AssistScreen(
          state: 'ok',
          package: 'org.mozilla.firefox',
          app: 'Firefox',
          text: 'ASUS Dual RTX 3060 12 GB',
          jpeg: png,
        );
        final env = await open(t, folders: snapshot);
        Finder chip() => find.byKey(const Key('assist.screen'));
        expect(chip(), findsOneWidget);
        final at = t.getRect(chip());
        final pill = t.getRect(pillBody());
        final g = await hold(t, env, 'kenyér');
        await g.up();
        await t.pumpAndSettle();
        final card = t.getRect(find.byKey(const Key('assist.saved')));
        expect(card.bottom, closeTo(at.top - DelveAssistant.gap, 1));
        expect(card.left, closeTo(pill.left, 1));
        expect(card.right, closeTo(pill.right, 1));
        expect(card.overlaps(at), isFalse);
        expect(t.getRect(chip()), at);
        expect(t.getRect(pillBody()), pill);
        // its time over: the row closes, nothing else moved
        await t.pump(DelveAssistant.savedFor);
        await t.pumpAndSettle();
        expect(find.byKey(const Key('assist.saved')), findsNothing);
        expect(t.getRect(chip()), at);
        expect(t.getRect(pillBody()), pill);
      });

      testWidgets('let go on the disc: the default folder; in a checklist '
          'folder a task – its first line the title; Open opens the note', (
        t,
      ) async {
        final env = await open(t, folders: snapshot);
        final g = await hold(t, env, 'kenyér');
        await g.up();
        await t.pumpAndSettle();
        expect(
          env.notesMailbox.notes.values.single.folderId,
          kDefaultNoteFolderId,
        );
        expect(find.text('Saved to Notes'), findsOneWidget);

        final g2 = await hold(t, env, 'csavar\n10 db, M6');
        await g2.moveTo(t.getCenter(folder(shop)));
        await t.pump();
        await g2.up();
        await t.pumpAndSettle();
        final task = env.notesMailbox.notes.values.firstWhere(
          (n) => n.folderId == shop,
        );
        expect(task.title, 'csavar');
        expect(task.body, '10 db, M6');
        expect(find.text('Saved to Bevásárló'), findsOneWidget);
        await t.tap(find.byKey(const Key('assist.saved.open')));
        await t.pump();
        expect(window.opened, [Routes.note(task.id)]);
        // the main app takes it from the mailbox
        expect(env.notesMailbox.notes.containsKey(task.id), isTrue);
      });

      testWidgets('let go anywhere else: cancelled – nothing saved, the '
          'text stays, Send again', (t) async {
        final env = await open(t, folders: snapshot);
        final g = await hold(t, env, 'maradjon');
        await g.moveTo(const Offset(40, 300));
        await t.pump();
        await g.up();
        await t.pumpAndSettle();
        expect(env.notesMailbox.notes, isEmpty);
        expect(text(t), 'maradjon');
        expect(send(), findsOneWidget);
        expect(folder(lola), findsNothing);
        expect(env.haptics.cancels, greaterThan(0));
        expect(fake.calls, isEmpty);
      });

      testWidgets('let go before it fires: a tap still sends (the charge '
          'stopped); without the main app\'s file the default folder alone', (
        t,
      ) async {
        final env = await open(t);
        await t.enterText(field(), 'gyors');
        await t.pumpAndSettle();
        final g = await t.startGesture(t.getCenter(send()));
        await t.pump(const Duration(milliseconds: 200));
        await g.up();
        await t.pumpAndSettle();
        expect(env.haptics.cancels, greaterThan(0));
        expect(fake.calls, ['send gyors null']);
        expect(env.notesMailbox.notes, isEmpty);

        final h = await hold(t, env, 'egy jegyzet');
        expect(folder(kDefaultNoteFolderId), findsOneWidget);
        expect(find.byType(AssistFolderPills), findsOneWidget);
        await h.up();
        await t.pumpAndSettle();
        expect(
          env.notesMailbox.notes.values.single.folderId,
          kDefaultNoteFolderId,
        );
      });

      testWidgets('with the socket up the server gets the note once its card '
          'has gone; the mailbox then says so', (t) async {
        final env = await open(t, status: liveStatus, folders: snapshot);
        env.server.json('POST', '/api/v1/notes', {
          'id': '0190e1a2-0000-7000-8000-0000000000ff',
          'folder_id': kDefaultNoteFolderId,
          'title': '',
          'body': 'x',
          'rev': 1,
        });
        final g = await hold(t, env, 'a szerverre is');
        await g.up();
        await t.pumpAndSettle();
        bool posted() => env.server.requests.any(
          (r) => r.method == 'POST' && r.path.endsWith('/api/v1/notes'),
        );
        expect(posted(), isFalse); // the Undo is still open
        await t.pump(DelveAssistant.savedFor);
        await t.pumpAndSettle();
        await t.runAsync(() => Future<void>.delayed(Duration.zero));
        await t.pumpAndSettle();
        expect(find.byKey(const Key('assist.saved')), findsNothing);
        expect(posted(), isTrue);
        final note = env.notesMailbox.notes.values.single;
        expect(note.sent, isTrue);
        expect(note.body, 'a szerverre is');
      });

      testWidgets('no connection: Send shakes the disc and says to hold it; '
          'holding saves a note', (t) async {
        final env = await open(
          t,
          status: const ConnectionStatus(phase: ConnectionPhase.backoff),
          folders: snapshot,
        );
        await t.pump(const Duration(seconds: 3));
        await t.pumpAndSettle();
        await t.enterText(field(), 'offline');
        await t.pumpAndSettle();
        await gap(t);
        env.haptics.played.clear();
        await t.tap(send());
        await t.pump();
        expect(fake.calls, isEmpty);
        expect(env.haptics.names, ['click 1.00 + lowTick 0.50']); // reject
        expect(find.byKey(const Key('assist.offlineHint')), findsOneWidget);
        expect(
          find.text('The computer is off – hold Send to save it as a note'),
          findsOneWidget,
        );
        // the disc shakes (an eighth of the way: a swing's top)
        await t.pump(const Duration(milliseconds: 30));
        final shaken = t.getRect(send()).left;
        await t.pumpAndSettle();
        expect(shaken, isNot(closeTo(t.getRect(send()).left, 0.5)));
        expect(text(t), 'offline');
        // the microphone, + and Thinking need the computer; holding does not
        final g = await hold(t, env, 'offline');
        await g.up();
        await t.pumpAndSettle();
        expect(env.notesMailbox.notes.values.single.body, 'offline');
        await t.pump(DelveAssistant.offlineHint);
        await t.pumpAndSettle();
        expect(find.byKey(const Key('assist.offlineHint')), findsNothing);
        await t.pump(DelveAssistant.savedFor);
        await t.pumpAndSettle();
        expect(env.server.requests.where((r) => r.method == 'POST'), isEmpty);
      });

      test('a note from outside: its page (the saved card\'s Open), else a '
          'chat', () {
        const id = '0190e1a2-0000-7000-8000-0000000000aa';
        expect(launchedNote(Routes.note(id), notes: Routes.notes), id);
        expect(launchedNote('c_42', notes: Routes.notes), isNull);
        expect(
          launchedNote('${Routes.notes}/trash', notes: Routes.notes),
          isNull,
        );
      });
    });
  });
}

const liveStatus = ConnectionStatus(phase: ConnectionPhase.live);
