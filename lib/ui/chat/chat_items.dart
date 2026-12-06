import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../api/models/models.dart';
import '../../api/protocol.dart';
import '../../data/db/database.dart';
import '../../haptics/haptics.dart';
import '../../l10n/app_localizations.dart';
import '../../sync/live_runs.dart';
import '../../theme/delve_theme.dart';
import '../desktop/desktop_row.dart';
import '../format.dart' show elapsedText;
import '../widgets/page_scaffolds.dart';
import '../widgets/run_pulse.dart';
import '../widgets/status_ui.dart';
import 'approval_card.dart';
import 'attachments.dart';
import 'markdown.dart';
import 'screen_context.dart';
import 'thinking_block.dart';
import 'tool_step_card.dart';

void _copyWithNote(BuildContext context, String text) {
  context.haptic(HapticRecipe.copy);
  unawaited(Clipboard.setData(ClipboardData(text: text)));
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(content: Text(AppLocalizations.of(context).chatCopied)),
    );
}

/// The user's message: surface-2 bubble on the right (radius 16/16/4/16),
/// at most 86 % wide, its photos and files above it, above them the phone
/// screen that went with it (V2b). Long press copies (the desktop: right
/// click, Copy).
class UserBubble extends StatelessWidget {
  const UserBubble({
    super.key,
    required this.text,
    this.footer,
    this.attachments = const [],
    this.onOpenAttachment,
    this.screen,
  });

  final String text;

  /// Under the bubble (outbox state).
  final Widget? footer;
  final List<Attachment> attachments;
  final void Function(Attachment)? onOpenAttachment;

  /// The phone screen sent with it (`message_context`).
  final MessageContext? screen;

  @override
  Widget build(BuildContext context) {
    final cs = context.colors;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        if (screen case final s?)
          Padding(
            padding: EdgeInsets.only(
              bottom: text.isEmpty && attachments.isEmpty
                  ? 0
                  : DelveTokens.space2,
            ),
            child: ScreenContextTag(screen: s),
          ),
        if (attachments.isNotEmpty)
          Padding(
            padding: EdgeInsets.only(
              bottom: text.isEmpty ? 0 : DelveTokens.space2,
            ),
            child: MessageAttachments(
              attachments: attachments,
              onOpen: onOpenAttachment,
            ),
          ),
        if (text.isNotEmpty)
          FractionallySizedBox(
            widthFactor: 0.86,
            alignment: Alignment.centerRight,
            child: Align(
              alignment: Alignment.centerRight,
              child: GestureDetector(
                onLongPress: () => _copyWithNote(context, text),
                child: DesktopMenuRegion(
                  items: () => [
                    DesktopMenuItem(
                      key: const Key('msg.menu.copy'),
                      icon: DelveIcons.copy,
                      label: AppLocalizations.of(context).desktopMenuCopy,
                      onSelected: () => _copyWithNote(context, text),
                    ),
                  ],
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 10,
                    ),
                    decoration: BoxDecoration(
                      color: cs.surfaceContainer,
                      borderRadius: const BorderRadius.only(
                        topLeft: Radius.circular(DelveTokens.rlg),
                        topRight: Radius.circular(DelveTokens.rlg),
                        bottomLeft: Radius.circular(DelveTokens.rlg),
                        bottomRight: Radius.circular(4),
                      ),
                    ),
                    child: Text(text, style: context.text.bodyLarge),
                  ),
                ),
              ),
            ),
          ),
        if (footer != null)
          Padding(
            padding: const EdgeInsets.only(top: DelveTokens.space1),
            child: footer,
          ),
      ],
    );
  }
}

/// A message the server has not acknowledged: the bubble with its state —
/// waiting for the connection, sending, or not sent (Retry / Discard). An
/// acknowledged one (`sent`) waits only for its message to be written and
/// looks like it, without a footer.
class OutboxBubble extends StatelessWidget {
  const OutboxBubble({
    super.key,
    required this.row,
    required this.onRetry,
    required this.onDiscard,
    this.onOpenAttachment,
  });

  final OutboxRow row;
  final VoidCallback onRetry;
  final VoidCallback onDiscard;
  final void Function(Attachment)? onOpenAttachment;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final d = context.delve;
    final Widget? footer;
    if (row.state == 'sent') {
      footer = null;
    } else if (row.state == 'failed') {
      footer = Wrap(
        alignment: WrapAlignment.end,
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: DelveTokens.space1,
        children: [
          SymbolIcon(
            DelveIcons.error,
            size: 14,
            filled: true,
            color: d.alertFg,
          ),
          Text(switch (row.lastError) {
            null => l.outboxFailed,
            // the loaded local model has no image input (M)
            'model_no_vision' => l.outboxFailedWhy(l.outboxNoVision),
            final String why => l.outboxFailedWhy(why),
          }, style: context.text.labelSmall!.copyWith(color: d.alertFg)),
          TextButton(onPressed: onRetry, child: Text(l.outboxRetry)),
          TextButton(onPressed: onDiscard, child: Text(l.outboxDiscard)),
        ],
      );
    } else {
      final sending = row.state == 'sending';
      footer = Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          SymbolIcon(
            sending ? DelveIcons.sync : DelveIcons.schedule,
            size: 14,
            color: d.textMuted,
          ),
          const SizedBox(width: DelveTokens.space1),
          Text(
            sending ? l.outboxSending : l.outboxWaiting,
            style: context.text.labelSmall!.copyWith(color: d.textMuted),
          ),
        ],
      );
    }
    return UserBubble(
      key: ValueKey('outbox.${row.clientMsgId}'),
      text: row.body,
      footer: footer,
      attachments: row.attachments,
      onOpenAttachment: onOpenAttachment,
      screen: row.context,
    );
  }
}

/// A system message (e.g. the late-approval prompt): centred, small.
class SystemLine extends StatelessWidget {
  const SystemLine({super.key, required this.text});

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: DelveTokens.space6),
    child: Text(
      text,
      textAlign: TextAlign.center,
      style: context.text.bodySmall!.copyWith(
        color: context.colors.onSurfaceVariant,
      ),
    ),
  );
}

/// The command of a late-approval prompt: what follows its first blank
/// line (the backend's fixed prompt puts the command last, decision 153).
String followUpCommand(String prompt) {
  final at = prompt.indexOf('\n\n');
  return (at < 0 ? prompt : prompt.substring(at + 2)).trim();
}

/// 08b: the prompt of a follow-up run after a late approval, shown as
/// "Follow-up run: approved" and the command as inline code.
class FollowUpLine extends StatelessWidget {
  const FollowUpLine({super.key, required this.command});

  final String command;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final cs = context.colors;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: DelveTokens.space6),
      child: Column(
        children: [
          Text(
            l.chatFollowUp,
            textAlign: TextAlign.center,
            style: context.text.bodySmall!.copyWith(color: cs.onSurfaceVariant),
          ),
          const SizedBox(height: DelveTokens.space1),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
            decoration: BoxDecoration(
              color: cs.surfaceContainer,
              border: Border.all(
                color: cs.outlineVariant,
                width: DelveTokens.hairline,
              ),
              borderRadius: BorderRadius.circular(DelveTokens.rxs),
            ),
            child: Text(
              displayCommand(command),
              key: const Key('followUp.command'),
              textAlign: TextAlign.center,
              style: DelveText.monoSmall.copyWith(color: cs.onSurface),
            ),
          ),
        ],
      ),
    );
  }
}

/// One run: interim remarks, tool steps and the answer on a rail (indent
/// 20, 2 dp rail, 8 dp nodes). A run that is still going sits in a surface-1
/// container with a signal rail and a "running · m:ss" footer.
class RunBlock extends StatelessWidget {
  const RunBlock({
    super.key,
    required this.message,
    required this.run,
    required this.steps,
    required this.approvals,
    this.live,
    this.onRetry,
    this.onAnswer,
    this.selfDevice,
    this.onInspect,
  });

  final MessageRow message;
  final RunRow? run;
  final List<ToolStepRow> steps;
  final Map<String, ApprovalRow> approvals;

  /// The streaming part, while this run streams.
  final LiveRun? live;

  /// Re-sends the message that started a failed run.
  final VoidCallback? onRetry;

  /// Answers an approval; null when not connected (the card's buttons are
  /// disabled then).
  final Future<void> Function(ApprovalRow approval, ApprovalChoice choice)?
  onAnswer;

  /// This phone's device name (answers it gave read "by you").
  final String? selfDevice;

  /// The desktop: shows this run (and a step of it) in the inspector – the
  /// context menus' “Show in inspector”; null: not offered.
  final void Function(int? stepId)? onInspect;

  bool get active =>
      (run != null && openRunStatuses.contains(run!.status)) ||
      message.status == 'streaming';

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final cs = context.colors;
    final d = context.delve;
    final isActive = active;
    final railColor = isActive ? context.delve.signal : cs.outlineVariant;
    final nodeColor = isActive
        ? context.delve.signal
        : cs.surfaceContainerHighest;

    final live = this.live;
    final interim = live != null
        ? live.interim
        : [
            for (final s in (message.interim ?? '').split('\n\n'))
              if (s.trim().isNotEmpty) s.trim(),
          ];
    var text = message.content;
    if (live != null && live.text.isNotEmpty) {
      text = live.partial ? '…${live.text}' : live.text;
    }
    final failed = run?.status == 'failed' || message.status == 'failed';
    final cancelled =
        run?.status == 'cancelled' || message.status == 'cancelled';

    // Thinking runs (05): live while the model reasons (no text, no step
    // yet), then "Thought for …" with the reasoning once it arrived.
    final thinkingRun = (run?.thinking ?? false) || (live?.thinking ?? false);
    final thinkingNow =
        isActive &&
        thinkingRun &&
        steps.isEmpty &&
        interim.isEmpty &&
        (live != null ? live.isThinking : text.trim().isEmpty);

    final items = <Widget>[
      if (thinkingRun)
        _RailItem(
          rail: railColor,
          node: nodeColor,
          child: ThinkingBlock(
            key: ValueKey('thinking.${message.id}'),
            live: thinkingNow,
            since: run?.startedAt ?? live?.startedAt ?? message.createdAt,
            tokens: live?.contextGrowth ?? 0,
            seconds: thoughtSeconds(run, live),
            reasoning: message.reasoning,
          ),
        ),
      for (final s in interim)
        _RailItem(
          rail: railColor,
          node: nodeColor,
          child: Text(
            s,
            style: context.text.bodyMedium!.copyWith(
              fontStyle: FontStyle.italic,
              color: cs.onSurfaceVariant,
            ),
          ),
        ),
      for (final step in steps)
        _RailItem(
          rail: railColor,
          node: _stepNode(context, step, nodeColor),
          child: _step(step),
        ),
      if (text.trim().isNotEmpty)
        _RailItem(
          rail: railColor,
          node: nodeColor,
          child: GestureDetector(
            onLongPress: () => _copyWithNote(context, message.content),
            child: DesktopMenuRegion(
              items: () => [
                DesktopMenuItem(
                  key: const Key('msg.menu.copy'),
                  icon: DelveIcons.copy,
                  label: l.desktopMenuCopy,
                  onSelected: () => _copyWithNote(context, message.content),
                ),
                if (onInspect case final inspect?)
                  DesktopMenuItem(
                    key: const Key('run.menu.inspect'),
                    icon: DelveIcons.inspector,
                    label: l.desktopMenuShowRun,
                    onSelected: () => inspect(null),
                  ),
              ],
              child: DelveMarkdown(data: text),
            ),
          ),
        ),
      if (failed)
        _RailItem(
          rail: railColor,
          node: d.alertFg,
          child: FailedRunCard(error: run?.error, onRetry: onRetry),
        )
      else if (cancelled)
        _RailItem(
          rail: railColor,
          node: d.infoFg,
          child: Text(
            l.chatRunStopped,
            style: context.text.labelMedium!.copyWith(color: d.textMuted),
          ),
        ),
      if (isActive)
        _RailItem(
          rail: railColor,
          node: nodeColor,
          last: true,
          child: _RunningFooter(
            since: run?.startedAt ?? live?.startedAt ?? message.createdAt,
            seed: run?.runId ?? message.runId ?? 'msg.${message.id}',
            waiting: run?.status == 'waiting_for_approval',
            queued: run?.status == 'queued',
          ),
        ),
    ];

    final column = Column(
      key: ValueKey('run.${message.id}'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: items,
    );
    if (!isActive) return column;
    return Container(
      padding: const EdgeInsets.fromLTRB(
        DelveTokens.space3,
        DelveTokens.space3,
        DelveTokens.space3,
        DelveTokens.space2 + 2,
      ),
      decoration: BoxDecoration(
        color: cs.surfaceContainerLow,
        border: Border.all(
          color: cs.primaryContainer,
          width: DelveTokens.hairline,
        ),
        borderRadius: BorderRadius.circular(DelveTokens.rlg),
      ),
      child: column,
    );
  }

  /// An answerable approval replaces its step (04, 08a); otherwise the tool
  /// card, with how its approval ended.
  Widget _step(ToolStepRow step) {
    final approval = step.approvalRequestId == null
        ? null
        : approvals[step.approvalRequestId];
    if (approval != null && isAnswerable(approval)) {
      final answer = onAnswer;
      return ApprovalCard(
        approval: approval,
        onAnswer: answer == null ? null : (c) => answer(approval, c),
      );
    }
    final inspect = onInspect;
    return ToolStepCard(
      step: step,
      approval: approval,
      selfDevice: selfDevice,
      onInspect: inspect == null ? null : () => inspect(step.id),
    );
  }

  Color _stepNode(BuildContext context, ToolStepRow step, Color normal) {
    final d = context.delve;
    final approval = step.approvalRequestId == null
        ? null
        : approvals[step.approvalRequestId];
    return switch (stepLook(step, approval)) {
      StepLook.waiting => d.warnFg,
      StepLook.error || StepLook.blocked => d.alertFg,
      _ => normal,
    };
  }
}

/// How long the model thought: the run's time to its first text
/// (`perf.first_delta_s`), or what this app saw live.
double? thoughtSeconds(RunRow? run, LiveRun? live) {
  final measured = run?.perf?['first_delta_s'];
  if (measured is num) return measured.toDouble();
  final first = live?.firstDeltaAt;
  if (live == null || first == null) return null;
  return first.difference(live.startedAt).inMilliseconds / 1000;
}

/// One entry on the run rail: the rail segment, its node, the content.
class _RailItem extends StatelessWidget {
  const _RailItem({
    required this.rail,
    required this.node,
    required this.child,
    this.last = false,
  });

  final Color rail;
  final Color node;
  final Widget child;

  /// The rail ends at this node.
  final bool last;

  static const double indent = 20;
  static const double nodeSize = 8;
  static const double nodeTop = 8;

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        Positioned(
          left: 3,
          top: 0,
          bottom: last ? null : 0,
          height: last ? nodeTop : null,
          child: Container(width: DelveTokens.railWidth, color: rail),
        ),
        Positioned(
          left: 0,
          top: nodeTop,
          child: Container(
            width: nodeSize,
            height: nodeSize,
            decoration: BoxDecoration(color: node, shape: BoxShape.circle),
          ),
        ),
        Padding(
          padding: EdgeInsets.only(
            left: indent,
            bottom: last ? 0 : DelveTokens.space2,
          ),
          child: child,
        ),
      ],
    );
  }
}

/// The run's last line while it goes (Ákos, 12-04): the turning dots with
/// its word and time ([RunPulse]); `waiting for approval · 1m 05s` in the
/// warning colour, without dots, while it waits for an answer; `queued`.
class _RunningFooter extends StatefulWidget {
  const _RunningFooter({
    required this.since,
    required this.seed,
    required this.waiting,
    required this.queued,
  });

  final DateTime since;
  final String seed;
  final bool waiting;
  final bool queued;

  @override
  State<_RunningFooter> createState() => _RunningFooterState();
}

class _RunningFooterState extends State<_RunningFooter> {
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted && widget.waiting) setState(() {});
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final d = context.delve;
    if (!widget.queued && !widget.waiting) {
      return KeyedSubtree(
        key: const Key('run.footer'),
        child: RunPulse(since: widget.since, seed: widget.seed),
      );
    }
    return Text(
      widget.queued
          ? l.chatRunQueued
          : l.chatRunWaiting(
              elapsedText(DateTime.now().difference(widget.since)),
            ),
      key: const Key('run.footer'),
      style: DelveText.monoSmall.copyWith(
        color: widget.waiting ? d.warnFg : d.signal,
      ),
    );
  }
}

/// 09: the run failed — what happened and a Retry that sends the message
/// again.
class FailedRunCard extends StatelessWidget {
  const FailedRunCard({super.key, required this.error, this.onRetry});

  /// The backend's error code or text (`run_lost`, `stream_unstable`, …).
  final String? error;
  final VoidCallback? onRetry;

  static String reason(AppLocalizations l, String? error) => switch (error) {
    null || '' => l.runFailedUnknown,
    'run_lost' => l.runFailedLost,
    'stream_unstable' => l.runFailedUnstable,
    final e when e.startsWith('hermes_') => l.runFailedHermes(e),
    // the agent's own words for a reply that ran out of room (N73)
    final e when e.contains('cut off') && e.contains('length limit') =>
      l.runFailedCutOff,
    final e => e,
  };

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final c = context.status(StatusKind.alert);
    return Container(
      key: const Key('run.failed'),
      padding: const EdgeInsets.fromLTRB(
        DelveTokens.space3,
        DelveTokens.space3,
        DelveTokens.space2,
        DelveTokens.space3,
      ),
      decoration: BoxDecoration(
        color: c.bg,
        border: Border.all(color: c.border, width: DelveTokens.hairline),
        borderRadius: BorderRadius.circular(DelveTokens.rmd),
      ),
      child: Row(
        children: [
          SymbolIcon(
            DelveIcons.error,
            size: DelveTokens.iconMd,
            filled: true,
            color: c.fg,
          ),
          const SizedBox(width: DelveTokens.space3),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(l.runFailed, style: context.text.titleSmall),
                Text(
                  reason(l, error),
                  key: const Key('run.failed.reason'),
                  // the agent's text can be long (N73)
                  maxLines: 4,
                  overflow: TextOverflow.ellipsis,
                  style: context.text.bodySmall!.copyWith(
                    color: context.colors.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
          if (onRetry != null)
            FilledButton.tonalIcon(
              onPressed: onRetry,
              icon: const SymbolIcon(
                DelveIcons.refresh,
                size: DelveTokens.iconMd,
              ),
              label: Text(l.runRetry),
            ),
        ],
      ),
    );
  }
}
