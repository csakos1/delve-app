import 'dart:async';
import 'dart:ui' show lerpDouble;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';

import '../../api/protocol.dart';
import '../../app/layout.dart';
import '../../data/db/database.dart';
import '../../haptics/haptics.dart';
import '../../theme/delve_theme.dart';
import '../widgets/delve_sheet.dart' show SpringCurve;
import 'approval_card.dart';
import 'arrival.dart';
import 'new_below.dart';

/// Which approvals of a chat began to wait since its last loaded build
/// (H2b, M4): the first loaded build is what was there (an opened chat says
/// nothing). [reset] when the screen shows another chat.
class ApprovalWatch {
  Set<String>? _seen;

  /// The request ids waiting now (null: the chat is not loaded yet); those
  /// that began to wait.
  Set<String> update(Set<String>? waiting) {
    if (waiting == null) return const {};
    final seen = _seen;
    _seen = waiting;
    return seen == null ? const {} : waiting.difference(seen);
  }

  void reset() => _seen = null;
}

/// A tool step's place on the run rail, where its approval comes and goes
/// (H2b, M4 · A "In place"):
///
/// * **arrives** – the step unfolds into the [ApprovalCard] where it stands
///   (gentle; from nothing when the step came with it); the card's outline
///   passes once through `signal`; `attention` (1.0) as it lands, when it
///   [arrived] near the chat's newest end (further up, [NewBelow]'s
///   "↓ Approval needed" said it at once);
/// * **Allow** – the button fills (the card), the card holds 160 ms more,
///   then folds back into the step, which says how it was answered;
///   `confirm` (1.0) as it lands;
/// * **Deny** – `reject` (1.0) and the shake at once; the card folds once
///   the answer is in;
/// * **expired** – it fades to 35 % and narrows to 0.95 (350 ms), then
///   folds; nothing to feel;
/// * answered elsewhere – it folds.
///
/// The card stays until the answer is in, whatever the hold. The phone
/// only; with reduced motion it comes and goes at once, the haptics stay.
class ApprovalSlot extends StatefulWidget {
  const ApprovalSlot({
    super.key,
    required this.approval,
    required this.arrived,
    required this.onAnswer,
    required this.step,
  });

  /// The step's approval (null: none).
  final ApprovalRow? approval;

  /// It began to wait while the chat showed ([ApprovalWatch]).
  final bool arrived;

  /// Sends the answer (null: not connected); an [Exception] is a refusal.
  final Future<void> Function(ApprovalChoice choice)? onAnswer;

  /// The step card (with how its approval ended).
  final Widget step;

  /// Allow's fill and the moment after it, before the card goes.
  static const Duration allowHold = Duration(milliseconds: 360);

  /// The expired card fades and narrows.
  static const Duration fade = Duration(milliseconds: 350);

  /// The card fades as it folds.
  static const double foldFade = 140 / 360;

  /// Statuses of an approval that was let through.
  static const Set<String> allowed = {
    'approved_once',
    'approved_session',
    'late_approved',
    'followup_started',
    'executed',
  };

  @override
  State<ApprovalSlot> createState() => _ApprovalSlotState();
}

enum _Phase { idle, arriving, folding }

class _ApprovalSlotState extends State<ApprovalSlot>
    with TickerProviderStateMixin {
  // made in initState: a lazy one would be made (a ticker!) in dispose
  late final AnimationController _room;
  late final AnimationController _hold;
  late final AnimationController _shake;
  late final AnimationController _fade;

  /// The card keeps its state (its fill) as it moves over the step to fold.
  final GlobalKey _cardKey = GlobalKey(debugLabel: 'approval.slot.card');

  /// The card on screen (its last answerable row); null: the step.
  ApprovalRow? _held;
  _Phase _phase = _Phase.idle;

  /// The room's runs (each one starts from the height it had); a fresh
  /// card's opens from nothing.
  int _run = 0;
  bool _fromZero = false;

  /// The card's outline passes (it arrived in sight).
  bool _outline = false;

  /// `attention` as the arrival lands.
  bool _attention = false;

  /// What was answered here (and not refused).
  ApprovalChoice? _given;

  /// The approval is answered or gone: the card goes when its hold allows.
  bool _left = false;
  bool _expired = false;
  bool _confirm = false;

  bool _decided = false;

  static final Curve _gentle = SpringCurve(
    DelveMotion.gentle,
    Arrival.length.inMicroseconds / 1e6,
  );

  @override
  void initState() {
    super.initState();
    _room = AnimationController(vsync: this, duration: Arrival.length)
      ..addStatusListener(_roomDone);
    _hold = AnimationController(vsync: this, duration: ApprovalSlot.allowHold)
      ..addStatusListener(_holdDone);
    _shake = AnimationController(
      vsync: this,
      duration: DelveMotion.shakeDuration,
    )..addStatusListener(_holdDone);
    _fade = AnimationController(vsync: this, duration: ApprovalSlot.fade)
      ..addStatusListener(_holdDone);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_decided) return;
    _decided = true;
    // what is there as it is first built
    final a = widget.approval;
    if (a == null || !isAnswerable(a)) return;
    _held = a;
    if (widget.arrived) _arrive(fresh: true);
  }

  @override
  void didUpdateWidget(ApprovalSlot oldWidget) {
    super.didUpdateWidget(oldWidget);
    final a = widget.approval;
    final waits = a != null && isAnswerable(a);
    if (_held == null) {
      if (waits) {
        _held = a;
        _arrive(fresh: false);
      }
      return;
    }
    if (waits && !_left) {
      _held = a; // the countdown, the agent stopping to wait
      return;
    }
    if (!_left) _leave(a);
  }

  @override
  void dispose() {
    _room.dispose();
    _hold.dispose();
    _shake.dispose();
    _fade.dispose();
    super.dispose();
  }

  /// No motion here: the desktop, or reduced motion.
  bool get _still =>
      DesktopLayout.of(context) || MediaQuery.disableAnimationsOf(context);

  /// The chat on top and the app in front.
  bool get _inSight {
    final life = WidgetsBinding.instance.lifecycleState;
    return TickerMode.valuesOf(context).enabled &&
        (life == null || life == AppLifecycleState.resumed);
  }

  /// The list at (or near) its newest end: the card is where one looks.
  bool get _nearNewest {
    final p = Scrollable.maybeOf(context)?.position;
    return p == null || !p.hasPixels || p.pixels <= NewBelow.away;
  }

  /// The card comes: from the step ([fresh]: from nothing).
  void _arrive({required bool fresh}) {
    _attention = widget.arrived && _inSight && _nearNewest;
    if (_still) {
      if (_attention) context.haptic(HapticRecipe.attention);
      _attention = false;
      return;
    }
    _outline = widget.arrived;
    _phase = _Phase.arriving;
    _fromZero = fresh;
    _run++;
    unawaited(_room.forward(from: 0));
  }

  /// The approval is no longer waiting ([a]: how it ended; null: gone).
  void _leave(ApprovalRow? a) {
    _left = true;
    final status = a?.status;
    final given = _given;
    _confirm =
        given != null &&
        given != ApprovalChoice.deny &&
        ApprovalSlot.allowed.contains(status);
    _expired = given == null && status == 'expired';
    _maybeFold();
  }

  /// Answered here: Deny shakes now; an Allow holds while it fills.
  Future<void> _answer(ApprovalChoice choice) async {
    final send = widget.onAnswer;
    if (send == null) return;
    _given = choice;
    if (choice == ApprovalChoice.deny) {
      context.haptic(HapticRecipe.reject);
      if (!_still) unawaited(_shake.forward(from: 0));
    } else if (!_still) {
      unawaited(_hold.forward(from: 0));
    }
    try {
      await send(choice);
    } on Exception {
      // refused: the card stays as it was
      _given = null;
      rethrow;
    }
  }

  void _holdDone(AnimationStatus status) {
    if (status == AnimationStatus.completed) _maybeFold();
  }

  /// The card goes once the answer is in and its own moment is over.
  void _maybeFold() {
    if (!mounted || !_left || _held == null || _phase == _Phase.folding) {
      return;
    }
    if (_phase == _Phase.arriving ||
        _hold.isAnimating ||
        _shake.isAnimating ||
        _fade.isAnimating) {
      return;
    }
    if (_still) {
      _gone();
      return;
    }
    if (_expired && !_fade.isCompleted) {
      unawaited(_fade.forward());
      return;
    }
    setState(() {
      _phase = _Phase.folding;
      _fromZero = false;
      _run++;
    });
    unawaited(_room.forward(from: 0));
  }

  void _roomDone(AnimationStatus status) {
    if (status != AnimationStatus.completed || !mounted) return;
    switch (_phase) {
      case _Phase.arriving:
        setState(() => _phase = _Phase.idle);
        if (_attention && _inSight) context.haptic(HapticRecipe.attention);
        _attention = false;
        _maybeFold(); // answered while it came
      case _Phase.folding:
        _gone();
      case _Phase.idle:
        break;
    }
  }

  /// The step again; `confirm` when an Allow from here landed.
  void _gone() {
    if (_confirm && _inSight) context.haptic(HapticRecipe.confirm);
    setState(() {
      _held = null;
      _phase = _Phase.idle;
      _left = false;
      _expired = false;
      _confirm = false;
      _given = null;
      _outline = false;
    });
    _fade.value = 0;
  }

  @override
  Widget build(BuildContext context) {
    final held = _held;
    final folding = _phase == _Phase.folding;
    final Widget? card = held == null
        ? null
        : KeyedSubtree(
            key: _cardKey,
            child: AnimatedBuilder(
              animation: Listenable.merge([_room, _fade]),
              builder: (context, child) {
                final r = _room.value;
                var opacity = switch (_phase) {
                  // it comes in over the first part of the way
                  _Phase.arriving => (r / 0.3).clamp(0.0, 1.0),
                  _Phase.folding =>
                    1 - (r / ApprovalSlot.foldFade).clamp(0.0, 1.0),
                  _Phase.idle => 1.0,
                };
                final f = _fade.value;
                opacity *= 1 - 0.65 * f;
                return Opacity(
                  opacity: opacity,
                  child: Transform(
                    alignment: Alignment.center,
                    transform: Matrix4.diagonal3Values(1 - 0.05 * f, 1, 1),
                    child: child,
                  ),
                );
              },
              child: ApprovalCard(
                approval: held,
                onAnswer: widget.onAnswer == null ? null : _answer,
                arrived: _outline,
                fills: true,
              ),
            ),
          );
    final children = <Widget>[
      if (held == null || folding) widget.step,
      if (card != null)
        folding ? Positioned(top: 0, left: 0, right: 0, child: card) : card,
    ];
    return AnimatedBuilder(
      animation: _shake,
      builder: (context, slot) => Transform.translate(
        offset: Offset(
          _shake.isAnimating ? DelveMotion.shake(_shake.value) : 0,
          0,
        ),
        child: slot,
      ),
      child: AnimatedBuilder(
        animation: _room,
        builder: (context, stack) => _Room(
          run: _run,
          fromZero: _fromZero,
          moving: _phase != _Phase.idle,
          t: _gentle.transform(_room.value),
          child: stack,
        ),
        // the step and the card as wide as the rail gives them; the card
        // over the step is clipped by the folding room alone
        child: Stack(
          fit: StackFit.passthrough,
          clipBehavior: Clip.none,
          children: children,
        ),
      ),
    );
  }
}

/// The slot's room (H2b): its child's height while still; while [moving],
/// from the height it had when the run began ([fromZero]: nothing) to the
/// child's height now, at [t], clipped to it. (Not `AnimatedSize`: that one
/// animates every change of the step's own size, and a zero duration for
/// those re-dirties it in its own layout.)
class _Room extends SingleChildRenderObjectWidget {
  const _Room({
    required this.run,
    required this.fromZero,
    required this.moving,
    required this.t,
    required super.child,
  });

  final int run;
  final bool fromZero;
  final bool moving;
  final double t;

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderRoom(run: run, fromZero: fromZero, moving: moving, t: t);

  @override
  void updateRenderObject(BuildContext context, _RenderRoom r) => r
    ..fromZero = fromZero
    ..run = run
    ..moving = moving
    ..t = t;
}

class _RenderRoom extends RenderProxyBox {
  _RenderRoom({
    required int run,
    required this.fromZero,
    required bool moving,
    required double t,
  }) : _run = run,
       _moving = moving,
       _t = t;

  /// The next run opens from nothing.
  bool fromZero;

  int _run;
  set run(int v) {
    if (v == _run) return;
    _run = v;
    _start = true;
    markNeedsLayout();
  }

  bool _moving;
  set moving(bool v) {
    if (v == _moving) return;
    _moving = v;
    markNeedsLayout();
  }

  double _t;
  set t(double v) {
    if (v == _t) return;
    _t = v;
    if (_moving) markNeedsLayout();
  }

  /// A run began: its first layout takes the height it had.
  bool _start = false;
  double _from = 0;

  @override
  void performLayout() {
    final c = child;
    if (c == null) {
      size = constraints.smallest;
      return;
    }
    if (_start) {
      _from = fromZero || !hasSize ? 0 : size.height;
      _start = false;
    }
    c.layout(constraints, parentUsesSize: true);
    final height = _moving
        ? lerpDouble(_from, c.size.height, _t)!
        : c.size.height;
    size = constraints.constrain(Size(c.size.width, height));
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    final c = child;
    if (c == null) return;
    if (!_moving || size.height >= c.size.height) {
      context.paintChild(c, offset);
      return;
    }
    _clip.layer = context.pushClipRect(
      needsCompositing,
      offset,
      Offset.zero & size,
      super.paint,
      oldLayer: _clip.layer,
    );
  }

  final _clip = LayerHandle<ClipRectLayer>();

  @override
  void dispose() {
    _clip.layer = null;
    super.dispose();
  }
}
