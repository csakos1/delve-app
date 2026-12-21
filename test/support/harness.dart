import 'dart:typed_data';

import 'package:delve/app/app.dart';
import 'package:delve/app/chat.dart';
import 'package:delve/app/platform.dart';
import 'package:delve/app/providers.dart';
import 'package:delve/app/session.dart';
import 'package:delve/assist/assistant_settings.dart';
import 'package:delve/attachments/attachment_store.dart';
import 'package:delve/attachments/image_prep.dart';
import 'package:delve/attachments/picker.dart';
import 'package:delve/data/credentials.dart';
import 'package:delve/data/db/database.dart';
import 'package:delve/data/wake_store.dart';
import 'package:delve/files/files_providers.dart';
import 'package:delve/general/general_database.dart';
import 'package:delve/general/general_providers.dart';
import 'package:delve/haptics/haptics.dart';
import 'package:delve/mirror/mirror_controller.dart';
import 'package:delve/notes/notes_database.dart';
import 'package:delve/notes/notes_mailbox.dart';
import 'package:delve/notes/notes_providers.dart';
import 'package:delve/push/push_controller.dart';
import 'package:delve/push/push_providers.dart';
import 'package:delve/quick/region.dart';
import 'package:delve/share/share_channel.dart';
import 'package:delve/sync/connection_status.dart';
import 'package:delve/sync/sync_providers.dart';
import 'package:delve/terminal/terminal_providers.dart';
import 'package:delve/ui/desktop/desktop_prefs.dart';
import 'package:delve/ui/desktop/intake.dart';
import 'package:delve/ui/links.dart';
import 'package:delve/voice/speech_output.dart';
import 'package:delve/voice/voice_input.dart';
import 'package:drift/drift.dart' show DatabaseConnection;
import 'package:drift/native.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'assistant_fakes.dart';
import 'fake_openrouter.dart';
import 'fake_server.dart';
import 'files_fakes.dart';
import 'haptics_fakes.dart';
import 'mirror_fakes.dart';
import 'terminal_fakes.dart';
import 'voice_fakes.dart';

AppDatabase memoryDb() => AppDatabase(
  DatabaseConnection(NativeDatabase.memory(), closeStreamsSynchronously: true),
);

NotesDatabase memoryNotesDb() => NotesDatabase(
  DatabaseConnection(NativeDatabase.memory(), closeStreamsSynchronously: true),
);

final testServer = Uri.parse('https://archlinux.example.ts.net');

Credentials pairedCredentials() => Credentials(
  server: testServer,
  token: 'dlv_test-token',
  deviceId: '0f5e2c3a-1b2d-4e6f-8a9b-0c1d2e3f4a5b',
  deviceName: 'pixel',
  pairedAt: DateTime.utc(2026, 10, 12, 18),
);

const testAppInfo = AppInfo('0.1.0', '1');

/// Everything a test needs to drive the app and look behind it.
class TestEnv {
  TestEnv({
    Credentials? credentials,
    this.status,
    this.statusFeed,
    this.actions,
    this.push,
    this.attachments,
    this.share,
    TerminalFakes? terminal,
    String? generalKey,
    FakeMirror? mirror,
    FakeAssistant? assistant,
    FakeVoice? voice,
    FakeSpeech? speech,
    this.caps,
  }) : terminal = terminal ?? TerminalFakes(),
       mirror = mirror ?? FakeMirror(),
       assistant = assistant ?? FakeAssistant(),
       voice = voice ?? FakeVoice(),
       speech = speech ?? FakeSpeech(),
       db = memoryDb(),
       store = MemoryCredentialStore(credentials),
       server = FakeServer(),
       general = memoryGeneralDb(),
       notes = memoryNotesDb(),
       generalKeys = MemoryGeneralKeyStore(generalKey),
       openRouter = FakeOpenRouter();

  final AppDatabase db;
  final MemoryCredentialStore store;
  final FakeServer server;

  /// The General chats (on the phone) and the phone's OpenRouter key.
  final GeneralDatabase general;
  final MemoryGeneralKeyStore generalKeys;

  /// OpenRouter as the General chat sees it.
  final FakeOpenRouter openRouter;

  /// The notes (J3) and the assistant's mailbox (no files in tests).
  final NotesDatabase notes;
  final MemoryNotesMailbox notesMailbox = MemoryNotesMailbox();

  /// Links the app opened (url_launcher is off in tests).
  final LinkLog links = LinkLog();

  /// The desktop's clipboard for Ctrl+V (wl-paste is off in tests).
  final FakePasteboard pasteboard = FakePasteboard();

  /// Quick ask's Region (`slurp` + `grim` are not run in tests).
  final FakeRegion region = FakeRegion();

  /// The desktop's settings file (no path_provider in tests).
  final MemoryDesktopPrefsStore desktopPrefs = MemoryDesktopPrefsStore();

  /// The waking device the phone keeps (W1; no Keystore in tests).
  final MemoryWakeStore wakeStore = MemoryWakeStore();

  /// Connection state the screens see (the socket itself is off in tests).
  final ConnectionStatus? status;

  /// Instead of [status]: a connection state that changes (N1134).
  final Stream<ConnectionStatus>? statusFeed;

  /// What the chat screen sends (the socket is off in tests).
  final ChatActions? actions;

  /// Push on this phone as Settings sees it (push itself is off in tests).
  final PushState? push;

  /// Pickers, resizing and uploads of attachments (plugins are off in tests).
  final AttachmentFakes? attachments;

  /// Shares from other apps (the platform channel is off in tests).
  final ShareSource? share;

  /// The terminal's storage, SSH and biometrics (no plugins in tests).
  final TerminalFakes terminal;

  /// The Android side of notification mirroring (no platform channel).
  final FakeMirror mirror;

  /// The Android side of Settings → Assistant (no platform channel).
  final FakeAssistant assistant;

  /// The microphone (V3).
  final FakeVoice voice;

  /// The vibrator (H0).
  final FakeHaptics haptics = FakeHaptics();

  /// The speaker (V3c).
  final FakeSpeech speech;

  /// The platform the app thinks it runs on (default: the phone).
  final PlatformCaps? caps;

  // (The override list is written out twice: its element type lives in a
  // different library across Riverpod versions.)
  ProviderScope app(Widget child) => ProviderScope(
    overrides: [
      databaseProvider.overrideWithValue(db),
      credentialStoreProvider.overrideWithValue(store),
      httpAdapterProvider.overrideWithValue(server),
      appInfoProvider.overrideWith((ref) async => testAppInfo),
      syncEnabledProvider.overrideWithValue(false), // no socket here
      pushEnabledProvider.overrideWithValue(false), // no Firebase here
      shareSourceProvider.overrideWithValue(share), // no platform channel
      linkOpenerProvider.overrideWithValue(links.open), // no browser
      terminalStoreProvider.overrideWithValue(terminal.store),
      sshDialerProvider.overrideWithValue(terminal.dialer),
      biometricsProvider.overrideWithValue(terminal.biometrics),
      terminalTimingProvider.overrideWithValue(terminal.timing),
      terminalNetworkProvider.overrideWithValue(terminal.network.stream),
      terminalKeepAliveProvider.overrideWithValue(terminal.keepAlive),
      filesDialerProvider.overrideWithValue(terminal.files),
      deviceFilesProvider.overrideWithValue(terminal.device),
      pdfPagesProvider.overrideWithValue(terminal.pdf),
      filesTimingProvider.overrideWithValue(fastFilesTiming),
      transferNoticeProvider.overrideWithValue(terminal.notice),
      generalDatabaseProvider.overrideWithValue(general),
      notesDatabaseProvider.overrideWithValue(notes),
      notesMailboxProvider.overrideWithValue(notesMailbox),
      generalKeyStoreProvider.overrideWithValue(generalKeys),
      openRouterAdapterProvider.overrideWithValue(openRouter),
      mirrorPlatformProvider.overrideWithValue(mirror),
      assistantPlatformProvider.overrideWithValue(assistant),
      hapticsPlatformProvider.overrideWithValue(haptics),
      voiceInputProvider.overrideWithValue(voice),
      speechOutputProvider.overrideWithValue(speech),
      desktopPasteboardProvider.overrideWithValue(pasteboard),
      regionCaptureProvider.overrideWithValue(region),
      desktopPrefsStoreProvider.overrideWithValue(desktopPrefs),
      wakeStoreProvider.overrideWithValue(wakeStore),
      if (caps case final c?) platformCapsProvider.overrideWithValue(c),
      if (push case final p?)
        pushStateProvider.overrideWith((ref) => Stream.value(p)),
      if (statusFeed case final f?)
        connectionStatusProvider.overrideWith((ref) => f)
      else if (status case final s?)
        connectionStatusProvider.overrideWith((ref) => Stream.value(s)),
      if (actions case final a?) chatActionsProvider.overrideWithValue(a),
      if (attachments case final f?) ...[
        attachmentApiProvider.overrideWithValue(f.api),
        attachmentPickerProvider.overrideWithValue(f.picker),
        imagePrepProvider.overrideWithValue(f.prep),
      ],
    ],
    child: child,
  );

  ProviderContainer container() {
    final c = ProviderContainer(
      overrides: [
        databaseProvider.overrideWithValue(db),
        credentialStoreProvider.overrideWithValue(store),
        httpAdapterProvider.overrideWithValue(server),
        appInfoProvider.overrideWith((ref) async => testAppInfo),
        syncEnabledProvider.overrideWithValue(false), // no socket here
        pushEnabledProvider.overrideWithValue(false), // no Firebase here
        shareSourceProvider.overrideWithValue(share), // no platform channel
        linkOpenerProvider.overrideWithValue(links.open), // no browser
        terminalStoreProvider.overrideWithValue(terminal.store),
        sshDialerProvider.overrideWithValue(terminal.dialer),
        biometricsProvider.overrideWithValue(terminal.biometrics),
        terminalTimingProvider.overrideWithValue(terminal.timing),
        terminalNetworkProvider.overrideWithValue(terminal.network.stream),
        terminalKeepAliveProvider.overrideWithValue(terminal.keepAlive),
        filesDialerProvider.overrideWithValue(terminal.files),
        deviceFilesProvider.overrideWithValue(terminal.device),
        pdfPagesProvider.overrideWithValue(terminal.pdf),
        filesTimingProvider.overrideWithValue(fastFilesTiming),
        transferNoticeProvider.overrideWithValue(terminal.notice),
        generalDatabaseProvider.overrideWithValue(general),
        notesDatabaseProvider.overrideWithValue(notes),
        notesMailboxProvider.overrideWithValue(notesMailbox),
        generalKeyStoreProvider.overrideWithValue(generalKeys),
        openRouterAdapterProvider.overrideWithValue(openRouter),
        mirrorPlatformProvider.overrideWithValue(mirror),
        assistantPlatformProvider.overrideWithValue(assistant),
        hapticsPlatformProvider.overrideWithValue(haptics),
        voiceInputProvider.overrideWithValue(voice),
        speechOutputProvider.overrideWithValue(speech),
        desktopPasteboardProvider.overrideWithValue(pasteboard),
        regionCaptureProvider.overrideWithValue(region),
        desktopPrefsStoreProvider.overrideWithValue(desktopPrefs),
        wakeStoreProvider.overrideWithValue(wakeStore),
        if (caps case final c?) platformCapsProvider.overrideWithValue(c),
        if (push case final p?)
          pushStateProvider.overrideWith((ref) => Stream.value(p)),
        if (statusFeed case final f?)
          connectionStatusProvider.overrideWith((ref) => f)
        else if (status case final s?)
          connectionStatusProvider.overrideWith((ref) => Stream.value(s)),
        if (actions case final a?) chatActionsProvider.overrideWithValue(a),
        if (attachments case final f?) ...[
          attachmentApiProvider.overrideWithValue(f.api),
          attachmentPickerProvider.overrideWithValue(f.picker),
          imagePrepProvider.overrideWithValue(f.prep),
        ],
      ],
    );
    addTearDown(c.dispose);
    return c;
  }

  /// N1183: a failed test leaves its widgets up, and with them queries that
  /// never end – closing would wait the test's ten minutes, and the rest of
  /// the file with it. A test that passed closes at once.
  Future<void> dispose() async {
    openRouter.close();
    for (final close in [general.close, notes.close, db.close]) {
      await close().timeout(const Duration(seconds: 3), onTimeout: () {});
    }
  }
}

/// The design's phone (448 × 998 dp) instead of the 800 × 600 default.
void setDesignSize(WidgetTester tester) {
  tester.view.physicalSize = const Size(448 * 3, 998 * 3);
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.reset);
}

/// A desktop window of [size] dp (device pixel ratio 1), e.g. the design's
/// 1440 × 900 frame for the desktop layout (L2).
void setWindowSize(WidgetTester tester, Size size) {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
}

/// Pumps the whole app; [paired] starts with stored credentials; [window]
/// sizes the window instead of the design's phone.
Future<TestEnv> pumpDelve(
  WidgetTester tester, {
  bool paired = true,
  ConnectionStatus? status,
  ChatActions? actions,
  PushState? push,
  AttachmentFakes? attachments,
  ShareSource? share,
  TerminalFakes? terminal,
  String? generalKey,
  FakeMirror? mirror,
  FakeAssistant? assistant,
  PlatformCaps? caps,
  Future<void> Function(TestEnv env)? before,
  bool settle = true,
  Size? window,
}) async {
  final env = TestEnv(
    credentials: paired ? pairedCredentials() : null,
    status: status,
    actions: actions,
    push: push,
    attachments: attachments,
    share: share,
    terminal: terminal,
    generalKey: generalKey,
    mirror: mirror,
    assistant: assistant,
    caps: caps,
  );
  addTearDown(env.dispose);
  setDesignSize(tester);
  if (window != null) setWindowSize(tester, window);
  if (before != null) await tester.runAsync(() => before(env));
  await tester.pumpWidget(env.app(const DelveApp()));
  if (settle) {
    await tester.pumpAndSettle();
  } else {
    for (var i = 0; i < 20; i++) {
      await tester.pump(const Duration(milliseconds: 50));
    }
  }
  return env;
}

/// The attachment plugins and uploads for a test.
class AttachmentFakes {
  AttachmentFakes({
    required this.api,
    required this.picker,
    required this.prep,
  });
  final AttachmentApi api;
  final AttachmentPicker picker;
  final ImagePrep prep;
}

/// The desktop's clipboard: [next] is what Ctrl+V finds.
class FakePasteboard implements DesktopPasteboard {
  PasteContent next = const PasteText();
  int reads = 0;

  @override
  Future<PasteContent> read() async {
    reads++;
    return next;
  }
}

/// Quick ask's region: [next] is the image a choice gives (null: the choice
/// is cancelled), [error] a failure.
class FakeRegion implements RegionCapture {
  Uint8List? next;
  Object? error;
  int captures = 0;

  @override
  Future<Uint8List?> capture() async {
    captures++;
    final e = error;
    if (e != null) throw e;
    return next;
  }
}

/// The links a test's app opened; [result] is what the "browser" answers.
class LinkLog {
  final List<Uri> opened = [];
  bool result = true;

  Future<bool> open(Uri url) async {
    opened.add(url);
    return result;
  }
}
