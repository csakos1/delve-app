import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' show lerpDouble;

import 'package:flutter/foundation.dart' show listEquals;
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/physics.dart';
import 'package:flutter/rendering.dart';

import '../haptics/haptics.dart';
import '../l10n/app_localizations.dart';
import '../theme/delve_assistant.dart';
import '../theme/delve_theme.dart';
import '../ui/widgets/page_scaffolds.dart';

/// What the pill's one disc shows: an empty field → the microphone, text →
/// Send, an empty field while a run is live → Stop; while it listens →
/// Stop listening; while the recording is on its way → a neutral, inert
/// disc.
enum AssistAction { mic, send, stop, listening, transcribing }

/// What the pill shows in place of its field while the voice is in use
/// (28P-d); null: the field.
@immutable
sealed class PillVoice {
  const PillVoice();
}

/// Listening: “Listening…”, the bars following the level (0 – 1, oldest
/// first), the time so far.
final class PillListening extends PillVoice {
  const PillListening({required this.levels, required this.elapsed});

  final List<double> levels;
  final Duration elapsed;
}

/// The recording is on its way: the bars fall flat, “Transcribing…”.
final class PillTranscribing extends PillVoice {
  const PillTranscribing({required this.levels, required this.elapsed});

  final List<double> levels;
  final Duration elapsed;
}

/// The text is back: it goes by itself once the line under it has filled
/// (1 s); [onUndo] or a tap on the text ([onEdit]) keeps it in the field.
final class PillRecognised extends PillVoice {
  const PillRecognised({
    required this.text,
    required this.onEdit,
    required this.onUndo,
  });

  final String text;
  final VoidCallback onEdit;
  final VoidCallback onUndo;
}

/// Holding the disc while it shows Send (J6, DS 38 (e)): [start] once the
/// hold fires (450 ms) – with the disc's and the pill's rects on the screen
/// –, then the finger's [move]s and where it is let go ([end]); [cancel]
/// when the hold stops without an end (the pointer was taken from it, the
/// disc went).
@immutable
class AssistHold {
  const AssistHold({
    required this.start,
    required this.move,
    required this.end,
    required this.cancel,
  });

  /// [text]: where the field's text stands (a saved text flies from there
  /// into its pill – N1152).
  final void Function(Rect disc, Rect pill, Rect text) start;
  final ValueChanged<Offset> move;
  final ValueChanged<Offset> end;
  final VoidCallback cancel;
}

/// Where the opening (or closing) motion stands for the pill. [width] runs
/// 0 → 1 (64 dp → the full width): [fromLeft], its left end stays where the
/// opening's disc landed and it opens rightwards; else its right end stays
/// by the microphone (the closing). The others are opacities and the
/// disc's scale.
@immutable
class PillReveal {
  const PillReveal({
    required this.width,
    this.fromLeft = false,
    required this.background,
    required this.contents,
    required this.discScale,
    required this.discOpacity,
  });

  static const done = PillReveal(
    width: 1,
    background: 1,
    contents: 1,
    discScale: 1,
    discOpacity: 1,
  );

  final double width;
  final bool fromLeft;
  final double background;
  final double contents;
  final double discScale;
  final double discOpacity;
}

/// The pill's body – also the opening's disc, which becomes its left end.
/// Its 1 dp outline (the More tiles' and the bottom bar's) is there from
/// the start, not only while the field has the focus.
BoxDecoration assistPillBody(ColorScheme cs, {required double radius}) =>
    BoxDecoration(
      color: cs.surfaceContainer,
      borderRadius: BorderRadius.circular(radius),
      border: Border.all(color: cs.outline, width: DelveTokens.hairline),
      boxShadow: const [
        BoxShadow(
          color: Color(0x73000000),
          blurRadius: 24,
          offset: Offset(0, 8),
        ),
      ],
    );

/// The assistant's composer (28 Pill): “+” · the field · Thinking · the
/// action disc, 64 high, growing with the text to five lines. Its contents
/// are laid out at the final width from the first frame (a tap during the
/// opening lands where it will be); the opening only paints them inside
/// the pill's growing shape.
class AssistPill extends StatefulWidget {
  const AssistPill({
    super.key,
    required this.controller,
    required this.focus,
    required this.enabled,
    required this.hint,
    required this.thinking,
    required this.onThinking,
    required this.onAdd,
    required this.action,
    required this.onAction,
    this.reveal = PillReveal.done,
    this.voice,
    this.live = true,
    this.hold,
    this.noting = false,
    this.shakes = 0,
  });

  final TextEditingController controller;
  final FocusNode focus;

  /// False: not paired – the field takes no focus and the disc is inert.
  final bool enabled;

  /// False: no connection (J6) – the field and Send still work (Send says
  /// the computer is off; holding it saves a note), the rest is inert.
  final bool live;

  /// Holding Send saves the text as a note (J6); null: not now (no text,
  /// something attached).
  final AssistHold? hold;

  /// The hold has fired: the disc shows the note glyph.
  final bool noting;

  /// Bumped for each “no” (Send tapped with the computer off): the disc
  /// shakes (S1).
  final int shakes;
  final String hint;
  final bool thinking;
  final VoidCallback? onThinking;
  final VoidCallback? onAdd;
  final AssistAction action;
  final VoidCallback? onAction;
  final PillReveal reveal;

  /// The voice in place of the field (null: the field).
  final PillVoice? voice;

  @override
  State<AssistPill> createState() => _AssistPillState();
}

class _AssistPillState extends State<AssistPill> {
  /// Taller than one line: the corners are 28 instead of 32.
  bool _multiline = false;

  @override
  Widget build(BuildContext context) {
    final cs = context.colors;
    final r = widget.reveal;
    final radius = _multiline
        ? DelveAssistant.pillRadiusMultiline
        : DelveAssistant.pillRadius;

    final voice = widget.voice;
    final Widget row = switch (voice) {
      null => _fieldRow(context),
      PillListening(:final levels, :final elapsed) => _voiceRow(
        context,
        listening: true,
        levels: levels,
        elapsed: elapsed,
      ),
      PillTranscribing(:final levels, :final elapsed) => _voiceRow(
        context,
        listening: false,
        levels: levels,
        elapsed: elapsed,
      ),
      final PillRecognised recognised => _Recognised(
        key: const ValueKey('assist.voice.recognised'),
        voice: recognised,
      ),
    };
    final contents = Padding(
      padding: const EdgeInsets.all(DelveAssistant.pillPadding),
      child: AnimatedSwitcher(
        duration: DelveAssistant.voiceSwap,
        layoutBuilder: (current, previous) => Stack(
          alignment: Alignment.bottomCenter,
          children: [...previous, ?current],
        ),
        child: row,
      ),
    );

    return LayoutBuilder(
      builder: (context, box) {
        final full = box.maxWidth;
        final w = lerpDouble(
          DelveAssistant.pillHeight,
          full,
          r.width,
        )!.clamp(DelveAssistant.pillHeight, full + 8.0);
        return Stack(
          clipBehavior: Clip.none,
          children: [
            // the pill's body: opening, its left end fixed (it opens
            // rightwards out of the disc); closing, its right end
            Positioned(
              top: 0,
              bottom: 0,
              left: r.fromLeft ? 0 : null,
              right: r.fromLeft ? null : 0,
              width: w,
              child: Opacity(
                opacity: r.background.clamp(0.0, 1.0),
                child: DecoratedBox(
                  key: const Key('assist.pill.body'),
                  decoration: assistPillBody(cs, radius: radius),
                ),
              ),
            ),
            _Measured(
              onHeight: (h) {
                final multi = h > DelveAssistant.pillHeight + 0.5;
                if (multi != _multiline) setState(() => _multiline = multi);
              },
              child: _RevealClip(
                left: r.fromLeft ? 0 : (full - w).clamp(0.0, full),
                right: r.fromLeft ? w.clamp(0.0, full) : full,
                radius: radius,
                child: Opacity(
                  opacity: r.contents.clamp(0.0, 1.0),
                  child: contents,
                ),
              ),
            ),
            // recognised: no disc – the text goes by itself
            if (voice is! PillRecognised)
              Positioned(
                right: DelveAssistant.pillPadding,
                bottom: DelveAssistant.pillPadding,
                child: Opacity(
                  opacity: r.discOpacity.clamp(0.0, 1.0),
                  child: Transform.scale(
                    scale: r.discScale,
                    child: _ActionDisc(
                      action: widget.action,
                      // offline only Send stays (it says why it does not go)
                      enabled:
                          widget.enabled &&
                          (widget.live || widget.action == AssistAction.send),
                      onPressed: widget.onAction,
                      hold: widget.hold,
                      pill: _rect,
                      text: _textRect,
                      noting: widget.noting,
                      shakes: widget.shakes,
                    ),
                  ),
                ),
              ),
          ],
        );
      },
    );
  }

  /// The pill on the screen (where a hold's pills stand above).
  Rect _rect() {
    final box = context.findRenderObject();
    if (box is! RenderBox || !box.hasSize) return Rect.zero;
    return box.localToGlobal(Offset.zero) & box.size;
  }

  /// The field (with its padding) on the screen; empty when it is not
  /// shown.
  final _fieldBox = GlobalKey();
  Rect _textRect() {
    final box = _fieldBox.currentContext?.findRenderObject();
    if (box is! RenderBox || !box.hasSize) return Rect.zero;
    return box.localToGlobal(Offset.zero) & box.size;
  }

  /// “+” · the field · Thinking · the disc's place.
  Widget _fieldRow(BuildContext context) {
    final l = AppLocalizations.of(context);
    final d = context.delve;
    return Row(
      key: const ValueKey('assist.pill.field'),
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        _RoundButton(
          key: const Key('assist.add'),
          icon: DelveIcons.add,
          tooltip: l.assistAdd,
          filled: true,
          onPressed: widget.enabled && widget.live ? widget.onAdd : null,
        ),
        const SizedBox(width: DelveTokens.space1),
        Expanded(
          child: KeyedSubtree(
            key: _fieldBox,
            child: TextField(
              key: const Key('assist.field'),
              controller: widget.controller,
              focusNode: widget.focus,
              enabled: widget.enabled,
              minLines: 1,
              maxLines: 5,
              keyboardType: TextInputType.multiline,
              textCapitalization: TextCapitalization.sentences,
              cursorColor: d.signal,
              cursorWidth: 2,
              style: context.text.bodyLarge!.copyWith(
                fontSize: 16,
                height: 1.5,
              ),
              decoration: InputDecoration(
                isDense: true,
                border: InputBorder.none,
                enabledBorder: InputBorder.none,
                focusedBorder: InputBorder.none,
                disabledBorder: InputBorder.none,
                filled: false,
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 6,
                  vertical: 12,
                ),
                hintText: widget.hint,
                hintStyle: context.text.bodyLarge!.copyWith(
                  fontSize: 16,
                  height: 1.5,
                  color: d.textMuted,
                ),
              ),
            ),
          ),
        ),
        _RoundButton(
          key: const Key('assist.thinking'),
          icon: DelveIcons.thinking,
          tooltip: l.assistThinking,
          selected: widget.thinking,
          onPressed: widget.enabled && widget.live ? widget.onThinking : null,
        ),
        const SizedBox(width: DelveTokens.space1),
        // the disc's place: the disc itself is drawn on top (it has a
        // motion of its own)
        const SizedBox(
          width: DelveAssistant.action,
          height: DelveAssistant.action,
        ),
      ],
    );
  }

  /// Listening / transcribing: the label, the bars, the time, the disc's
  /// place. One row for both (the bars fall flat in it, nothing swaps).
  Widget _voiceRow(
    BuildContext context, {
    required bool listening,
    required List<double> levels,
    required Duration elapsed,
  }) {
    final l = AppLocalizations.of(context);
    final cs = context.colors;
    final d = context.delve;
    return SizedBox(
      key: const ValueKey('assist.pill.voice'),
      height: DelveAssistant.action,
      child: Row(
        children: [
          const SizedBox(width: DelveTokens.space3),
          Text(
            listening ? l.assistListening : l.assistTranscribing,
            key: Key(
              listening
                  ? 'assist.voice.listening'
                  : 'assist.voice.transcribing',
            ),
            style: context.text.labelLarge!.copyWith(
              fontSize: 13,
              color: listening ? context.delve.signal : cs.onSurfaceVariant,
            ),
          ),
          const SizedBox(width: DelveTokens.space3),
          Expanded(
            child: _VoiceBars(levels: levels, flat: !listening),
          ),
          const SizedBox(width: DelveTokens.space3),
          Text(
            voiceClock(elapsed),
            key: const Key('assist.voice.clock'),
            style: DelveText.monoSmall.copyWith(color: d.textMuted),
          ),
          const SizedBox(width: DelveTokens.space3),
          const SizedBox(width: DelveAssistant.action),
        ],
      ),
    );
  }
}

/// `m:ss` of a recording.
String voiceClock(Duration d) {
  final s = d.inSeconds;
  return '${s ~/ 60}:${(s % 60).toString().padLeft(2, '0')}';
}

/// The waveform: bars 3 wide, 3 apart, 4 – 36 high, the newest at the
/// right; [flat] (transcribing) brings them down to 4 dp at 55 % in 150 ms.
class _VoiceBars extends StatelessWidget {
  const _VoiceBars({required this.levels, required this.flat});

  final List<double> levels;
  final bool flat;

  @override
  Widget build(BuildContext context) {
    final color = context.delve.signal;
    return SizedBox(
      key: const Key('assist.voice.bars'),
      height: DelveAssistant.voiceBarMax,
      child: TweenAnimationBuilder<double>(
        tween: Tween(end: flat ? 0 : 1),
        duration: DelveAssistant.voiceFlatten,
        builder: (context, lift, _) => CustomPaint(
          painter: VoiceBarsPainter(levels: levels, lift: lift, color: color),
        ),
      ),
    );
  }
}

/// Paints [levels] (0 – 1) as bars from the right; [lift] 1 = live, 0 =
/// flat at 4 dp and 55 %.
class VoiceBarsPainter extends CustomPainter {
  const VoiceBarsPainter({
    required this.levels,
    required this.lift,
    required this.color,
  });

  final List<double> levels;
  final double lift;
  final Color color;

  /// How many bars fit in [width].
  static int countFor(double width) {
    const step = DelveAssistant.voiceBar + DelveAssistant.voiceBarGap;
    return ((width + DelveAssistant.voiceBarGap) / step).floor();
  }

  @override
  void paint(Canvas canvas, Size size) {
    final count = countFor(size.width);
    if (count <= 0) return;
    final opacity = lerpDouble(DelveAssistant.voiceFlatOpacity, 1, lift)!;
    final paint = Paint()..color = color.withValues(alpha: opacity);
    final shown = levels.length > count
        ? levels.sublist(levels.length - count)
        : levels;
    final pad = count - shown.length;
    final mid = size.height / 2;
    const span = DelveAssistant.voiceBarMax - DelveAssistant.voiceBarMin;
    for (var i = 0; i < count; i++) {
      final v = i < pad ? 0.0 : shown[i - pad].clamp(0.0, 1.0);
      final h = DelveAssistant.voiceBarMin + span * v * lift;
      final x = i * (DelveAssistant.voiceBar + DelveAssistant.voiceBarGap);
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(x, mid - h / 2, DelveAssistant.voiceBar, h),
          const Radius.circular(DelveAssistant.voiceBar / 2),
        ),
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(VoiceBarsPainter old) =>
      old.lift != lift || old.color != color || !listEquals(old.levels, levels);
}

/// Recognised: the text (a tap keeps it for editing), under it the 2 dp
/// line that fills in 1 s, “Sending…” and Undo.
class _Recognised extends StatelessWidget {
  const _Recognised({super.key, required this.voice});

  final PillRecognised voice;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final cs = context.colors;
    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: DelveAssistant.action),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(10, 6, 4, 0),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Semantics(
              button: true,
              label: l.assistEditSpoken,
              child: GestureDetector(
                key: const Key('assist.voice.text'),
                behavior: HitTestBehavior.opaque,
                onTap: voice.onEdit,
                child: Text(
                  voice.text,
                  maxLines: 5,
                  overflow: TextOverflow.ellipsis,
                  style: context.text.bodyLarge!.copyWith(
                    fontSize: 16,
                    height: 1.5,
                  ),
                ),
              ),
            ),
            const SizedBox(height: DelveTokens.space1),
            Row(
              children: [
                Expanded(
                  child: TweenAnimationBuilder<double>(
                    key: const Key('assist.voice.line'),
                    tween: Tween(begin: 0, end: 1),
                    duration: DelveAssistant.recognisedSend,
                    builder: (context, t, _) => Container(
                      height: DelveAssistant.recognisedLine,
                      decoration: BoxDecoration(
                        color: cs.outlineVariant,
                        borderRadius: BorderRadius.circular(1),
                      ),
                      alignment: Alignment.centerLeft,
                      child: FractionallySizedBox(
                        widthFactor: t,
                        child: Container(
                          decoration: BoxDecoration(
                            color: context.delve.signal,
                            borderRadius: BorderRadius.circular(1),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: DelveTokens.space3),
                Text(
                  l.assistSending,
                  style: context.text.labelMedium!.copyWith(
                    color: cs.onSurfaceVariant,
                  ),
                ),
                TextButton(
                  key: const Key('assist.voice.undo'),
                  onPressed: voice.onUndo,
                  child: Text(l.assistUndo),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// The one 48 dp disc: microphone, Send or Stop (ink); while listening,
/// Stop listening (ink, usable without a connection); while the
/// recording is on its way, neutral (`surface-4`) and inert.
///
/// Send and the empty field's face (the microphone or Stop) are on a ball
/// (Ákos, 12-05): the first letter rolls it away from you – that face turns
/// up and over the top, Send comes up from below – and emptying the field
/// rolls it back ([DelveAssistant.discRoll]); while it turns, its top and
/// bottom darken and it dips a little. Reduced motion: a 100 ms
/// cross-fade. The other changes (microphone ↔ Stop, the voice states)
/// swap in place. Half way, as the new face tips over, a `roll` (H4b; with
/// reduced motion too).
///
/// J6: held while it shows Send ([hold]) it gives toward 0.96 from 100 ms
/// (`charge`); at 450 ms (`fire`) it rolls on to the note glyph (back down
/// the way Send came – [noting]) and the hold is the surface's; let go
/// before, it springs back (`hapticCancel`) and a tap still sends. [shakes]
/// shakes it (S1).
class _ActionDisc extends StatefulWidget {
  const _ActionDisc({
    required this.action,
    required this.enabled,
    required this.onPressed,
    this.hold,
    required this.pill,
    required this.text,
    this.noting = false,
    this.shakes = 0,
  });

  final AssistAction action;
  final bool enabled;
  final VoidCallback? onPressed;
  final AssistHold? hold;
  final ValueGetter<Rect> pill;
  final ValueGetter<Rect> text;
  final bool noting;
  final int shakes;

  @override
  State<_ActionDisc> createState() => _ActionDiscState();
}

class _ActionDiscState extends State<_ActionDisc>
    with TickerProviderStateMixin {
  /// 0: the empty field's face in front, 1: Send in front (a little past
  /// either while the spring swings).
  late final AnimationController _roll;

  /// Send is the face in front (past half way): where it changes, the ball
  /// tips over.
  late bool _sendInFront;

  /// The face Send rolls away from and back to: the last action that was
  /// not Send.
  late AssistAction _face = widget.action == AssistAction.send
      ? AssistAction.mic
      : widget.action;

  static const _tolerance = Tolerance(distance: 0.001, velocity: 0.01);

  static double _target(AssistAction action) =>
      action == AssistAction.send ? 1 : 0;

  /// J6: the face Send rolls back to is the note glyph while the hold has
  /// fired – and until it has rolled away again.
  static double _targetOf(_ActionDisc w) => w.noting ? 0 : _target(w.action);

  // --- J6: the hold -----------------------------------------------------------

  /// 0 → 1: the disc giving toward [DelveAssistant.holdGive].
  late final AnimationController _give;
  late final AnimationController _shake;
  Timer? _charge;
  bool _charged = false;

  /// The hold has fired and not ended yet.
  bool _holding = false;

  /// The face behind Send is the note glyph.
  bool _note = false;

  @override
  void initState() {
    super.initState();
    final at = _targetOf(widget);
    _sendInFront = at >= 0.5;
    _note = widget.noting;
    _roll = AnimationController.unbounded(vsync: this, value: at)
      ..addListener(_rolled)
      ..addStatusListener(_rollDone);
    _give = AnimationController(
      vsync: this,
      duration: DelveAssistant.holdFire - DelveAssistant.holdCharge,
    );
    _shake = AnimationController(
      vsync: this,
      duration: DelveMotion.shakeDuration,
    );
  }

  /// Half way the new face tips over: `roll` (not the note's: the hold has
  /// its own).
  void _rolled() {
    final send = _roll.value >= 0.5;
    if (send == _sendInFront) return;
    _sendInFront = send;
    if (!_note) context.haptic(HapticRecipe.roll);
  }

  /// Rolled back to Send after a hold: the face behind it is the field's
  /// again.
  void _rollDone(AnimationStatus status) {
    if (status != AnimationStatus.completed) return;
    if (_note && !widget.noting && _roll.value >= 0.5 && mounted) {
      setState(() => _note = false);
    }
  }

  void _down(LongPressDownDetails _) {
    _charge?.cancel();
    _charge = Timer(DelveAssistant.holdCharge, () {
      if (!mounted) return;
      _charged = true;
      context.haptic(HapticRecipe.charge);
      unawaited(_give.forward(from: 0));
    });
  }

  /// Let go (or moved) before it fired: it springs back; a tap still sends.
  void _cancelled() {
    _charge?.cancel();
    _charge = null;
    if (_charged) {
      context.hapticCancel();
      _springBack();
    }
    _charged = false;
  }

  void _springBack() {
    unawaited(
      _give.animateWith(
        SpringSimulation(DelveMotion.snappy, _give.value, 0, 0),
      ),
    );
  }

  void _fired(LongPressStartDetails _) {
    _charge?.cancel();
    _charge = null;
    _charged = false;
    final hold = widget.hold;
    if (hold == null) return;
    _holding = true;
    context.haptic(HapticRecipe.fire);
    _springBack();
    final box = context.findRenderObject();
    final disc = box is RenderBox && box.hasSize
        ? box.localToGlobal(Offset.zero) & box.size
        : Rect.zero;
    hold.start(disc, widget.pill(), widget.text());
  }

  void _moved(LongPressMoveUpdateDetails d) {
    if (_holding) widget.hold?.move(d.globalPosition);
  }

  void _ended(LongPressEndDetails d) {
    if (!_holding) return;
    _holding = false;
    widget.hold?.end(d.globalPosition);
  }

  /// The pointer was taken after the hold fired (the recognizer says
  /// nothing then).
  void _taken() {
    if (!_holding) return;
    _holding = false;
    widget.hold?.cancel();
  }

  Map<Type, GestureRecognizerFactory> get _gestures => widget.hold == null
      ? const <Type, GestureRecognizerFactory>{}
      : {
          LongPressGestureRecognizer:
              GestureRecognizerFactoryWithHandlers<LongPressGestureRecognizer>(
                () => LongPressGestureRecognizer(
                  duration: DelveAssistant.holdFire,
                  debugOwner: this,
                ),
                (r) => r
                  ..onLongPressDown = _down
                  ..onLongPressCancel = _cancelled
                  ..onLongPressStart = _fired
                  ..onLongPressMoveUpdate = _moved
                  ..onLongPressEnd = _ended,
              ),
        };

  @override
  void didUpdateWidget(_ActionDisc oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.action != AssistAction.send) _face = widget.action;
    // J6: the hold fired – the note glyph; saved (the field emptied) – the
    // field's face at once (it swaps in place, as the other changes do)
    if (widget.noting) {
      _note = true;
    } else if (widget.action != AssistAction.send) {
      _note = false;
    }
    if (widget.shakes != oldWidget.shakes) unawaited(_shake.forward(from: 0));
    if (widget.hold == null && _charged) _cancelled();
    final to = _targetOf(widget);
    if (to == _targetOf(oldWidget)) return;
    if (MediaQuery.disableAnimationsOf(context)) {
      _roll.animateTo(to, duration: DelveAssistant.micToSend);
    } else {
      // from where it is and as fast as it goes: typing and emptying the
      // field quickly turns it back half way
      _roll.animateWith(
        SpringSimulation(
          DelveAssistant.discRoll,
          _roll.value,
          to,
          _roll.velocity,
          snapToEnd: true,
          tolerance: _tolerance,
        ),
      );
    }
  }

  @override
  void dispose() {
    _charge?.cancel();
    // a hold that was going: over (after the frame – the surface may be
    // building)
    if (_holding) {
      final hold = widget.hold;
      WidgetsBinding.instance.addPostFrameCallback((_) => hold?.cancel());
    }
    _roll.dispose();
    _give.dispose();
    _shake.dispose();
    super.dispose();
  }

  static (IconData, bool) _look(AssistAction action) => switch (action) {
    AssistAction.mic => (DelveIcons.mic, true),
    AssistAction.send => (DelveIcons.send, false),
    AssistAction.stop || AssistAction.listening => (DelveIcons.stop, true),
    AssistAction.transcribing => (DelveIcons.more, false),
  };

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final cs = context.colors;
    final d = context.delve;
    final action = widget.action;
    final label = switch (action) {
      AssistAction.mic => l.assistVoice,
      AssistAction.send => l.assistSend,
      AssistAction.stop => l.assistStop,
      AssistAction.listening => l.assistVoiceStop,
      AssistAction.transcribing => l.assistTranscribing,
    };
    final neutral = action == AssistAction.transcribing;
    final on =
        !neutral &&
        widget.onPressed != null &&
        (widget.enabled || action == AssistAction.listening);
    final fg = neutral
        ? cs.onSurfaceVariant
        : on
        ? cs.onPrimary
        : d.textDisabled;
    final reduced = MediaQuery.disableAnimationsOf(context);
    final (faceIcon, faceFilled) = _note
        ? (DelveIcons.note, true)
        : _look(_face);
    final (sendIcon, _) = _look(AssistAction.send);
    return Semantics(
      button: true,
      label: label,
      child: AnimatedBuilder(
        animation: Listenable.merge([_roll, _give, _shake]),
        builder: (context, _) {
          final p = _roll.value;
          // most half way, a little in the spring's swing past the end
          final turning = reduced ? 0.0 : math.sin(p * math.pi).abs();
          final give = reduced
              ? 0.0
              : (1 - DelveAssistant.holdGive) * _give.value.clamp(0.0, 1.0);
          final shake = !reduced && _shake.isAnimating
              ? DelveMotion.shake(_shake.value)
              : 0.0;
          return Transform.translate(
            offset: Offset(shake, 0),
            child: Transform.scale(
              scale: (1 - DelveAssistant.discRollDip * turning) * (1 - give),
              child: Listener(
                onPointerCancel: (_) => _taken(),
                child: RawGestureDetector(
                  gestures: _gestures,
                  child: Material(
                    key: Key('assist.action.${action.name}'),
                    color: neutral
                        ? cs.surfaceContainerHighest
                        : on
                        ? cs.primary
                        : cs.onSurface.withValues(alpha: 0.12),
                    shape: const CircleBorder(),
                    clipBehavior: Clip.antiAlias,
                    child: InkWell(
                      onTap: on ? widget.onPressed : null,
                      child: SizedBox.square(
                        dimension: DelveAssistant.action,
                        child: Stack(
                          fit: StackFit.expand,
                          children: [
                            _DiscFace(
                              icon: faceIcon,
                              filled: faceFilled,
                              color: fg,
                              at: p,
                              reduced: reduced,
                            ),
                            _DiscFace(
                              icon: sendIcon,
                              filled: false,
                              color: fg,
                              at: p - 1,
                              reduced: reduced,
                            ),
                            if (turning > 0.001) _BallShade(turning: turning),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

/// One face of the disc's ball, [at] quarter turns from the front (above
/// 0: turned up and away, below 0: still under the ball), in perspective;
/// it thins out just before the rim and is gone past it. Reduced motion:
/// no turn, it fades by how far it is from the front.
class _DiscFace extends StatelessWidget {
  const _DiscFace({
    required this.icon,
    required this.filled,
    required this.color,
    required this.at,
    required this.reduced,
  });

  final IconData icon;
  final bool filled;
  final Color color;
  final double at;
  final bool reduced;

  @override
  Widget build(BuildContext context) {
    final glyph = Center(
      child: SymbolIcon(
        icon,
        size: DelveAssistant.actionIcon,
        filled: filled,
        color: color,
      ),
    );
    if (reduced) {
      final fade = (1 - at.abs()).clamp(0.0, 1.0);
      if (fade == 0) return const SizedBox.shrink();
      return Opacity(opacity: fade, child: glyph);
    }
    final angle = at * math.pi / 2;
    final seen = ((math.cos(angle) - 0.05) / 0.4).clamp(0.0, 1.0);
    if (seen == 0) return const SizedBox.shrink();
    const r = DelveAssistant.action / 2;
    // about the ball's centre, r behind the face; up is a negative turn
    // about x (y grows downwards)
    final turn = Matrix4.identity()
      ..setEntry(3, 2, 1 / (DelveAssistant.discRollEye * r))
      ..multiply(Matrix4.translationValues(0, 0, r))
      ..multiply(Matrix4.rotationX(-angle))
      ..multiply(Matrix4.translationValues(0, 0, -r));
    return Opacity(
      opacity: seen,
      child: Transform(
        transform: turn,
        alignment: Alignment.center,
        child: glyph,
      ),
    );
  }
}

/// The ball's shading while it turns ([turning] 0 – 1): its top and bottom
/// darken, and a little its rim.
class _BallShade extends StatelessWidget {
  const _BallShade({required this.turning});

  final double turning;

  @override
  Widget build(BuildContext context) {
    final k = DelveAssistant.discRollShade * turning;
    Color dark(double a) => Color.fromRGBO(0, 0, 0, a * k);
    final clear = dark(0);
    return IgnorePointer(
      key: const Key('assist.action.shade'),
      child: DecoratedBox(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [dark(0.24), clear, clear, dark(0.24)],
            stops: const [0, 0.3, 0.7, 1],
          ),
        ),
        child: DecoratedBox(
          decoration: BoxDecoration(
            gradient: RadialGradient(
              // as far as the corners of the disc's square, as in the
              // sample: the rim gets a little of the 22 %
              radius: math.sqrt2 / 2,
              colors: [clear, dark(0.22)],
              stops: const [0.5, 1],
            ),
          ),
        ),
      ),
    );
  }
}

/// “+” (filled: a surface-3 disc) and the Thinking toggle (on: an
/// accent-container disc and the filled icon), 44 in a 48 target.
class _RoundButton extends StatelessWidget {
  const _RoundButton({
    super.key,
    required this.icon,
    required this.tooltip,
    required this.onPressed,
    this.filled = false,
    this.selected = false,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback? onPressed;
  final bool filled;
  final bool selected;

  @override
  Widget build(BuildContext context) {
    final cs = context.colors;
    final d = context.delve;
    final on = onPressed != null;
    final Color bg;
    final Color fg;
    if (selected) {
      bg = cs.primaryContainer;
      fg = cs.onPrimaryContainer;
    } else {
      bg = filled ? cs.surfaceContainerHigh : Colors.transparent;
      fg = on ? cs.onSurfaceVariant : d.textDisabled;
    }
    return Semantics(
      button: true,
      toggled: filled ? null : selected,
      label: tooltip,
      child: Tooltip(
        message: tooltip,
        child: SizedBox(
          width: DelveAssistant.pillButton,
          height: DelveAssistant.action,
          child: Center(
            child: Material(
              color: bg,
              shape: const CircleBorder(),
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                onTap: onPressed,
                child: SizedBox(
                  width: selected ? 40 : DelveAssistant.pillButton,
                  height: selected ? 40 : DelveAssistant.pillButton,
                  child: Center(
                    child: SymbolIcon(
                      icon,
                      size: 22,
                      filled: selected,
                      color: fg,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Paints its child only inside a rounded rectangle from [left] to [right]
/// (the moving pill's shape); hit testing is not clipped, so the controls
/// work where they will be before the pill reaches them.
class _RevealClip extends SingleChildRenderObjectWidget {
  const _RevealClip({
    required this.left,
    required this.right,
    required this.radius,
    super.child,
  });

  final double left;
  final double right;
  final double radius;

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderRevealClip(left, right, radius);

  @override
  void updateRenderObject(
    BuildContext context,
    _RenderRevealClip renderObject,
  ) {
    renderObject
      ..left = left
      ..right = right
      ..radius = radius;
  }
}

class _RenderRevealClip extends RenderProxyBox {
  _RenderRevealClip(this._left, this._right, this._radius);

  double _left;
  set left(double v) {
    if (v == _left) return;
    _left = v;
    markNeedsPaint();
  }

  double _right;
  set right(double v) {
    if (v == _right) return;
    _right = v;
    markNeedsPaint();
  }

  double _radius;
  set radius(double v) {
    if (v == _radius) return;
    _radius = v;
    markNeedsPaint();
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    if (child == null) return;
    if (_left <= 0.5 && _right >= size.width - 0.5) {
      layer = null;
      context.paintChild(child!, offset);
      return;
    }
    final clip = RRect.fromRectAndRadius(
      Rect.fromLTRB(_left, 0, math.max(_left, _right), size.height),
      Radius.circular(_radius),
    );
    layer = context.pushClipRRect(
      needsCompositing,
      offset,
      Offset.zero & size,
      clip,
      super.paint,
      oldLayer: layer as ClipRRectLayer?,
    );
  }
}

/// Tells [onHeight] its child's height after a layout that changed it.
class _Measured extends SingleChildRenderObjectWidget {
  const _Measured({required this.onHeight, super.child});

  final ValueChanged<double> onHeight;

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderMeasured(onHeight);

  @override
  void updateRenderObject(BuildContext context, _RenderMeasured renderObject) {
    renderObject.onHeight = onHeight;
  }
}

class _RenderMeasured extends RenderProxyBox {
  _RenderMeasured(this.onHeight);

  ValueChanged<double> onHeight;
  double? _last;

  @override
  void performLayout() {
    super.performLayout();
    final h = size.height;
    if (_last == h) return;
    _last = h;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (attached) onHeight(h);
    });
  }
}
