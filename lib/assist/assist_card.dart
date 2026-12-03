import 'dart:async';

import 'package:flutter/material.dart';

import '../api/models/models.dart';
import '../api/protocol.dart';
import '../data/db/database.dart';
import '../l10n/app_localizations.dart';
import '../sync/live_runs.dart';
import '../theme/delve_assistant.dart';
import '../theme/delve_theme.dart';
import '../ui/chat/approval_card.dart';
import '../ui/chat/chat_items.dart';
import '../ui/chat/markdown.dart';
import '../ui/chat/tool_step_card.dart';
import '../ui/widgets/delve_mark.dart';
import '../ui/widgets/page_scaffolds.dart';
import '../ui/widgets/status_ui.dart';
import '../voice/read_aloud.dart';

/// Ákos's question in the answer card: right-aligned, at most 86 % wide,
/// what went with it above the text – the screen's tag (V1b), the other
/// attachments.
class AssistQuestion extends StatelessWidget {
  const AssistQuestion({
    super.key,
    required this.text,
    this.attachments = const [],
    this.screen,
    this.footer,
  });

  final String text;
  final List<Attachment> attachments;

  /// The screen that went with it (its files are not in [attachments]).
  final Widget? screen;

  /// Under the text: the outbox state of a question not yet sent.
  final Widget? footer;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final cs = context.colors;
    final label = context.text.labelMedium!.copyWith(
      color: cs.onSurfaceVariant,
    );
    return LayoutBuilder(
      builder: (context, box) => Align(
        alignment: Alignment.centerRight,
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxWidth: box.maxWidth * DelveAssistant.bubbleMaxFraction,
          ),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            decoration: ShapeDecoration(
              color: cs.surfaceContainerHigh,
              shape: const RoundedRectangleBorder(
                borderRadius: BorderRadius.only(
                  topLeft: Radius.circular(18),
                  topRight: Radius.circular(18),
                  bottomLeft: Radius.circular(18),
                  bottomRight: Radius.circular(4),
                ),
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              mainAxisSize: MainAxisSize.min,
              children: [
                if (screen case final tag?) ...[
                  tag,
                  const SizedBox(height: DelveTokens.space1),
                ],
                if (attachments.isNotEmpty) ...[
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      SymbolIcon(
                        attachments.every((a) => a.isImage)
                            ? DelveIcons.photos
                            : DelveIcons.attachFile,
                        size: DelveTokens.iconSm,
                        color: cs.onSurfaceVariant,
                      ),
                      const SizedBox(width: DelveTokens.space1),
                      Flexible(
                        child: Text(
                          attachments.length == 1
                              ? attachments.single.filename
                              : l.assistAttachments(attachments.length),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: label,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: DelveTokens.space1),
                ],
                if (text.trim().isNotEmpty)
                  Text(text, style: context.text.bodyLarge),
                ?footer,
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// One tool step as one line (the chat's step card is one tap away, in
/// the app): status icon · tool · argument · duration.
class AssistStepLine extends StatelessWidget {
  const AssistStepLine({super.key, required this.step, this.approval});

  final ToolStepRow step;
  final ApprovalRow? approval;

  @override
  Widget build(BuildContext context) {
    final cs = context.colors;
    final d = context.delve;
    final look = stepLook(step, approval);
    final (icon, color, filled) = switch (look) {
      StepLook.running => (DelveIcons.progress, cs.primary, false),
      StepLook.ok => (DelveIcons.ok, d.okFg, true),
      StepLook.error => (DelveIcons.error, d.alertFg, true),
      StepLook.blocked => (DelveIcons.gppBad, d.alertFg, true),
      StepLook.waiting => (DelveIcons.approvals, d.warnFg, true),
      StepLook.cancelled => (DelveIcons.cancel, d.infoFg, true),
      StepLook.denied => (DelveIcons.block, d.infoFg, true),
      StepLook.timeout => (DelveIcons.timerOff, d.infoFg, true),
    };
    final argument = (step.preview ?? '').trim().split('\n').first;
    final seconds = step.durationS;
    return SizedBox(
      key: ValueKey('assist.step.${step.id}'),
      height: DelveAssistant.stepLine,
      child: Row(
        children: [
          SymbolIcon(
            icon,
            size: DelveTokens.iconSm,
            filled: filled,
            color: color,
          ),
          const SizedBox(width: DelveTokens.space2),
          Text(
            step.tool,
            style: DelveText.monoSmall.copyWith(color: cs.onSurfaceVariant),
          ),
          const SizedBox(width: DelveTokens.space2),
          Expanded(
            child: Text(
              displayCommand(argument),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: DelveText.mono.copyWith(
                fontSize: 12.5,
                color: cs.onSurface,
              ),
            ),
          ),
          if (seconds != null) ...[
            const SizedBox(width: DelveTokens.space2),
            Text(
              formatDuration(seconds),
              style: DelveText.monoSmall.copyWith(color: d.textMuted),
            ),
          ],
        ],
      ),
    );
  }
}

/// A 2 dp line under the steps while one of them runs (no glow).
class AssistProgressLine extends StatelessWidget {
  const AssistProgressLine({super.key});

  @override
  Widget build(BuildContext context) {
    final cs = context.colors;
    return ClipRRect(
      borderRadius: BorderRadius.circular(1),
      child: LinearProgressIndicator(
        minHeight: 2,
        color: cs.primary,
        backgroundColor: cs.surfaceContainerHighest,
      ),
    );
  }
}

/// “waiting for the agent · m:ss” with the 2 dp line, until the run says
/// more (a step, text, an approval).
class AssistWaiting extends StatefulWidget {
  const AssistWaiting({super.key, required this.since});

  final DateTime since;

  @override
  State<AssistWaiting> createState() => _AssistWaitingState();
}

class _AssistWaitingState extends State<AssistWaiting> {
  Timer? _tick;

  @override
  void initState() {
    super.initState();
    _tick = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _tick?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final cs = context.colors;
    var elapsed = DateTime.now().toUtc().difference(widget.since.toUtc());
    if (elapsed.isNegative) elapsed = Duration.zero;
    final s = elapsed.inSeconds;
    final clock = '${s ~/ 60}:${(s % 60).toString().padLeft(2, '0')}';
    return Column(
      key: const Key('assist.waiting'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          children: [
            SymbolIcon(
              DelveIcons.progress,
              size: DelveTokens.iconSm,
              color: cs.primary,
            ),
            const SizedBox(width: DelveTokens.space2),
            Expanded(
              child: Text(
                l.assistWaiting(clock),
                style: DelveText.monoSmall.copyWith(color: cs.primary),
              ),
            ),
          ],
        ),
        const SizedBox(height: DelveTokens.space2),
        const AssistProgressLine(),
      ],
    );
  }
}

/// The answer: Markdown, then a meta line (model · context), Read aloud
/// (Stop reading while it is read) and Copy.
class AssistAnswer extends StatelessWidget {
  const AssistAnswer({
    super.key,
    required this.text,
    this.meta,
    this.onCopy,
    this.onRead,
    this.reading = false,
  });

  final String text;
  final String? meta;
  final VoidCallback? onCopy;

  /// Read aloud, or stop reading when [reading].
  final VoidCallback? onRead;
  final bool reading;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final d = context.delve;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        DelveMarkdown(data: text),
        if (meta != null || onCopy != null || onRead != null)
          Row(
            children: [
              Expanded(
                child: Text(
                  meta ?? '',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: DelveText.monoSmall.copyWith(color: d.textMuted),
                ),
              ),
              if (onRead case final read?)
                IconButton(
                  key: const Key('assist.read'),
                  tooltip: reading ? l.assistStopReading : l.assistReadAloud,
                  onPressed: read,
                  icon: SymbolIcon(
                    reading ? DelveIcons.stop : DelveIcons.volume,
                    size: DelveTokens.iconMd,
                    color: reading ? context.colors.primary : d.textMuted,
                  ),
                ),
              if (onCopy case final copy?)
                IconButton(
                  key: const Key('assist.copy'),
                  tooltip: l.desktopMenuCopy,
                  onPressed: copy,
                  icon: SymbolIcon(
                    DelveIcons.copy,
                    size: DelveTokens.iconMd,
                    color: d.textMuted,
                  ),
                ),
            ],
          ),
      ],
    );
  }
}

/// Reading aloud (V3c, 28P-i): a row under the answer – `surface-3`,
/// radius 12: `volume_up` in the accent, “Reading aloud” (“· phone voice”
/// when the phone's own voice reads), the time since the first word, Stop
/// (36); under the words a 2 dp line that moves while the first words are
/// fetched, then shows how far the reading is.
class AssistReadingRow extends StatefulWidget {
  const AssistReadingRow({super.key, required this.view, required this.onStop});

  final ReadingView view;
  final VoidCallback onStop;

  @override
  State<AssistReadingRow> createState() => _AssistReadingRowState();
}

class _AssistReadingRowState extends State<AssistReadingRow> {
  Timer? _tick;

  @override
  void initState() {
    super.initState();
    _tick = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted && widget.view.startedAt != null) setState(() {});
    });
  }

  @override
  void dispose() {
    _tick?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final cs = context.colors;
    final d = context.delve;
    final view = widget.view;
    var elapsed = view.startedAt == null
        ? Duration.zero
        : DateTime.now().difference(view.startedAt!);
    if (elapsed.isNegative) elapsed = Duration.zero;
    final s = elapsed.inSeconds;
    final clock = '${s ~/ 60}:${(s % 60).toString().padLeft(2, '0')}';
    final total = view.total < 1 ? 1 : view.total;
    final Widget line;
    if (view.phase == ReadPhase.preparing) {
      line = const AssistProgressLine();
    } else {
      line = TweenAnimationBuilder<double>(
        tween: Tween(
          begin: view.segment / total,
          end: ((view.segment + 1) / total).clamp(0.0, 1.0),
        ),
        duration: view.segmentLength,
        builder: (context, value, _) => ClipRRect(
          borderRadius: BorderRadius.circular(1),
          child: LinearProgressIndicator(
            key: const Key('assist.reading.progress'),
            value: value,
            minHeight: 2,
            color: cs.primary,
            backgroundColor: cs.surfaceContainerHighest,
          ),
        ),
      );
    }
    return Container(
      key: const Key('assist.reading'),
      padding: const EdgeInsets.fromLTRB(
        DelveTokens.space3,
        DelveTokens.space1,
        DelveTokens.space1,
        DelveTokens.space1,
      ),
      decoration: BoxDecoration(
        color: cs.surfaceContainerHigh,
        borderRadius: BorderRadius.circular(DelveAssistant.readingRadius),
      ),
      child: Row(
        children: [
          SymbolIcon(
            DelveIcons.volume,
            size: DelveTokens.iconMd,
            color: cs.primary,
          ),
          const SizedBox(width: DelveTokens.space2),
          Expanded(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  view.phoneVoice ? l.assistReadingPhone : l.assistReadingAloud,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: context.text.labelLarge!.copyWith(color: cs.onSurface),
                ),
                const SizedBox(height: DelveTokens.space1 + 2),
                line,
              ],
            ),
          ),
          const SizedBox(width: DelveTokens.space3),
          Text(
            clock,
            key: const Key('assist.reading.time'),
            style: DelveText.monoSmall.copyWith(color: d.textMuted),
          ),
          const SizedBox(width: DelveTokens.space1),
          SizedBox.square(
            dimension: DelveAssistant.readingStop,
            child: IconButton(
              key: const Key('assist.reading.stop'),
              padding: EdgeInsets.zero,
              tooltip: l.assistStopReading,
              onPressed: widget.onStop,
              icon: SymbolIcon(
                DelveIcons.stop,
                size: DelveTokens.iconMd,
                color: cs.onSurface,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// A note in the card or above the chip row: radius 14, the status colours
/// with their icon and words, an optional action.
class AssistNote extends StatelessWidget {
  const AssistNote({
    super.key,
    required this.kind,
    required this.icon,
    required this.text,
    this.detail,
    this.actions = const [],
  });

  final StatusKind kind;
  final IconData icon;
  final String text;
  final String? detail;
  final List<Widget> actions;

  @override
  Widget build(BuildContext context) {
    final c = context.status(kind);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: c.bg,
        border: Border.all(color: c.border, width: DelveTokens.hairline),
        borderRadius: BorderRadius.circular(DelveAssistant.noteRadius),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SymbolIcon(
                icon,
                size: DelveTokens.iconMd,
                filled: true,
                color: c.fg,
              ),
              const SizedBox(width: DelveTokens.space3),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(text, style: context.text.bodyMedium),
                    if (detail case final more?)
                      Text(
                        more,
                        maxLines: 4,
                        overflow: TextOverflow.ellipsis,
                        style: context.text.bodySmall!.copyWith(
                          color: context.colors.onSurfaceVariant,
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
          if (actions.isNotEmpty) ...[
            const SizedBox(height: DelveTokens.space2),
            Wrap(
              alignment: WrapAlignment.end,
              spacing: DelveTokens.space2,
              runSpacing: DelveTokens.space2,
              children: actions,
            ),
          ],
        ],
      ),
    );
  }
}

/// What the run needs from the surface.
@immutable
class AssistRunActions {
  const AssistRunActions({
    this.onAnswer,
    this.onStartLlama,
    this.onCancel,
    this.onRetry,
    this.onCopy,
    this.onRead,
    this.onStopReading,
  });

  /// Answers an approval; null when not connected.
  final Future<void> Function(ApprovalRow approval, ApprovalChoice choice)?
  onAnswer;

  /// llama-server is stopped and the question waits: start it.
  final VoidCallback? onStartLlama;

  /// The queued question is given up (its run stopped).
  final void Function(String runId)? onCancel;

  /// A failed run: the question again.
  final VoidCallback? onRetry;
  final void Function(String text)? onCopy;

  /// A finished answer read aloud (V3c); [onStopReading]: silence.
  final void Function(MessageRow answer)? onRead;
  final VoidCallback? onStopReading;
}

/// One answer in the card: the step lines (an approval as the chat's card),
/// the waiting row or the queued note, the answer with its meta line, a
/// failure with Retry.
class AssistRun extends StatelessWidget {
  const AssistRun({
    super.key,
    required this.message,
    required this.run,
    required this.steps,
    required this.approvals,
    required this.actions,
    this.live,
    this.llamaIntent,
    this.llamaStatus,
    this.meta,
    this.reading,
  });

  final MessageRow message;
  final RunRow? run;
  final List<ToolStepRow> steps;
  final Map<String, ApprovalRow> approvals;
  final LiveRun? live;
  final AssistRunActions actions;

  /// The loaded model's state (`intent` “stopped”: the question waits until
  /// llama-server is started; `status` “loading”: until it is up).
  final String? llamaIntent;
  final String? llamaStatus;

  /// Model · context, under a finished answer.
  final String? meta;

  /// This answer is being read aloud (V3c): the row under it.
  final ReadingView? reading;

  bool get _active =>
      (run != null && openRunStatuses.contains(run!.status)) ||
      message.status == 'streaming';

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final active = _active;
    var text = message.content;
    final live = this.live;
    if (live != null && live.text.isNotEmpty) {
      text = live.partial ? '…${live.text}' : live.text;
    }
    final failed = run?.status == 'failed' || message.status == 'failed';
    final cancelled =
        run?.status == 'cancelled' || message.status == 'cancelled';
    final queued = run?.status == 'queued';

    final parts = <Widget>[];
    var answerable = false;
    var stepRunning = false;
    final lines = <Widget>[];
    for (final step in steps) {
      final approval = step.approvalRequestId == null
          ? null
          : approvals[step.approvalRequestId];
      if (approval != null && isAnswerable(approval)) {
        answerable = true;
        if (lines.isNotEmpty) {
          parts.add(_lines(List.of(lines)));
          lines.clear();
        }
        final answer = actions.onAnswer;
        parts.add(
          ApprovalCard(
            key: ValueKey('assist.approval.${approval.requestId}'),
            approval: approval,
            onAnswer: answer == null ? null : (c) => answer(approval, c),
          ),
        );
        continue;
      }
      if (stepLook(step, approval) == StepLook.running) stepRunning = true;
      lines.add(AssistStepLine(step: step, approval: approval));
    }
    if (lines.isNotEmpty) parts.add(_lines(lines));
    if (stepRunning && active) parts.add(const AssistProgressLine());

    if (queued && !answerable) {
      final stopped = llamaIntent == 'stopped';
      final runId = run!.runId;
      parts.add(
        AssistNote(
          key: const Key('assist.queued'),
          kind: StatusKind.info,
          icon: DelveIcons.scheduleSend,
          text: stopped
              ? l.assistQueuedStopped
              : llamaStatus == 'loading'
              ? l.assistQueuedLoading
              : l.chatRunQueued,
          actions: [
            if (actions.onCancel case final cancel?)
              TextButton(
                key: const Key('assist.queued.cancel'),
                onPressed: () => cancel(runId),
                child: Text(l.assistCancelMessage),
              ),
            if (stopped && actions.onStartLlama != null)
              FilledButton(
                key: const Key('assist.queued.start'),
                onPressed: actions.onStartLlama,
                child: Text(l.assistStartLlama),
              ),
          ],
        ),
      );
    } else if (active && !answerable && steps.isEmpty && text.trim().isEmpty) {
      parts.add(
        AssistWaiting(
          since:
              run?.startedAt ??
              live?.startedAt ??
              run?.queuedAt ??
              message.createdAt,
        ),
      );
    }

    final reading = this.reading;
    if (text.trim().isNotEmpty) {
      final copy = actions.onCopy;
      final read = actions.onRead;
      final stopReading = actions.onStopReading;
      parts.add(
        AssistAnswer(
          key: ValueKey('assist.answer.${message.id}'),
          text: text,
          meta: active ? null : meta,
          onCopy: active || copy == null ? null : () => copy(message.content),
          onRead: active || read == null
              ? null
              : reading != null
              ? stopReading
              : () => read(message),
          reading: reading != null,
        ),
      );
      if (reading != null && stopReading != null) {
        parts.add(AssistReadingRow(view: reading, onStop: stopReading));
      }
    }
    if (failed) {
      parts.add(
        AssistNote(
          key: const Key('assist.failed'),
          kind: StatusKind.alert,
          icon: DelveIcons.error,
          text: l.runFailed,
          detail: FailedRunCard.reason(l, run?.error),
          actions: [
            if (actions.onRetry case final retry?)
              FilledButton.tonal(
                key: const Key('assist.retry'),
                onPressed: retry,
                child: Text(l.runRetry),
              ),
          ],
        ),
      );
    } else if (cancelled) {
      parts.add(
        Text(
          l.chatRunStopped,
          style: context.text.labelMedium!.copyWith(
            color: context.delve.textMuted,
          ),
        ),
      );
    }

    return Column(
      key: ValueKey('assist.run.${message.id}'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        for (final (i, p) in parts.indexed) ...[
          if (i > 0) const SizedBox(height: DelveTokens.space2),
          p,
        ],
      ],
    );
  }

  Widget _lines(List<Widget> lines) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    mainAxisSize: MainAxisSize.min,
    children: lines,
  );
}

/// Not paired (or a server too old): no pill, one card that sends Ákos to
/// the app.
class AssistPairCard extends StatelessWidget {
  const AssistPairCard({
    super.key,
    required this.title,
    required this.text,
    required this.action,
    required this.onAction,
  });

  final String title;
  final String text;
  final String action;
  final VoidCallback onAction;

  @override
  Widget build(BuildContext context) {
    final cs = context.colors;
    return Container(
      key: const Key('assist.pair'),
      padding: const EdgeInsets.all(DelveAssistant.cardPadding + 6),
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
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          const DelveMark(height: 28),
          const SizedBox(height: DelveTokens.space4),
          Text(title, style: context.text.titleLarge),
          const SizedBox(height: DelveTokens.space2),
          Text(
            text,
            style: context.text.bodyMedium!.copyWith(
              color: cs.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: DelveTokens.space4),
          Align(
            alignment: Alignment.centerRight,
            child: FilledButton(
              key: const Key('assist.pair.open'),
              onPressed: onAction,
              child: Text(action),
            ),
          ),
        ],
      ),
    );
  }
}

/// Continue in Delve: the second chip of the row, from the first question
/// on (it fades and slides in).
class AssistContinueChip extends StatelessWidget {
  const AssistContinueChip({super.key, required this.onPressed});

  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final cs = context.colors;
    final style = context.text.labelLarge!.copyWith(
      fontSize: 13,
      color: cs.primary,
    );
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: const Duration(milliseconds: 150),
      curve: Curves.easeOut,
      builder: (context, t, child) => Opacity(
        opacity: t,
        child: Transform.translate(
          offset: Offset(8 * (1 - t), 0),
          child: child,
        ),
      ),
      child: Material(
        key: const Key('assist.continue'),
        color: cs.surfaceContainerHigh,
        // elevation-1
        elevation: 3,
        shadowColor: Colors.black,
        shape: StadiumBorder(
          side: BorderSide(
            color: cs.outlineVariant,
            width: DelveTokens.hairline,
          ),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onPressed,
          child: Container(
            height: DelveAssistant.chipHeight,
            padding: const EdgeInsets.symmetric(horizontal: 14),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(l.assistContinue, style: style),
                const SizedBox(width: DelveTokens.space1),
                SymbolIcon(DelveIcons.openOutward, size: 18, color: cs.primary),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
