import 'dart:async';
import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../api/protocol.dart';
import '../app/chat.dart';
import '../app/layout.dart';
import '../app/providers.dart';
import '../app/session.dart';
import '../data/db/database.dart';
import '../l10n/app_localizations.dart';
import '../sync/connection_status.dart';
import '../sync/live_runs.dart';
import '../sync/sync_lifecycle.dart';
import '../sync/sync_providers.dart';
import '../theme/delve_theme.dart';
import '../ui/chat/chat_items.dart';
import '../ui/widgets/delve_mark.dart';
import '../ui/widgets/page_scaffolds.dart';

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
  /// How tall the window may grow (70 % of the monitor's work area).
  Future<double> maxHeight();

  /// The window's height to [height] (the width stays).
  void resize(double height);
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
/// 70 % of the screen, then the answer scrolls). One agent chat: the
/// question, the answer streaming in, follow-ups in the same field. The
/// app's pairing from the keyring and its socket; a database of its own in
/// memory (main.dart).
class QuickApp extends StatelessWidget {
  const QuickApp({
    super.key,
    this.onClose = quickClose,
    this.onContinue = quickContinue,
    this.window = const ChannelQuickWindow(),
  });

  /// Esc (tests count it).
  final void Function() onClose;

  /// Continue in Delve with the chat's id (tests note it).
  final Future<void> Function(String id) onContinue;

  /// The window's height (tests note it).
  final QuickWindow window;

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
class QuickAskScreen extends ConsumerStatefulWidget {
  const QuickAskScreen({
    super.key,
    required this.onClose,
    required this.onContinue,
    required this.window,
  });

  final void Function() onClose;
  final Future<void> Function(String id) onContinue;
  final QuickWindow window;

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

  @override
  void initState() {
    super.initState();
    _text.addListener(() => setState(() {}));
    unawaited(
      widget.window.maxHeight().then((h) {
        if (mounted) setState(() => _maxHeight = h);
      }),
    );
  }

  @override
  void dispose() {
    _opened?.close();
    _text.dispose();
    _field.dispose();
    super.dispose();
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

  Future<void> _send() async {
    final text = _text.text.trim();
    final actions = ref.read(chatActionsProvider);
    if (text.isEmpty || actions == null || _sending) return;
    setState(() => _sending = true);
    try {
      final id = await actions.send(
        text,
        conversationId: _conversationId,
        thinking: _conversationId == null ? _thinking : null,
      );
      _text.clear();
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
        UserBubble(key: ValueKey('msg.${created.id}'), text: created.content)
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
        if (mounted) _field.requestFocus();
      });
    }
    final field = _QuickField(
      controller: _text,
      focus: _field,
      enabled: paired,
      hint: switch (session) {
        SessionPaired() => l.quickHint,
        SessionServerTooOld() => l.quickServerTooOld,
        SessionUnpaired() => l.quickNotPaired,
        SessionLoading() => '',
      },
      connecting: paired && !live,
      thinking: thinking,
      onThinking: paired ? () => _toggleThinking(thinking) : null,
      onStop: stopTarget == null
          ? null
          : () => unawaited(_stop(stopTarget.runId)),
      onSend: () => unawaited(_send()),
    );

    // what the window shows, at its own height: the runner makes the window
    // as tall (the answer scrolls once the window cannot grow any more)
    final answerMax = math.max(
      120.0,
      _maxHeight - _QuickField.height - _QuickKeys.height - 1,
    );
    final content = Column(
      key: _content,
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        field,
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
          body: NotificationListener<SizeChangedLayoutNotification>(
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
/// live, Thinking (a toggle) and Stop while a run goes. Enter sends,
/// Shift+Enter is a new line.
class _QuickField extends StatelessWidget {
  const _QuickField({
    required this.controller,
    required this.focus,
    required this.enabled,
    required this.hint,
    required this.connecting,
    required this.thinking,
    required this.onThinking,
    required this.onStop,
    required this.onSend,
  });

  static const double height = 52;

  final TextEditingController controller;
  final FocusNode focus;
  final bool enabled;
  final String hint;
  final bool connecting;
  final bool thinking;
  final VoidCallback? onThinking;
  final VoidCallback? onStop;
  final VoidCallback onSend;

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
    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: height),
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
                color: thinking ? cs.primary : muted,
              ),
            ),
            if (onStop case final stop?)
              IconButton(
                key: const Key('quick.stop'),
                tooltip: l.quickStop,
                constraints: compact,
                padding: EdgeInsets.zero,
                onPressed: stop,
                icon: SymbolIcon(DelveIcons.stop, size: 20, color: cs.primary),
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
