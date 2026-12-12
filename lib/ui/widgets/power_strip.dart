import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../api/models/models.dart';
import '../../api/wake_client.dart';
import '../../app/actions.dart';
import '../../app/layout.dart';
import '../../app/power.dart';
import '../../app/router.dart';
import '../../app/wake.dart';
import '../../haptics/haptics.dart';
import '../../l10n/app_localizations.dart';
import '../../theme/delve_power.dart';
import '../../theme/delve_theme.dart';
import 'actions_ui.dart';
import 'delve_sheet.dart' show SpringCurve;
import 'page_scaffolds.dart';
import 'rolling_text.dart';
import 'status_ui.dart';

String _mss(Duration d) {
  final s = d.isNegative ? 0 : d.inSeconds;
  return '${s ~/ 60}:${(s % 60).toString().padLeft(2, '0')}';
}

/// The seconds left before the power-off (the first ten after it was
/// asked); null after that.
int? powerOffLeft(DateTime? asked, DateTime now) {
  if (asked == null) return null;
  final left = DelvePower.powerOffDelay - now.difference(asked);
  if (left <= Duration.zero || left > DelvePower.powerOffDelay) return null;
  return (left.inMilliseconds / 1000).ceil();
}

/// How long the computer has been on: “12 min”, “3 h 12 min”, “3 h”,
/// “2 d 4 h”, “2 d” – at least a minute (N1115).
String uptimeText(AppLocalizations l, Duration up) {
  final minutes = up.inMinutes < 1 ? 1 : up.inMinutes;
  if (minutes < 60) return l.powerUptimeMinutes(minutes);
  final hours = minutes ~/ 60;
  final m = minutes % 60;
  if (hours < 24) {
    return m == 0
        ? l.powerUptimeWholeHours(hours)
        : l.powerUptimeHours(hours, m);
  }
  final days = hours ~/ 24;
  final h = hours % 24;
  return h == 0 ? l.powerUptimeWholeDays(days) : l.powerUptimeDays(days, h);
}

/// The strip's state line for [view] at [now] (Components → Power components
/// (39)): “On · 3 h 12 min” (“On” while the boot time is not known),
/// “Starting… 0:42”, “On · Delve isn't answering ›”, “Shutting down… 10 s”,
/// “Off since 22:14”, “Can't reach home ↻”.
String powerLineText(AppLocalizations l, PowerView view, DateTime now) {
  final r = view.reading;
  return switch (r.state) {
    DelvePowerState.on =>
      view.justNow
          ? l.powerOnJustNow
          : switch (view.bootedAt) {
              final at? => l.powerOnFor(uptimeText(l, now.difference(at))),
              null => l.powerOn,
            },
    DelvePowerState.starting => l.powerStarting(
      _mss(now.difference(r.since ?? now)),
    ),
    DelvePowerState.notAnswering => l.powerNotAnswering,
    DelvePowerState.shuttingDown => switch (powerOffLeft(r.since, now)) {
      final left? => l.powerShuttingDownIn(left),
      null => l.powerShuttingDown,
    },
    // without a probe "off" is only a guess: the computer does not answer
    DelvePowerState.off =>
      r.noProbe
          ? l.powerNoAnswer
          : switch (r.since) {
              final at? => l.powerOffSince(DateFormat('HH:mm').format(at)),
              null => l.powerOff,
            },
    DelvePowerState.unknown =>
      r.checking
          ? l.powerChecking
          : view.hasWaker && !r.noProbe
          ? l.powerCantReach
          : l.powerNoAnswer,
  };
}

/// The note under the strip's row – what the hold would end, a failed wake,
/// the Pi's warning after a power-off it did not confirm; null: closed.
({String text, StatusKind kind})? powerNoteText(
  AppLocalizations l,
  PowerView view, {
  required bool holding,
  ActionList? list,
}) {
  if (holding) {
    final runs = list?.activeRuns ?? 0;
    final jobs = list?.jobs ?? 0;
    final parts = [
      if (runs > 0) l.powerEndsRuns(runs),
      if (jobs > 0) l.powerEndsJobs(jobs),
    ];
    if (parts.isEmpty) return null;
    return (text: l.powerEnds(parts.join(' · ')), kind: StatusKind.warn);
  }
  if (view.wakeFailure case final failure?) {
    return (
      text: switch (failure) {
        WakeFailure.unreachable => l.wakeUnreachable,
        WakeFailure.refused => l.wakeRefused,
        WakeFailure.failed => l.wakeFailed,
      },
      kind: StatusKind.alert,
    );
  }
  if (view.piWarning) return (text: l.powerPiWarning, kind: StatusKind.warn);
  return null;
}

/// W2, P1 (round 18): the computer's state and its On / Off at the very top
/// of More, always there on the phone ([PowerView.shown]). On wakes it (W1's
/// wake); Off is held 1.5 s and powers it off (`POST /actions/poweroff`,
/// with `force` when a run would end – the note row says what ends). A
/// failed answer shakes the strip.
class PowerStrip extends ConsumerStatefulWidget {
  const PowerStrip({super.key});

  @override
  ConsumerState<PowerStrip> createState() => _PowerStripState();
}

class _PowerStripState extends ConsumerState<PowerStrip>
    with SingleTickerProviderStateMixin {
  // made in initState: a lazy one would be made (a ticker!) in dispose
  late final AnimationController _shake;

  /// The running time and the countdown tick once a second while shown;
  /// the time it has been on, once a minute.
  Timer? _tick;
  Duration? _tickEvery;
  ValueListenable<TickerModeData>? _mode;

  bool _holding = false;
  bool _offPending = false;
  bool _checking = false;

  /// On was pressed here: `confirm` when the computer answers.
  bool _wokeHere = false;

  @override
  void initState() {
    super.initState();
    _shake = AnimationController(
      vsync: this,
      duration: DelveMotion.shakeDuration,
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _mode = TickerMode.getValuesNotifier(context);
  }

  @override
  void dispose() {
    _tick?.cancel();
    _shake.dispose();
    super.dispose();
  }

  bool get _reduced => MediaQuery.disableAnimationsOf(context);

  DateTime _now() => ref.read(powerClockProvider)();

  void _no() {
    context.haptic(HapticRecipe.reject);
    if (!_reduced) unawaited(_shake.forward(from: 0));
  }

  void _ticking(PowerView view) {
    final seconds =
        view.state == DelvePowerState.starting ||
        (view.state == DelvePowerState.shuttingDown &&
            powerOffLeft(view.reading.since, _now()) != null);
    final minutes = view.state == DelvePowerState.on && view.bootedAt != null;
    final every = seconds
        ? const Duration(seconds: 1)
        : minutes
        ? const Duration(minutes: 1)
        : null;
    if (every == _tickEvery) return;
    _tick?.cancel();
    _tick = null;
    _tickEvery = every;
    if (every != null) {
      _tick = Timer.periodic(every, (_) {
        if (mounted && (_mode?.value.enabled ?? true)) setState(() {});
      });
    }
  }

  Future<void> _wake() async {
    context.haptic(HapticRecipe.send);
    _wokeHere = true;
    final step = await ref.read(wakeProvider.notifier).wake();
    if (!mounted) return;
    if (step == WakeStep.failed) {
      _wokeHere = false;
      _no();
    } else {
      unawaited(ref.read(powerProvider.notifier).check());
    }
  }

  Future<void> _powerOff() async {
    final l = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final list = ref.read(actionsProvider).list;
    setState(() => _offPending = true);
    try {
      final row = await ref
          .read(actionsProvider.notifier)
          .run(ActionName.poweroff, force: (list?.activeRuns ?? 0) > 0);
      if (!mounted || row == null) return;
      context.haptic(HapticRecipe.confirm);
    } on Object catch (e) {
      if (!mounted) return;
      _no();
      messenger.showSnackBar(
        SnackBar(content: Text(actionErrorText(l, ActionName.poweroff, e))),
      );
    } finally {
      if (mounted) setState(() => _offPending = false);
    }
  }

  Future<void> _checkAgain() async {
    setState(() => _checking = true);
    await ref.read(powerProvider.notifier).check(force: true);
    if (mounted) setState(() => _checking = false);
  }

  VoidCallback? _lineTap(PowerView view) => switch (view.state) {
    DelvePowerState.notAnswering => () => context.open(Routes.connectionLog),
    DelvePowerState.unknown
        when view.hasWaker && !view.reading.checking && !_checking =>
      () => unawaited(_checkAgain()),
    _ => null,
  };

  @override
  Widget build(BuildContext context) {
    final view = ref.watch(powerProvider);
    if (!view.shown) return const SizedBox.shrink();
    ref.listen(powerProvider.select((v) => v.state), (_, next) {
      if (_wokeHere && next == DelvePowerState.on) {
        _wokeHere = false;
        context.haptic(HapticRecipe.confirm);
      }
    });
    _ticking(view);
    final l = AppLocalizations.of(context);
    final cs = context.colors;
    final dc = context.delve;
    final reduced = _reduced;
    final list = ref.watch(actionsProvider.select((v) => v.list));
    final state = view.state;
    final line = _holding
        ? l.powerHolding
        : _checking
        ? l.powerChecking
        : powerLineText(l, view, _now());
    final note = powerNoteText(l, view, holding: _holding, list: list);
    final lineStyle = context.text.bodySmall!.copyWith(
      fontSize: 13,
      height: 18 / 13,
      color: state == DelvePowerState.notAnswering && !_holding
          ? dc.warnFg
          : cs.onSurfaceVariant,
      fontFeatures: const [FontFeature.tabularFigures()],
    );
    final tap = _holding ? null : _lineTap(view);

    final row = Row(
      children: [
        _Dot(state: state, reduced: reduced),
        const SizedBox(width: DelvePower.stripGap),
        Expanded(
          child: Semantics(
            button: tap != null,
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: tap,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    l.powerTitle,
                    style: context.text.titleSmall!.copyWith(
                      color: cs.onSurface,
                    ),
                  ),
                  RollingLine(
                    line,
                    textKey: const Key('power.line'),
                    rollKey: (state, _holding, _checking),
                    style: lineStyle,
                  ),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(width: DelvePower.stripGap),
        _OnPill(
          key: const Key('power.on'),
          label: l.powerOnButton,
          hint: l.powerOnHint,
          enabled: view.canWake && !_holding,
          busy: state == DelvePowerState.starting || view.waking,
          reduced: reduced,
          onTap: () => unawaited(_wake()),
        ),
        const SizedBox(width: DelvePower.pillGap),
        _OffPill(
          key: const Key('power.off'),
          label: l.powerOffButton,
          hint: l.powerOffHint,
          enabled: view.canOff && !_offPending,
          pending: _offPending,
          busy: state == DelvePowerState.shuttingDown,
          reduced: reduced,
          onHolding: (holding) {
            if (mounted && holding != _holding) {
              setState(() => _holding = holding);
            }
          },
          onFired: () => unawaited(_powerOff()),
        ),
      ],
    );

    final noteText = note == null
        ? const SizedBox(width: double.infinity)
        : Padding(
            key: ValueKey(note.text),
            padding: const EdgeInsets.only(
              left: DelvePower.noteIndent - 14,
              top: DelveTokens.space1,
            ),
            child: Align(
              alignment: AlignmentDirectional.centerStart,
              child: Text(
                note.text,
                key: const Key('power.note'),
                style: lineStyle.copyWith(color: context.status(note.kind).fg),
              ),
            ),
          );
    final noteRow = reduced
        ? noteText
        : AnimatedSize(
            duration: const Duration(milliseconds: 300),
            curve: const SpringCurve(DelveMotion.snappy, 0.3),
            alignment: Alignment.topCenter,
            child: AnimatedSwitcher(
              duration: DelvePower.noteFade,
              child: noteText,
            ),
          );

    final strip = Material(
      key: const Key('power.strip'),
      color: cs.surfaceContainerLow,
      shape: RoundedRectangleBorder(
        side: BorderSide(color: cs.outline, width: DelveTokens.hairline),
        borderRadius: BorderRadius.circular(DelvePower.stripRadius),
      ),
      clipBehavior: Clip.antiAlias,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: DelvePower.stripMinHeight),
        child: Padding(
          padding: DelvePower.stripPadding,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [row, noteRow],
          ),
        ),
      ),
    );
    return AnimatedBuilder(
      animation: _shake,
      builder: (context, child) => Transform.translate(
        offset: Offset(
          _shake.isAnimating ? DelveMotion.shake(_shake.value) : 0,
          0,
        ),
        child: child,
      ),
      child: strip,
    );
  }
}

/// The state's dot: filled (on, starting, not answering, shutting down), a
/// 2 dp ring (off) or a dashed ring (unknown); the colour tweens.
class _Dot extends StatelessWidget {
  const _Dot({required this.state, required this.reduced});

  final DelvePowerState state;
  final bool reduced;

  @override
  Widget build(BuildContext context) {
    final dc = context.delve;
    final outline = context.colors.outline;
    if (state == DelvePowerState.unknown) {
      return SizedBox.square(
        key: const Key('power.dot'),
        dimension: DelvePower.dot,
        child: CustomPaint(painter: _DashedRing(outline)),
      );
    }
    final fill = switch (state) {
      DelvePowerState.on => dc.okFg,
      DelvePowerState.starting => dc.signal,
      DelvePowerState.notAnswering => dc.warnFg,
      DelvePowerState.shuttingDown => dc.textMuted,
      DelvePowerState.off ||
      DelvePowerState.unknown => outline.withValues(alpha: 0),
    };
    return AnimatedContainer(
      key: const Key('power.dot'),
      duration: reduced ? Duration.zero : DelvePower.tween,
      width: DelvePower.dot,
      height: DelvePower.dot,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: fill,
        border: Border.all(
          color: state == DelvePowerState.off ? outline : fill,
          width: 2,
        ),
      ),
    );
  }
}

class _DashedRing extends CustomPainter {
  const _DashedRing(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    const dashes = 8;
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5;
    final rect = (Offset.zero & size).deflate(0.75);
    const sweep = 2 * math.pi / dashes;
    for (var i = 0; i < dashes; i++) {
      canvas.drawArc(rect, i * sweep, sweep * 0.55, false, paint);
    }
  }

  @override
  bool shouldRepaint(_DashedRing old) => old.color != color;
}

/// The pill that cannot act: in place, 1 dp outline-variant, no fill, the
/// disabled text colour.
BoxDecoration _disabled(BuildContext context) => BoxDecoration(
  borderRadius: BorderRadius.circular(DelvePower.buttonRadius),
  border: Border.all(color: context.colors.outlineVariant),
);

Widget _spinner(Color color) => SizedBox.square(
  dimension: DelvePower.spinner,
  child: CircularProgressIndicator(strokeWidth: 2, color: color),
);

/// On: an ink pill with the power icon; a tap wakes the computer. In
/// Starting it cannot act and shows a spinner.
class _OnPill extends StatefulWidget {
  const _OnPill({
    super.key,
    required this.label,
    required this.hint,
    required this.enabled,
    required this.busy,
    required this.reduced,
    required this.onTap,
  });

  final String label;
  final String hint;
  final bool enabled;
  final bool busy;
  final bool reduced;
  final VoidCallback onTap;

  @override
  State<_OnPill> createState() => _OnPillState();
}

class _OnPillState extends State<_OnPill> {
  bool _pressed = false;

  void _press(bool down) {
    if (!widget.enabled || _pressed == down) return;
    setState(() => _pressed = down);
  }

  @override
  Widget build(BuildContext context) {
    final cs = context.colors;
    final enabled = widget.enabled;
    final content = enabled ? cs.onPrimary : context.delve.textDisabled;
    final duration = widget.reduced ? Duration.zero : DelvePower.tween;
    return Semantics(
      button: true,
      enabled: enabled,
      label: widget.label,
      hint: widget.hint,
      excludeSemantics: true,
      child: GestureDetector(
        onTapDown: (_) => _press(true),
        onTapUp: (_) => _press(false),
        onTapCancel: () => _press(false),
        onTap: enabled ? widget.onTap : null,
        child: AnimatedScale(
          scale: _pressed && !widget.reduced ? 0.96 : 1,
          duration: DelveTokens.fast,
          child: AnimatedContainer(
            duration: duration,
            height: DelvePower.buttonHeight,
            padding: const EdgeInsets.symmetric(
              horizontal: DelvePower.buttonPaddingH,
            ),
            decoration: enabled
                ? BoxDecoration(
                    color: cs.primary,
                    borderRadius: BorderRadius.circular(
                      DelvePower.buttonRadius,
                    ),
                    border: Border.all(color: cs.primary),
                  )
                : _disabled(context),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (widget.busy)
                  _spinner(content)
                else
                  SymbolIcon(
                    DelveIcons.power,
                    size: DelvePower.buttonIcon,
                    color: content,
                  ),
                const SizedBox(width: 6),
                Text(
                  widget.label,
                  style: context.text.labelLarge!.copyWith(color: content),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Off: alert-fg at 16 % with an alert-fg label; held 1.5 s it fills left →
/// right in alert-fg (`charge`), fires (`fire`) and the power-off goes out –
/// full while it is [pending]; let go before, it empties in 250 ms
/// (`hapticCancel`) and nothing is done. In Shutting down it cannot act and
/// shows a spinner.
class _OffPill extends StatefulWidget {
  const _OffPill({
    super.key,
    required this.label,
    required this.hint,
    required this.enabled,
    required this.pending,
    required this.busy,
    required this.reduced,
    required this.onHolding,
    required this.onFired,
  });

  final String label;
  final String hint;
  final bool enabled;
  final bool pending;
  final bool busy;
  final bool reduced;
  final ValueChanged<bool> onHolding;
  final VoidCallback onFired;

  @override
  State<_OffPill> createState() => _OffPillState();
}

class _OffPillState extends State<_OffPill>
    with SingleTickerProviderStateMixin {
  // made in initState: a lazy one would be made (a ticker!) in dispose
  late final AnimationController _fill;
  bool _holding = false;

  @override
  void initState() {
    super.initState();
    _fill = AnimationController(
      vsync: this,
      duration: DelvePower.hold,
      reverseDuration: DelvePower.holdEmpty,
    )..addStatusListener(_status);
  }

  @override
  void didUpdateWidget(_OffPill old) {
    super.didUpdateWidget(old);
    // the answer came: shutting down (no fill), or refused (it empties)
    if (old.pending && !widget.pending) unawaited(_fill.reverse());
    // it can no longer act (the state changed under the finger): let go
    if (!widget.enabled && !widget.pending && _holding) {
      _holding = false;
      context.hapticCancel();
      unawaited(_fill.reverse());
      final onHolding = widget.onHolding;
      WidgetsBinding.instance.addPostFrameCallback((_) => onHolding(false));
    }
  }

  @override
  void dispose() {
    _fill.dispose();
    super.dispose();
  }

  void _status(AnimationStatus s) {
    if (s != AnimationStatus.completed || !_holding || !mounted) return;
    _holding = false;
    context.haptic(HapticRecipe.fire);
    widget.onHolding(false);
    widget.onFired();
  }

  void _down(PointerDownEvent _) {
    if (!widget.enabled || _holding) return;
    setState(() => _holding = true);
    context.haptic(HapticRecipe.charge);
    widget.onHolding(true);
    unawaited(_fill.forward(from: _fill.value));
  }

  void _up(PointerEvent _) => _letGo(cancel: true);

  void _letGo({required bool cancel}) {
    if (!_holding) return;
    setState(() => _holding = false);
    if (cancel) context.hapticCancel();
    widget.onHolding(false);
    unawaited(_fill.reverse());
  }

  @override
  Widget build(BuildContext context) {
    final alert = context.delve.alertFg;
    final active = widget.enabled || widget.pending;
    final duration = widget.reduced ? Duration.zero : DelvePower.tween;
    final disabledText = context.delve.textDisabled;
    return Listener(
      onPointerDown: _down,
      onPointerUp: _up,
      onPointerCancel: _up,
      child: Semantics(
        button: true,
        enabled: widget.enabled,
        label: widget.label,
        hint: widget.hint,
        excludeSemantics: true,
        child: AnimatedContainer(
          duration: duration,
          height: DelvePower.buttonHeight,
          constraints: const BoxConstraints(minWidth: DelvePower.offMinWidth),
          decoration: active
              ? BoxDecoration(
                  color: alert.withValues(alpha: DelvePower.offTrackAlpha),
                  borderRadius: BorderRadius.circular(DelvePower.buttonRadius),
                  border: Border.all(color: Colors.transparent),
                )
              : _disabled(context),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(DelvePower.buttonRadius),
            child: AnimatedBuilder(
              animation: _fill,
              builder: (context, _) {
                final flipped = _fill.value > DelvePower.holdLabelFlip;
                final color = !active
                    ? disabledText
                    : flipped
                    ? context.colors.onError
                    : alert;
                return Stack(
                  alignment: Alignment.center,
                  children: [
                    if (active)
                      Positioned.fill(
                        child: FractionallySizedBox(
                          alignment: Alignment.centerLeft,
                          widthFactor: _fill.value,
                          child: ColoredBox(color: alert),
                        ),
                      ),
                    Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: DelvePower.buttonPaddingH,
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          if (widget.busy) ...[
                            _spinner(disabledText),
                            const SizedBox(width: 6),
                          ],
                          Text(
                            widget.label,
                            style: context.text.labelLarge!.copyWith(
                              color: color,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                );
              },
            ),
          ),
        ),
      ),
    );
  }
}
