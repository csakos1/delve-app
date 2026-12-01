import 'dart:io';

import 'package:delve/app/launch.dart';
import 'package:delve/data/db/database.dart';
import 'package:delve/data/db/store.dart';
import 'package:delve/quick/quick_app.dart';
import 'package:delve/quick/region.dart';
import 'package:delve/ui/desktop/intake.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'attachments_test.dart'
    show FakeAttachmentApi, FakePicker, FakePrep, png;
import 'chat_screen_test.dart'
    show FakeChatActions, conversation, liveStatus, message;
import 'support/fake_server.dart';
import 'support/harness.dart';

/// The window's heights as Quick ask asked for them, its hide and show, and
/// the runner's calls ([region], [focusOut]).
class FakeQuickWindow implements QuickWindow {
  final heights = <double>[];
  final events = <String>[];
  void Function()? _onRegion;
  void Function()? _onFocusOut;

  @override
  Future<double> maxHeight() async => 600;

  @override
  void resize(double height) => heights.add(height);

  @override
  Future<void> hide() async => events.add('hide');

  @override
  Future<void> show() async => events.add('show');

  @override
  void listen({
    required void Function() onRegion,
    required void Function() onFocusOut,
  }) {
    _onRegion = onRegion;
    _onFocusOut = onFocusOut;
  }

  void region() => _onRegion!();

  void focusOut() => _onFocusOut!();
}

Future<void> _dropEvent(WidgetTester t, String method, Object? args) async {
  await t.binding.defaultBinaryMessenger.handlePlatformMessage(
    'desktop_drop',
    const StandardMethodCodec().encodeMethodCall(MethodCall(method, args)),
    (_) {},
  );
  await t.pump();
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
    expect(isRegionLaunch(['--quick', '--region']), isTrue);
    expect(isRegionLaunch(['--quick']), isFalse);
    expect(isRegionLaunch(['--region']), isFalse);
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

    late FakeAttachmentApi api;
    setUp(() => api = FakeAttachmentApi());

    Future<TestEnv> open(
      WidgetTester t, {
      bool paired = true,
      bool attach = false,
      bool region = false,
      void Function(TestEnv env)? before,
    }) async {
      final env = TestEnv(
        credentials: paired ? pairedCredentials() : null,
        actions: fake,
        status: attach ? liveStatus : null,
        attachments: attach
            ? AttachmentFakes(api: api, picker: FakePicker(), prep: FakePrep())
            : null,
      );
      fake.db = env.db;
      addTearDown(env.dispose);
      before?.call(env);
      // the window as the runner sizes it: the palette's width
      setWindowSize(t, const Size(660, 600));
      await t.pumpWidget(
        env.app(
          QuickApp(
            onClose: () => closed++,
            onContinue: (id) async => continued.add(id),
            window: window,
            startWithRegion: region,
            focusGrace: Duration.zero,
          ),
        ),
      );
      await t.pumpAndSettle();
      return env;
    }

    Future<void> ctrlV(WidgetTester t) async {
      await t.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
      await t.sendKeyEvent(LogicalKeyboardKey.keyV);
      await t.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
      await t.pumpAndSettle();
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

    // --- Ú2b: attachments ----------------------------------------------------

    testWidgets('Ctrl+V attaches an image under the field; Enter sends it '
        'with the question; text still pastes', (t) async {
      final env = await open(t, attach: true);
      final before = window.heights.last;
      env.pasteboard.next = PasteImage(png, 'image/png');
      await ctrlV(t);
      expect(env.pasteboard.reads, 1);
      expect(api.uploads.single.$1, 'image');
      expect(find.byKey(const Key('composer.attachments')), findsOneWidget);
      expect(find.textContaining('pasted-'), findsOneWidget);
      // the window grows with the chip, still only the field above it
      expect(window.heights.last, greaterThan(before));
      expect(find.byKey(const Key('quick.list')), findsNothing);

      // text: the field pastes it as before
      final messenger = t.binding.defaultBinaryMessenger;
      messenger.setMockMethodCallHandler(
        SystemChannels.platform,
        (call) async => switch (call.method) {
          'Clipboard.getData' => <String, Object?>{'text': 'what is this?'},
          'Clipboard.hasStrings' => <String, Object?>{'value': true},
          _ => null,
        },
      );
      addTearDown(
        () => messenger.setMockMethodCallHandler(SystemChannels.platform, null),
      );
      env.pasteboard.next = const PasteText();
      await ctrlV(t);
      expect(env.pasteboard.reads, 2);
      expect(find.text('what is this?'), findsOneWidget);
      expect(api.uploads, hasLength(1));

      await t.sendKeyEvent(LogicalKeyboardKey.enter);
      await t.pumpAndSettle();
      expect(fake.calls, ['send what is this? null [att_1]']);
      expect(find.byKey(const Key('composer.attachments')), findsNothing);
    });

    testWidgets('Region: the window hides, the region comes back as an '
        'image; an image alone can be sent', (t) async {
      final env = await open(t, attach: true);
      env.region.next = png;
      await t.tap(find.byKey(const Key('quick.region')));
      await t.pumpAndSettle();
      expect(env.region.captures, 1);
      expect(window.events, ['hide', 'show']);
      expect(find.textContaining('region-'), findsOneWidget);
      expect(api.uploads.single.$1, 'image');
      final field = t.widget<TextField>(find.byKey(const Key('quick.field')));
      expect(field.focusNode!.hasFocus, isTrue);

      await t.sendKeyEvent(LogicalKeyboardKey.enter);
      await t.pumpAndSettle();
      expect(fake.calls, ['send  null [att_1]']);
    });

    testWidgets('Region cancelled from the button: the window comes back, '
        'nothing attached; a failure says so', (t) async {
      final env = await open(t, attach: true);
      await t.tap(find.byKey(const Key('quick.region')));
      await t.pumpAndSettle();
      expect(window.events, ['hide', 'show']);
      expect(find.byKey(const Key('composer.attachments')), findsNothing);
      expect(closed, 0);

      env.region.error = const RegionFailed('slurp: not found');
      await t.tap(find.byKey(const Key('quick.region')));
      await t.pumpAndSettle();
      expect(
        find.text('Could not cut out a region - slurp and grim are needed'),
        findsOneWidget,
      );
      expect(window.events, ['hide', 'show', 'hide', 'show']);
      // the note goes after a while
      await t.pump(const Duration(seconds: 6));
      expect(find.byKey(const Key('quick.note')), findsNothing);
    });

    testWidgets('--quick --region: the region first, then the window with '
        'it', (t) async {
      final env = await open(
        t,
        attach: true,
        region: true,
        before: (env) => env.region.next = png,
      );
      expect(env.region.captures, 1);
      expect(window.events, ['hide', 'show']);
      expect(find.textContaining('region-'), findsOneWidget);
      expect(closed, 0);
    });

    testWidgets('--quick --region cancelled: Quick ask closes without '
        'showing', (t) async {
      final env = await open(t, attach: true, region: true);
      expect(env.region.captures, 1);
      expect(window.events, ['hide']);
      expect(closed, 1);
    });

    testWidgets('a later --quick --region (the runner says region) cuts out '
        'one in the open window', (t) async {
      final env = await open(t, attach: true);
      env.region.next = png;
      window.region();
      await t.pumpAndSettle();
      expect(env.region.captures, 1);
      expect(window.events, ['hide', 'show']);
      expect(find.textContaining('region-'), findsOneWidget);
    });

    testWidgets('a model without image input: the image is left out and the '
        'line says why', (t) async {
      final env = await open(
        t,
        attach: true,
        before: (env) {
          final s = FakeServer.sample('system');
          env.server.json('GET', '/api/v1/system', {
            ...s,
            'llama': {
              ...s['llama']! as Map<String, Object?>,
              'model': 'Qwen3.8-27B abliterated',
              'vision': false,
            },
          });
        },
      );
      env.pasteboard.next = PasteImage(png, 'image/png');
      await ctrlV(t);
      expect(api.uploads, isEmpty);
      expect(find.byKey(const Key('composer.attachments')), findsNothing);
      expect(
        find.text("Qwen3.8-27B abliterated can't read images"),
        findsOneWidget,
      );
    });

    testWidgets('files dropped on the window are attached', (t) async {
      await open(t, attach: true);
      final dir = Directory.systemTemp.createTempSync('delve_quick_drop');
      addTearDown(() => dir.deleteSync(recursive: true));
      final note = File('${dir.path}/note.txt')..writeAsStringSync('x');
      final at = t.getCenter(find.byKey(const Key('quick.field')));
      await _dropEvent(t, 'entered', [at.dx, at.dy]);
      expect(find.text('Drop to attach'), findsOneWidget);
      await _dropEvent(t, 'performOperation', [note.path]);
      expect(find.text('note.txt'), findsOneWidget);
      expect(find.text('Ask the agent'), findsOneWidget);
      // the file is read for real
      for (var i = 0; i < 20 && api.uploads.isEmpty; i++) {
        await t.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 20)),
        );
        await t.pump();
      }
      expect(api.uploads, [('file', 'note.txt', 'text/plain', 1)]);
    });

    testWidgets('losing the focus closes it while nothing was asked, typed '
        'or attached', (t) async {
      await open(t);
      window.focusOut();
      expect(closed, 1);
    });

    testWidgets('losing the focus with a question typed or a chat going: it '
        'stays', (t) async {
      await open(t);
      await t.enterText(find.byKey(const Key('quick.field')), 'half a');
      await t.pump();
      window.focusOut();
      expect(closed, 0);
      await t.sendKeyEvent(LogicalKeyboardKey.enter);
      await t.pumpAndSettle();
      expect(fake.calls, ['send half a null']);
      window.focusOut();
      expect(closed, 0);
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
