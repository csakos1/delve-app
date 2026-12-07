import 'package:delve/app/platform.dart';
import 'package:delve/assist/assist_app.dart';
import 'package:delve/assist/assist_pill.dart';
import 'package:delve/assist/assist_screen.dart';
import 'package:delve/data/db/database.dart';
import 'package:delve/data/db/store.dart';
import 'package:delve/haptics/haptics.dart';
import 'package:delve/haptics/list_edge.dart';
import 'package:delve/l10n/app_localizations.dart';
import 'package:delve/terminal/secrets.dart';
import 'package:delve/terminal/terminal_providers.dart';
import 'package:delve/theme/delve_theme.dart';
import 'package:drift/drift.dart' show Value;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'assist_test.dart' show FakeAssistWindow, liveStatus;
import 'attachments_test.dart'
    show FakeAttachmentApi, FakePicker, FakePrep, png;
import 'chat_screen_test.dart' show FakeChatActions, conversation, message;
import 'support/haptics_fakes.dart';
import 'support/harness.dart';

/// H4b: the assistant answers the hand – the disc's roll, send, Stop,
/// Thinking, a run's end, the pull down, the Screen chip, and the chat's
/// long press on its questions and answers (N990). (The voice's
/// `listenOn` / `listenOff` in assist_test and voice_test.)
void main() {
  /// Real time between two haptics (the 35 ms gap drops a second one).
  Future<void> gap(WidgetTester t) =>
      t.runAsync(() => Future<void>.delayed(Haptics.minGap * 2));

  group('the disc', () {
    late FakeHaptics fake;
    late MemorySecretStore store;
    final controller = TextEditingController();
    final focus = FocusNode();
    tearDownAll(() {
      controller.dispose();
      focus.dispose();
    });

    Widget pill(AssistAction action) => ProviderScope(
      overrides: [
        hapticsPlatformProvider.overrideWithValue(fake),
        terminalStoreProvider.overrideWithValue(store),
        platformCapsProvider.overrideWithValue(PlatformCaps.android),
      ],
      child: MaterialApp(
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
      ),
    );

    testWidgets('it rolls to Send and back with a roll half way; the '
        'microphone and Stop swap in place, silently; with animations off '
        'the cross-fade says it too', (t) async {
      fake = FakeHaptics();
      store = MemorySecretStore();
      await t.pumpWidget(pill(AssistAction.mic));
      await t.pumpAndSettle();
      expect(fake.names, isEmpty);

      await t.pumpWidget(pill(AssistAction.send));
      await t.pump(const Duration(milliseconds: 5));
      expect(fake.names, isEmpty); // not over yet
      await t.pumpAndSettle();
      expect(fake.names, ['lowTick 0.35']);

      await gap(t);
      await t.pumpWidget(pill(AssistAction.mic));
      await t.pumpAndSettle();
      expect(fake.names, ['lowTick 0.35', 'lowTick 0.35']);

      // microphone ↔ Stop: no roll
      await gap(t);
      fake.played.clear();
      await t.pumpWidget(pill(AssistAction.stop));
      await t.pumpAndSettle();
      await t.pumpWidget(pill(AssistAction.mic));
      await t.pumpAndSettle();
      expect(fake.names, isEmpty);

      t.platformDispatcher.accessibilityFeaturesTestValue =
          const FakeAccessibilityFeatures(disableAnimations: true);
      addTearDown(t.platformDispatcher.clearAccessibilityFeaturesTestValue);
      await t.pumpWidget(pill(AssistAction.send));
      await t.pumpAndSettle();
      expect(fake.names, ['lowTick 0.35']);
    });
  });

  group('the surface', () {
    late FakeChatActions actions;
    late FakeAssistWindow window;
    String? copied;

    setUp(() {
      actions = FakeChatActions();
      window = FakeAssistWindow();
      copied = null;
    });

    Finder field() => find.byKey(const Key('assist.field'));
    Finder disc(String name) => find.byKey(Key('assist.action.$name'));
    final menu = find.byKey(const Key('msgPress.menu'));

    Future<TestEnv> open(WidgetTester t, {AttachmentFakes? attachments}) async {
      final env = TestEnv(
        credentials: pairedCredentials(),
        actions: actions,
        status: liveStatus,
        attachments: attachments,
      );
      actions.db = env.db;
      addTearDown(env.dispose);
      // the Pixel 9 Pro XL in portrait
      setWindowSize(t, const Size(448, 998));
      await t.pumpWidget(env.app(AssistApp(window: window)));
      window.displayed();
      await t.pumpAndSettle();
      return env;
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

    /// A question goes; the server makes its chat `c_q` with run `r_q` in
    /// [status] and the answer [answer] (streaming while the run is open).
    Future<void> asked(
      WidgetTester t,
      TestEnv env, {
      String status = 'running',
      String answer = 'Reading the sensors.',
    }) async {
      await t.enterText(field(), 'how hot is it?');
      await t.pump();
      await t.tap(disc('send'));
      await t.pump();
      await t.pump(const Duration(milliseconds: 300));
      final db = env.db;
      await db.putConversation(conversation('c_q', title: null));
      await db
          .into(db.messages)
          .insert(
            message(
              9,
              'user',
              'how hot is it?',
              conversationId: 'c_q',
              clientMsgId: 'cm_1',
              runId: 'r_q',
            ),
          );
      await db.forgetOutbox('cm_1');
      await db
          .into(db.runs)
          .insert(
            RunsCompanion.insert(
              runId: 'r_q',
              conversationId: 'c_q',
              status: status,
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
              status: status == 'running' ? 'streaming' : 'final',
            ),
          );
      // the pulse turns while the run goes: no settling then
      for (var i = 0; i < 10; i++) {
        await t.pump(const Duration(milliseconds: 100));
      }
    }

    /// The run ends as [status]; the answer is [content].
    Future<void> ends(
      WidgetTester t,
      TestEnv env,
      String status, {
      String content = '71 °C.',
    }) async {
      final db = env.db;
      await (db.update(db.runs)..where((r) => r.runId.equals('r_q'))).write(
        RunsCompanion(status: Value(status)),
      );
      await (db.update(db.messages)..where((m) => m.id.equals(10))).write(
        MessagesCompanion(
          content: Value(content),
          status: Value(status == 'completed' ? 'final' : status),
        ),
      );
      await t.pumpAndSettle();
    }

    testWidgets('a typed question: the roll as the first letter comes, send '
        'as it goes; Thinking switches on and off', (t) async {
      final env = await open(t);
      await t.enterText(field(), 'w');
      await t.pumpAndSettle();
      expect(env.haptics.names, ['lowTick 0.35']);

      await gap(t);
      await t.tap(disc('send'));
      await t.pump();
      expect(actions.calls, ['send w null']);
      expect(env.haptics.names, ['lowTick 0.35', 'click 0.60']);
      await t.pumpAndSettle();

      await gap(t);
      env.haptics.played.clear();
      await t.tap(find.byKey(const Key('assist.thinking')));
      await t.pump();
      expect(env.haptics.names, ['click 0.70']);
      await gap(t);
      await t.tap(find.byKey(const Key('assist.thinking')));
      await t.pump();
      expect(env.haptics.names, ['click 0.70', 'lowTick 0.60']);
    });

    testWidgets('a run that ends in sight with its answer: a snap', (t) async {
      final env = await open(t);
      await asked(t, env);
      await gap(t);
      env.haptics.played.clear();
      await ends(t, env, 'completed');
      expect(find.textContaining('71 °C.'), findsOneWidget);
      expect(env.haptics.names, ['lowTick 0.75']);
    });

    testWidgets('a run that fails in sight: a reject', (t) async {
      final env = await open(t);
      await asked(t, env);
      await gap(t);
      env.haptics.played.clear();
      await ends(t, env, 'failed');
      expect(find.byKey(const Key('assist.failed')), findsOneWidget);
      expect(env.haptics.names, ['click 1.00 + lowTick 0.50']);
    });

    testWidgets('Stop on the disc: a stop; its end says nothing more', (
      t,
    ) async {
      final env = await open(t);
      await asked(t, env);
      await gap(t);
      env.haptics.played.clear();
      expect(disc('stop'), findsOneWidget);
      await t.tap(disc('stop'));
      await t.pump();
      expect(actions.calls, contains('stop r_q'));
      expect(env.haptics.names, ['thud 0.70']);
      await gap(t);
      await ends(t, env, 'cancelled');
      expect(env.haptics.names, ['thud 0.70']);
    });

    testWidgets('pulled down: teeth on the way, the line at 96 dp and back '
        'under it; let go short of it, a snap as it springs back', (t) async {
      final env = await open(t);
      final g = await t.startGesture(
        t.getCenter(find.byKey(const Key('assist.add'))),
      );
      // the touch slop first: the drag starts from there
      await g.moveBy(const Offset(0, 24));
      await t.pump(const Duration(milliseconds: 16));
      for (var i = 0; i < 2; i++) {
        await g.moveBy(const Offset(0, 6));
        await t.pump(const Duration(milliseconds: 16));
      }
      // 12 dp: the first tooth, 12 / 96 of the way
      expect(env.haptics.names, ['tick 0.19']);
      for (var i = 0; i < 15; i++) {
        await g.moveBy(const Offset(0, 6));
        await t.pump(const Duration(milliseconds: 16));
      }
      // 102 dp: past the line (it cuts the teeth)
      expect(env.haptics.names.last, 'click 0.80');
      await gap(t);
      await g.moveBy(const Offset(0, -14));
      await t.pump(const Duration(milliseconds: 16));
      expect(env.haptics.names.last, 'tick 0.35');
      await gap(t);
      env.haptics.played.clear();
      await t.pump(const Duration(milliseconds: 200));
      await g.up();
      await t.pumpAndSettle();
      expect(window.closed, 0);
      expect(env.haptics.names, hasLength(1));
      expect(env.haptics.names.single, startsWith('lowTick '));
    });

    testWidgets('the Screen chip attached: a light snap as its miniature '
        'comes', (t) async {
      window.nextScreen = AssistScreen(
        state: 'ok',
        package: 'org.mozilla.firefox',
        app: 'Firefox',
        url: 'https://hardverapro.hu/apro/asus_rtx_3060.html',
        text: 'ASUS Dual RTX 3060 12 GB\n78 000 Ft',
        jpeg: png,
      );
      final env = await open(
        t,
        attachments: AttachmentFakes(
          api: FakeAttachmentApi(),
          picker: FakePicker(),
          prep: FakePrep(),
        ),
      );
      await t.tap(find.byKey(const Key('assist.screen')));
      await t.pumpAndSettle();
      expect(find.byKey(const Key('assist.screen.attached')), findsOneWidget);
      // snap at 0.4 of a gesture's strength (the disc's roll follows
      // closer than the gap)
      expect(env.haptics.names.first, 'lowTick 0.70');
    });

    testWidgets('a fling to the end of the card is felt, as in the app '
        '(N926)', (t) async {
      await open(t);
      expect(
        find.ancestor(
          of: find.byType(AssistSurface),
          matching: find.byType(ListEdgeHaptics),
        ),
        findsOneWidget,
      );
    });

    group('the long press (N990, Ákos 12-07)', () {
      /// Holds [of] until its menu shows, lets go; the haptics cleared.
      Future<void> hold(WidgetTester t, TestEnv env, Finder of) async {
        final g = await t.startGesture(t.getCenter(of));
        await t.pump();
        await t.pump(const Duration(milliseconds: 200));
        await gap(t);
        await t.pump(const Duration(milliseconds: 300));
        await g.up();
        await t.pumpAndSettle();
        expect(menu, findsOneWidget);
        await gap(t);
        env.haptics.played.clear();
      }

      testWidgets('an answer: no Copy on its meta line; held, it lifts and '
          'its menu docks – Copy (the text), Copy as Markdown, Select text, '
          'Quote into the pill', (t) async {
        clipboard(t);
        final env = await open(t);
        await asked(t, env, status: 'completed', answer: 'It is **71 °C**.');
        await t.pumpAndSettle();
        expect(find.byKey(const Key('assist.copy')), findsNothing);
        final answer = find.byKey(const ValueKey('assist.answer.10'));

        await hold(t, env, find.textContaining('71 °C'));
        for (final row in ['copy', 'markdown', 'select', 'quote']) {
          expect(find.byKey(Key('msgPress.$row')), findsOneWidget);
        }
        // over the dim, above the answer
        expect(t.getRect(menu).bottom, lessThan(t.getRect(answer).top));
        await t.tap(find.byKey(const Key('msgPress.copy')));
        await t.pumpAndSettle();
        expect(copied, 'It is 71 °C.');
        expect(env.haptics.names, ['tick 0.60 + tick 0.40']);
        expect(menu, findsNothing);
        expect(window.closed, 0);

        await hold(t, env, find.textContaining('71 °C'));
        await t.tap(find.byKey(const Key('msgPress.markdown')));
        await t.pumpAndSettle();
        expect(copied, 'It is **71 °C**.');

        await gap(t);
        await hold(t, env, find.textContaining('71 °C'));
        await t.tap(find.byKey(const Key('msgPress.quote')));
        await t.pumpAndSettle();
        expect(menu, findsNothing);
        expect(
          t.widget<TextField>(field()).controller!.text,
          '> It is **71 °C**.\n\n',
        );
        expect(t.widget<TextField>(field()).focusNode!.hasFocus, isTrue);
        expect(window.closed, 0);
        expect(t.takeException(), isNull);
      });

      testWidgets('a question: Copy and Quote; back closes the menu, not the '
          'assistant', (t) async {
        clipboard(t);
        final env = await open(t);
        await asked(t, env, status: 'completed', answer: 'Fine.');
        await t.pumpAndSettle();
        await hold(t, env, find.text('how hot is it?'));
        expect(find.byKey(const Key('msgPress.copy')), findsOneWidget);
        expect(find.byKey(const Key('msgPress.quote')), findsOneWidget);
        expect(find.byKey(const Key('msgPress.markdown')), findsNothing);
        expect(find.byKey(const Key('msgPress.select')), findsNothing);

        await t.binding.handlePopRoute();
        await t.pumpAndSettle();
        expect(menu, findsNothing);
        expect(window.closed, 0);

        await hold(t, env, find.text('how hot is it?'));
        await t.tap(find.byKey(const Key('msgPress.copy')));
        await t.pumpAndSettle();
        expect(copied, 'how hot is it?');
      });
    });
  });
}
