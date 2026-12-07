import 'package:flutter/material.dart';

import '../api/models/models.dart';
import '../api/protocol.dart';
import '../data/db/database.dart';
import '../haptics/haptics.dart';
import '../l10n/app_localizations.dart';
import '../sync/live_runs.dart';
import '../theme/delve_assistant.dart';
import '../theme/delve_theme.dart';
import '../ui/chat/approval_card.dart';
import '../ui/chat/chat_items.dart';
import '../ui/chat/markdown.dart';
import '../ui/chat/message_press.dart';
import '../ui/chat/tool_step_card.dart';
import '../ui/widgets/delve_mark.dart';
import '../ui/widgets/page_scaffolds.dart';
import '../ui/widgets/run_pulse.dart';
import '../ui/widgets/status_ui.dart';
import '../voice/read_aloud.dart';

/// Ákos's question in the answer card: right-aligned, at most 86 % wide,
/// what went with it above the text – the screen's tag (V1b), the other
/// attachments. A long press lifts it and docks its menu, as in the chat
/// (H4b, [MessagePress]: Copy, Quote).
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
          child: _bubble(
            context,
            Column(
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

  static const _corners = BorderRadius.only(
    topLeft: Radius.circular(18),
    topRight: Radius.circular(18),
    bottomLeft: Radius.circular(18),
    bottomRight: Radius.circular(4),
  );

  /// The surface-3 bubble: painted by its long press when it has words to
  /// copy (lighter while lifted), else a plain one.
  Widget _bubble(BuildContext context, Widget column) {
    final body = Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      child: column,
    );
    if (text.trim().isEmpty) {
      return DecoratedBox(
        decoration: ShapeDecoration(
          color: context.colors.surfaceContainerHigh,
          shape: const RoundedRectangleBorder(borderRadius: _corners),
        ),
        child: body,
      );
    }
    return MessagePress(
      source: text,
      markdown: false,
      end: true,
      bubble: _corners,
      onCard: true,
      child: body,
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
      StepLook.running => (DelveIcons.progress, context.delve.signal, false),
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

/// The answer: Markdown, then a meta line (model · context) and Read aloud
/// (Stop reading while it is read). A long press lifts it and docks its
/// menu, as in the chat (H4b, Ákos 12-07: Copy, Copy as Markdown, Select
/// text, Quote – instead of the meta line's Copy); a double tap still
/// selects a word.
class AssistAnswer extends StatelessWidget {
  const AssistAnswer({
    super.key,
    required this.text,
    String? source,
    this.meta,
    this.onRead,
    this.reading = false,
  }) : source = source ?? text;

  final String text;

  /// The answer as written, for its menu (the streamed text while it
  /// streams; [text] may start with “…”).
  final String source;
  final String? meta;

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
        MessagePress(
          source: source,
          onCard: true,
          child: DelveMarkdown(data: text),
        ),
        if (meta != null || onRead != null)
          SizedBox(
            height: DelveAssistant.metaLine,
            child: OverflowBox(
              alignment: Alignment.topCenter,
              minHeight: 48,
              maxHeight: 48,
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      meta ?? '',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: DelveText.monoSmall.copyWith(color: d.textMuted),
                    ),
                  ),
                  Transform.translate(
                    offset: const Offset(DelveAssistant.metaButtonShift, 0),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (onRead case final read?)
                          SizedBox.square(
                            dimension: DelveAssistant.metaButton,
                            child: IconButton(
                              key: const Key('assist.read'),
                              padding: EdgeInsets.zero,
                              tooltip: reading
                                  ? l.assistStopReading
                                  : l.assistReadAloud,
                              onPressed: read,
                              icon: SymbolIcon(
                                reading ? DelveIcons.stop : DelveIcons.volume,
                                size: DelveTokens.iconMd,
                                color: reading
                                    ? context.delve.signal
                                    : d.textMuted,
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
      ],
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

  /// A finished answer read aloud (V3c); [onStopReading]: silence.
  final void Function(MessageRow answer)? onRead;
  final VoidCallback? onStopReading;
}

/// One answer in the card: the step lines (an approval as the chat's card),
/// the queued note, the answer with its meta line, and while the run works
/// the turning dots with its word and time under all of it ([RunPulse]); a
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

  /// This answer is being read aloud (V3c): its meta line's button is Stop
  /// reading (there is no row under it – Ákos, 12-04).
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
      lines.add(AssistStepLine(step: step, approval: approval));
    }
    if (lines.isNotEmpty) parts.add(_lines(lines));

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
    }

    final reading = this.reading;
    if (text.trim().isNotEmpty) {
      final read = actions.onRead;
      final stopReading = actions.onStopReading;
      parts.add(
        AssistAnswer(
          key: ValueKey('assist.answer.${message.id}'),
          text: text,
          source: live != null && live.text.isNotEmpty
              ? live.text
              : message.content,
          meta: active ? null : meta,
          onRead: active || read == null
              ? null
              : reading != null
              ? stopReading
              : () => read(message),
          reading: reading != null,
        ),
      );
    }
    // the run works: under all of it, to its end (an approval it waits for
    // says so itself)
    if (active &&
        !queued &&
        !answerable &&
        run?.status != 'waiting_for_approval') {
      parts.add(
        RunPulse(
          key: const Key('assist.pulse'),
          since:
              run?.startedAt ??
              live?.startedAt ??
              run?.queuedAt ??
              message.createdAt,
          seed: run?.runId ?? 'msg.${message.id}',
        ),
      );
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

    return AssistRunEnd(
      active: active,
      failed: failed,
      cancelled: cancelled,
      child: Column(
        key: ValueKey('assist.run.${message.id}'),
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final (i, p) in parts.indexed) ...[
            if (i > 0) const SizedBox(height: DelveTokens.space2),
            p,
          ],
        ],
      ),
    );
  }

  Widget _lines(List<Widget> lines) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    mainAxisSize: MainAxisSize.min,
    children: lines,
  );
}

/// A run's end while the surface is up (H4b): its answer done, a `snap`
/// 0.5 (plan 4.8); failed, `reject` (as in the chat); stopped, nothing –
/// Stop said `stop` at the tap. Only an end seen happen, with the surface in
/// front.
class AssistRunEnd extends StatefulWidget {
  const AssistRunEnd({
    super.key,
    required this.active,
    required this.failed,
    required this.cancelled,
    required this.child,
  });

  final bool active;
  final bool failed;
  final bool cancelled;
  final Widget child;

  @override
  State<AssistRunEnd> createState() => _AssistRunEndState();
}

class _AssistRunEndState extends State<AssistRunEnd> {
  @override
  void didUpdateWidget(AssistRunEnd old) {
    super.didUpdateWidget(old);
    if (!old.active || widget.active || widget.cancelled) return;
    final life = WidgetsBinding.instance.lifecycleState;
    if (!TickerMode.valuesOf(context).enabled ||
        (life != null && life != AppLifecycleState.resumed)) {
      return;
    }
    if (widget.failed) {
      context.haptic(HapticRecipe.reject);
    } else {
      context.haptic(HapticRecipe.snap, strength: 0.5);
    }
  }

  @override
  Widget build(BuildContext context) => widget.child;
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
      color: context.delve.signal,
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
                SymbolIcon(
                  DelveIcons.openOutward,
                  size: 18,
                  color: context.delve.signal,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
