import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../api/models/models.dart';
import '../../api/protocol.dart';
import '../../app/layout.dart';
import '../../data/db/database.dart';
import '../../l10n/app_localizations.dart';
import '../../theme/delve_theme.dart';
import '../format.dart';
import '../widgets/page_scaffolds.dart';
import '../widgets/status_ui.dart';
import 'tool_step_card.dart' show displayCommand;

/// `decided_by` of the answer Delve gave itself to a follow-up run.
const String lateApprovalDecider = 'late_approval';

/// Whether [a] is still answerable: shown as an [ApprovalCard] in place of
/// its tool step.
bool isAnswerable(ApprovalRow a) =>
    answerableApprovalStatuses.contains(a.status);

/// The `action_class` as the class chip names it.
String approvalClassLabel(AppLocalizations l, String actionClass) =>
    switch (actionClass) {
      'pkg_upgrade' => l.approvalClassPkgUpgrade,
      'service_restart' => l.approvalClassServiceRestart,
      'delete_kill' => l.approvalClassDeleteKill,
      _ => l.approvalClassOther,
    };

/// The approval card (04 waiting, 08a expired in the agent): the class, the
/// command verbatim, the countdown and Allow once / Deny (/ Allow for
/// session while the agent still waits). `always` is never offered.
///
/// In the chat (H2b, M4 · A): one that [arrived] while the chat showed has
/// its outline pass once through `signal` and back (700 ms, a colour, no
/// glow); with [fills], an Allow fills from where it was touched (200 ms)
/// and says so; a refused answer takes the fill back. The phone only;
/// with reduced motion the outline does not pass and the fill fades in
/// 110 ms.
class ApprovalCard extends StatefulWidget {
  const ApprovalCard({
    super.key,
    required this.approval,
    this.onAnswer,
    this.arrived = false,
    this.fills = false,
  });

  final ApprovalRow approval;

  /// Sends the answer. Null when not connected: the buttons are disabled
  /// (an answer is never queued, decision 170). An [Exception] it throws is
  /// a refusal the host has already said: the card takes its fill back.
  final Future<void> Function(ApprovalChoice choice)? onAnswer;

  /// It began to wait while the chat showed: the outline passes (read once).
  final bool arrived;

  /// Allow once / for session fill as they are pressed.
  final bool fills;

  /// "Agent waits" turns alert-coloured at or below this.
  static const Duration urgent = Duration(seconds: 60);

  /// The outline's pass through `signal`.
  static const Duration outlinePass = Duration(milliseconds: 700);

  /// An Allow's fill (reduced motion: a 110 ms fade).
  static const Duration fill = Duration(milliseconds: 200);
  static const Duration fillReduced = Duration(milliseconds: 110);

  @override
  State<ApprovalCard> createState() => _ApprovalCardState();
}

class _ApprovalCardState extends State<ApprovalCard>
    with TickerProviderStateMixin {
  Timer? _tick;
  bool _busy = false;

  // made in initState: a lazy one would be made (a ticker!) in dispose
  late final AnimationController _fill;
  AnimationController? _outline;
  bool _decided = false;

  /// The Allow that fills, and where it was touched (its own box).
  ApprovalChoice? _filling;
  Offset? _from;
  final Map<ApprovalChoice, Offset> _down = {};

  @override
  void initState() {
    super.initState();
    _tick = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() {});
    });
    _fill = AnimationController(vsync: this, duration: ApprovalCard.fill);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_decided) return;
    _decided = true;
    if (widget.arrived && !_still) {
      _outline = AnimationController(
        vsync: this,
        duration: ApprovalCard.outlinePass,
      )..forward();
    }
  }

  @override
  void dispose() {
    _tick?.cancel();
    _fill.dispose();
    _outline?.dispose();
    super.dispose();
  }

  /// No motion here: the desktop, or reduced motion.
  bool get _still =>
      DesktopLayout.of(context) || MediaQuery.disableAnimationsOf(context);

  Future<void> _answer(ApprovalChoice choice) async {
    final send = widget.onAnswer;
    if (send == null || _busy) return;
    setState(() => _busy = true);
    _startFill(choice);
    try {
      await send(choice);
    } on Exception {
      // refused: the host said why; the button is as it was
      if (mounted) unawaited(_fill.reverse());
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  /// An Allow fills from its touch point; Deny takes a fill back.
  void _startFill(ApprovalChoice choice) {
    if (!widget.fills || DesktopLayout.of(context)) return;
    if (choice == ApprovalChoice.deny) {
      if (_fill.value > 0) unawaited(_fill.reverse());
      return;
    }
    _filling = choice;
    _from = _down[choice];
    _fill.duration = MediaQuery.disableAnimationsOf(context)
        ? ApprovalCard.fillReduced
        : ApprovalCard.fill;
    unawaited(_fill.forward(from: 0));
  }

  /// An Allow that fills as it is pressed (with [fills]).
  Widget _fillable(
    ApprovalChoice choice,
    Widget button, {
    required Color fill,
    required Color on,
  }) {
    if (!widget.fills) return button;
    final l = AppLocalizations.of(context);
    final reduced = MediaQuery.disableAnimationsOf(context);
    return Listener(
      onPointerDown: (e) => _down[choice] = e.localPosition,
      child: Stack(
        // the button as wide as it was without the fill
        fit: StackFit.passthrough,
        children: [
          button,
          Positioned.fill(
            child: IgnorePointer(
              child: AnimatedBuilder(
                animation: _fill,
                builder: (context, _) {
                  final t = _fill.value;
                  if (_filling != choice || t <= 0) {
                    return const SizedBox.shrink();
                  }
                  return ClipRRect(
                    key: Key('approval.fill.${choice.wire}'),
                    borderRadius: BorderRadius.circular(DelveTokens.rmd),
                    child: CustomPaint(
                      painter: _FillPainter(
                        from: _from,
                        // reduced: the whole button fades in
                        t: reduced ? 1 : Curves.easeOut.transform(t),
                        color: reduced ? fill.withValues(alpha: t) : fill,
                      ),
                      child: Center(
                        child: Opacity(
                          opacity: t,
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              SymbolIcon(
                                DelveIcons.check,
                                size: DelveTokens.iconSm,
                                color: on,
                              ),
                              const SizedBox(width: DelveTokens.space1),
                              Text(
                                l.approvalApproved,
                                style: context.text.labelLarge!.copyWith(
                                  color: on,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final cs = context.colors;
    final d = context.delve;
    final a = widget.approval;
    final now = DateTime.now();
    final waiting = a.status == 'pending';
    final closed = !waiting && now.isAfter(a.expiresAt);
    final canAnswer = widget.onAnswer != null && !_busy && !closed;

    void Function()? press(ApprovalChoice c) =>
        canAnswer ? () => unawaited(_answer(c)) : null;

    final header = Row(
      children: [
        SymbolIcon(
          waiting ? DelveIcons.approvals : DelveIcons.timerOff,
          size: DelveTokens.iconMd,
          filled: waiting,
          color: waiting ? d.warnFg : cs.onSurfaceVariant,
        ),
        const SizedBox(width: DelveTokens.space2),
        Expanded(
          child: Text(
            waiting ? l.approvalNeeded : l.approvalStoppedWaiting,
            style: context.text.titleSmall!.copyWith(
              color: waiting ? d.warnFg : cs.onSurface,
            ),
          ),
        ),
        const SizedBox(width: DelveTokens.space2),
        ApprovalClassChip(label: approvalClassLabel(l, a.actionClass)),
      ],
    );

    final description = a.description?.trim();
    final children = <Widget>[
      header,
      const SizedBox(height: DelveTokens.space3),
      Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(
          color: cs.surfaceContainerLow,
          borderRadius: BorderRadius.circular(DelveTokens.rsm),
        ),
        child: SelectableText(
          displayCommand(a.command),
          key: const Key('approval.command'),
          style: DelveText.mono.copyWith(color: cs.onSurface),
        ),
      ),
      if (description != null &&
          description.isNotEmpty &&
          description != a.command)
        Padding(
          padding: const EdgeInsets.only(top: DelveTokens.space2),
          child: Text(
            description,
            style: context.text.bodySmall!.copyWith(color: cs.onSurfaceVariant),
          ),
        ),
      const SizedBox(height: DelveTokens.space3),
      if (waiting)
        ApprovalCountdown(
          remaining: a.hermesDeadline.difference(now),
          total: a.hermesDeadline.difference(a.createdAt),
        )
      else
        _LateBody(
          text: closed
              ? l.approvalClosed(clockTime(a.expiresAt, now))
              : l.approvalLateBody(clockTime(a.expiresAt, now)),
          time: clockTime(a.expiresAt, now),
        ),
      if (widget.onAnswer == null && !closed)
        Padding(
          padding: const EdgeInsets.only(top: DelveTokens.space2),
          child: Row(
            key: const Key('approval.offline'),
            children: [
              SymbolIcon(DelveIcons.cloudOff, size: 16, color: d.textMuted),
              const SizedBox(width: DelveTokens.space1),
              Expanded(
                child: Text(
                  l.approvalOffline,
                  style: context.text.labelSmall!.copyWith(color: d.textMuted),
                ),
              ),
            ],
          ),
        ),
      const SizedBox(height: DelveTokens.space3),
      Row(
        children: [
          Expanded(
            child: _fillable(
              ApprovalChoice.once,
              FilledButton(
                key: const Key('approval.once'),
                onPressed: press(ApprovalChoice.once),
                child: Text(l.approvalAllowOnce),
              ),
              fill: cs.primaryContainer,
              on: cs.onPrimaryContainer,
            ),
          ),
          const SizedBox(width: DelveTokens.space2),
          Expanded(
            child: FilledButton(
              key: const Key('approval.deny'),
              style: FilledButton.styleFrom(
                backgroundColor: cs.surfaceContainerHighest,
                foregroundColor: cs.onSurface,
              ),
              onPressed: press(ApprovalChoice.deny),
              child: Text(l.approvalDeny),
            ),
          ),
        ],
      ),
      if (waiting && a.choices.contains(ApprovalChoice.session.wire))
        SizedBox(
          width: double.infinity,
          child: _fillable(
            ApprovalChoice.session,
            TextButton(
              key: const Key('approval.session'),
              onPressed: press(ApprovalChoice.session),
              child: Text(l.approvalAllowSession),
            ),
            fill: cs.primary,
            on: cs.onPrimary,
          ),
        )
      else
        const SizedBox(height: DelveTokens.space3),
    ];

    final edge = waiting ? d.warnBorder : d.infoBorder;
    final outline = _outline;
    return Semantics(
      container: true,
      child: AnimatedBuilder(
        animation: outline ?? kAlwaysCompleteAnimation,
        builder: (context, column) => Container(
          key: ValueKey('approval.${a.requestId}'),
          padding: const EdgeInsets.fromLTRB(
            DelveTokens.space3,
            DelveTokens.space3,
            DelveTokens.space3,
            0,
          ),
          decoration: BoxDecoration(
            color: cs.surfaceContainerHigh,
            border: Border.all(
              // H2b: once through signal and back as it arrives
              color: outline == null || !outline.isAnimating
                  ? edge
                  : Color.lerp(
                      edge,
                      d.signal,
                      math.sin(math.pi * outline.value),
                    )!,
              width: DelveTokens.hairline,
            ),
            borderRadius: BorderRadius.circular(DelveTokens.rlg),
          ),
          child: column,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: children,
        ),
      ),
    );
  }
}

/// An Allow's fill: a circle growing from the touch point ([from]; the
/// middle when there was none) until it covers the button.
class _FillPainter extends CustomPainter {
  const _FillPainter({
    required this.from,
    required this.t,
    required this.color,
  });

  final Offset? from;
  final double t;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final o = from ?? size.center(Offset.zero);
    // the farthest corner: the radius that covers it all
    final r = [
      Offset.zero,
      Offset(size.width, 0),
      Offset(0, size.height),
      Offset(size.width, size.height),
    ].map((c) => (c - o).distance).reduce(math.max);
    canvas.drawCircle(o, r * t, Paint()..color = color);
  }

  @override
  bool shouldRepaint(_FillPainter old) =>
      old.from != from || old.t != t || old.color != color;
}

/// Class chip (`action_class`): h 28 · radius-full · surface-4 · labelMedium.
class ApprovalClassChip extends StatelessWidget {
  const ApprovalClassChip({super.key, required this.label});

  final String label;

  @override
  Widget build(BuildContext context) => Container(
    constraints: const BoxConstraints(minHeight: 28),
    alignment: Alignment.center,
    padding: const EdgeInsets.symmetric(horizontal: DelveTokens.space3),
    decoration: ShapeDecoration(
      color: context.colors.surfaceContainerHighest,
      shape: const StadiumBorder(),
    ),
    child: Text(
      label,
      key: const Key('approval.class'),
      style: context.text.labelMedium,
    ),
  );
}

/// "Agent waits m:ss" with a 20 dp ring: warn above a minute, alert below.
class ApprovalCountdown extends StatelessWidget {
  const ApprovalCountdown({
    super.key,
    required this.remaining,
    required this.total,
  });

  final Duration remaining;
  final Duration total;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final left = remaining.isNegative ? Duration.zero : remaining;
    final kind = left <= ApprovalCard.urgent
        ? StatusKind.alert
        : StatusKind.warn;
    final c = context.status(kind);
    final value = total.inMilliseconds <= 0
        ? 0.0
        : (left.inMilliseconds / total.inMilliseconds).clamp(0.0, 1.0);
    return Row(
      key: const Key('approval.countdown'),
      children: [
        SizedBox.square(
          dimension: 20,
          child: CircularProgressIndicator(
            value: value,
            strokeWidth: 3,
            color: c.fg,
            backgroundColor: c.bg,
          ),
        ),
        const SizedBox(width: DelveTokens.space2),
        Flexible(
          child: Text(
            l.approvalWaits(countdownText(left)),
            style: context.text.labelMedium!.copyWith(
              color: c.fg,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ),
      ],
    );
  }
}

/// 08a: the agent stopped waiting; the deadline of the late approval in
/// bold.
class _LateBody extends StatelessWidget {
  const _LateBody({required this.text, required this.time});

  final String text;
  final String time;

  @override
  Widget build(BuildContext context) {
    final style = context.text.bodySmall!.copyWith(
      color: context.colors.onSurfaceVariant,
    );
    final at = text.indexOf(time);
    if (at < 0) {
      return Text(text, key: const Key('approval.late'), style: style);
    }
    return Text.rich(
      key: const Key('approval.late'),
      TextSpan(
        style: style,
        children: [
          TextSpan(text: text.substring(0, at)),
          TextSpan(
            text: time,
            style: TextStyle(
              fontWeight: FontWeight.w600,
              color: context.colors.onSurface,
            ),
          ),
          TextSpan(text: text.substring(at + time.length)),
        ],
      ),
    );
  }
}

/// Status chip of an answered (or lapsed) approval: kind, icon, word.
(StatusKind, IconData, String) approvalOutcomeLook(
  AppLocalizations l,
  String status,
) => switch (status) {
  'approved_once' ||
  'approved_session' => (StatusKind.ok, DelveIcons.ok, l.approvalApproved),
  'late_approved' ||
  'followup_started' => (StatusKind.ok, DelveIcons.ok, l.approvalApprovedLate),
  'executed' => (StatusKind.ok, DelveIcons.ok, l.approvalRanLater),
  'superseded' => (StatusKind.info, DelveIcons.info, l.approvalSuperseded),
  'denied' => (StatusKind.info, DelveIcons.block, l.approvalDenied),
  'expired' => (StatusKind.info, DelveIcons.timerOff, l.approvalExpired),
  _ => (StatusKind.info, DelveIcons.cancel, l.approvalCancelled),
};

/// How an approval ended, for the line under its tool step (resolved
/// state): status chip, who and when.
class ApprovalOutcome extends StatelessWidget {
  const ApprovalOutcome({super.key, required this.approval, this.selfDevice});

  final ApprovalRow approval;

  /// This phone's device name: its answers read "by you".
  final String? selfDevice;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final a = approval;
    final (kind, icon, label) = approvalOutcomeLook(l, a.status);
    final by = a.decidedBy;
    final parts = <String>[
      if (by != null && by != lateApprovalDecider)
        by == selfDevice ? l.approvalByYou : l.approvalBy(by),
      if (a.choice == ApprovalChoice.once.wire && a.status != 'denied')
        l.approvalAllowOnce,
      if (a.choice == ApprovalChoice.session.wire) l.approvalAllowSession,
      if (a.respondedAt case final at?) clockTime(at, DateTime.now()),
    ];
    return Wrap(
      key: ValueKey('approval.outcome.${a.requestId}'),
      spacing: DelveTokens.space2,
      runSpacing: DelveTokens.space1,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        StatusChip(kind: kind, icon: icon, label: label),
        if (parts.isNotEmpty)
          Text(
            parts.join(' · '),
            style: context.text.labelMedium!.copyWith(
              color: context.delve.textMuted,
            ),
          ),
      ],
    );
  }
}
