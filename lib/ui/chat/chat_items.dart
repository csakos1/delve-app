import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/physics.dart';

import '../../api/models/models.dart';
import '../../api/protocol.dart';
import '../../data/db/database.dart';
import '../../haptics/haptics.dart';
import '../../haptics/probe.dart';
import '../../l10n/app_localizations.dart';
import '../../sync/live_runs.dart';
import '../../theme/delve_theme.dart';
import '../desktop/desktop_row.dart';
import '../format.dart' show elapsedText;
import '../widgets/page_scaffolds.dart';
import '../widgets/rolling_text.dart';
import '../widgets/run_pulse.dart';
import '../widgets/status_ui.dart';
import 'approval_card.dart' show isAnswerable;
import 'approval_motion.dart';
import 'attachments.dart';
import 'markdown.dart';
import 'message_press.dart';
import 'screen_context.dart';
import 'send_flight.dart';
import 'streaming_text.dart';
import 'thinking_block.dart';
import 'tool_step_card.dart';

/// The user's message: surface-2 bubble on the right (radius 16/16/4/16),
/// at most 86 % wide, its photos and files above it, above them the phone
/// screen that went with it (V2b). A long press lifts it and opens its menu
/// (H2b, [MessagePress]; the desktop: right click, Copy).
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

  /// Under the bubble (outbox state; it brings its own room above it).
  final Widget? footer;
  final List<Attachment> attachments;
  final void Function(Attachment)? onOpenAttachment;

  /// The phone screen sent with it (`message_context`).
  final MessageContext? screen;

  @override
  Widget build(BuildContext context) {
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
              child: DesktopMenuRegion(
                items: () => [
                  DesktopMenuItem(
                    key: const Key('msg.menu.copy'),
                    icon: DelveIcons.copy,
                    label: AppLocalizations.of(context).desktopMenuCopy,
                    onSelected: () => copyWithNote(context, text),
                  ),
                ],
                // H2b: where a sent message lands ([SendFlight])
                child: SendLanding(
                  text: text,
                  // H2b (M2): a long press lifts it, its menu docks
                  child: MessagePress(
                    source: text,
                    markdown: false,
                    end: true,
                    bubble: const BorderRadius.only(
                      topLeft: Radius.circular(DelveTokens.rlg),
                      topRight: Radius.circular(DelveTokens.rlg),
                      bottomLeft: Radius.circular(DelveTokens.rlg),
                      bottomRight: Radius.circular(4),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 10,
                      ),
                      child: Text(text, style: context.text.bodyLarge),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ?footer,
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
  Widget build(BuildContext context) => UserBubble(
    key: ValueKey('outbox.${row.clientMsgId}'),
    text: row.body,
    footer: _OutboxLine(row: row, onRetry: onRetry, onDiscard: onDiscard),
    attachments: row.attachments,
    onOpenAttachment: onOpenAttachment,
    screen: row.context,
  );
}

/// An outbox bubble's state line. "Sending…" only once sending takes a
/// while (H2b): a send that goes through at once says nothing, so its
/// bubble does not grow a line under the flight and lose it a moment
/// later; waiting for the connection and not sent show at once. The line
/// opens and closes on the short curve.
class _OutboxLine extends StatefulWidget {
  const _OutboxLine({
    required this.row,
    required this.onRetry,
    required this.onDiscard,
  });

  final OutboxRow row;
  final VoidCallback onRetry;
  final VoidCallback onDiscard;

  /// How long sending goes unsaid.
  static const Duration quiet = Duration(milliseconds: 800);

  @override
  State<_OutboxLine> createState() => _OutboxLineState();
}

class _OutboxLineState extends State<_OutboxLine> {
  Timer? _quiet;

  @override
  void initState() {
    super.initState();
    _quiet = Timer(_OutboxLine.quiet, () {
      _quiet = null;
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _quiet?.cancel();
    super.dispose();
  }

  Widget? _line(BuildContext context) {
    final l = AppLocalizations.of(context);
    final d = context.delve;
    final row = widget.row;
    switch (row.state) {
      case 'sent':
        return null;
      case 'failed':
        return Wrap(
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
            TextButton(onPressed: widget.onRetry, child: Text(l.outboxRetry)),
            TextButton(
              onPressed: widget.onDiscard,
              child: Text(l.outboxDiscard),
            ),
          ],
        );
    }
    final sending = row.state == 'sending';
    if (sending && _quiet != null) return null;
    return Row(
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

  @override
  Widget build(BuildContext context) {
    final line = _line(context);
    // the bubble's width either way: only the height moves
    final room = line == null
        ? const Align(heightFactor: 0)
        : Align(
            alignment: Alignment.centerRight,
            child: Padding(
              padding: const EdgeInsets.only(top: DelveTokens.space1),
              child: line,
            ),
          );
    // reduced motion: at once (an AnimatedSize must not have a zero length)
    if (MediaQuery.disableAnimationsOf(context)) return room;
    return AnimatedSize(
      duration: DelveTokens.short,
      curve: DelveTokens.shortCurve,
      alignment: Alignment.topRight,
      child: room,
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
///
/// H2b (M3): its answer streams in evenly with a caret ([StreamingText]);
/// when it ends in sight, the container flows into the page, the footer
/// fades and folds, and the run settles from 0.97 (bouncy) – a `confirm`
/// (0.5) as it lands, a `reject` when it failed, nothing when stopped (Stop
/// said it).
///
/// N1030 (b): a run with more than [foldOver] steps folds its earlier
/// finished steps into one row on the rail ([foldedSteps]) – a long run
/// opens light (84 steps built at once cost ~90 ms).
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
    this.arrivedApprovals = const {},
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

  /// Approvals (request ids) that began to wait while the chat showed: they
  /// arrive (H2b, [ApprovalSlot]).
  final Set<String> arrivedApprovals;

  bool get active =>
      (run != null && openRunStatuses.contains(run!.status)) ||
      message.status == 'streaming';

  /// Above this many steps a run folds its earlier ones (N1030 b).
  static const int foldOver = 8;

  /// The last steps a folded run still shows.
  static const int foldKeep = 3;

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

    // N1030 (b): the earlier finished steps of a long run, folded
    final fold = foldedSteps(steps, approvals);
    var foldFailed = 0;
    for (final step in steps.take(fold)) {
      final look = stepLook(step, _approvalOf(step));
      if (look == StepLook.error || look == StepLook.blocked) foldFailed++;
    }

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
      if (fold > 0)
        _StepFold(
          key: ValueKey('fold.${message.id}'),
          storage: 'steps.fold.${message.id}',
          count: fold,
          failed: foldFailed,
          rail: railColor,
          node: foldFailed > 0 ? d.alertFg : nodeColor,
          step: (i) => _railStep(context, steps[i], railColor, nodeColor),
        ),
      for (final step in steps.skip(fold))
        _railStep(context, step, railColor, nodeColor),
      if (text.trim().isNotEmpty)
        _RailItem(
          // keyed: the reveal keeps its place as steps come in above
          key: ValueKey('text.${message.id}'),
          rail: railColor,
          node: nodeColor,
          // H2b (M2): a long press lifts the answer, its menu docks
          child: MessagePress(
            source: live != null && live.text.isNotEmpty
                ? live.text
                : message.content,
            child: DesktopMenuRegion(
              items: () => [
                DesktopMenuItem(
                  key: const Key('msg.menu.copy'),
                  icon: DelveIcons.copy,
                  label: l.desktopMenuCopy,
                  onSelected: () => copyWithNote(context, message.content),
                ),
                if (onInspect case final inspect?)
                  DesktopMenuItem(
                    key: const Key('run.menu.inspect'),
                    icon: DelveIcons.inspector,
                    label: l.desktopMenuShowRun,
                    onSelected: () => inspect(null),
                  ),
              ],
              child: live != null
                  ? StreamingText(
                      key: ValueKey('stream.${message.id}'),
                      data: text,
                    )
                  : DelveMarkdown(data: text),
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
      // H2b: the footer fades and folds when the run ends
      _FooterSlot(
        key: ValueKey('footer.${message.id}'),
        child: isActive
            ? _RailItem(
                rail: railColor,
                node: nodeColor,
                last: true,
                child: _RunningFooter(
                  since: run?.startedAt ?? live?.startedAt ?? message.createdAt,
                  seed: run?.runId ?? message.runId ?? 'msg.${message.id}',
                  waiting: run?.status == 'waiting_for_approval',
                  queued: run?.status == 'queued',
                ),
              )
            : null,
      ),
    ];

    final column = Column(
      key: ValueKey('run.${message.id}'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: items,
    );
    // the running container flows into the page as the run ends (H2b)
    final box = cs.surfaceContainerLow;
    final edge = cs.primaryContainer;
    return _RunEnd(
      active: isActive,
      outcome: failed
          ? _RunOutcome.failed
          : cancelled
          ? _RunOutcome.stopped
          : _RunOutcome.done,
      child: AnimatedContainer(
        duration: MediaQuery.disableAnimationsOf(context)
            ? Duration.zero
            : DelveTokens.short,
        curve: DelveTokens.shortCurve,
        padding: isActive
            ? const EdgeInsets.fromLTRB(
                DelveTokens.space3,
                DelveTokens.space3,
                DelveTokens.space3,
                DelveTokens.space2 + 2,
              )
            : EdgeInsets.zero,
        decoration: BoxDecoration(
          color: isActive ? box : box.withValues(alpha: 0),
          border: Border.all(
            color: isActive ? edge : edge.withValues(alpha: 0),
            width: DelveTokens.hairline,
          ),
          borderRadius: BorderRadius.circular(DelveTokens.rlg),
        ),
        child: column,
      ),
    );
  }

  ApprovalRow? _approvalOf(ToolStepRow step) =>
      step.approvalRequestId == null ? null : approvals[step.approvalRequestId];

  /// One step on the rail.
  Widget _railStep(
    BuildContext context,
    ToolStepRow step,
    Color rail,
    Color node,
  ) => _RailItem(
    // keyed: a step keeps its state (its approval's motion) as items come
    // in above it
    key: ValueKey('steprail.${step.id}'),
    rail: rail,
    node: _stepNode(context, step, node),
    // H5-0: the lab's probe (what a tool step costs)
    child: CostProbe(label: 'step', child: _step(step)),
  );

  /// An answerable approval replaces its step (04, 08a); otherwise the tool
  /// card, with how its approval ended. The slot moves between them (H2b).
  Widget _step(ToolStepRow step) {
    final approval = step.approvalRequestId == null
        ? null
        : approvals[step.approvalRequestId];
    final answer = onAnswer;
    final inspect = onInspect;
    return ApprovalSlot(
      key: ValueKey('approvalSlot.${step.id}'),
      approval: approval,
      arrived:
          approval != null && arrivedApprovals.contains(approval.requestId),
      onAnswer: approval == null || answer == null
          ? null
          : (c) => answer(approval, c),
      step: ToolStepCard(
        step: step,
        approval: approval,
        selfDevice: selfDevice,
        onInspect: inspect == null ? null : () => inspect(step.id),
      ),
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

/// N1030 (b): how many of a run's first steps fold into one row – none up
/// to [RunBlock.foldOver] steps; above that all but the last
/// [RunBlock.foldKeep], never from the first step still running or waiting
/// for an answer on (it shows, and what follows it), and at least two (one
/// step stays a step).
int foldedSteps(List<ToolStepRow> steps, Map<String, ApprovalRow> approvals) {
  if (steps.length <= RunBlock.foldOver) return 0;
  var n = steps.length - RunBlock.foldKeep;
  for (var i = 0; i < n; i++) {
    final step = steps[i];
    final approval = step.approvalRequestId == null
        ? null
        : approvals[step.approvalRequestId];
    final look = stepLook(step, approval);
    if (look == StepLook.running ||
        look == StepLook.waiting ||
        (approval != null && isAnswerable(approval))) {
      n = i;
      break;
    }
  }
  return n < 2 ? 0 : n;
}

/// N1030 (b): a long run's earlier steps folded into one row on the rail –
/// "81 earlier steps · 2 failed" (a red node when any failed); a tap opens
/// them in place, above the steps that show, and folds them again. While
/// the run goes on, the count rolls as finished steps slip in. Open or
/// folded is kept while the chat is open (the page's storage).
class _StepFold extends StatefulWidget {
  const _StepFold({
    super.key,
    required this.storage,
    required this.count,
    required this.failed,
    required this.rail,
    required this.node,
    required this.step,
  });

  /// The page-storage identifier of open / folded.
  final String storage;

  /// The steps folded, and how many of them failed.
  final int count;
  final int failed;

  final Color rail;
  final Color node;

  /// Builds the [index]th folded step (only when open).
  final Widget Function(int index) step;

  @override
  State<_StepFold> createState() => _StepFoldState();
}

class _StepFoldState extends State<_StepFold> {
  bool _open = false;

  @override
  void initState() {
    super.initState();
    final kept = PageStorage.maybeOf(
      context,
    )?.readState(context, identifier: widget.storage);
    if (kept is bool) _open = kept;
  }

  void _toggle() {
    setState(() => _open = !_open);
    PageStorage.maybeOf(
      context,
    )?.writeState(context, _open, identifier: widget.storage);
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final d = context.delve;
    final muted = context.text.labelMedium!.copyWith(color: d.textMuted);
    final row = _RailItem(
      rail: widget.rail,
      node: widget.node,
      child: Align(
        alignment: Alignment.centerLeft,
        child: InkWell(
          key: const Key('steps.fold'),
          onTap: _toggle,
          borderRadius: BorderRadius.circular(DelveTokens.rxs),
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 28),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                SymbolIcon(
                  DelveIcons.history,
                  size: DelveTokens.iconSm,
                  color: d.textMuted,
                ),
                const SizedBox(width: 6),
                RollingText(
                  l.chatStepsEarlier(widget.count),
                  textKey: const Key('steps.fold.label'),
                  style: muted,
                ),
                if (widget.failed > 0) ...[
                  Text(' · ', style: muted),
                  Text(
                    l.chatStepsFailed(widget.failed),
                    key: const Key('steps.fold.failed'),
                    style: muted.copyWith(color: d.alertFg),
                  ),
                ],
                const SizedBox(width: DelveTokens.space1),
                SymbolIcon(
                  _open ? DelveIcons.expandLess : DelveIcons.expandMore,
                  size: 18,
                  color: d.textMuted,
                ),
              ],
            ),
          ),
        ),
      ),
    );
    return AnimatedSize(
      duration: MediaQuery.disableAnimationsOf(context)
          ? Duration.zero
          : DelveTokens.medium,
      curve: DelveTokens.standard,
      alignment: Alignment.topCenter,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          row,
          if (_open)
            for (var i = 0; i < widget.count; i++) widget.step(i),
        ],
      ),
    );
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
    super.key,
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

/// How a run that ended in sight ended (H2b).
enum _RunOutcome { done, failed, stopped }

/// A run's end in sight (H2b, M3): it settles from [sink] on the bouncy
/// spring and says how it ended as it lands – `confirm` 0.5, `reject` 1.0,
/// nothing when stopped. Only an end seen happen, in sight (a chat opened
/// on finished runs says nothing); reduced motion: no settling, the haptic
/// at once.
class _RunEnd extends StatefulWidget {
  const _RunEnd({
    required this.active,
    required this.outcome,
    required this.child,
  });

  static const double sink = 0.97;

  final bool active;
  final _RunOutcome outcome;
  final Widget child;

  @override
  State<_RunEnd> createState() => _RunEndState();
}

class _RunEndState extends State<_RunEnd> with SingleTickerProviderStateMixin {
  // made in initState: a lazy one would be made (a ticker!) in dispose
  late final AnimationController _settle;
  final _landing = SpringLanding();
  int _run = 0;

  /// What the landing says (null: nothing).
  (HapticRecipe, double)? _say;

  @override
  void initState() {
    super.initState();
    _settle = AnimationController.unbounded(vsync: this, value: 1)
      ..addListener(_tick);
  }

  @override
  void didUpdateWidget(_RunEnd oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.active && !widget.active) _ended();
  }

  @override
  void dispose() {
    _settle.dispose();
    super.dispose();
  }

  void _ended() {
    final say = switch (widget.outcome) {
      _RunOutcome.done => (HapticRecipe.confirm, 0.5),
      _RunOutcome.failed => (HapticRecipe.reject, 1.0),
      _RunOutcome.stopped => null,
    };
    // in sight only: the chat on top, the app in front
    final life = WidgetsBinding.instance.lifecycleState;
    if (say == null ||
        !TickerMode.valuesOf(context).enabled ||
        (life != null && life != AppLifecycleState.resumed)) {
      return;
    }
    if (MediaQuery.disableAnimationsOf(context)) {
      context.haptic(say.$1, strength: say.$2);
      return;
    }
    _settle.value = _RunEnd.sink;
    _say = say;
    _run++;
    unawaited(
      _settle.animateWith(
        SpringSimulation(
          DelveMotion.bouncy,
          _RunEnd.sink,
          1,
          0,
          snapToEnd: true,
        ),
      ),
    );
  }

  void _tick() {
    final say = _say;
    if (say == null) return;
    final peak = _landing.sample(
      run: _run,
      value: _settle.value,
      velocity: _settle.velocity,
      target: 1,
      swings: DelveMotion.swings(DelveMotion.bouncy),
      done: !_settle.isAnimating,
    );
    if (peak == null) return;
    _say = null;
    if (mounted) context.haptic(say.$1, strength: say.$2);
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: _settle,
    builder: (context, child) =>
        Transform.scale(scale: _settle.value, child: child),
    child: widget.child,
  );
}

/// The footer's place (H2b): while there is a [child] it shows; when it
/// goes, the last one fades (250 ms) and folds (gentle) instead of
/// vanishing. Reduced motion: it goes at once.
class _FooterSlot extends StatefulWidget {
  const _FooterSlot({super.key, required this.child});

  static const Duration fade = Duration(milliseconds: 250);
  static const Duration fold = Duration(milliseconds: 320);

  final Widget? child;

  @override
  State<_FooterSlot> createState() => _FooterSlotState();
}

class _FooterSlotState extends State<_FooterSlot>
    with SingleTickerProviderStateMixin {
  // made in initState: a lazy one would be made (a ticker!) in dispose
  late final AnimationController _out;
  late final CurvedAnimation _fold;
  late final CurvedAnimation _fadeOut;

  /// The footer that is going.
  Widget? _last;

  /// Keeps the footer's state (the run's clock) as it starts to go.
  final _keep = GlobalKey();

  @override
  void initState() {
    super.initState();
    _out = AnimationController(vsync: this, duration: _FooterSlot.fold);
    _fold = CurvedAnimation(parent: _out, curve: Curves.easeInOutCubic);
    _fadeOut = CurvedAnimation(
      parent: _out,
      curve: Interval(
        0,
        _FooterSlot.fade.inMicroseconds / _FooterSlot.fold.inMicroseconds,
        curve: Curves.easeOut,
      ),
    );
  }

  @override
  void didUpdateWidget(_FooterSlot oldWidget) {
    super.didUpdateWidget(oldWidget);
    final gone = oldWidget.child;
    if (gone != null && widget.child == null) {
      if (MediaQuery.disableAnimationsOf(context)) return;
      _last = gone;
      unawaited(
        _out.forward(from: 0).then((_) {
          if (mounted) setState(() => _last = null);
        }),
      );
    } else if (widget.child != null) {
      _out.stop();
      _last = null;
    }
  }

  @override
  void dispose() {
    _fold.dispose();
    _fadeOut.dispose();
    _out.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final child = widget.child;
    if (child != null) return KeyedSubtree(key: _keep, child: child);
    final last = _last;
    if (last == null) return const SizedBox.shrink();
    return IgnorePointer(
      child: SizeTransition(
        sizeFactor: ReverseAnimation(_fold),
        axisAlignment: -1,
        child: FadeTransition(
          opacity: ReverseAnimation(_fadeOut),
          child: KeyedSubtree(key: _keep, child: last),
        ),
      ),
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
