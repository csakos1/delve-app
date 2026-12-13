import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;
import 'dart:ui' as ui;
import 'dart:ui' show lerpDouble;

import 'package:dio/dio.dart' show CancelToken;
import 'package:flutter/material.dart';
import 'package:flutter/physics.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../api/api_error.dart';
import '../api/models/models.dart';
import '../api/protocol.dart';
import '../api/rest_client.dart';
import '../app/chat.dart';
import '../app/providers.dart';
import '../app/router.dart' show Routes;
import '../app/session.dart';
import '../app/system.dart';
import '../attachments/attachment_store.dart';
import '../attachments/composer_attachments.dart';
import '../attachments/image_prep.dart';
import '../attachments/picker.dart';
import '../data/db/database.dart';
import '../haptics/haptics.dart';
import '../haptics/list_edge.dart';
import '../l10n/app_localizations.dart';
import '../notes/notes_mailbox.dart';
import '../notes/notes_providers.dart' show notesMailboxProvider;
import '../sync/connection_status.dart';
import '../sync/live_runs.dart';
import '../sync/sync_lifecycle.dart';
import '../sync/sync_providers.dart';
import '../theme/delve_assistant.dart';
import '../theme/delve_theme.dart';
import '../ui/chat/attachments.dart';
import '../ui/chat/chat_items.dart';
import '../ui/chat/message_press.dart';
import '../ui/widgets/page_scaffolds.dart';
import '../ui/widgets/status_ui.dart';
import '../voice/read_aloud.dart';
import '../voice/speech_output.dart';
import '../voice/voice_input.dart';
import '../voice/voice_take.dart';
import '../voice/wav.dart';
import 'assist_card.dart';
import 'assist_note_save.dart';
import 'assist_opening.dart';
import 'assist_pill.dart';
import 'assist_screen.dart';
import 'assist_window.dart';
import 'assistant_settings.dart';

final _assistCreatedProvider = StreamProvider.autoDispose
    .family<MessageRow?, String>(
      (ref, clientMsgId) =>
          ref.watch(databaseProvider).watchMessageByClientId(clientMsgId),
    );

final _assistOutboxProvider = StreamProvider.autoDispose
    .family<OutboxRow?, String>(
      (ref, clientMsgId) =>
          ref.watch(databaseProvider).watchOutboxRow(clientMsgId),
    );

/// The assistant (V): Delve as the phone's default digital assistant.
/// Holding the power button opens `AssistActivity` (translucent, full
/// screen) over the app on screen; this is its Flutter side, started with
/// `--assist` – a database of its own in memory (main.dart), the app's
/// pairing and its socket. One question to the local agent, always a new
/// Agent chat; the run, an approval and the answer grow in a card above
/// the pill. Design: “28 Assistant – Pill”.
class AssistApp extends StatelessWidget {
  const AssistApp({super.key, this.window = const ChannelAssistWindow()});

  final AssistWindow window;

  @override
  Widget build(BuildContext context) {
    final theme = buildDelveTheme().copyWith(
      scaffoldBackgroundColor: Colors.transparent,
    );
    return MaterialApp(
      onGenerateTitle: (context) => AppLocalizations.of(context).assistTitle,
      debugShowCheckedModeBanner: false,
      color: Colors.transparent,
      theme: theme,
      darkTheme: theme,
      themeMode: ThemeMode.dark,
      localizationsDelegates: const [
        AppLocalizations.delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      supportedLocales: AppLocalizations.supportedLocales,
      // H4b: a fling to a list's end is felt, as in the app (N926) – the
      // card, a sheet over it
      builder: (context, child) =>
          ListEdgeHaptics(child: child ?? const SizedBox()),
      home: SyncLifecycle(child: AssistSurface(window: window)),
    );
  }
}

/// The surface: the scrim over the other app and, bottom up, the pill, the
/// chip row (attachments, Continue in Delve) and the answer card – at most
/// 65 % of the screen, then the card scrolls and gets a handle that
/// extends it to the top (and stays while it is extended, to bring it
/// back). Opens out of the microphone once the window shows
/// (320 ms: the pill leftwards from the bottom-right corner, the dim in from
/// the right); closes by a swipe down, a tap on the scrim or back, and a run
/// goes on meanwhile. The microphone (V3a) listens in the pill until the
/// question is over (silence or Stop), the computer turns the recording into
/// text, and the text goes after 1 s unless Undo (Settings → Assistant: Send
/// what I said; Listen when opened starts it with the opening). The answer
/// to a spoken question is read aloud (V3c; Read answers aloud), any
/// finished answer by its meta line's button.
///
/// J6: held while it shows Send (text, nothing attached), the disc saves the
/// text as a note – the folders' pills come out over the pill, let go on
/// one (or on the disc: the default folder) and it is in the mailbox the
/// main app takes in, with a “Saved to …” card (Open, Undo) for 4 s; then,
/// with the socket up, the server gets it too. With no connection the field
/// still takes text: a tap on Send shakes the disc and says to hold it.
///
/// Its haptics (H4b; none of its own at the opening – the system's power
/// button already says it): the disc's `roll` half way, the microphone's
/// `listenOn` / `listenOff` (by itself only), `send`, Stop's `stop`,
/// Thinking's `toggleOn` / `toggleOff`, the Screen chip attached `snap`
/// 0.4, a run's end (`AssistRunEnd`), and the pull down: `detent` every
/// 12 dp, `thresholdIn` / `thresholdOut` at the line, a `snap` when it
/// springs back. A long press on a question or an answer lifts it and docks
/// its menu, as in the chat (Quote goes into the pill).
class AssistSurface extends ConsumerStatefulWidget {
  const AssistSurface({
    super.key,
    required this.window,
    this.connectionGrace = const Duration(seconds: 2),
  });

  final AssistWindow window;

  /// A socket still coming up this soon after the surface opened is not
  /// “no connection” yet.
  final Duration connectionGrace;

  @override
  ConsumerState<AssistSurface> createState() => _AssistSurfaceState();
}

class _AssistSurfaceState extends ConsumerState<AssistSurface>
    with TickerProviderStateMixin {
  final _text = TextEditingController();
  final _field = FocusNode(debugLabel: 'assist.field');
  final _cardScroll = ScrollController();

  /// The chat once the server has made it.
  String? _conversationId;

  /// The outbox entry of the first message.
  String? _firstClientMsgId;
  OutboxRow? _lastOutbox;

  /// Thinking for the new chat; off by default.
  bool _thinking = false;
  bool _sending = false;
  ChatActions? _opened;
  late final ComposerAttachments _attachments;

  // --- the screen (V1b) ------------------------------------------------------

  /// What this call saw of the screen (null: not handed over yet, or none).
  AssistScreen? _screen;

  /// When this call's screen was handed over (the context's `at`).
  DateTime _screenAt = DateTime.now();

  /// Bumped by every call, so a late answer of an earlier one is dropped.
  int _screenCall = 0;

  /// The Screen chip is attached; [_screenShot]: with the screenshot.
  bool _screenAttached = false;
  bool _screenShot = true;

  /// The screen's files (screen.md, screen.jpg), uploaded once attached.
  late final ComposerAttachments _screenFiles;

  /// The screen went with a question: the chip goes, the question's bubble
  /// shows its tag (the uploaded ids, the label, the miniature).
  final Set<String> _sentScreenIds = {};
  String? _sentScreenLabel;
  Uint8List? _sentScreenShot;

  /// A short note above the chip row (a failure, something the voice
  /// says for a moment); gone after a few seconds.
  String? _note;
  StatusKind _noteKind = StatusKind.info;
  Timer? _noteTimer;

  // --- the voice (V3a) -------------------------------------------------------

  /// The microphone, the recording to text.
  late final VoiceTake _voice;

  /// Settings → Assistant as this call found it (Listen when opened, Send
  /// what I said); read again by every call.
  Future<AssistantSettings?> _settings = Future.value();
  bool _sendSpoken = true;

  /// Recognised: the text goes when this fires (Undo cancels it).
  Timer? _sendSpokenTimer;

  /// Listen when opened: from the opening's 160 ms on.
  Timer? _autoListen;

  // --- reading aloud (V3c) -------------------------------------------------

  late final ReadAloud _reader;

  /// Settings → Assistant: Read answers aloud (for spoken questions).
  bool _readAloud = true;

  /// The text in the field came from the microphone (edited or not).
  bool _fromVoice = false;

  /// The questions that were spoken (their client ids): their answers are
  /// read aloud.
  final Set<String> _spokenIds = {};

  /// Answers read aloud by themselves once (or passed over): never again.
  final Set<int> _readOnce = {};

  // --- notes (J6): hold Send to save the text as a note ---------------------

  /// The folders' pills for a hold (read with every call).
  List<FolderPill> _folders = const [kDefaultFolderPill];

  /// The hold has fired: the pills are out. [_holdDisc] / [_holdPill]:
  /// where the disc and the pill were (the screen) – until the pills are
  /// back in the disc.
  bool _holding = false;
  Rect? _holdDisc;
  Rect? _holdPill;

  /// Where the field's text stood at the hold (the screen): a saved text
  /// flies from there into its pill (N1152).
  Rect? _holdText;

  /// Let go on pill [_landing]: the pills stay out, it lit, until the text
  /// has flown into it ([_flight]); then they go back and the card comes.
  int? _landing;
  _NoteFlight? _flight;

  /// The pill under the finger.
  int? _hot;
  final _pills = GlobalKey<AssistFolderPillsState>();

  /// The note just saved: its card (Open, Undo) until [_savedTimer].
  _SavedNote? _saved;
  Timer? _savedTimer;

  /// Send tapped with no connection: the disc shakes ([_shakes]), the hint
  /// stands for a while.
  int _shakes = 0;
  bool _offlineHint = false;
  Timer? _offlineTimer;

  /// The socket had its time to come up.
  bool _graceOver = false;
  Timer? _graceTimer;
  bool _systemAsked = false;

  // --- motion ---------------------------------------------------------------

  /// The opening, 0 → 1 over [AssistOpening.total] (620 ms; reduced
  /// motion: a plain fade). It starts when the activity's first frame is on
  /// screen ([_displayed]).
  late final AnimationController _open;
  final AssistOpening _motion = AssistOpening.standard;

  /// How the screen is turned (where the power button is: the disc starts
  /// there).
  int _rotation = 0;

  /// The closing by a tap on the scrim or back, 0 → 1 over 160 ms.
  late final AnimationController _close;

  /// How far the surface is dragged (or swiped) down, dp.
  late final AnimationController _drag;

  /// The card between its two heights: 0 = the 65 % limit, 1 = extended to
  /// the top.
  late final AnimationController _expand;

  bool _started = false;
  bool _reduced = false;
  bool _closing = false;

  /// The window shows the surface's first frame (or the fallback ran out).
  bool _windowShown = false;
  Timer? _openFallback;

  /// The pill's width when the closing started (it closes from there) –
  /// towards the microphone, or, during the opening, towards its left end.
  double _closeFromWidth = 1;
  bool _closeFromLeft = false;

  /// The surface's height under the card: the note, the chip row and the
  /// pill with their gaps (measured).
  double _lower = DelveAssistant.pillHeight + DelveAssistant.sideMargin;

  /// The card's content is taller than the card: it scrolls, the handle
  /// shows.
  bool _overflow = false;

  /// The vertical drag that started on the handle extends the card (false:
  /// it closes the surface).
  bool _dragExpands = false;

  /// The pull down is past the line (it closes when let go): `thresholdIn`,
  /// back under it by [_dragHysteresis] `thresholdOut` (H4b).
  bool _dragArmed = false;

  /// The pull springs back (not the finger, not the closing): its landing
  /// is a `snap` as strong as it came ([_dragFeel]: a pull worth feeling).
  bool _dragSpringing = false;
  bool _dragFeel = false;
  int _dragRun = 0;
  final _dragLanding = SpringLanding();

  /// A `detent` every this much on the way to the line…
  static const double _dragTooth = 12;

  /// …and back under it by this much before it holds again (no chatter).
  static const double _dragHysteresis = 6;

  /// The top's speed on a spring back from the line: a full `snap`.
  static final double _dragSnapRef = DelveMotion.peakSpeed(
    DelveAssistant.springBack,
    DelveAssistant.closeDistance,
  );

  @override
  void initState() {
    super.initState();
    // this engine is new with every call: the stored level is read now, so
    // the first haptic already plays at it (N918; a play waits for it)
    ref.read(hapticsProvider);
    _text.addListener(_textChanged);
    _voice = VoiceTake(
      input: ref.read(voiceInputProvider),
      transcribe: _transcribe,
      onText: _heard,
      haptic: (recipe) {
        if (mounted) context.haptic(recipe);
      },
    )..addListener(_voiceChanged);
    _reader = ReadAloud(
      output: ref.read(speechOutputProvider),
      source: _ApiSpeech(api: () => ref.read(apiProvider), meta: () => _meta),
    )..addListener(_readerChanged);
    _loadSettings();
    _attachments = ComposerAttachments(
      api: () => mounted ? ref.read(attachmentApiProvider) : null,
      prep: ref.read(imagePrepProvider),
      cache: ref.read(attachmentCacheProvider),
    )..addListener(_attachmentsChanged);
    _screenFiles = ComposerAttachments(
      api: () => mounted ? ref.read(attachmentApiProvider) : null,
      prep: ref.read(imagePrepProvider),
      cache: ref.read(attachmentCacheProvider),
    )..addListener(_screenFilesChanged);
    _open = AnimationController(vsync: this, duration: _motion.total);
    _close = AnimationController(
      vsync: this,
      duration: DelveAssistant.closeReverse,
    );
    _drag = AnimationController.unbounded(vsync: this)..addListener(_dragTick);
    _expand = AnimationController.unbounded(vsync: this);
    widget.window.listen(onShow: _restart, onDisplayed: _displayed);
    unawaited(_loadScreen());
    unawaited(_loadFolders());
    _graceTimer = Timer(widget.connectionGrace, () {
      if (mounted) setState(() => _graceOver = true);
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _reduced = MediaQuery.disableAnimationsOf(context);
    if (_started) return;
    _started = true;
    // everything waits, invisible, for the window to show
    _openFallback = Timer(DelveAssistant.openFallback, () => _displayed(0));
  }

  @override
  void dispose() {
    _opened?.close();
    _autoListen?.cancel();
    _sendSpokenTimer?.cancel();
    _voice
      ..removeListener(_voiceChanged)
      ..dispose();
    _reader
      ..removeListener(_readerChanged)
      ..dispose();
    _noteTimer?.cancel();
    _graceTimer?.cancel();
    _openFallback?.cancel();
    // a saved note's Undo still open: the main app sends it from the mailbox
    _savedTimer?.cancel();
    _offlineTimer?.cancel();
    _attachments
      ..removeListener(_attachmentsChanged)
      ..dispose();
    _screenFiles
      ..removeListener(_screenFilesChanged)
      ..dispose();
    _open.dispose();
    _close.dispose();
    _drag.dispose();
    _expand.dispose();
    _cardScroll.dispose();
    _text.dispose();
    _field.dispose();
    super.dispose();
  }

  void _attachmentsChanged() {
    if (mounted) setState(() {});
  }

  /// Typing after a failed recording: the note about it goes. An emptied
  /// field is no longer what was said.
  void _textChanged() {
    if (_text.text.isNotEmpty && _voice.failure != null && !_voice.busy) {
      _voice.clearFailure();
    }
    if (_text.text.trim().isEmpty) _fromVoice = false;
    if (mounted) setState(() {});
  }

  // --- the screen ---------------------------------------------------------------

  /// Asks the activity what this call saw of the screen (the system hands it
  /// over just after the call; the activity waits for it).
  Future<void> _loadScreen() async {
    final call = ++_screenCall;
    final screen = await widget.window.screen();
    if (!mounted || call != _screenCall) return;
    setState(() {
      _screenAt = DateTime.now();
      _screen = screen;
      _screenShot = screen?.screenshotByDefault ?? true;
    });
  }

  /// Forgets the screen of the call before (a new call while up).
  void _resetScreen() {
    _screenFiles.clear();
    _attachments.reserved = 0;
    _screen = null;
    _screenAttached = false;
    _sentScreenIds.clear();
    _sentScreenLabel = null;
    _sentScreenShot = null;
  }

  bool get _readsImages {
    final llama = ref.read(systemProvider).info?.llama;
    return llama?.vision != false;
  }

  String? get _noImagesModel {
    final llama = ref.read(systemProvider).info?.llama;
    if (llama?.vision != false) return null;
    return llama?.model ?? AppLocalizations.of(context).modelThisModel;
  }

  /// The screen's files as they go: screen.md, and the screenshot when it is
  /// sent – uploaded now, so Send only binds them.
  void _attachScreen({required bool shot}) {
    final screen = _screen;
    if (screen == null) return;
    final l = AppLocalizations.of(context);
    final sendShot = screen.sendsShot(choice: shot, readsImages: _readsImages);
    // API 29 takes the text as the message's context: only the screenshot
    // is a file; an older server reads screen.md (V1b)
    final viaContext = _contextSupported;
    final count = (sendShot ? 1 : 0) + (viaContext ? 0 : 1);
    if (_attachments.items.length + count > kMaxAttachments) {
      _say(l.assistScreenNoRoom(kMaxAttachments), kind: StatusKind.alert);
      return;
    }
    _screenFiles
      ..clear()
      ..addAll([
        if (!viaContext) _screenMarkdownFile(screen, shot: sendShot),
        if (sendShot)
          PickedAttachment(
            kind: 'image',
            name: 'screen.jpg',
            mime: 'image/jpeg',
            size: screen.jpeg!.length,
            read: () async => screen.jpeg!,
          ),
      ]);
    _attachments.reserved = count;
    setState(() {
      _screenAttached = true;
      _screenShot = sendShot;
    });
    // the miniature flies in above the pill
    context.haptic(HapticRecipe.snap, strength: 0.4);
  }

  /// The server takes the screen as the message's context (API 29).
  bool get _contextSupported {
    final session = ref.read(sessionProvider);
    final revision = session is SessionPaired
        ? session.meta?.apiRevision
        : null;
    return revision != null && revision >= kScreenContextRevision;
  }

  /// screen.md for an older server (V1b): what the agent reads with a tool.
  static PickedAttachment _screenMarkdownFile(
    AssistScreen screen, {
    required bool shot,
  }) {
    final md = utf8.encode(screenMarkdown(screen, shot: shot));
    return PickedAttachment(
      kind: 'file',
      name: kScreenMarkdownName,
      mime: 'text/markdown',
      size: md.length,
      read: () async => md,
    );
  }

  void _removeScreen() {
    _screenFiles.clear();
    _attachments.reserved = 0;
    setState(() => _screenAttached = false);
  }

  /// The chip's menu: Text only / Text and screenshot; choosing attaches.
  Future<void> _screenMenu(Rect anchor) async {
    final screen = _screen;
    if (screen == null) return;
    _finishOpening();
    _field.unfocus();
    final shot = await showScreenMenu(
      context,
      anchor: anchor,
      screen: screen,
      shot: screen.sendsShot(choice: _screenShot, readsImages: _readsImages),
      noImagesModel: _noImagesModel,
    );
    if (!mounted || shot == null) return;
    if (_screenAttached && shot == _screenShot) return;
    _attachScreen(shot: shot);
  }

  /// An upload of the screen failed: it comes off, with a note (the chip
  /// can be tapped again).
  void _screenFilesChanged() {
    if (!mounted) return;
    if (_screenFiles.hasFailed) {
      _removeScreen();
      _say(
        AppLocalizations.of(context).assistScreenFailed,
        kind: StatusKind.alert,
      );
      return;
    }
    setState(() {});
  }

  // --- opening and closing ---------------------------------------------------

  /// The activity's first frame is on screen: the opening can be seen.
  /// Before it, Android may still be bringing the window in, and an opening
  /// started then would run unseen. [rotation]: how the screen is turned.
  void _displayed(int rotation) {
    _openFallback?.cancel();
    if (!mounted || _windowShown) return;
    _windowShown = true;
    _rotation = rotation;
    // a touch may already have finished it
    if (!_closing && _open.value == 0) _startOpening();
  }

  void _startOpening() {
    _closing = false;
    _dragArmed = false;
    _dragSpringing = false;
    _close.value = 0;
    _drag.value = 0;
    _expand.value = 0;
    _open.duration = _reduced ? DelveAssistant.reducedFade : _motion.total;
    unawaited(_open.forward(from: 0));
    _scheduleAutoListen();
  }

  /// The pill's width in the opening, 0 → 1 (64 dp → the full width).
  double get _openWidth =>
      _reduced ? 1 : _motion.pillWidthAt(_open.value * _motion.totalMs);

  /// A touch during the opening: the motion jumps to its end (the touch
  /// then acts where everything already is).
  void _finishOpening() {
    if (_closing || _open.isCompleted) return;
    _open.value = 1;
  }

  /// A new call while the surface is up: a new chat, the opening again.
  void _restart() {
    if (!mounted) return;
    _opened?.close();
    _opened = null;
    _stopVoice();
    _loadSettings();
    _text.clear();
    _attachments.clear();
    _field.unfocus();
    _noteTimer?.cancel();
    _flushSaved();
    _offlineTimer?.cancel();
    _resetScreen();
    _fromVoice = false;
    _spokenIds.clear();
    _readOnce.clear();
    setState(() {
      _conversationId = null;
      _firstClientMsgId = null;
      _lastOutbox = null;
      _thinking = false;
      _note = null;
      _overflow = false;
      _offlineHint = false;
      _holding = false;
      _hot = null;
      _landing = null;
      _flight = null;
    });
    _startOpening();
    unawaited(_loadScreen());
    unawaited(_loadFolders());
  }

  /// A tap on the scrim, back: the entrance reversed, faster; from the
  /// extended card, back first returns it to 65 %.
  Future<void> _dismiss() async {
    if (_closing) return;
    if (_expand.value > 0.01) {
      _settleExpand(0);
      return;
    }
    _closing = true;
    _stopVoice();
    _flushSaved();
    _field.unfocus();
    _closeFromLeft = !_open.isCompleted;
    _open.stop();
    _closeFromWidth = _openWidth;
    _close.duration = _reduced
        ? DelveAssistant.reducedClose
        : DelveAssistant.closeReverse;
    await _close.forward(from: 0);
    await widget.window.close();
  }

  /// The surface follows a downward drag 1 : 1.
  void _dragUpdate(DragUpdateDetails d) {
    if (_closing) return;
    _finishOpening();
    _dragSpringing = false;
    _drag.stop();
    final before = _drag.value;
    _drag.value = math.max(0, before + d.delta.dy);
    _feelDrag(before, _drag.value);
  }

  /// The teeth on the way to the line, the line itself (as a row's swipe).
  void _feelDrag(double before, double pull) {
    const line = DelveAssistant.closeDistance;
    final tooth = (pull / _dragTooth).floor();
    if (tooth != (before / _dragTooth).floor() &&
        tooth > 0 &&
        !_dragArmed &&
        pull < line) {
      context.haptic(
        HapticRecipe.detent,
        strength: (pull / line).clamp(0.0, 1.0),
      );
    }
    if (!_dragArmed && pull >= line) {
      _dragArmed = true;
      context.haptic(HapticRecipe.thresholdIn);
    } else if (_dragArmed && pull < line - _dragHysteresis) {
      _dragArmed = false;
      context.haptic(HapticRecipe.thresholdOut);
    }
  }

  /// A spring back lands: a `snap` as strong as it came.
  void _dragTick() {
    if (!_dragSpringing) return;
    final peak = _dragLanding.sample(
      run: _dragRun,
      value: _drag.value,
      velocity: _drag.velocity,
      target: 0,
      swings: DelveMotion.swings(DelveAssistant.springBack),
      done: !_drag.isAnimating,
    );
    if (!_drag.isAnimating) _dragSpringing = false;
    if (peak != null && _dragFeel && mounted) {
      context.haptic(
        HapticRecipe.snap,
        strength: (peak / _dragSnapRef).clamp(0.0, 1.0),
      );
    }
  }

  /// Released past 96 dp (or still past the line: not yet back under it by
  /// its hysteresis – what the haptics said), or fast enough: it leaves
  /// downwards; otherwise it springs back.
  Future<void> _dragEnd(DragEndDetails d) async {
    if (_closing) return;
    final v = d.velocity.pixelsPerSecond.dy;
    if (_dragArmed ||
        _drag.value > DelveAssistant.closeDistance ||
        v > DelveAssistant.closeVelocity) {
      _closing = true;
      _dragSpringing = false;
      _stopVoice();
      _flushSaved();
      _field.unfocus();
      final height = MediaQuery.sizeOf(context).height;
      await _drag.animateTo(
        height,
        duration: DelveAssistant.closeOut,
        curve: Curves.easeInCubic,
      );
      await widget.window.close();
      return;
    }
    _dragArmed = false;
    // a pull of a few dp is not a landing worth feeling
    _dragFeel = _drag.value > 4;
    _dragRun++;
    _dragSpringing = true;
    unawaited(
      _drag.animateWith(
        SpringSimulation(DelveAssistant.springBack, _drag.value, 0, v),
      ),
    );
  }

  /// The handle: up extends the card, down returns it to 65 % – and from
  /// 65 % a downward drag closes the surface like anywhere else.
  void _handleStart(DragStartDetails _) {
    _expand.stop();
    _dragExpands = true;
  }

  void _handleUpdate(DragUpdateDetails d, double span) {
    if (_closing) return;
    if (_dragExpands &&
        _expand.value <= 0 &&
        d.delta.dy > 0 &&
        _drag.value <= 0) {
      _dragExpands = false;
    }
    if (!_dragExpands) {
      _dragUpdate(d);
      return;
    }
    if (span <= 0) return;
    _expand.value = (_expand.value - d.delta.dy / span).clamp(0.0, 1.0);
  }

  void _handleEnd(DragEndDetails d) {
    if (!_dragExpands) {
      unawaited(_dragEnd(d));
      return;
    }
    final v = d.velocity.pixelsPerSecond.dy;
    final double target;
    if (v < -DelveAssistant.detentVelocity) {
      target = 1;
    } else if (v > DelveAssistant.detentVelocity) {
      target = 0;
    } else {
      target = _expand.value >= 0.5 ? 1 : 0;
    }
    _settleExpand(target);
  }

  void _settleExpand(double target) {
    unawaited(
      _expand.animateWith(
        SpringSimulation(DelveAssistant.detentSpring, _expand.value, target, 0),
      ),
    );
  }

  // --- notes -----------------------------------------------------------------

  void _say(String text, {StatusKind kind = StatusKind.info}) {
    _noteTimer?.cancel();
    setState(() {
      _note = text;
      _noteKind = kind;
    });
    _noteTimer = Timer(const Duration(seconds: 4), () {
      if (mounted) setState(() => _note = null);
    });
  }

  // --- the chat ----------------------------------------------------------------

  bool get _canSend {
    final hasText = _text.text.trim().isNotEmpty;
    final screen = _screenAttached;
    if (_attachments.isEmpty && !screen) return hasText;
    final live =
        ref.read(connectionStatusProvider).value?.phase == ConnectionPhase.live;
    return !_attachments.busy &&
        !_attachments.hasFailed &&
        !(screen && (_screenFiles.busy || _screenFiles.hasFailed)) &&
        live;
  }

  Future<void> _send() async {
    // J6: no connection – nothing goes; hold Send to save it as a note
    if (_noConnectionNow) {
      _offline();
      return;
    }
    final text = _text.text.trim();
    final actions = ref.read(chatActionsProvider);
    if (!_canSend || actions == null || _sending) return;
    // the question goes (typed, or what was said after its second)
    context.haptic(HapticRecipe.send);
    final spoken = _fromVoice;
    unawaited(_reader.stop()); // a new question: the old answer is enough
    setState(() => _sending = true);
    // the screen first: the agent reads what the question is about. API 29
    // gets it as the message's context (its screenshot stays a file); a
    // screen.md uploaded before the revision was known is left out then
    final attached = _screenAttached ? _screen : null;
    final screenContext = attached != null && _contextSupported
        ? attached.toContext(at: _screenAt)
        : null;
    final viaContext = screenContext != null;
    final screen = attached == null
        ? const <Attachment>[]
        : [
            for (final a in _screenFiles.ready)
              if (!viaContext || a.filename != kScreenMarkdownName) a,
          ];
    try {
      final id = await actions.send(
        text,
        conversationId: _conversationId,
        thinking: _conversationId == null ? _thinking : null,
        attachments: [...screen, ..._attachments.ready],
        context: screenContext,
      );
      if (spoken) _spokenIds.add(id);
      _fromVoice = false;
      _text.clear();
      _attachments.clear();
      if (mounted) {
        _voice.clearFailure();
        if (attached != null) _screenSent(screen);
        // the keyboard goes down: the answer gets the room (N768)
        _field.unfocus();
      }
      if (_conversationId == null && _firstClientMsgId == null && mounted) {
        setState(() => _firstClientMsgId = id);
      }
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  // --- notes (J6) ---------------------------------------------------------------

  /// No connection (the socket had its time): as the build says it.
  bool get _noConnectionNow {
    if (ref.read(sessionProvider) is! SessionPaired) return false;
    final phase = ref.read(connectionStatusProvider).value?.phase;
    return phase == ConnectionPhase.authFailed ||
        (_graceOver && phase == ConnectionPhase.backoff);
  }

  /// Send tapped with no connection (DS 38 (g)): the disc shakes, `reject`,
  /// the hint for a while; the text stays.
  void _offline() {
    context.haptic(HapticRecipe.reject);
    _offlineTimer?.cancel();
    setState(() {
      _shakes++;
      _offlineHint = true;
    });
    _offlineTimer = Timer(DelveAssistant.offlineHint, () {
      if (mounted) setState(() => _offlineHint = false);
    });
  }

  Future<void> _loadFolders() async {
    final live =
        ref.read(connectionStatusProvider).value?.phase == ConnectionPhase.live;
    final folders = await loadAssistFolders(
      ref.read(notesMailboxProvider),
      api: live ? ref.read(apiProvider) : null,
    );
    if (mounted) setState(() => _folders = folders);
  }

  AssistHold get _hold => AssistHold(
    start: _holdStart,
    move: _holdMove,
    end: _holdEnd,
    cancel: _holdCancel,
  );

  /// The hold fired: the pills come out over the pill.
  void _holdStart(Rect disc, Rect pill, Rect text) {
    if (!mounted || _closing || _landing != null) return;
    _finishOpening();
    setState(() {
      _holding = true;
      _holdDisc = disc;
      _holdPill = pill;
      _holdText = text;
      _hot = null;
    });
  }

  /// The finger on a pill: it lifts, `segment` (the DS's tick, as the
  /// Notes' ticks).
  void _holdMove(Offset at) {
    if (!_holding || _landing != null) return;
    final hot = _pills.currentState?.pillAt(at);
    if (hot == _hot) return;
    if (hot != null) context.haptic(HapticRecipe.segment);
    setState(() => _hot = hot);
  }

  /// Let go on a pill: saved there; on the disc: in the default folder
  /// (N1105) – its pill nearest the disc; anywhere else: cancelled – the
  /// pills fall back, the text stays (`hapticCancel`).
  void _holdEnd(Offset at) {
    if (!_holding || _landing != null) return;
    final hot = _pills.currentState?.pillAt(at);
    final onDisc = _holdDisc?.inflate(8).contains(at) ?? false;
    final int? into;
    if (hot != null && hot < _folders.length) {
      into = hot;
    } else if (onDisc) {
      into = 0;
    } else {
      into = null;
    }
    if (into == null) {
      setState(() {
        _holding = false;
        _hot = null;
      });
      context.hapticCancel();
      return;
    }
    // N1152: the pills stay out, the one lit, until the text is in it
    setState(() {
      _landing = into;
      _hot = into;
    });
    unawaited(_saveNote(_folders[into], into));
  }

  void _holdCancel() {
    if (!mounted || !_holding || _landing != null) return;
    setState(() {
      _holding = false;
      _hot = null;
    });
  }

  /// The pills go back into the disc (a save done, or failed).
  void _endLanding() {
    if (!mounted) return;
    setState(() {
      _holding = false;
      _hot = null;
      _landing = null;
    });
  }

  /// The text into the mailbox as a note of [folder] (a task in a checklist
  /// folder): `confirm`, the field empties; the text flies into pill [pill]
  /// (N1152, DS 38 (e): smaller, fading, 180 ms), then the pills go back and
  /// the card comes for 4 s.
  Future<void> _saveNote(FolderPill folder, int pill) async {
    final text = _text.text.trim();
    if (text.isEmpty) {
      _endLanding();
      return;
    }
    final note = assistNote(
      text,
      folder,
      id: newAssistNoteId(),
      at: DateTime.now(),
    );
    try {
      await ref.read(notesMailboxProvider).put(note);
    } on Object {
      if (!mounted) return;
      _endLanding();
      context.haptic(HapticRecipe.reject);
      _say(
        AppLocalizations.of(context).assistNoteFailed,
        kind: StatusKind.alert,
      );
      return;
    }
    if (!mounted) return;
    context.haptic(HapticRecipe.confirm);
    // an earlier note's Undo is over
    _flushSaved();
    _fromVoice = false;
    final saved = _SavedNote(note, folder.name, text);
    final from = _holdText;
    final to = _pills.currentState?.landingOf(pill);
    _text.clear();
    if (_reduced || from == null || from.isEmpty || to == null) {
      _endLanding();
      _showSaved(saved);
      return;
    }
    setState(() => _flight = _NoteFlight(text, from, to, saved));
  }

  /// The text is in its pill: the pills go back, the card comes.
  void _flown() {
    final flight = _flight;
    if (flight == null || !mounted) return;
    setState(() => _flight = null);
    _endLanding();
    _showSaved(flight.saved);
  }

  void _showSaved(_SavedNote saved) {
    if (!mounted) return;
    _savedTimer?.cancel();
    _savedTimer = Timer(DelveAssistant.savedFor, _flushSaved);
    setState(() => _saved = saved);
  }

  /// The saved note's Undo is over (its time, the surface closing, a new
  /// call): the card goes; with the socket up the server gets the note too
  /// (otherwise the main app sends it from the mailbox).
  void _flushSaved() {
    _savedTimer?.cancel();
    _savedTimer = null;
    final saved = _saved;
    if (saved == null) return;
    _saved = null;
    if (mounted) setState(() {});
    unawaited(_handOver(saved.note));
  }

  Future<void> _handOver(MailboxNote note) async {
    final live =
        ref.read(connectionStatusProvider).value?.phase == ConnectionPhase.live;
    final api = ref.read(apiProvider);
    final mailbox = ref.read(notesMailboxProvider);
    if (!live || api == null) return;
    try {
      await api.createNote(assistNoteNew(note));
      // the main app takes it as the server's
      await mailbox.put(assistNoteSent(note));
    } on Object {
      // the main app sends it from the mailbox
    }
  }

  /// Undo: the note is not saved after all; the text back in the field,
  /// `snap 0.5`.
  Future<void> _undoSaved() async {
    final saved = _saved;
    if (saved == null) return;
    _savedTimer?.cancel();
    _savedTimer = null;
    setState(() => _saved = null);
    try {
      await ref.read(notesMailboxProvider).remove(saved.note.id);
    } on Object {
      // gone already
    }
    if (!mounted) return;
    context.haptic(HapticRecipe.snap, strength: 0.5);
    if (_text.text.trim().isEmpty) _text.text = saved.text;
  }

  /// Open: the app shows the note (it takes it from the mailbox first);
  /// the surface goes.
  void _openSaved() {
    final saved = _saved;
    if (saved == null) return;
    _savedTimer?.cancel();
    _savedTimer = null;
    setState(() => _saved = null);
    unawaited(widget.window.openInDelve(Routes.note(saved.note.id)));
  }

  /// The screen went with a question: the chip goes (a follow-up does not
  /// send it again), the bubble shows its tag.
  void _screenSent(List<Attachment> sent) {
    final screen = _screen;
    _sentScreenIds.addAll(sent.map((a) => a.id));
    _sentScreenLabel = [
      screen?.app ?? AppLocalizations.of(context).assistScreenThisApp,
      ?screen?.site,
    ].join(' · ');
    _sentScreenShot = _screenShot ? screen?.jpeg : null;
    _screenFiles.clear();
    _attachments.reserved = 0;
    _screenAttached = false;
    _screen = null;
  }

  /// A question's bubble: the screen that went with it as its tag (its
  /// context, API 29, or its files), the other attachments as before.
  Widget _question(
    Key key,
    String text,
    List<Attachment> attachments,
    MessageContext? screenContext,
  ) {
    final String? label;
    if (screenContext != null) {
      label = [
        screenContext.app ??
            screenContext.package ??
            AppLocalizations.of(context).assistScreenThisApp,
        ?screenContext.site,
      ].join(' · ');
    } else if (attachments.any((a) => _sentScreenIds.contains(a.id))) {
      label = _sentScreenLabel;
    } else {
      label = null;
    }
    return AssistQuestion(
      key: key,
      text: text,
      attachments: [
        for (final a in attachments)
          if (!_sentScreenIds.contains(a.id)) a,
      ],
      screen: label == null
          ? null
          : AssistScreenTag(label: label, jpeg: _sentScreenShot),
    );
  }

  /// The chat exists: the surface follows it, the socket streams it.
  void _follow(String id) {
    if (_conversationId != null) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || _conversationId != null) return;
      setState(() => _conversationId = id);
      final actions = ref.read(chatActionsProvider);
      _opened = actions;
      unawaited(actions?.open(id));
    });
  }

  void _toggleThinking(bool on) {
    context.haptic(on ? HapticRecipe.toggleOff : HapticRecipe.toggleOn);
    final id = _conversationId;
    if (id == null) {
      setState(() => _thinking = !on);
      return;
    }
    unawaited(
      ref
          .read(chatActionsProvider)
          ?.setThinking(id, thinking: !on)
          .catchError((Object _) {}),
    );
  }

  Future<void> _stop(String runId) async {
    try {
      await ref.read(chatActionsProvider)?.stop(runId);
    } on Exception {
      // the run's state says what became of it
    }
  }

  Future<void> _answer(ApprovalRow approval, ApprovalChoice choice) async {
    final l = AppLocalizations.of(context);
    try {
      await ref.read(chatActionsProvider)?.answer(approval.requestId, choice);
    } on Exception catch (e) {
      if (mounted) _say(l.approvalFailed('$e'), kind: StatusKind.alert);
    }
  }

  Future<void> _startLlama() async {
    final l = AppLocalizations.of(context);
    try {
      await ref.read(systemProvider.notifier).llama(LlamaAction.start);
    } on Exception catch (e) {
      if (mounted) _say(l.assistStartFailed('$e'), kind: StatusKind.alert);
    }
  }

  void _retry(MessageRow asked) {
    final id = _conversationId;
    final actions = ref.read(chatActionsProvider);
    if (id == null || actions == null) return;
    final spoken = _spokenIds.contains(asked.clientMsgId);
    unawaited(
      actions.send(asked.content, conversationId: id).then((clientMsgId) {
        if (spoken) _spokenIds.add(clientMsgId);
      }),
    );
  }

  /// The message menu's Quote: "> …" into the pill (as the chat's
  /// composer), the keyboard up for the follow-up.
  void _quote(String quote) {
    _finishOpening();
    _keepSpoken();
    insertQuote(_text, quote);
    _field.requestFocus();
  }

  Future<void> _add() {
    final llama = ref.read(systemProvider).info?.llama;
    _field.unfocus();
    return pickAttachmentsInto(
      context,
      ref.read(attachmentPickerProvider),
      _attachments,
      noImagesModel: llama?.vision == false
          ? (llama!.model ?? AppLocalizations.of(context).modelThisModel)
          : null,
    );
  }

  void _continue() {
    unawaited(widget.window.openInDelve(_conversationId));
  }

  // --- the voice ---------------------------------------------------------------

  void _loadSettings() {
    final settings = ref.read(assistantPlatformProvider).state();
    _settings = settings;
    unawaited(
      settings.then((s) {
        if (s == null) return;
        _sendSpoken = s.sendWhatISaid;
        _readAloud = s.readAloud;
      }),
    );
  }

  /// The server recognises speech (API 30); not known yet: it is tried.
  bool get _sttSupported {
    final session = ref.read(sessionProvider);
    final revision = session is SessionPaired
        ? session.meta?.apiRevision
        : null;
    return revision == null || revision >= kSttRevision;
  }

  /// The longest recording the server takes (`/meta`'s `stt_max_s`).
  double get _sttMaxS {
    final session = ref.read(sessionProvider);
    final max = session is SessionPaired ? session.meta?.sttMaxS : null;
    return max ?? kSttDefaultMaxS;
  }

  Future<SttResult> _transcribe(Uint8List wav) async {
    final api = ref.read(apiProvider);
    if (api == null) throw const ApiUnreachable('', 'not paired');
    return api.transcribe(wav, speak: _readAloud && _computerSpeaks);
  }

  /// The microphone: listening until silence or Stop, then the text.
  Future<void> _listen() async {
    _finishOpening();
    if (!_sttSupported) {
      _say(AppLocalizations.of(context).assistVoiceServerOld);
      return;
    }
    _noteTimer?.cancel();
    _field.unfocus();
    setState(() => _note = null);
    await _reader.stop(); // the microphone: silence first
    if (!mounted) return;
    await _voice.start(maxSeconds: _sttMaxS);
  }

  /// Listen when opened (Settings → Assistant): once the pill has opened
  /// (reduced motion: with the fade's end), only when the microphone is
  /// allowed already – the surface never asks for it by itself.
  void _scheduleAutoListen() {
    _autoListen?.cancel();
    _autoListen = Timer(
      _reduced ? DelveAssistant.reducedFade : _motion.opened,
      () => unawaited(_autoListenNow()),
    );
  }

  Future<void> _autoListenNow() async {
    _autoListen = null;
    final settings = await _settings;
    if (!mounted || _closing) return;
    if (settings == null || !settings.listenWhenOpened || !_mayListen) return;
    if (await _voice.input.permission() != MicPermission.granted) return;
    if (!mounted || _closing || !_mayListen) return;
    await _listen();
  }

  /// Nothing else is going on: paired, the server takes speech, an empty
  /// field, nothing being sent.
  bool get _mayListen {
    if (ref.read(sessionProvider) is! SessionPaired || !_sttSupported) {
      return false;
    }
    return _voice.phase == VoicePhase.idle &&
        !_sending &&
        _text.text.trim().isEmpty &&
        _attachments.isEmpty;
  }

  /// The text is back: into the field; with Send what I said it goes after
  /// 1 s unless Undo or a tap on it, otherwise it waits there.
  void _heard(String text) {
    _text.value = TextEditingValue(
      text: text,
      selection: TextSelection.collapsed(offset: text.length),
    );
    _fromVoice = true;
    if (!_sendSpoken) {
      _voice.done();
      return;
    }
    _sendSpokenTimer?.cancel();
    _sendSpokenTimer = Timer(
      DelveAssistant.recognisedSend,
      () => unawaited(_sendSpokenNow()),
    );
  }

  Future<void> _sendSpokenNow() async {
    _sendSpokenTimer = null;
    if (!mounted || _voice.phase != VoicePhase.recognised) return;
    _voice.done();
    await _send();
  }

  /// Undo, or a tap on the recognised text ([edit]: the keyboard comes for
  /// it): the text stays in the field, nothing is sent.
  void _keepSpoken({bool edit = false}) {
    _sendSpokenTimer?.cancel();
    _sendSpokenTimer = null;
    _voice.done();
    if (!edit) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _field.requestFocus();
    });
  }

  /// The surface goes or a new call came: whatever the voice was doing
  /// ends, nothing is sent.
  void _stopVoice() {
    _autoListen?.cancel();
    _autoListen = null;
    _sendSpokenTimer?.cancel();
    _sendSpokenTimer = null;
    unawaited(_voice.cancel());
    unawaited(_reader.stop());
  }

  void _voiceChanged() {
    if (!mounted) return;
    final failure = _voice.failure;
    if (failure != null && failure.passing) {
      // said for a moment, like any note
      _say(_failureText(failure));
      _voice.clearFailure();
      return;
    }
    setState(() {});
  }

  String _failureText(VoiceFailure failure) {
    final l = AppLocalizations.of(context);
    return switch (failure) {
      VoiceFailure.micDenied => l.assistMicDenied,
      VoiceFailure.micBlocked => l.assistMicBlocked,
      VoiceFailure.micBusy => l.assistMicBusy,
      VoiceFailure.nothingHeard => l.assistVoiceNothing,
      VoiceFailure.sttUnavailable => l.assistVoiceUnavailable,
      VoiceFailure.sttFailed => l.assistVoiceFailed,
      VoiceFailure.badAudio => l.assistVoiceBadAudio,
      VoiceFailure.unreachable => l.assistVoiceUnreachable,
      VoiceFailure.serverTooOld => l.assistVoiceServerOld,
    };
  }

  /// A failure that stays until something else happens: the recognizer or
  /// the server (Retry sends the same recording again), the microphone
  /// blocked (the app's settings) or held by another app.
  Widget _voiceNote(VoiceFailure failure) {
    final l = AppLocalizations.of(context);
    return AssistNote(
      key: const Key('assist.voice.note'),
      kind: StatusKind.alert,
      icon: DelveIcons.error,
      text: _failureText(failure),
      actions: [
        if (_voice.canRetry)
          FilledButton.tonal(
            key: const Key('assist.voice.retry'),
            onPressed: () => unawaited(_voice.retry()),
            child: Text(l.assistVoiceRetry),
          ),
        if (failure == VoiceFailure.micBlocked)
          FilledButton.tonal(
            key: const Key('assist.voice.settings'),
            onPressed: () => unawaited(_openMicSettings()),
            child: Text(l.assistMicSettings),
          ),
      ],
    );
  }

  /// The app's page in the system settings; the surface goes meanwhile.
  Future<void> _openMicSettings() async {
    await _voice.input.openSettings();
    if (!mounted) return;
    _voice.clearFailure();
    await _dismiss();
  }

  // --- reading aloud ------------------------------------------------------------

  ServerMeta? get _meta {
    final session = ref.read(sessionProvider);
    return session is SessionPaired ? session.meta : null;
  }

  /// The computer has a voice (API 31 and `/meta`'s `tts`).
  bool get _computerSpeaks {
    final meta = _meta;
    return meta != null &&
        meta.apiRevision >= kTtsRevision &&
        (meta.tts ?? false);
  }

  void _readerChanged() {
    if (!mounted) return;
    if (_reader.trouble == ReadTrouble.noVoice) {
      _reader.clearTrouble();
      _say(
        AppLocalizations.of(context).assistReadNoVoice,
        kind: StatusKind.alert,
      );
      return;
    }
    setState(() {});
  }

  /// The answer to a spoken question is read aloud by itself once its run
  /// has finished (Read answers aloud on) – the run's last answer, once.
  void _readWhenDone(ChatData data, MessageRow answer, MessageRow? asked) {
    if (!_readAloud || _readOnce.contains(answer.id)) return;
    final spoken = asked?.clientMsgId;
    if (spoken == null || !_spokenIds.contains(spoken)) return;
    final run = answer.runId == null ? null : data.runs[answer.runId];
    if (answer.status != 'final' ||
        (run?.status ?? 'completed') != 'completed') {
      return;
    }
    final last = data.messages
        .where((m) => m.role == 'assistant' && m.runId == answer.runId)
        .lastOrNull;
    if (last?.id != answer.id || answer.content.trim().isEmpty) return;
    _readOnce.add(answer.id);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      // the microphone or a new question came first: not now
      if (!mounted || _closing || _sending) return;
      if (_voice.phase != VoicePhase.idle) return;
      unawaited(_reader.read(answer.id, answer.content));
    });
  }

  // --- build -------------------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final session = ref.watch(sessionProvider);
    final paired = session is SessionPaired;
    final phase = ref.watch(
      connectionStatusProvider.select((s) => s.value?.phase),
    );
    final live = phase == ConnectionPhase.live;
    final noConnection =
        paired &&
        (phase == ConnectionPhase.authFailed ||
            (_graceOver && phase == ConnectionPhase.backoff));

    // the system view: whether the model reads images, llama-server's state
    if (paired && !_systemAsked) {
      _systemAsked = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        unawaited(
          ref.read(systemProvider.notifier).refresh().catchError((Object _) {}),
        );
      });
    }
    final llama = ref.watch(systemProvider.select((v) => v.info?.llama));

    final id = _conversationId;
    final first = _firstClientMsgId;
    final data = id == null ? null : ref.watch(chatProvider(id)).value;
    final liveRun = id == null ? null : ref.watch(liveRunsProvider)[id];
    final created = first == null
        ? null
        : ref.watch(_assistCreatedProvider(first)).value;
    if (created != null) _follow(created.conversationId);
    final current = first == null || id != null
        ? null
        : ref.watch(_assistOutboxProvider(first)).value;
    if (current != null) _lastOutbox = current;

    final items = <Widget>[
      if (data != null)
        ..._items(data, liveRun, connected: live, llama: llama)
      else if (created != null)
        _question(
          ValueKey('msg.${created.id}'),
          created.content,
          created.attachments,
          created.context,
        )
      else if (current ?? (first != null ? _lastOutbox : null)
          case final outbox?)
        _outbox(outbox, forget: true),
    ];

    final stopTarget = data?.openRuns.firstOrNull;
    final thinking = data?.conversation?.thinking ?? _thinking;
    final canAttach = ref.watch(attachmentApiProvider) != null;
    final hasDraft =
        _text.text.trim().isNotEmpty ||
        !_attachments.isEmpty ||
        _screenAttached;
    final voice = _voice.phase;
    final action = switch (voice) {
      VoicePhase.listening => AssistAction.listening,
      VoicePhase.transcribing => AssistAction.transcribing,
      _ =>
        hasDraft
            ? AssistAction.send
            : stopTarget != null
            ? AssistAction.stop
            : AssistAction.mic,
    };
    // J6: Send held saves a note – only text, nothing attached
    final canHold =
        paired &&
        !_closing &&
        action == AssistAction.send &&
        _attachments.isEmpty &&
        !_screenAttached;
    final PillVoice? pillVoice = switch (voice) {
      VoicePhase.idle => null,
      VoicePhase.listening => PillListening(
        levels: _voice.levels,
        elapsed: _voice.elapsed,
      ),
      VoicePhase.transcribing => PillTranscribing(
        levels: _voice.levels,
        elapsed: _voice.elapsed,
      ),
      VoicePhase.recognised => PillRecognised(
        text: _voice.text ?? _text.text,
        onEdit: () => _keepSpoken(edit: true),
        onUndo: _keepSpoken,
      ),
    };

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) unawaited(_dismiss());
      },
      child: Scaffold(
        backgroundColor: Colors.transparent,
        resizeToAvoidBottomInset: false,
        // H4b (N990, Ákos 12-07): a long press on a question or an answer
        // lifts it and docks its menu, as in the chat; the menu may stand
        // over the dim above the card
        body: MessageMenuScope(
          onQuote: _quote,
          screen: true,
          child: AnimatedBuilder(
            animation: Listenable.merge([_open, _close, _drag, _expand]),
            builder: (context, _) => _layout(
              context,
              session: session,
              paired: paired,
              noConnection: noConnection,
              items: items,
              pill: (reveal) => AssistPill(
                controller: _text,
                focus: _field,
                // J6: the field still takes text with no connection
                enabled: paired,
                live: !noConnection,
                hold: canHold ? _hold : null,
                noting: _holding,
                shakes: _shakes,
                hint: id == null && first == null
                    ? l.assistHint
                    : l.assistFollowUpHint,
                thinking: thinking,
                onThinking: () => _toggleThinking(thinking),
                onAdd: canAttach ? () => unawaited(_add()) : null,
                action: action,
                onAction: switch (action) {
                  AssistAction.send => () => unawaited(_send()),
                  AssistAction.stop => () {
                    context.haptic(HapticRecipe.stop);
                    unawaited(_stop(stopTarget!.runId));
                  },
                  AssistAction.mic => () => unawaited(_listen()),
                  AssistAction.listening => () => unawaited(_voice.finish()),
                  AssistAction.transcribing => null,
                },
                reveal: reveal,
                voice: pillVoice,
              ),
            ),
          ),
        ),
      ),
    );
  }

  /// Everything placed for the current motion values.
  Widget _layout(
    BuildContext context, {
    required SessionState session,
    required bool paired,
    required bool noConnection,
    required List<Widget> items,
    required Widget Function(PillReveal reveal) pill,
  }) {
    final l = AppLocalizations.of(context);
    final mq = MediaQuery.of(context);
    final height = mq.size.height;
    final keyboard = mq.viewInsets.bottom;
    final bottom = math.max(keyboard, mq.viewPadding.bottom);

    // --- where the motion stands
    final t = _open.value;
    final c = _close.value;
    // opening: a disc from the power button to the pill's left end, the
    // pill rightwards out of it, the microphone, its contents; the dim
    // spreads from the button (reduced motion: everything fades)
    final button = DelveAssistant.powerButton(mq.size, _rotation);
    final OpeningFrame? f = _reduced
        ? null
        : _motion.at(
            t * _motion.totalMs,
            button: button,
            start: DelveAssistant.discStart(mq.size, _rotation),
            target: Offset(
              DelveAssistant.sideMargin + DelveAssistant.pillHeight / 2,
              height -
                  bottom -
                  DelveAssistant.sideMargin -
                  DelveAssistant.pillHeight / 2,
            ),
            size: mq.size,
          );
    final double scrimAlpha;
    final double scrimRadius;
    final double contents;
    final double chips;
    final double discScale;
    final double discOpacity;
    final double background;
    if (f == null) {
      scrimAlpha = t;
      scrimRadius = double.infinity;
      contents = t;
      chips = t;
      discScale = 1;
      discOpacity = t;
      background = t;
    } else {
      scrimAlpha = f.scrimAlpha;
      scrimRadius = f.scrimRadius;
      contents = f.contents;
      chips = f.chips;
      discScale = f.micScale;
      discOpacity = f.micOpacity;
      background = f.pillShown ? 1 : 0;
    }
    // closing by tap / back: contents fade in 60 ms, the pill closes to the
    // microphone (during the opening: to its left end), the scrim fades
    final fadeOut = 1 - const Interval(0, 0.375).transform(c);
    final width = _closing && c > 0
        ? lerpDouble(_closeFromWidth, 0, Curves.easeInCubic.transform(c))!
        : (f?.pillWidth ?? 1);
    final dragFade = (1 - _drag.value / DelveAssistant.scrimDragSpan).clamp(
      0.0,
      1.0,
    );
    final scrim = DelveAssistant.scrimOpacity * scrimAlpha * (1 - c) * dragFade;
    final reveal = PillReveal(
      width: _reduced ? 1 : width,
      fromLeft: !_closing || _closeFromLeft,
      background: background * (_reduced ? 1 - c : 1),
      contents: contents * fadeOut,
      discScale: discScale,
      discOpacity: discOpacity * (1 - const Interval(0.6, 1).transform(c)),
    );

    // --- heights: the surface at most 65 % of the screen above the bottom
    // inset (the keyboard's top when it is up); extended, up to the status
    // bar
    final space = height - keyboard;
    final limit = DelveAssistant.heightLimitFraction * space;
    final cardAt65 = math.max(
      0.0,
      limit - DelveAssistant.sideMargin - _lower - DelveAssistant.gap,
    );
    final cardAtTop = math.max(
      cardAt65,
      height -
          bottom -
          mq.viewPadding.top -
          8 -
          DelveAssistant.sideMargin -
          _lower -
          DelveAssistant.gap,
    );
    final cardMax = lerpDouble(
      cardAt65,
      cardAtTop,
      _expand.value.clamp(0.0, 1.0),
    )!;

    final Widget? card;
    if (session is SessionUnpaired || session is SessionServerTooOld) {
      final tooOld = session is SessionServerTooOld;
      card = AssistPairCard(
        title: tooOld ? l.assistServerTooOldTitle : l.assistNotPairedTitle,
        text: tooOld ? l.assistServerTooOldText : l.assistNotPairedText,
        action: tooOld ? l.assistOpenDelve : l.assistOpenToPair,
        onAction: () => unawaited(widget.window.openInDelve(null)),
      );
    } else if (items.isNotEmpty) {
      card = _card(items, cardMax, cardAtTop - cardAt65);
    } else {
      card = null;
    }

    final failure = paired ? _voice.failure : null;
    final note = _offlineHint && paired
        ? AssistNote(
            key: const Key('assist.offlineHint'),
            kind: StatusKind.warn,
            icon: DelveIcons.power,
            text: l.assistOfflineHold,
          )
        : noConnection
        ? AssistNote(
            key: const Key('assist.noConnection'),
            kind: StatusKind.alert,
            icon: DelveIcons.offline,
            text: l.assistNoConnection,
          )
        : failure != null
        ? _voiceNote(failure)
        : _note == null
        ? null
        : AssistNote(
            key: const Key('assist.note'),
            kind: _noteKind,
            icon: _noteKind == StatusKind.alert
                ? DelveIcons.error
                : DelveIcons.info,
            text: _note!,
          );
    final screen = paired ? _screen : null;
    final hasChips =
        paired &&
        (screen != null || !_attachments.isEmpty || _conversationId != null);
    // the Screen chip at the left (its own width, at most about half the
    // row when more chips share it), the attachments, Continue at the right
    final others = !_attachments.isEmpty || _conversationId != null;
    final chipRow = !hasChips
        ? null
        : LayoutBuilder(
            builder: (context, box) => Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                if (screen != null)
                  ConstrainedBox(
                    constraints: BoxConstraints(
                      maxWidth: box.maxWidth * (others ? 0.55 : 1),
                    ),
                    child: AssistScreenChip(
                      screen: screen,
                      attached: _screenAttached,
                      shot: _screenShot,
                      busy: _screenAttached && _screenFiles.busy,
                      unavailable: screen.unavailable(
                        readsImages: _readsImages,
                      ),
                      onAttach: () => _attachScreen(shot: _screenShot),
                      onRemove: _removeScreen,
                      onMenu: (anchor) => unawaited(_screenMenu(anchor)),
                    ),
                  ),
                if (screen != null && !_attachments.isEmpty)
                  const SizedBox(width: DelveTokens.space2),
                Expanded(
                  child: _attachments.isEmpty
                      ? const SizedBox.shrink()
                      : DraftAttachmentStrip(controller: _attachments),
                ),
                if (_conversationId != null) ...[
                  const SizedBox(width: DelveTokens.space2),
                  AssistContinueChip(onPressed: _continue),
                ],
              ],
            ),
          );

    final lower = _MeasuredLower(
      onHeight: (h) {
        if ((h - _lower).abs() > 0.5) setState(() => _lower = h);
      },
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (note != null) ...[
            Opacity(opacity: (chips * fadeOut).clamp(0.0, 1.0), child: note),
            const SizedBox(height: DelveAssistant.gap),
          ],
          // J6b (Ákos 12-13): the saved card in a row of its own above the
          // chips – over them it covered the Screen chip; the chips and the
          // pill stay, an open answer card slides up while it stands
          AnimatedSize(
            duration: _reduced ? Duration.zero : DelveAssistant.savedIn,
            curve: Curves.easeOutCubic,
            alignment: Alignment.bottomCenter,
            child: switch (_saved) {
              null => const SizedBox.shrink(),
              final saved => Padding(
                padding: const EdgeInsets.only(bottom: DelveAssistant.gap),
                child: Opacity(
                  opacity: fadeOut.clamp(0.0, 1.0),
                  child: AssistSavedCard(
                    key: ValueKey('assist.saved.${saved.note.id}'),
                    folder: saved.folder,
                    onOpen: _openSaved,
                    onUndo: () => unawaited(_undoSaved()),
                  ),
                ),
              ),
            },
          ),
          if (chipRow != null) ...[
            Opacity(opacity: (chips * fadeOut).clamp(0.0, 1.0), child: chipRow),
            const SizedBox(height: DelveAssistant.gap),
          ],
          if (paired || session is SessionLoading)
            // while the landed disc still bounces, the pill goes with it
            Transform.translate(
              offset: f?.pillShift ?? Offset.zero,
              child: pill(reveal),
            ),
        ],
      ),
    );

    final surface = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // the card grows by itself (_GrowingCard): nothing around it may
        // clip it
        if (card != null)
          Opacity(
            opacity: (contents * fadeOut).clamp(0.0, 1.0),
            child: Padding(
              padding: const EdgeInsets.only(bottom: DelveAssistant.gap),
              child: card,
            ),
          ),
        // the lower part takes the drags that close the surface
        GestureDetector(
          key: const Key('assist.lower'),
          behavior: HitTestBehavior.translucent,
          onVerticalDragUpdate: _dragUpdate,
          onVerticalDragEnd: (d) => unawaited(_dragEnd(d)),
          child: Listener(onPointerDown: (_) => _finishOpening(), child: lower),
        ),
      ],
    );

    return Stack(
      children: [
        Positioned.fill(
          child: GestureDetector(
            key: const Key('assist.scrim'),
            behavior: HitTestBehavior.opaque,
            onTap: () => unawaited(_dismiss()),
            child: CustomPaint(
              key: const Key('assist.scrim.paint'),
              painter: AssistScrimPainter(
                alpha: scrim,
                origin: button,
                radius: scrimRadius,
              ),
              child: const SizedBox.expand(),
            ),
          ),
        ),
        // the opening's disc, until the pill takes over
        if (f != null && !f.pillShown && f.discOpacity > 0)
          _disc(context, f, fadeOut),
        Positioned(
          left: DelveAssistant.sideMargin,
          right: DelveAssistant.sideMargin,
          bottom: bottom + DelveAssistant.sideMargin,
          child: Transform.translate(
            offset: Offset(0, _drag.value),
            child: surface,
          ),
        ),
        // N1152: a saved text on its way into its pill (under the pills)
        if (_flight case final flight?)
          AssistTextFlight(
            key: const Key('assist.flight'),
            text: flight.text,
            from: flight.from,
            to: flight.to,
            style: context.text.bodyLarge!.copyWith(fontSize: 16, height: 1.5),
            onDone: _flown,
          ),
        // J6: the folders' pills while Send is held (and on their way back)
        if ((_holdDisc, _holdPill) case (final disc?, final at?))
          Positioned.fill(
            child: AssistFolderPills(
              key: _pills,
              folders: _folders,
              disc: disc,
              bottom: at.top - DelveAssistant.folderGap,
              right: mq.size.width - disc.right,
              out: _holding,
              hot: _hot,
              onGone: () {
                if (!mounted || _holding) return;
                setState(() {
                  _holdDisc = null;
                  _holdPill = null;
                });
              },
            ),
          ),
      ],
    );
  }

  /// The opening's disc: the pill's body, round, around the frame's disc
  /// centre (half off the edge while it is on the button).
  Widget _disc(BuildContext context, OpeningFrame f, double fadeOut) {
    final r = f.discScale * DelveAssistant.pillHeight / 2;
    return Positioned(
      left: f.disc.dx - r,
      top: f.disc.dy - r,
      width: 2 * r,
      height: 2 * r,
      child: IgnorePointer(
        child: Opacity(
          opacity: (f.discOpacity * fadeOut).clamp(0.0, 1.0),
          child: DecoratedBox(
            key: const Key('assist.disc'),
            decoration: assistPillBody(context.colors, radius: r),
          ),
        ),
      ),
    );
  }

  /// The answer card: one card for the whole exchange, newest at the
  /// bottom; past its limit it scrolls inside and gets the handle, which
  /// stays while the card is extended even when all of it fits there –
  /// it is what brings the card back to 65 % (Ákos, 12-04). Its frame stays
  /// whole while it grows ([_GrowingCard]).
  Widget _card(List<Widget> items, double maxHeight, double span) {
    final cs = context.colors;
    final handle = _overflow || _expand.value > 0.001;
    final scroll = NotificationListener<ScrollMetricsNotification>(
      onNotification: (n) {
        // only the card's own scroll view: the answer's selectable text has
        // scrollables of its own that never overflow, and their reports
        // took the handle away and back with every streamed word
        if (n.depth == 0) _checkOverflow();
        return false;
      },
      child: SingleChildScrollView(
        key: const Key('assist.card.scroll'),
        controller: _cardScroll,
        // the newest at the bottom, kept in view while it streams
        reverse: true,
        padding: EdgeInsets.fromLTRB(
          DelveAssistant.cardPadding,
          handle ? 0 : DelveAssistant.cardPadding,
          DelveAssistant.cardPadding,
          DelveAssistant.cardPadding,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final (i, item) in items.indexed) ...[
              if (i > 0) const SizedBox(height: DelveAssistant.cardGap),
              item,
            ],
          ],
        ),
      ),
    );
    return _GrowingCard(
      frame: (body) => Container(
        key: const Key('assist.card'),
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(
          color: cs.surfaceContainer,
          borderRadius: BorderRadius.circular(DelveAssistant.cardRadius),
          border: Border.all(
            color: cs.outlineVariant,
            width: DelveTokens.hairline,
          ),
          boxShadow: const [
            BoxShadow(
              color: Color(0x73000000),
              blurRadius: 24,
              offset: Offset(0, 8),
            ),
          ],
        ),
        child: ConstrainedBox(
          constraints: BoxConstraints(maxHeight: maxHeight),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (handle)
                GestureDetector(
                  key: const Key('assist.handle'),
                  behavior: HitTestBehavior.opaque,
                  onVerticalDragStart: _handleStart,
                  onVerticalDragUpdate: (d) => _handleUpdate(d, span),
                  onVerticalDragEnd: _handleEnd,
                  child: SizedBox(
                    height: DelveAssistant.handleZone + 8,
                    child: Center(
                      child: TweenAnimationBuilder<double>(
                        tween: Tween(begin: 0, end: 1),
                        duration: const Duration(milliseconds: 150),
                        builder: (context, o, child) =>
                            Opacity(opacity: o, child: child),
                        child: Container(
                          width: DelveAssistant.handle.width,
                          height: DelveAssistant.handle.height,
                          decoration: BoxDecoration(
                            color: cs.outline,
                            borderRadius: BorderRadius.circular(2),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              Flexible(child: body),
            ],
          ),
        ),
      ),
      child: scroll,
    );
  }

  /// The handle shows while the card's content is taller than the card –
  /// read from the card's scroll position as it is now, not from the
  /// report that asked.
  void _checkOverflow() {
    if (!mounted) return;
    if (SchedulerBinding.instance.schedulerPhase ==
        SchedulerPhase.persistentCallbacks) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _checkOverflow());
      return;
    }
    if (!_cardScroll.hasClients) return;
    final position = _cardScroll.position;
    if (!position.hasContentDimensions) return;
    final over = position.maxScrollExtent > 0.5;
    if (over != _overflow) setState(() => _overflow = over);
  }

  /// The chat oldest first: the questions, an answer per run, then what is
  /// still in the outbox.
  List<Widget> _items(
    ChatData data,
    LiveRun? live, {
    required bool connected,
    LlamaInfo? llama,
  }) {
    final pct = data.conversation?.contextPct;
    final model = llama == null
        ? null
        : llama.model ?? llama.presetNamed(llama.preset)?.model;
    final meta = [?model, if (pct != null) '${pct.round()}%'].join(' ');
    return [
      for (final m in data.messages)
        switch (m.role) {
          'user' => _question(
            ValueKey('msg.${m.id}'),
            m.content,
            m.attachments,
            m.context,
          ),
          'assistant' => _run(
            data,
            m,
            live,
            connected: connected,
            llama: llama,
            meta: meta.isEmpty ? null : meta,
          ),
          _ => SystemLine(key: ValueKey('msg.${m.id}'), text: m.content),
        },
      for (final o in data.outbox) _outbox(o),
    ];
  }

  Widget _run(
    ChatData data,
    MessageRow m,
    LiveRun? live, {
    required bool connected,
    LlamaInfo? llama,
    String? meta,
  }) {
    final asked = _askedOf(data, m);
    _readWhenDone(data, m, asked);
    return AssistRun(
      key: ValueKey('msg.${m.id}'),
      message: m,
      run: m.runId == null ? null : data.runs[m.runId],
      steps: m.runId == null
          ? const <ToolStepRow>[]
          : data.steps[m.runId] ?? const <ToolStepRow>[],
      approvals: data.approvals,
      live: live != null && live.runId == m.runId ? live : null,
      llamaIntent: llama?.intent,
      llamaStatus: llama?.status,
      meta: meta,
      reading: _reader.viewOf(m.id),
      actions: AssistRunActions(
        onAnswer: connected ? _answer : null,
        onStartLlama: () => unawaited(_startLlama()),
        onCancel: (runId) => unawaited(_stop(runId)),
        onRetry: asked == null ? null : () => _retry(asked),
        onRead: (answer) => unawaited(_reader.read(answer.id, answer.content)),
        onStopReading: () => unawaited(_reader.stop()),
      ),
    );
  }

  /// The question that started [answer]'s run.
  MessageRow? _askedOf(ChatData data, MessageRow answer) {
    final runId = answer.runId;
    if (runId == null) return null;
    return data.messages
        .where((u) => u.role == 'user' && u.runId == runId)
        .firstOrNull;
  }

  /// A question still in the outbox: the bubble with its state; a failed
  /// one offers Retry and Discard.
  Widget _outbox(OutboxRow row, {bool forget = false}) {
    final actions = ref.read(chatActionsProvider);
    return OutboxBubble(
      key: ValueKey('outbox.${row.clientMsgId}'),
      row: row,
      onRetry: () => unawaited(actions?.retry(row.clientMsgId)),
      onDiscard: () {
        unawaited(actions?.discard(row.clientMsgId));
        if (forget) {
          setState(() {
            _firstClientMsgId = null;
            _lastOutbox = null;
          });
        }
      },
    );
  }
}

/// A saved text on its way into its pill (N1152): from where it stood in
/// the field to the pill's middle; the card after it.
class _NoteFlight {
  const _NoteFlight(this.text, this.from, this.to, this.saved);

  final String text;
  final Rect from;
  final Offset to;
  final _SavedNote saved;
}

/// The note just saved (J6): what its card says, and the text it was (an
/// Undo puts it back).
class _SavedNote {
  const _SavedNote(this.note, this.folder, this.text);

  final MailboxNote note;
  final String folder;
  final String text;
}

/// The computer's side of reading aloud: `/tts/prepare` and `/tts` (API
/// 31); an older server cuts nothing up and has no voice.
class _ApiSpeech implements SpeechSource {
  _ApiSpeech({required this.api, required this.meta});

  final DelveApi? Function() api;
  final ServerMeta? Function() meta;

  int get _revision => meta()?.apiRevision ?? 0;

  DelveApi get _api => api() ?? (throw const ApiUnreachable('', 'not paired'));

  @override
  bool get hasVoice => _revision >= kTtsRevision && (meta()?.tts ?? false);

  @override
  Future<List<String>?> prepare(String markdown) async {
    final api = _api;
    if (_revision < kTtsRevision) return null;
    return (await api.ttsPrepare(markdown)).segments;
  }

  @override
  Future<WavAudio> speak(String text, CancelToken cancel) async {
    final wav = readWav(await _api.tts(text, cancel: cancel));
    if (wav == null) throw const ApiBadResponse('not a PCM16 mono WAV');
    return wav;
  }
}

/// Tells [onHeight] its child's height after each layout that changed it.
class _MeasuredLower extends StatefulWidget {
  const _MeasuredLower({required this.onHeight, required this.child});

  final ValueChanged<double> onHeight;
  final Widget child;

  @override
  State<_MeasuredLower> createState() => _MeasuredLowerState();
}

class _MeasuredLowerState extends State<_MeasuredLower> {
  final _key = GlobalKey();
  double? _last;

  @override
  Widget build(BuildContext context) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final box = _key.currentContext?.findRenderObject() as RenderBox?;
      if (box == null || !box.hasSize) return;
      final h = box.size.height;
      if (_last == h) return;
      _last = h;
      widget.onHeight(h);
    });
    return KeyedSubtree(key: _key, child: widget.child);
  }
}

/// The answer card's growth. It comes once out of nothing (250 ms: its
/// height from 0, faded in), then follows its content line by line
/// (150 ms). Only the height of what is inside the frame moves, and it is
/// top-aligned: the card's top edge and its text rise together and a new
/// line is uncovered at the bottom – the corners, the border and the top of
/// the question are never cut (a streamed answer used to make them flicker).
class _GrowingCard extends StatefulWidget {
  const _GrowingCard({required this.frame, required this.child});

  /// The card around [child]'s visible part (decoration, limit, handle).
  final Widget Function(Widget body) frame;
  final Widget child;

  @override
  State<_GrowingCard> createState() => _GrowingCardState();
}

class _GrowingCardState extends State<_GrowingCard>
    with SingleTickerProviderStateMixin {
  late final AnimationController _appear = AnimationController(
    vsync: this,
    duration: DelveAssistant.cardAppear,
  );
  bool _started = false;
  bool _reduced = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _reduced = MediaQuery.disableAnimationsOf(context);
    if (_started) return;
    _started = true;
    if (_reduced) {
      _appear.value = 1;
    } else {
      unawaited(_appear.forward());
    }
  }

  @override
  void dispose() {
    _appear.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // the same tree all the time: the scroll view keeps its place
    return AnimatedBuilder(
      animation: _appear,
      builder: (context, body) {
        final t = Curves.easeOutCubic.transform(_appear.value);
        return Opacity(
          opacity: t,
          child: widget.frame(
            ClipRect(
              child: Align(
                alignment: Alignment.topCenter,
                heightFactor: t,
                child: body,
              ),
            ),
          ),
        );
      },
      child: AnimatedSize(
        duration: _reduced ? Duration.zero : DelveAssistant.lineGrow,
        curve: Curves.easeOutCubic,
        alignment: Alignment.topCenter,
        child: widget.child,
      ),
    );
  }
}

/// The dim over the other app. In the opening it spreads from the power
/// button ([origin]) behind a soft front – [radius] its outer edge,
/// [DelveAssistant.scrimFeather] wide; from then on (an infinite
/// [radius]), and while it closes or is dragged, it is even.
class AssistScrimPainter extends CustomPainter {
  const AssistScrimPainter({
    required this.alpha,
    this.origin = Offset.zero,
    this.radius = double.infinity,
  });

  /// The dim's opacity behind the front.
  final double alpha;
  final Offset origin;
  final double radius;

  // a smoothstep over the front: no visible edge where it starts or ends
  static const _ramp = [1.0, 0.844, 0.5, 0.156, 0.0];
  static const _stops = [0.0, 0.25, 0.5, 0.75, 1.0];

  @override
  void paint(Canvas canvas, Size size) {
    if (alpha <= 0 || radius <= 0) return;
    final paint = Paint();
    if (radius.isInfinite) {
      paint.color = Colors.black.withValues(alpha: alpha);
    } else {
      final inner = ((radius - DelveAssistant.scrimFeather) / radius).clamp(
        0.0,
        1.0,
      );
      paint.shader = ui.Gradient.radial(
        origin,
        radius,
        [
          Colors.black.withValues(alpha: alpha),
          for (final a in _ramp) Colors.black.withValues(alpha: alpha * a),
        ],
        [0.0, for (final s in _stops) inner + (1 - inner) * s],
      );
    }
    canvas.drawRect(Offset.zero & size, paint);
  }

  @override
  bool shouldRepaint(AssistScrimPainter old) =>
      old.alpha != alpha || old.origin != origin || old.radius != radius;
}
