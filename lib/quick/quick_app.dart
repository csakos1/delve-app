import 'dart:async';
import 'dart:io';
import 'dart:math' as math;

import 'package:desktop_drop/desktop_drop.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../api/protocol.dart';
import '../app/chat.dart';
import '../app/layout.dart';
import '../app/providers.dart';
import '../app/session.dart';
import '../app/system.dart';
import '../attachments/attachment_store.dart';
import '../attachments/composer_attachments.dart';
import '../attachments/image_prep.dart';
import '../attachments/picker.dart';
import '../data/db/database.dart';
import '../l10n/app_localizations.dart';
import '../sync/connection_status.dart';
import '../sync/live_runs.dart';
import '../sync/sync_lifecycle.dart';
import '../sync/sync_providers.dart';
import '../theme/delve_theme.dart';
import '../ui/chat/attachments.dart';
import '../ui/chat/chat_items.dart';
import '../ui/desktop/intake.dart';
import '../ui/widgets/delve_mark.dart';
import '../ui/widgets/page_scaffolds.dart';
import 'region.dart';

/// Closes Quick ask (Esc): the process ends. A run that is going on goes on
/// on the server; the chat stays there.
void quickClose() => exit(0);

/// Continue in Delve: the app opens the chat ([id]) – a running one is
/// asked over D-Bus by the runner, otherwise it starts with the chat –, then
/// Quick ask closes.
Future<void> quickContinue(String id) async {
  try {
    await Process.start(Platform.resolvedExecutable, [
      '--open-chat',
      id,
    ], mode: ProcessStartMode.detached);
  } on Object {
    // the chat is on the server: the app's list has it anyway
  }
  exit(0);
}

/// Quick ask's window as the runner sizes it (`delve/quick`): it is as tall
/// as its content, up to [maxHeight].
abstract class QuickWindow {
  /// How tall the window may grow (60 % of the monitor's height).
  Future<double> maxHeight();

  /// The window's height to [height] (the width stays).
  void resize(double height);

  /// Off the screen while a region is cut out (Ú2b).
  Future<void> hide();

  /// Back on the screen, in its place, focused.
  Future<void> show();

  /// What the runner says: [onRegion] – a later `--quick --region`;
  /// [onFocusOut] – the window lost the focus.
  void listen({
    required void Function() onRegion,
    required void Function() onFocusOut,
  });
}

/// The Linux runner's `delve/quick` channel; without a runner (another
/// platform) nothing happens.
class ChannelQuickWindow implements QuickWindow {
  const ChannelQuickWindow();

  static const _channel = MethodChannel('delve/quick');

  @override
  Future<double> maxHeight() async {
    try {
      final h = await _channel.invokeMethod<int>('maxHeight');
      return (h ?? 600).toDouble();
    } on Object {
      return 600;
    }
  }

  @override
  void resize(double height) {
    unawaited(
      _channel
          .invokeMethod<void>('resize', height.ceil())
          .catchError((Object _) {}),
    );
  }

  @override
  Future<void> hide() =>
      _channel.invokeMethod<void>('hide').catchError((Object _) {});

  @override
  Future<void> show() =>
      _channel.invokeMethod<void>('show').catchError((Object _) {});

  @override
  void listen({
    required void Function() onRegion,
    required void Function() onFocusOut,
  }) {
    _channel.setMethodCallHandler((call) async {
      switch (call.method) {
        case 'region':
          onRegion();
        case 'focusOut':
          onFocusOut();
      }
      return null;
    });
  }
}

final _quickCreatedProvider = StreamProvider.autoDispose
    .family<MessageRow?, String>(
      (ref, clientMsgId) =>
          ref.watch(databaseProvider).watchMessageByClientId(clientMsgId),
    );

final _quickOutboxProvider = StreamProvider.autoDispose
    .family<OutboxRow?, String>(
      (ref, clientMsgId) =>
          ref.watch(databaseProvider).watchOutboxRow(clientMsgId),
    );

/// Quick ask (Ú2): the Linux build's `--quick`, a spotlight over the
/// desktop – a window of its own (`hu.csakos.delve.quick`, floated, placed
/// and rounded by a Hyprland window rule) that is only the palette's field
/// until something is asked, then grows downwards with the answer (up to
/// 60 % of the screen, then the answer scrolls). One agent chat: the
/// question, the answer streaming in, follow-ups in the same field. The
/// app's pairing from the keyring and its socket; a database of its own in
/// memory (main.dart).
class QuickApp extends StatelessWidget {
  const QuickApp({
    super.key,
    this.onClose = quickClose,
    this.onContinue = quickContinue,
    this.window = const ChannelQuickWindow(),
    this.startWithRegion = false,
    this.focusGrace = const Duration(milliseconds: 600),
  });

  /// Esc (tests count it).
  final void Function() onClose;

  /// Continue in Delve with the chat's id (tests note it).
  final Future<void> Function(String id) onContinue;

  /// The window's height (tests note it).
  final QuickWindow window;

  /// `--quick --region`: a region is cut out first (Ú2b).
  final bool startWithRegion;

  /// A lost focus this soon after the window showed does not close it (the
  /// compositor moves the focus around while it maps the window).
  final Duration focusGrace;

  @override
  Widget build(BuildContext context) {
    final theme = delveDesktopTheme(buildDelveTheme());
    return MaterialApp(
      onGenerateTitle: (context) => AppLocalizations.of(context).quickTitle,
      debugShowCheckedModeBanner: false,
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
      home: DesktopLayout(
        child: SyncLifecycle(
          child: QuickAskScreen(
            onClose: onClose,
            onContinue: onContinue,
            window: window,
            startWithRegion: startWithRegion,
            focusGrace: focusGrace,
          ),
        ),
      ),
    );
  }
}

/// The spotlight: the field (the Delve mark, the question, Thinking, Stop
/// while a run goes), and under a hairline – once something was asked – the
/// chat and a line of keys with Continue in Delve. Enter sends (Shift+Enter
/// a new line), Esc closes, Ctrl+O continues in the app. The first message
/// starts a new agent chat; once the server has made a message of it the
/// window follows that chat. An approval is answered here like in the app.
/// Attachments (Ú2b) like the desktop composer's: Ctrl+V of an image or of
/// copied files, files dropped on the window, Region (`slurp` + `grim`, the
/// window hidden meanwhile; `--quick --region` starts with it) – under the
/// field as chips. While nothing was asked yet, the window closes when it
/// loses the focus.
class QuickAskScreen extends ConsumerStatefulWidget {
  const QuickAskScreen({
    super.key,
    required this.onClose,
    required this.onContinue,
    required this.window,
    this.startWithRegion = false,
    this.focusGrace = const Duration(milliseconds: 600),
  });

  final void Function() onClose;
  final Future<void> Function(String id) onContinue;
  final QuickWindow window;
  final bool startWithRegion;
  final Duration focusGrace;

  @override
  ConsumerState<QuickAskScreen> createState() => _QuickAskScreenState();
}

class _QuickAskScreenState extends ConsumerState<QuickAskScreen> {
  final _text = TextEditingController();
  final _field = FocusNode(debugLabel: 'quick.field');
  final _content = GlobalKey();

  /// The chat once the server has made it.
  String? _conversationId;

  /// The outbox entry of the first message.
  String? _firstClientMsgId;

  /// The last outbox entry of the first message seen (the entry may be gone
  /// a frame before the message made of it is there).
  OutboxRow? _lastOutbox;

  /// Thinking for the new chat; off by default (a quick answer).
  bool _thinking = false;

  bool _sending = false;

  /// The field took the focus once it could (it is disabled until paired).
  bool _focused = false;

  /// How tall the window may grow; until the runner says, 600.
  double _maxHeight = 600;

  /// The height last asked of the window.
  double? _height;

  ChatActions? _opened;

  /// The next message's images and files (Ú2b).
  late final ComposerAttachments _attachments;

  /// Picked before the pairing was read (a `--region` start): added once
  /// uploads can go.
  final List<PickedAttachment> _pending = [];

  /// A region is being cut out: the window is hidden.
  bool _capturing = false;

  /// Files are dragged over the window.
  bool _dragOver = false;

  /// A short line under the field (what was left out, a region that
  /// failed); gone after a few seconds.
  String? _note;
  Timer? _noteTimer;

  /// The system view (whether the loaded model reads images) was asked for.
  bool _systemAsked = false;

  /// When the window showed last (the focus grace counts from it).
  DateTime _shownAt = DateTime.now();

  @override
  void initState() {
    super.initState();
    _text.addListener(() => setState(() {}));
    _attachments = ComposerAttachments(
      api: () => mounted ? ref.read(attachmentApiProvider) : null,
      prep: ref.read(imagePrepProvider),
      cache: ref.read(attachmentCacheProvider),
    )..addListener(_attachmentsChanged);
    unawaited(
      widget.window.maxHeight().then((h) {
        if (mounted) setState(() => _maxHeight = h);
      }),
    );
    widget.window.listen(
      onRegion: () => unawaited(_region()),
      onFocusOut: _focusOut,
    );
    if (widget.startWithRegion) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) unawaited(_region(atStart: true));
      });
    }
  }

  @override
  void dispose() {
    _opened?.close();
    _noteTimer?.cancel();
    _attachments
      ..removeListener(_attachmentsChanged)
      ..dispose();
    _text.dispose();
    _field.dispose();
    super.dispose();
  }

  void _attachmentsChanged() {
    if (mounted) setState(() {});
  }

  /// [text] under the field for a few seconds.
  void _say(String text) {
    _noteTimer?.cancel();
    setState(() => _note = text);
    _noteTimer = Timer(const Duration(seconds: 5), () {
      if (mounted) setState(() => _note = null);
    });
  }

  /// The note when the loaded model reads no images (they are left out).
  String? _noImagesNote() {
    final llama = ref.read(systemProvider).info?.llama;
    if (llama == null || llama.vision != false) return null;
    final l = AppLocalizations.of(context);
    return l.modelCantReadImages(
      llama.model ?? llama.presetNamed(llama.preset)?.model ?? l.modelThisModel,
    );
  }

  /// A paste, a drop, a region: under the field, as the desktop composer
  /// adds them (at most [kMaxAttachments]).
  void _addPicked(List<PickedAttachment> picked) {
    if (picked.isEmpty || !mounted) return;
    final l = AppLocalizations.of(context);
    var take = picked;
    final noImages = _noImagesNote();
    if (noImages != null && take.any((p) => p.kind == 'image')) {
      take = [
        for (final p in take)
          if (p.kind != 'image') p,
      ];
      _say(noImages);
    }
    if (take.isEmpty) return;
    if (ref.read(attachmentApiProvider) == null) {
      setState(() => _pending.addAll(take));
      return;
    }
    if (_attachments.room <= 0) {
      _say(l.attachLimit(kMaxAttachments));
      return;
    }
    final left = _attachments.addAll(take);
    if (left > 0) _say(l.attachLeftOut(left, kMaxAttachments));
  }

  /// Ctrl+V: an image or copied files are attached; text is pasted.
  Future<void> _paste() async {
    final content = await ref.read(desktopPasteboardProvider).read();
    if (!mounted) return;
    final picked = pickedOfPaste(content);
    if (picked != null) {
      _addPicked(picked);
      return;
    }
    final focus = FocusManager.instance.primaryFocus?.context;
    if (focus == null || !focus.mounted) return;
    Actions.maybeInvoke(
      focus,
      const PasteTextIntent(SelectionChangedCause.keyboard),
    );
  }

  void _dropped(List<String> paths) =>
      _addPicked([for (final p in paths) ?pickedFromPath(p)]);

  /// Region: the window goes off the screen, `slurp` chooses a region,
  /// `grim` takes it, the window comes back with the image under the field.
  /// [atStart] (`--quick --region`): a cancelled choice closes Quick ask –
  /// its window never showed.
  Future<void> _region({bool atStart = false}) async {
    if (_capturing) return;
    final l = AppLocalizations.of(context);
    final capture = ref.read(regionCaptureProvider);
    setState(() => _capturing = true);
    Uint8List? png;
    var failed = false;
    try {
      await widget.window.hide();
      png = await capture.capture();
    } on RegionFailed {
      failed = true;
    }
    if (!mounted) return;
    if (atStart && png == null && !failed) {
      widget.onClose();
      return;
    }
    await widget.window.show();
    if (!mounted) return;
    _shownAt = DateTime.now();
    // the runner places the window again: its height is said once more
    _height = null;
    setState(() => _capturing = false);
    if (failed) _say(l.quickRegionFailed);
    if (png case final bytes?) {
      final stamp = DateFormat('HHmmss').format(DateTime.now());
      _addPicked([
        PickedAttachment(
          kind: 'image',
          name: 'region-$stamp.png',
          mime: 'image/png',
          size: bytes.length,
          read: () async => bytes,
        ),
      ]);
    }
    if (_field.canRequestFocus) _field.requestFocus();
  }

  /// The window lost the focus: while nothing was asked, typed or attached,
  /// Quick ask closes (like rofi); once there is something, it stays.
  void _focusOut() {
    if (!mounted || _capturing) return;
    if (DateTime.now().difference(_shownAt) < widget.focusGrace) return;
    final idle =
        _firstClientMsgId == null &&
        _conversationId == null &&
        _text.text.trim().isEmpty &&
        _attachments.isEmpty &&
        _pending.isEmpty;
    if (idle) widget.onClose();
  }

  void _close() => widget.onClose();

  void _continue() {
    final id = _conversationId;
    if (id != null) unawaited(widget.onContinue(id));
  }

  /// The window as tall as what it shows (after the frame that laid it out).
  void _fit() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final box = _content.currentContext?.findRenderObject() as RenderBox?;
      if (box == null || !box.hasSize) return;
      final h = math.min(box.size.height, _maxHeight);
      if (_height != null && (h - _height!).abs() < 1) return;
      _height = h;
      widget.window.resize(h);
    });
  }

  /// Text or attachments; attachments only once all are uploaded, and over a
  /// live connection (as in the app's composer).
  bool get _canSend {
    final hasText = _text.text.trim().isNotEmpty;
    if (_attachments.isEmpty) return hasText;
    final live =
        ref.read(connectionStatusProvider).value?.phase == ConnectionPhase.live;
    return !_attachments.busy && !_attachments.hasFailed && live;
  }

  Future<void> _send() async {
    final text = _text.text.trim();
    final actions = ref.read(chatActionsProvider);
    if (!_canSend || actions == null || _sending) return;
    setState(() => _sending = true);
    try {
      final id = await actions.send(
        text,
        conversationId: _conversationId,
        thinking: _conversationId == null ? _thinking : null,
        attachments: _attachments.ready,
      );
      _text.clear();
      _attachments.clear();
      if (_conversationId == null && _firstClientMsgId == null && mounted) {
        setState(() => _firstClientMsgId = id);
      }
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  /// The chat exists: the window follows it, the socket streams it.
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
    final messenger = ScaffoldMessenger.of(context);
    try {
      await ref.read(chatActionsProvider)?.answer(approval.requestId, choice);
    } on Exception catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(l.approvalFailed('$e'))));
      // the card takes its fill back (H2b)
      rethrow;
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final cs = context.colors;
    final session = ref.watch(sessionProvider);
    final paired = session is SessionPaired;
    final live = ref.watch(
      connectionStatusProvider.select(
        (s) => s.value?.phase == ConnectionPhase.live,
      ),
    );

    final id = _conversationId;
    final first = _firstClientMsgId;
    final data = id == null ? null : ref.watch(chatProvider(id)).value;
    final liveRun = id == null ? null : ref.watch(liveRunsProvider)[id];
    final created = first == null
        ? null
        : ref.watch(_quickCreatedProvider(first)).value;
    if (created != null) _follow(created.conversationId);
    final current = first == null || id != null
        ? null
        : ref.watch(_quickOutboxProvider(first)).value;
    if (current != null) _lastOutbox = current;
    final items = <Widget>[
      if (data != null)
        ..._items(data, liveRun, connected: live)
      else if (created != null)
        UserBubble(
          key: ValueKey('msg.${created.id}'),
          text: created.content,
          attachments: created.attachments,
        )
      else if (current ?? (first != null ? _lastOutbox : null)
          case final outbox?)
        OutboxBubble(
          key: ValueKey('outbox.${outbox.clientMsgId}'),
          row: outbox,
          onRetry: () => unawaited(
            ref.read(chatActionsProvider)?.retry(outbox.clientMsgId),
          ),
          onDiscard: () {
            unawaited(
              ref.read(chatActionsProvider)?.discard(outbox.clientMsgId),
            );
            setState(() {
              _firstClientMsgId = null;
              _lastOutbox = null;
            });
          },
        ),
    ];
    final stopTarget = data?.openRuns.firstOrNull;
    final thinking = data?.conversation?.thinking ?? _thinking;

    // the field takes the focus once it can take it (Esc works before)
    if (paired && !_focused) {
      _focused = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && !_capturing) _field.requestFocus();
      });
    }
    // whether the loaded model reads images (asked once)
    if (paired && !_systemAsked) {
      _systemAsked = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted || ref.read(systemProvider).info != null) return;
        unawaited(
          ref.read(systemProvider.notifier).refresh().catchError((Object _) {}),
        );
      });
    }
    // what was picked before uploads could go
    final canUpload = ref.watch(attachmentApiProvider) != null;
    if (canUpload && _pending.isNotEmpty) {
      final waiting = List.of(_pending);
      _pending.clear();
      WidgetsBinding.instance.addPostFrameCallback((_) => _addPicked(waiting));
    }
    final field = _QuickField(
      controller: _text,
      focus: _field,
      enabled: paired,
      hint: _dragOver
          ? l.desktopDropToAttach
          : switch (session) {
              SessionPaired() => l.quickHint,
              SessionServerTooOld() => l.quickServerTooOld,
              SessionUnpaired() => l.quickNotPaired,
              SessionLoading() => '',
            },
      dropping: _dragOver,
      connecting: paired && !live,
      thinking: thinking,
      onThinking: paired ? () => _toggleThinking(thinking) : null,
      onRegion: paired && !_capturing ? () => unawaited(_region()) : null,
      onStop: stopTarget == null
          ? null
          : () => unawaited(_stop(stopTarget.runId)),
      onSend: () => unawaited(_send()),
      onPaste: () => unawaited(_paste()),
    );

    // what the window shows, at its own height: the runner makes the window
    // as tall (the answer scrolls once the window cannot grow any more)
    final extra =
        (_attachments.isEmpty ? 0.0 : 64.0) + (_note == null ? 0.0 : 28.0);
    final answerMax = math.max(
      120.0,
      _maxHeight - _QuickField.height - _QuickKeys.height - 1 - extra,
    );
    final content = Column(
      key: _content,
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        field,
        if (!_attachments.isEmpty)
          Padding(
            padding: const EdgeInsets.fromLTRB(
              DelveTokens.space3,
              0,
              DelveTokens.space3,
              DelveTokens.space2,
            ),
            child: DraftAttachmentStrip(controller: _attachments),
          ),
        if (_note case final note?)
          Padding(
            padding: const EdgeInsets.fromLTRB(
              DelveTokens.space4,
              0,
              DelveTokens.space4,
              DelveTokens.space2,
            ),
            child: Text(
              note,
              key: const Key('quick.note'),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: context.text.labelMedium!.copyWith(
                color: context.delve.textMuted,
              ),
            ),
          ),
        if (items.isNotEmpty) ...[
          Container(height: DelveTokens.hairline, color: cs.outlineVariant),
          ConstrainedBox(
            constraints: BoxConstraints(maxHeight: answerMax),
            child: ListView.separated(
              key: const Key('quick.list'),
              shrinkWrap: true,
              // the newest at the bottom, kept in view while it streams
              reverse: true,
              padding: const EdgeInsets.fromLTRB(
                DelveTokens.space4,
                DelveTokens.space3,
                DelveTokens.space4,
                DelveTokens.space3,
              ),
              itemCount: items.length,
              separatorBuilder: (_, _) =>
                  const SizedBox(height: DelveTokens.space3),
              itemBuilder: (_, i) => items[items.length - 1 - i],
            ),
          ),
          _QuickKeys(onContinue: id == null ? null : _continue),
        ],
      ],
    );
    _fit();

    return CallbackShortcuts(
      bindings: {
        const SingleActivator(LogicalKeyboardKey.escape): _close,
        const SingleActivator(LogicalKeyboardKey.keyO, control: true):
            _continue,
      },
      child: Focus(
        autofocus: true,
        child: Scaffold(
          backgroundColor: cs.surfaceContainerHigh,
          // files dropped on the window are attached (the field says so
          // while they are dragged over it)
          body: DropTarget(
            enable: paired,
            onDragEntered: (_) => setState(() => _dragOver = true),
            onDragExited: (_) => setState(() => _dragOver = false),
            onDragDone: (details) {
              setState(() => _dragOver = false);
              _dropped([
                for (final f in details.files)
                  if (f.path.isNotEmpty) f.path,
              ]);
            },
            child: NotificationListener<SizeChangedLayoutNotification>(
              onNotification: (_) {
                _fit();
                return true;
              },
              child: Align(
                alignment: Alignment.topCenter,
                // laid out at its own height whatever the window's is now
                child: OverflowBox(
                  alignment: Alignment.topCenter,
                  minHeight: 0,
                  maxHeight: double.infinity,
                  child: SizeChangedLayoutNotifier(child: content),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  /// The chat oldest first (as the app's chat has it): the messages – a run
  /// per answer –, then what is still in the outbox.
  List<Widget> _items(ChatData data, LiveRun? live, {required bool connected}) {
    final self = ref.read(sessionProvider).credentials?.deviceName;
    return [
      for (final m in data.messages)
        switch (m.role) {
          'user' => UserBubble(
            key: ValueKey('msg.${m.id}'),
            text: m.content,
            attachments: m.attachments,
          ),
          'assistant' => RunBlock(
            key: ValueKey('msg.${m.id}'),
            message: m,
            run: m.runId == null ? null : data.runs[m.runId],
            steps: m.runId == null
                ? const <ToolStepRow>[]
                : data.steps[m.runId] ?? const <ToolStepRow>[],
            approvals: data.approvals,
            live: live != null && live.runId == m.runId ? live : null,
            onAnswer: connected ? _answer : null,
            selfDevice: self,
          ),
          _ => SystemLine(key: ValueKey('msg.${m.id}'), text: m.content),
        },
      for (final o in data.outbox)
        OutboxBubble(
          key: ValueKey('outbox.${o.clientMsgId}'),
          row: o,
          onRetry: () =>
              unawaited(ref.read(chatActionsProvider)?.retry(o.clientMsgId)),
          onDiscard: () =>
              unawaited(ref.read(chatActionsProvider)?.discard(o.clientMsgId)),
        ),
    ];
  }
}

/// The palette's field (52 tall, the Delve mark instead of the magnifier):
/// the question (up to four lines), “connecting…” while the socket is not
/// live, Region (Ú2b), Thinking (a toggle) and Stop while a run goes.
/// Enter sends, Shift+Enter is a new line, Ctrl+V attaches an image or
/// copied files (text is pasted). Tinted while files are dragged over it.
class _QuickField extends StatelessWidget {
  const _QuickField({
    required this.controller,
    required this.focus,
    required this.enabled,
    required this.hint,
    required this.dropping,
    required this.connecting,
    required this.thinking,
    required this.onThinking,
    required this.onRegion,
    required this.onStop,
    required this.onSend,
    required this.onPaste,
  });

  static const double height = 52;

  final TextEditingController controller;
  final FocusNode focus;
  final bool enabled;
  final String hint;
  final bool dropping;
  final bool connecting;
  final bool thinking;
  final VoidCallback? onThinking;
  final VoidCallback? onRegion;
  final VoidCallback? onStop;
  final VoidCallback onSend;
  final VoidCallback onPaste;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final cs = context.colors;
    final muted = context.delve.textMuted;
    // the hint the field's own size and line height: the row stays 52
    final style = context.text.bodyLarge!.copyWith(
      fontSize: 15,
      height: 22 / 15,
    );
    // 32 dp buttons: the field's row, not a touch target, sets the height
    const compact = BoxConstraints.tightFor(width: 32, height: 32);
    return Container(
      constraints: const BoxConstraints(minHeight: height),
      color: dropping ? cs.primaryContainer.withValues(alpha: 0.55) : null,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: DelveTokens.space4),
        child: Row(
          children: [
            const DelveMark(height: 20),
            const SizedBox(width: 12),
            Expanded(
              child: Padding(
                // the field is 32 in this theme: 10 + 32 + 10 = the palette's 52
                padding: const EdgeInsets.symmetric(vertical: 10),
                child: CallbackShortcuts(
                  bindings: {
                    const SingleActivator(LogicalKeyboardKey.enter): onSend,
                    const SingleActivator(LogicalKeyboardKey.numpadEnter):
                        onSend,
                    const SingleActivator(
                      LogicalKeyboardKey.keyV,
                      control: true,
                    ): onPaste,
                  },
                  child: TextField(
                    key: const Key('quick.field'),
                    controller: controller,
                    focusNode: focus,
                    enabled: enabled,
                    minLines: 1,
                    maxLines: 4,
                    keyboardType: TextInputType.multiline,
                    style: style,
                    decoration: InputDecoration(
                      hintText: hint,
                      hintStyle: style.copyWith(color: muted),
                      hintMaxLines: 1,
                      border: InputBorder.none,
                      enabledBorder: InputBorder.none,
                      focusedBorder: InputBorder.none,
                      disabledBorder: InputBorder.none,
                      filled: false,
                      isCollapsed: true,
                    ),
                  ),
                ),
              ),
            ),
            if (connecting) ...[
              const SizedBox(width: DelveTokens.space2),
              Text(
                l.quickConnecting,
                key: const Key('quick.connecting'),
                style: context.text.labelMedium!.copyWith(color: muted),
              ),
            ],
            const SizedBox(width: DelveTokens.space2),
            IconButton(
              key: const Key('quick.region'),
              tooltip: l.quickRegion,
              constraints: compact,
              padding: EdgeInsets.zero,
              onPressed: onRegion,
              icon: SymbolIcon(DelveIcons.region, size: 20, color: muted),
            ),
            IconButton(
              key: const Key('quick.thinking'),
              tooltip: l.composerThinking,
              isSelected: thinking,
              constraints: compact,
              padding: EdgeInsets.zero,
              onPressed: onThinking,
              icon: SymbolIcon(
                DelveIcons.thinking,
                size: 20,
                filled: thinking,
                color: thinking ? cs.onPrimaryContainer : muted,
              ),
            ),
            if (onStop case final stop?)
              IconButton(
                key: const Key('quick.stop'),
                tooltip: l.quickStop,
                constraints: compact,
                padding: EdgeInsets.zero,
                onPressed: stop,
                icon: SymbolIcon(
                  DelveIcons.stop,
                  size: 20,
                  color: context.delve.signal,
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// Under the chat: the keys (Esc, Ctrl+O) and Continue in Delve.
class _QuickKeys extends StatelessWidget {
  const _QuickKeys({required this.onContinue});

  static const double height = 36;

  final VoidCallback? onContinue;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final cs = context.colors;
    return Container(
      height: height,
      padding: const EdgeInsets.only(left: DelveTokens.space4, right: 6),
      decoration: BoxDecoration(
        border: Border(top: BorderSide(color: cs.outlineVariant)),
      ),
      child: Row(
        children: [
          Expanded(
            child: Text(
              l.quickKeys,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: context.text.labelMedium!.copyWith(
                color: context.delve.textMuted,
              ),
            ),
          ),
          TextButton(
            key: const Key('quick.continue'),
            onPressed: onContinue,
            child: Text(l.quickContinue),
          ),
        ],
      ),
    );
  }
}
