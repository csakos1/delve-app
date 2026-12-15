import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/physics.dart';

import '../../haptics/haptics.dart';
import '../../l10n/app_localizations.dart';
import '../../theme/delve_notes.dart';
import '../../theme/delve_theme.dart';
import '../chat/message_press.dart' show MessagePress;
import 'note_card.dart' show NoteIcons;
import 'page_scaffolds.dart';

/// What a note's menu offers (DS 38 “Card long press and Select mode”), in
/// its order.
enum NoteAction { move, pin, duplicate, select, delete }

/// J8b-1b: a lifted card moved: its drag begins – [pointer] holds it, the
/// finger is at [finger], the card's box at [card] (both global).
typedef NoteDragStart = void Function(int pointer, Offset finger, Rect card);

/// Opens a [NotePress]'s menu from outside: the card's long-press action
/// for a screen reader (a finger's long press goes to the press itself).
class NotePressHandle {
  _NotePressState? _state;

  /// Opens the menu – nothing when it is open or the press is off.
  void open() => _state?._fireAt(null);
}

/// J5b-3 (N1130): a long press on a note's card – the app's M2 · B “lift
/// and dock”, as [MessagePress]. 100 ms in, the charge starts (`charge`)
/// and the card gives, easing out, toward 0.955; at 450 ms it fires
/// (`fire`): the card lifts – `surface-2` under it, `elevation-1`, 1.02 on
/// the bouncy spring – and its menu docks 8 dp above it (below when there
/// is no room; over it, above the finger, when there is room on neither
/// side), lined up with the card's outer edge (the left one in the left
/// column, the right one in the right), sliding 10 dp and fading in on the
/// snappy spring; no scrim.
///
/// The menu (`surface-3`, radius 16, rows of 48, at least 214 wide): Move
/// to… · Pin / Unpin · Duplicate · Select · Delete (`alert-fg`). A pick
/// closes it at once and goes to [onPick]; a tap outside or Back closes
/// it; the card settles back on the snappy spring. Let go, or moved 10 dp,
/// before it fires: the charge stops (`hapticCancel`) and the card springs
/// back. On a tall card the give and the lift stay small (at most 18 /
/// 8 dp).
///
/// Reduced motion: no give, no growth; the plate and the shadow stay, the
/// menu fades in 110 ms; the haptics stay. [enabled] off (Select mode):
/// nothing happens here – the card's own long press works.
///
/// J8b-1b (2697.): lifted, a move of 10 dp drags the card – the menu goes
/// and [onDrag] takes the finger from here on (null: no drag; the menu
/// stays).
class NotePress extends StatefulWidget {
  const NotePress({
    super.key,
    required this.pinned,
    required this.onPick,
    required this.child,
    this.handle,
    this.enabled = true,
    this.onDrag,
  });

  /// The note is pinned: the menu says Unpin.
  final bool pinned;

  final ValueChanged<NoteAction> onPick;

  /// Opens the menu from outside ([NotePressHandle.open]).
  final NotePressHandle? handle;

  final bool enabled;
  final NoteDragStart? onDrag;
  final Widget child;

  /// The menu's height: its five rows and its padding.
  static const double menuHeight =
      2 * MessagePress.menuPad + 5 * MessagePress.menuRow;

  @override
  State<NotePress> createState() => _NotePressState();
}

class _NotePressState extends State<NotePress> with TickerProviderStateMixin {
  // made in initState: a lazy one would be made (a ticker!) in dispose
  late final AnimationController _hold;
  late final AnimationController _scale;
  late final AnimationController _lift;
  final LayerLink _link = LayerLink();

  /// The finger holding it, and where it went down (global).
  int? _pointer;
  Offset _down = Offset.zero;

  /// The charge plays (it is stopped if the finger lets go first).
  bool _charged = false;

  /// This press was let go or moved: its long press does nothing.
  bool _cancelled = false;

  /// This press's give and growth (smaller on a tall card).
  double _give = MessagePress.give;
  double _grow = MessagePress.lift;

  /// The open menu.
  _NoteMenu? _route;

  /// Where the finger was when it fired (null: by the handle – no drag),
  /// and whether this press went on into a drag.
  Offset? _firedAt;
  bool _dragged = false;

  @override
  void initState() {
    super.initState();
    _hold = AnimationController(vsync: this, duration: MessagePress.fireAt)
      ..addListener(_holding);
    _scale = AnimationController.unbounded(vsync: this, value: 1);
    _lift = AnimationController.unbounded(vsync: this);
    widget.handle?._state = this;
  }

  @override
  void didUpdateWidget(NotePress oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.handle, widget.handle)) {
      if (identical(oldWidget.handle?._state, this)) {
        oldWidget.handle?._state = null;
      }
      widget.handle?._state = this;
    }
    if (!widget.enabled && oldWidget.enabled && _pointer != null) {
      _letGo();
    }
  }

  @override
  void dispose() {
    final route = _route;
    _route = null;
    if (route != null) {
      // the card went with its menu open: the menu goes too, after this
      // frame (the tree is locked now)
      WidgetsBinding.instance.addPostFrameCallback((_) => route.remove());
    }
    if (identical(widget.handle?._state, this)) widget.handle?._state = null;
    _hold.dispose();
    _scale.dispose();
    _lift.dispose();
    super.dispose();
  }

  bool get _reduced => MediaQuery.disableAnimationsOf(context);

  void _spring(AnimationController c, double to, SpringDescription spring) {
    if (_reduced) {
      c.animateTo(to, duration: MessagePress.reducedFade);
    } else {
      c.animateWith(
        SpringSimulation(spring, c.value, to, c.velocity, snapToEnd: true),
      );
    }
  }

  /// This card's give and growth: the share, at most so many dp.
  void _measure() {
    final side = context.size?.longestSide ?? 0;
    _give = side <= 0
        ? MessagePress.give
        : math.min(MessagePress.give, MessagePress.maxGive / side);
    _grow = side <= 0
        ? MessagePress.lift
        : math.min(MessagePress.lift, MessagePress.maxLift / side);
  }

  void _press(PointerDownEvent e) {
    if (!widget.enabled || _pointer != null || _route != null) return;
    _pointer = e.pointer;
    _down = e.position;
    _cancelled = false;
    _charged = false;
    _measure();
    _hold.forward(from: 0);
  }

  /// The hold: from [MessagePress.chargeAt] the charge, and the give.
  void _holding() {
    if (_cancelled || _route != null) return;
    final ms = _hold.value * MessagePress.fireAt.inMilliseconds;
    final from = MessagePress.chargeAt.inMilliseconds;
    if (ms < from) return;
    if (!_charged) {
      _charged = true;
      context.haptic(HapticRecipe.charge);
    }
    if (_reduced) return;
    final p = ((ms - from) / (MessagePress.fireAt.inMilliseconds - from)).clamp(
      0.0,
      1.0,
    );
    _scale.value = 1 - _give * Curves.easeOut.transform(p);
  }

  void _move(PointerMoveEvent e) {
    if (e.pointer != _pointer) return;
    final route = _route;
    if (route != null) {
      _drag(e, route);
      return;
    }
    if (_cancelled) return;
    if ((e.position - _down).distance > MessagePress.slop) _letGo();
  }

  /// J8b-1b: lifted and moved – the menu goes, the card is dragged.
  void _drag(PointerMoveEvent e, _NoteMenu route) {
    final drag = widget.onDrag;
    final at = _firedAt;
    if (drag == null || at == null || _dragged) return;
    if ((e.position - at).distance <= MessagePress.slop) return;
    final box = context.findRenderObject();
    if (box is! RenderBox || !box.hasSize) return;
    _dragged = true;
    route.dismiss();
    drag(e.pointer, e.position, box.localToGlobal(Offset.zero) & box.size);
  }

  void _up(PointerEvent e) {
    if (e.pointer != _pointer) return;
    _pointer = null;
    if (_route == null && !_cancelled) _letGo();
  }

  /// Let go (or moved) before it fired: the charge stops, it comes back.
  void _letGo() {
    _cancelled = true;
    _hold.stop();
    if (_charged) context.hapticCancel();
    _charged = false;
    if (_scale.value != 1) _spring(_scale, 1, DelveMotion.snappy);
  }

  /// It fires: by a finger at [touch], or (null) from the handle.
  void _fireAt(Offset? touch) {
    if (!widget.enabled || _route != null || !mounted) return;
    if (touch != null && _cancelled) return;
    final overlay = Overlay.maybeOf(context, rootOverlay: true);
    final box = context.findRenderObject();
    if (overlay == null || box is! RenderBox || !box.hasSize) {
      _letGo();
      return;
    }
    if (touch == null) _measure();
    _hold.stop();
    _charged = false;
    _firedAt = touch;
    _dragged = false;
    context.haptic(HapticRecipe.fire);
    final reduced = _reduced;
    final rect = box.localToGlobal(Offset.zero) & box.size;
    late final _NoteMenu route;
    route = _NoteMenu(
      link: _link,
      place: _place(rect, touch ?? rect.center, reduced: reduced),
      reduced: reduced,
      pinned: widget.pinned,
      onPick: _pick,
      onClosed: () => _closed(route),
      barrierLabel: MaterialLocalizations.of(context).modalBarrierDismissLabel,
    );
    _route = route;
    route.show(
      overlay,
      ModalRoute.of(context),
      InheritedTheme.capture(from: context, to: overlay.context),
    );
    if (!reduced) _spring(_scale, 1 + _grow, DelveMotion.bouncy);
    _spring(_lift, 1, DelveMotion.snappy);
  }

  /// Where the menu docks on the card [rect] (global): above it, else
  /// below it, else (a card taller than the room) over it, above the
  /// finger – at the card's outer edge. Fixed to the card from then on: it
  /// moves with it ([CompositedTransformFollower]).
  _Place _place(Rect rect, Offset touch, {required bool reduced}) {
    final view = _view();
    // the lifted card is a touch larger than its box
    final growX = reduced ? 0.0 : _grow * rect.width / 2;
    final growY = reduced ? 0.0 : _grow * rect.height / 2;
    const h = NotePress.menuHeight;
    final gap = MessagePress.gap + growY;
    // the right column's cards line up with the right edge
    final end = rect.center.dx > MediaQuery.sizeOf(context).width / 2;
    final x = end ? growX : -growX;
    if (rect.top - gap - h >= view.top) {
      return _Place(
        target: end ? Alignment.topRight : Alignment.topLeft,
        follower: end ? Alignment.bottomRight : Alignment.bottomLeft,
        offset: Offset(x, -gap),
        slide: 1,
      );
    }
    if (rect.bottom + gap + h <= view.bottom) {
      return _Place(
        target: end ? Alignment.bottomRight : Alignment.bottomLeft,
        follower: end ? Alignment.topRight : Alignment.topLeft,
        offset: Offset(x, gap),
        slide: -1,
      );
    }
    final low = view.top + MessagePress.gap;
    final high = math.max(low, view.bottom - MessagePress.gap - h);
    final top = (touch.dy - MessagePress.overFinger - h).clamp(low, high);
    return _Place(
      target: end ? Alignment.topRight : Alignment.topLeft,
      follower: end ? Alignment.topRight : Alignment.topLeft,
      offset: Offset(x, top - rect.top),
      slide: 1,
    );
  }

  /// What of the page shows (global): the list the card is in, else the
  /// screen less its insets.
  Rect _view() {
    final media = MediaQuery.of(context);
    final list = Scrollable.maybeOf(context)?.context.findRenderObject();
    if (list is RenderBox && list.hasSize) {
      return list.localToGlobal(Offset.zero) & list.size;
    }
    return media.padding.deflateRect(Offset.zero & media.size);
  }

  void _pick(NoteAction action) {
    if (mounted) widget.onPick(action);
  }

  /// The menu went: the card settles back.
  void _closed(_NoteMenu route) {
    if (!identical(_route, route)) return;
    _route = null;
    if (!mounted) return;
    if (_scale.value != 1) _spring(_scale, 1, DelveMotion.snappy);
    _spring(_lift, 0, DelveMotion.snappy);
  }

  @override
  Widget build(BuildContext context) {
    return CompositedTransformTarget(
      link: _link,
      child: RawGestureDetector(
        // 450 ms: it wins over the card's own long press (500) and, once it
        // fires, over the list's drag
        gestures: widget.enabled
            ? <Type, GestureRecognizerFactory>{
                LongPressGestureRecognizer:
                    GestureRecognizerFactoryWithHandlers<
                      LongPressGestureRecognizer
                    >(
                      () => LongPressGestureRecognizer(
                        duration: MessagePress.fireAt,
                        debugOwner: this,
                      ),
                      (r) =>
                          r.onLongPressStart = (d) => _fireAt(d.globalPosition),
                    ),
              }
            : const <Type, GestureRecognizerFactory>{},
        child: Listener(
          onPointerDown: _press,
          onPointerMove: _move,
          onPointerUp: _up,
          onPointerCancel: _up,
          child: AnimatedBuilder(
            animation: _scale,
            builder: (context, child) =>
                Transform.scale(scale: _scale.value, child: child),
            child: CustomPaint(
              painter: _PlatePainter(
                lift: _lift,
                color: context.colors.surfaceContainer,
              ),
              child: widget.child,
            ),
          ),
        ),
      ),
    );
  }
}

/// Under the lifted card: `surface-2` in its shape, and its shadow – both
/// with the lift (the card itself has no fill).
class _PlatePainter extends CustomPainter {
  _PlatePainter({required this.lift, required this.color})
    : super(repaint: lift);

  final Animation<double> lift;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final q = lift.value.clamp(0.0, 1.0);
    if (q <= 0) return;
    final shape = RRect.fromRectAndRadius(
      Offset.zero & size,
      const Radius.circular(DelveNotes.cardRadius),
    );
    for (final s in DelveTokens.elevation1) {
      final shadow = BoxShadow(
        color: s.color.withValues(alpha: s.color.a * q),
        blurRadius: s.blurRadius,
      );
      canvas.drawRRect(
        shape.shift(s.offset).inflate(s.spreadRadius),
        shadow.toPaint(),
      );
    }
    canvas.drawRRect(
      shape,
      Paint()..color = color.withValues(alpha: color.a * q),
    );
  }

  @override
  bool shouldRepaint(_PlatePainter old) =>
      old.lift != lift || old.color != color;
}

/// Where the menu docks on its card, and which way it slides in (1: up
/// into place, -1: down).
@immutable
class _Place {
  const _Place({
    required this.target,
    required this.follower,
    required this.offset,
    required this.slide,
  });

  final Alignment target;
  final Alignment follower;
  final Offset offset;
  final double slide;
}

/// The menu over the page – an overlay entry, not a route: pushing a route
/// cancels every finger on the screen, and the finger still holding the
/// card goes on into its drag (J8b-1b). No scrim; a tap outside closes it,
/// and Back does (a local history entry of the page's route, which does not
/// show in the bar). It takes no focus.
class _NoteMenu {
  _NoteMenu({
    required this.link,
    required this.place,
    required this.reduced,
    required this.pinned,
    required this.onPick,
    required this.onClosed,
    required this.barrierLabel,
  });

  final LayerLink link;
  final _Place place;
  final bool reduced;
  final bool pinned;
  final ValueChanged<NoteAction> onPick;

  /// It began to close: the card settles back.
  final VoidCallback onClosed;
  final String barrierLabel;

  /// On: closing – the layer fades and shrinks, then [remove]s it.
  final ValueNotifier<bool> closing = ValueNotifier(false);

  OverlayEntry? _entry;
  ModalRoute<Object?>? _page;
  LocalHistoryEntry? _back;

  void show(
    OverlayState overlay,
    ModalRoute<Object?>? page,
    CapturedThemes themes,
  ) {
    final entry = OverlayEntry(
      builder: (_) => themes.wrap(_NoteMenuLayer(menu: this)),
    );
    _entry = entry;
    overlay.insert(entry);
    if (page != null) {
      final back = LocalHistoryEntry(
        impliesAppBarDismissal: false,
        onRemove: () {
          _back = null;
          dismiss();
        },
      );
      _page = page;
      _back = back;
      page.addLocalHistoryEntry(back);
    }
  }

  /// Closes it (once): it fades out, then goes.
  void dismiss() {
    if (_entry == null || closing.value) return;
    closing.value = true;
    _unback();
    onClosed();
  }

  /// It goes at once (its layer faded out, or the card went).
  void remove() {
    final entry = _entry;
    _entry = null;
    _unback();
    if (entry != null && entry.mounted) entry.remove();
    if (entry != null) {
      // after this frame: the layer may still be listening this one
      WidgetsBinding.instance.addPostFrameCallback((_) => closing.dispose());
    }
  }

  void _unback() {
    final back = _back;
    _back = null;
    if (back != null && (_page?.isActive ?? false)) back.remove();
  }
}

class _NoteMenuLayer extends StatefulWidget {
  const _NoteMenuLayer({required this.menu});

  final _NoteMenu menu;

  @override
  State<_NoteMenuLayer> createState() => _NoteMenuLayerState();
}

class _NoteMenuLayerState extends State<_NoteMenuLayer>
    with TickerProviderStateMixin {
  late final AnimationController _in;

  /// 1 → 0 as it closes.
  late final AnimationController _out;
  bool _picked = false;

  @override
  void initState() {
    super.initState();
    final menu = widget.menu;
    _in = AnimationController.unbounded(vsync: this);
    _out = AnimationController(vsync: this, value: 1);
    if (menu.reduced) {
      _in.animateTo(1, duration: MessagePress.reducedFade);
    } else {
      _in.animateWith(
        SpringSimulation(DelveMotion.snappy, 0, 1, 0, snapToEnd: true),
      );
    }
    menu.closing.addListener(_closing);
  }

  @override
  void dispose() {
    widget.menu.closing.removeListener(_closing);
    _in.dispose();
    _out.dispose();
    super.dispose();
  }

  /// It closes: it fades and shrinks, then goes.
  void _closing() {
    final menu = widget.menu;
    if (!menu.closing.value) return;
    _out
        .animateTo(
          0,
          duration: menu.reduced
              ? MessagePress.reducedFade
              : MessagePress.closing,
        )
        .whenCompleteOrCancel(menu.remove);
  }

  /// Every pick closes it at once (a sheet, Select mode, the card moving).
  void _tap(NoteAction action) {
    if (_picked) return;
    _picked = true;
    final menu = widget.menu;
    menu.dismiss();
    menu.onPick(action);
  }

  @override
  Widget build(BuildContext context) {
    final menu = widget.menu;
    final place = menu.place;
    return SizedBox.expand(
      child: Stack(
        children: [
          // a tap outside closes it (no scrim); not while it goes
          Positioned.fill(
            child: ValueListenableBuilder<bool>(
              valueListenable: menu.closing,
              builder: (context, closing, _) => IgnorePointer(
                ignoring: closing,
                child: Semantics(
                  label: menu.barrierLabel,
                  onDismiss: menu.dismiss,
                  child: GestureDetector(
                    key: const Key('notePress.barrier'),
                    behavior: HitTestBehavior.opaque,
                    excludeFromSemantics: true,
                    onTap: menu.dismiss,
                  ),
                ),
              ),
            ),
          ),
          AnimatedBuilder(
            animation: Listenable.merge([_in, _out]),
            builder: (context, child) {
              final q = _in.value;
              final out = _out.value;
              final opacity =
                  (menu.reduced ? q : q * 2.2).clamp(0.0, 1.0) * out;
              final dy = menu.reduced
                  ? 0.0
                  : place.slide * MessagePress.slide * (1 - q);
              final scale = menu.reduced
                  ? 1.0
                  : 1 - MessagePress.closeShrink * (1 - out);
              return CompositedTransformFollower(
                link: menu.link,
                showWhenUnlinked: false,
                targetAnchor: place.target,
                followerAnchor: place.follower,
                offset: place.offset + Offset(0, dy),
                child: Transform.scale(
                  scale: scale,
                  alignment: place.follower,
                  child: Opacity(opacity: opacity, child: child),
                ),
              );
            },
            child: _menu(context),
          ),
        ],
      ),
    );
  }

  Widget _menu(BuildContext context) {
    final l = AppLocalizations.of(context);
    final cs = context.colors;
    final d = context.delve;
    final pinned = widget.menu.pinned;
    Widget row(NoteAction action) {
      final (icon, label) = switch (action) {
        NoteAction.move => (NoteIcons.move, l.notesMoveToMenu),
        NoteAction.pin => (NoteIcons.pin, pinned ? l.notesUnpin : l.notesPin),
        NoteAction.duplicate => (NoteIcons.duplicate, l.notesDuplicate),
        NoteAction.select => (NoteIcons.select, l.notesSelect),
        NoteAction.delete => (NoteIcons.delete, l.notesDelete),
      };
      final alert = action == NoteAction.delete;
      return InkWell(
        key: Key('notePress.${action.name}'),
        onTap: () => _tap(action),
        child: SizedBox(
          height: MessagePress.menuRow,
          child: Padding(
            padding: const EdgeInsetsDirectional.only(
              start: 14,
              end: DelveTokens.space4,
            ),
            child: Row(
              children: [
                SymbolIcon(
                  icon,
                  size: DelveTokens.iconMd,
                  filled: action == NoteAction.pin && pinned,
                  color: alert ? d.alertFg : cs.onSurfaceVariant,
                ),
                const SizedBox(width: DelveTokens.space3),
                Text(
                  label,
                  style: context.text.bodyMedium!.copyWith(
                    color: alert ? d.alertFg : cs.onSurface,
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }

    final radius = BorderRadius.circular(DelveTokens.rlg);
    return DecoratedBox(
      key: const Key('notePress.menu'),
      decoration: BoxDecoration(
        borderRadius: radius,
        boxShadow: DelveTokens.elevation1,
      ),
      child: Material(
        color: cs.surfaceContainerHigh,
        borderRadius: radius,
        clipBehavior: Clip.antiAlias,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: MessagePress.menuPad),
          child: ConstrainedBox(
            constraints: const BoxConstraints(minWidth: MessagePress.menuWidth),
            child: IntrinsicWidth(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [for (final a in NoteAction.values) row(a)],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
