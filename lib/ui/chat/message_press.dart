import 'dart:async';
import 'dart:convert' show LineSplitter;
import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/physics.dart';
import 'package:flutter/services.dart';
import 'package:markdown/markdown.dart' as md;

import '../../app/layout.dart';
import '../../haptics/haptics.dart';
import '../../l10n/app_localizations.dart';
import '../../theme/delve_theme.dart';
import '../widgets/delve_sheet.dart';
import '../widgets/page_scaffolds.dart';
import 'code_block.dart' show CopyRoll;
import 'markdown.dart';

/// Copies [text] and says so: `copy`, the "Copied" snack bar. The desktop's
/// menus and a long press off the phone's chats ([MessagePress]).
void copyWithNote(BuildContext context, String text) {
  context.haptic(HapticRecipe.copy);
  unawaited(Clipboard.setData(ClipboardData(text: text)));
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(content: Text(AppLocalizations.of(context).chatCopied)),
    );
}

/// A chat on the phone whose messages open their menu on a long press
/// ([MessagePress]); Quote hands "> …" to [onQuote] (the composer; the
/// assistant's pill, H4b). Elsewhere (the quick reply) a long press copies
/// at once.
class MessageMenuScope extends InheritedWidget {
  const MessageMenuScope({
    super.key,
    required this.onQuote,
    this.onRemember,
    this.screen = false,
    required super.child,
  });

  final ValueChanged<String> onQuote;

  /// A project's chat (PR2b-1): the menu has Add to project memory, which
  /// hands the message's text on. Null: no such row.
  final ValueChanged<String>? onRemember;

  /// The menu docks anywhere on the screen (less its insets and the
  /// keyboard), not only inside the messages' list – the assistant (H4b):
  /// its card is small, the menu may stand over the dim above it.
  final bool screen;

  /// Read when it is needed, not watched: the screen's callback of now.
  static MessageMenuScope? maybeOf(BuildContext context) =>
      context.getInheritedWidgetOfExactType<MessageMenuScope>();

  @override
  bool updateShouldNotify(MessageMenuScope oldWidget) => false;
}

/// What the message menu does.
enum MessageAction { copy, markdown, select, quote, remember }

/// H2b (M2 · B “Lift and dock”, round 16): a long press on a message in a
/// phone chat. 100 ms in, the charge starts (`charge`) and the message
/// gives, easing out, toward 0.955; at 450 ms it fires (`fire`): it lifts –
/// one surface step lighter (an answer, which has no bubble, gets an 8 dp
/// surface-2 plate), `elevation-1`, 1.02 on the bouncy spring – and its menu
/// docks 8 dp above it (below when there is no room; over it, above the
/// finger, when there is room on neither side), sliding 10 dp and fading in
/// on the snappy spring:
///
/// - **Copy** – the text without its Markdown ([plainText]), `copy`;
/// - **Copy as Markdown** – the text as written, `copy` (an answer only:
///   the user's own words copy as written already – N983);
/// - **Select text** – the answer in a sheet, one selection across its
///   blocks ([showSelectText]; an answer only – N982: the long press here
///   lifts the message, it no longer starts a selection);
/// - **Quote** – "> …" into the composer ([MessageMenuScope]), `segment`;
/// - **Add to project memory** – in a project's chat
///   ([MessageMenuScope.onRemember]): a sheet with the text.
///
/// A copy turns its icon into a check and the menu goes 520 ms later; Quote
/// and Select text close it at once. A tap outside or Back closes it; the message settles
/// back on the snappy spring. Let go, or moved 10 dp, before it fires: the
/// charge stops (`hapticCancel`) and the message springs back. On a tall
/// message the give and the lift stay small (at most 18 / 8 dp).
///
/// Reduced motion: no give, no growth; the lighter surface and the shadow
/// stay, the menu fades in 110 ms; the haptics stay. Off the phone layout,
/// and where no [MessageMenuScope] is, a long press copies at once (as
/// before H2b).
class MessagePress extends StatefulWidget {
  const MessagePress({
    super.key,
    required this.source,
    required this.child,
    this.markdown = true,
    this.end = false,
    this.bubble,
    this.onCard = false,
  });

  /// The message as written (Copy as Markdown, Quote).
  final String source;

  /// [source] is Markdown: Copy takes its text ([plainText]); otherwise Copy
  /// takes it as it is (the user's own words).
  final bool markdown;

  /// It sits at the end of the line (the user's bubble): the menu lines up
  /// with its end edge.
  final bool end;

  /// The bubble's corners: it paints the bubble (surface-2, a step lighter
  /// while lifted). Null: no bubble (an answer gets its plate when lifted).
  final BorderRadius? bubble;

  /// It sits on a surface-2 card (the assistant's, H4b): the bubble is
  /// surface-3 (surface-4 lifted), an answer's plate surface-3 – a step
  /// lighter than what is under it, as in the chat.
  final bool onCard;

  final Widget child;

  /// The charge starts this long after touch-down (a tap never gives).
  static const Duration chargeAt = Duration(milliseconds: 100);

  /// It fires (the platform's long press is 500).
  static const Duration fireAt = Duration(milliseconds: 450);

  /// A finger moved this far is not holding any more.
  static const double slop = 10;

  /// How far it gives by [fireAt] (1 → 0.955), and at most in dp.
  static const double give = 0.045;
  static const double maxGive = 18;

  /// How much it grows as it lifts (1.02), and at most in dp.
  static const double lift = 0.02;
  static const double maxLift = 8;

  /// An answer's plate around its text while lifted.
  static const double plate = DelveTokens.space2;

  /// Between the message and its menu.
  static const double gap = DelveTokens.space2;

  /// Over a tall message the menu sits this far above the finger.
  static const double overFinger = 18;

  /// The menu: at least this wide, a row of [menuRow] per action
  /// ([actionsOf]).
  static const double menuWidth = 214;
  static const double menuRow = DelveTokens.touchTarget;
  static const double menuPad = 6;

  /// The menu's rows: an answer (Markdown) has Copy, Copy as Markdown,
  /// Select text and Quote; the user's own words (not Markdown) Copy and
  /// Quote; in a project's chat ([remember]) Add to project memory last.
  static List<MessageAction> actionsOf({
    required bool markdown,
    bool remember = false,
  }) => [
    MessageAction.copy,
    if (markdown) ...[MessageAction.markdown, MessageAction.select],
    MessageAction.quote,
    if (remember) MessageAction.remember,
  ];

  /// The menu's height with the rows of [actionsOf].
  static double menuHeightOf({required bool markdown, bool remember = false}) =>
      2 * menuPad +
      actionsOf(markdown: markdown, remember: remember).length * menuRow;

  /// How far the menu slides in.
  static const double slide = 10;

  /// After a copy the check shows this long, then the menu goes.
  static const Duration copiedHold = Duration(milliseconds: 520);

  /// The menu fades out in this, giving to 0.96.
  static const Duration closing = Duration(milliseconds: 120);
  static const double closeShrink = 0.04;

  /// With reduced motion the menu and the lift fade in this.
  static const Duration reducedFade = Duration(milliseconds: 110);

  @override
  State<MessagePress> createState() => _MessagePressState();
}

class _MessagePressState extends State<MessagePress>
    with TickerProviderStateMixin {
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

  /// This press's give and growth (smaller on a tall message).
  double _give = MessagePress.give;
  double _grow = MessagePress.lift;

  /// The open menu.
  _MenuRoute? _route;

  @override
  void initState() {
    super.initState();
    _hold = AnimationController(vsync: this, duration: MessagePress.fireAt)
      ..addListener(_holding);
    _scale = AnimationController.unbounded(vsync: this, value: 1);
    _lift = AnimationController.unbounded(vsync: this);
  }

  @override
  void dispose() {
    final route = _route;
    _route = null;
    if (route != null) {
      // the message went with its menu open: the menu goes too, after this
      // frame (the tree is locked now)
      WidgetsBinding.instance.addPostFrameCallback((_) => route.dismiss());
    }
    _hold.dispose();
    _scale.dispose();
    _lift.dispose();
    super.dispose();
  }

  bool get _reduced => MediaQuery.disableAnimationsOf(context);

  /// The chat is a project's: its memory can take the message.
  bool get _remembers => MessageMenuScope.maybeOf(context)?.onRemember != null;

  void _spring(AnimationController c, double to, SpringDescription spring) {
    if (_reduced) {
      c.animateTo(to, duration: MessagePress.reducedFade);
    } else {
      c.animateWith(
        SpringSimulation(spring, c.value, to, c.velocity, snapToEnd: true),
      );
    }
  }

  void _press(PointerDownEvent e) {
    if (_pointer != null || _route != null) return;
    _pointer = e.pointer;
    _down = e.position;
    _cancelled = false;
    _charged = false;
    final side = context.size?.longestSide ?? 0;
    _give = side <= 0
        ? MessagePress.give
        : math.min(MessagePress.give, MessagePress.maxGive / side);
    _grow = side <= 0
        ? MessagePress.lift
        : math.min(MessagePress.lift, MessagePress.maxLift / side);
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
    if (e.pointer != _pointer || _cancelled || _route != null) return;
    if ((e.position - _down).distance > MessagePress.slop) _letGo();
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

  void _fire(LongPressStartDetails details) {
    if (_cancelled || _route != null || !mounted) return;
    final navigator = Navigator.maybeOf(context, rootNavigator: true);
    final box = context.findRenderObject();
    if (navigator == null || box is! RenderBox || !box.hasSize) {
      _letGo();
      return;
    }
    _hold.stop();
    _charged = false;
    context.haptic(HapticRecipe.fire);
    final reduced = _reduced;
    final route = _MenuRoute(
      link: _link,
      place: _place(box, details.globalPosition, reduced: reduced),
      reduced: reduced,
      actions: MessagePress.actionsOf(
        markdown: widget.markdown,
        remember: _remembers,
      ),
      onPick: _pick,
      barrierLabel: MaterialLocalizations.of(context).modalBarrierDismissLabel,
      themes: InheritedTheme.capture(from: context, to: navigator.context),
    );
    _route = route;
    unawaited(navigator.push(route).then((_) => _closed(route)));
    if (!reduced) _spring(_scale, 1 + _grow, DelveMotion.bouncy);
    _spring(_lift, 1, DelveMotion.snappy);
  }

  /// Where the menu docks: above the message, else below it, else (a
  /// message taller than the room) over it, above the finger. Fixed to the
  /// message from then on: it moves with it ([CompositedTransformFollower]).
  _Place _place(RenderBox box, Offset touch, {required bool reduced}) {
    final rect = box.localToGlobal(Offset.zero) & box.size;
    final view = _view();
    // the lifted message is a touch larger than its box
    final growX = reduced ? 0.0 : _grow * box.size.width / 2;
    final growY = reduced ? 0.0 : _grow * box.size.height / 2;
    final h = MessagePress.menuHeightOf(
      markdown: widget.markdown,
      remember: _remembers,
    );
    final gap = MessagePress.gap + growY;
    final end = widget.end;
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

  /// What of the chat shows (global): its list, else (and in a
  /// [MessageMenuScope.screen] scope) the screen less its insets and the
  /// keyboard.
  Rect _view() {
    final media = MediaQuery.of(context);
    if (MessageMenuScope.maybeOf(context)?.screen ?? false) {
      final p = media.padding;
      return EdgeInsets.fromLTRB(
        p.left,
        p.top,
        p.right,
        math.max(p.bottom, media.viewInsets.bottom),
      ).deflateRect(Offset.zero & media.size);
    }
    final list = Scrollable.maybeOf(context)?.context.findRenderObject();
    if (list is RenderBox && list.hasSize) {
      return list.localToGlobal(Offset.zero) & list.size;
    }
    return media.padding.deflateRect(Offset.zero & media.size);
  }

  void _pick(MessageAction action) {
    if (!mounted) return;
    switch (action) {
      case MessageAction.copy:
        context.haptic(HapticRecipe.copy);
        final text = widget.markdown ? plainText(widget.source) : widget.source;
        unawaited(Clipboard.setData(ClipboardData(text: text)));
      case MessageAction.markdown:
        context.haptic(HapticRecipe.copy);
        unawaited(Clipboard.setData(ClipboardData(text: widget.source)));
      case MessageAction.select:
        // a sheet opens: no haptic of its own (a plain tap)
        unawaited(showSelectText(context, widget.source));
      case MessageAction.quote:
        context.haptic(HapticRecipe.segment);
        MessageMenuScope.maybeOf(context)?.onQuote(quoteOf(widget.source));
      case MessageAction.remember:
        // a sheet opens, as for Select text
        MessageMenuScope.maybeOf(context)?.onRemember?.call(
          widget.markdown ? plainText(widget.source) : widget.source,
        );
    }
  }

  /// The menu went: the message settles back.
  void _closed(_MenuRoute route) {
    if (!identical(_route, route)) return;
    _route = null;
    if (!mounted) return;
    if (_scale.value != 1) _spring(_scale, 1, DelveMotion.snappy);
    _spring(_lift, 0, DelveMotion.snappy);
  }

  @override
  Widget build(BuildContext context) {
    final cs = context.colors;
    final card = widget.onCard;
    final painted = CustomPaint(
      painter: _LiftPainter(
        lift: _lift,
        bubble: widget.bubble,
        rest: card ? cs.surfaceContainerHigh : cs.surfaceContainer,
        raised: card ? cs.surfaceContainerHighest : cs.surfaceContainerHigh,
        plate: card ? cs.surfaceContainerHigh : cs.surfaceContainer,
      ),
      child: widget.child,
    );
    // the desktop, the quick reply: a long press copies
    if (DesktopLayout.of(context) ||
        MessageMenuScope.maybeOf(context) == null) {
      return GestureDetector(
        onLongPress: () => copyWithNote(context, widget.source),
        child: painted,
      );
    }
    return CompositedTransformTarget(
      link: _link,
      child: RawGestureDetector(
        // 450 ms: it wins over the text's own long press (selection, 500)
        // and, once it fires, over the list's drag
        gestures: <Type, GestureRecognizerFactory>{
          LongPressGestureRecognizer:
              GestureRecognizerFactoryWithHandlers<LongPressGestureRecognizer>(
                () => LongPressGestureRecognizer(
                  duration: MessagePress.fireAt,
                  debugOwner: this,
                ),
                (r) => r.onLongPressStart = _fire,
              ),
        },
        child: Listener(
          onPointerDown: _press,
          onPointerMove: _move,
          onPointerUp: _up,
          onPointerCancel: _up,
          child: AnimatedBuilder(
            animation: _scale,
            builder: (context, child) =>
                Transform.scale(scale: _scale.value, child: child),
            child: painted,
          ),
        ),
      ),
    );
  }
}

/// The bubble (a step lighter as it lifts) or, lifted, an answer's plate;
/// the shadow with the lift.
class _LiftPainter extends CustomPainter {
  _LiftPainter({
    required this.lift,
    required this.bubble,
    required this.rest,
    required this.raised,
    required this.plate,
  }) : super(repaint: lift);

  final Animation<double> lift;
  final BorderRadius? bubble;
  final Color rest;
  final Color raised;
  final Color plate;

  @override
  void paint(Canvas canvas, Size size) {
    final q = lift.value.clamp(0.0, 1.0);
    final RRect shape;
    final Color fill;
    if (bubble case final corners?) {
      shape = corners.toRRect(Offset.zero & size);
      fill = Color.lerp(rest, raised, q)!;
    } else {
      if (q <= 0) return;
      final out = MessagePress.plate * q;
      shape = RRect.fromRectAndRadius(
        (Offset.zero & size).inflate(out),
        Radius.circular(DelveTokens.rxs + out),
      );
      fill = plate.withValues(alpha: plate.a * q);
    }
    if (q > 0) {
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
    }
    canvas.drawRRect(shape, Paint()..color = fill);
  }

  @override
  bool shouldRepaint(_LiftPainter old) =>
      old.lift != lift ||
      old.bubble != bubble ||
      old.rest != rest ||
      old.raised != raised ||
      old.plate != plate;
}

/// Where the menu docks on its message, and which way it slides in (1:
/// up into place, -1: down).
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

/// The menu over the chat: no scrim; a tap outside or Back closes it. It
/// takes no focus: an open keyboard stays open.
class _MenuRoute extends PopupRoute<void> {
  _MenuRoute({
    required this.link,
    required this.place,
    required this.reduced,
    required this.actions,
    required this.onPick,
    required this.barrierLabel,
    required this.themes,
  }) : super(requestFocus: false);

  final LayerLink link;
  final _Place place;
  final bool reduced;

  /// Its rows, in order ([MessagePress.actionsOf]).
  final List<MessageAction> actions;
  final ValueChanged<MessageAction> onPick;
  final CapturedThemes themes;

  @override
  final String barrierLabel;

  @override
  Color? get barrierColor => null;

  @override
  bool get barrierDismissible => true;

  // the menu's own spring brings it in; this is how long it takes to go
  @override
  Duration get transitionDuration => DelveTokens.short;

  @override
  Duration get reverseTransitionDuration =>
      reduced ? MessagePress.reducedFade : MessagePress.closing;

  @override
  Widget buildPage(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
  ) => themes.wrap(_MenuLayer(route: this));

  /// Closes it (once).
  void dismiss() {
    final navigator = this.navigator;
    if (navigator == null || !isActive) return;
    if (isCurrent) {
      navigator.pop();
    } else {
      navigator.removeRoute(this);
    }
  }
}

class _MenuLayer extends StatefulWidget {
  const _MenuLayer({required this.route});

  final _MenuRoute route;

  @override
  State<_MenuLayer> createState() => _MenuLayerState();
}

class _MenuLayerState extends State<_MenuLayer> with TickerProviderStateMixin {
  late final AnimationController _in;
  late final AnimationController _wait;

  /// The copy that was picked (its icon is a check now).
  MessageAction? _picked;

  @override
  void initState() {
    super.initState();
    _in = AnimationController.unbounded(vsync: this);
    if (widget.route.reduced) {
      _in.animateTo(1, duration: MessagePress.reducedFade);
    } else {
      _in.animateWith(
        SpringSimulation(DelveMotion.snappy, 0, 1, 0, snapToEnd: true),
      );
    }
    _wait = AnimationController(vsync: this, duration: MessagePress.copiedHold)
      ..addStatusListener((s) {
        if (s == AnimationStatus.completed) widget.route.dismiss();
      });
  }

  @override
  void dispose() {
    _in.dispose();
    _wait.dispose();
    super.dispose();
  }

  void _tap(MessageAction action) {
    if (_picked != null) return;
    final route = widget.route;
    // Quote, Select text and Add to project memory close it at once (the
    // composer, a sheet)
    if (action == MessageAction.quote ||
        action == MessageAction.select ||
        action == MessageAction.remember) {
      route.dismiss();
      route.onPick(action);
      return;
    }
    route.onPick(action);
    setState(() => _picked = action);
    _wait.forward();
  }

  @override
  Widget build(BuildContext context) {
    final route = widget.route;
    final place = route.place;
    final animation = route.animation!;
    return SizedBox.expand(
      child: Stack(
        children: [
          AnimatedBuilder(
            animation: Listenable.merge([_in, animation]),
            builder: (context, child) {
              final q = _in.value;
              final going =
                  animation.status == AnimationStatus.reverse ||
                  animation.status == AnimationStatus.dismissed;
              final out = going ? animation.value : 1.0;
              final opacity =
                  (route.reduced ? q : q * 2.2).clamp(0.0, 1.0) * out;
              final dy = route.reduced
                  ? 0.0
                  : place.slide * MessagePress.slide * (1 - q);
              final scale = route.reduced
                  ? 1.0
                  : 1 - MessagePress.closeShrink * (1 - out);
              return CompositedTransformFollower(
                link: route.link,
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
    Widget row(MessageAction action) {
      final (icon, label) = switch (action) {
        MessageAction.copy => (DelveIcons.copy, l.copy),
        MessageAction.markdown => (DelveIcons.markdown, l.chatCopyMarkdown),
        MessageAction.select => (DelveIcons.selectText, l.chatSelectText),
        MessageAction.quote => (DelveIcons.quote, l.chatQuote),
        MessageAction.remember => (DelveIcons.projectMemory, l.memoryAddTo),
      };
      final done = _picked == action;
      return InkWell(
        key: Key('msgPress.${action.name}'),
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
                CopyRoll(
                  copied: done,
                  child: SymbolIcon(
                    done ? DelveIcons.check : icon,
                    size: DelveTokens.iconMd,
                    color: done ? context.delve.signal : cs.onSurfaceVariant,
                  ),
                ),
                const SizedBox(width: DelveTokens.space3),
                Text(
                  label,
                  style: context.text.bodyMedium!.copyWith(color: cs.onSurface),
                ),
              ],
            ),
          ),
        ),
      );
    }

    final radius = BorderRadius.circular(DelveTokens.rlg);
    return DecoratedBox(
      key: const Key('msgPress.menu'),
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
                children: [
                  for (final action in widget.route.actions) row(action),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// N982: Select text – the answer in a sheet, rendered as in the chat, in
/// one selection area (a selection runs across its blocks); the long press
/// in the chat lifts the message instead.
Future<void> showSelectText(BuildContext context, String source) =>
    showDelveSheet<void>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => SelectTextSheet(source: source),
    );

/// The body of [showSelectText]: the title, the answer (scrolls past 70 %
/// of the screen).
class SelectTextSheet extends StatelessWidget {
  const SelectTextSheet({super.key, required this.source});

  /// The answer as written (Markdown).
  final String source;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    return Padding(
      key: const Key('msgPress.selectSheet'),
      padding: const EdgeInsets.fromLTRB(
        DelveTokens.space6,
        0,
        DelveTokens.space6,
        DelveTokens.space4,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(l.chatSelectText, style: context.text.titleMedium),
          const SizedBox(height: DelveTokens.space3),
          Flexible(
            child: ConstrainedBox(
              constraints: BoxConstraints(
                maxHeight: MediaQuery.sizeOf(context).height * 0.7,
              ),
              // the area outside the scroll: a selection dragged past the
              // edge scrolls it
              child: SelectionArea(
                key: const Key('msgPress.selectArea'),
                child: SingleChildScrollView(
                  child: DelveMarkdown(data: source),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// [source] as a quote for the composer: every line after "> " (an empty
/// one ">").
String quoteOf(String source) => source
    .trim()
    .split('\n')
    .map((line) => line.trimRight().isEmpty ? '>' : '> ${line.trimRight()}')
    .join('\n');

/// Puts [quote] into [field] – after what is typed there, a blank line
/// between – with a blank line after it and the caret at the end.
void insertQuote(TextEditingController field, String quote) {
  final typed = field.text.trimRight();
  final text = '${typed.isEmpty ? '' : '$typed\n\n'}$quote\n\n';
  field.value = TextEditingValue(
    text: text,
    selection: TextSelection.collapsed(offset: text.length),
  );
}

/// Markdown as plain text (Copy): the words without their marks; blocks
/// apart by a blank line, list items on their lines ("• ", "1. "), nested
/// ones indented, a table's cells by tabs, code blocks as they are, an
/// image by its alt text.
String plainText(String markdown) {
  final nodes = md.Document(
    extensionSet: md.ExtensionSet.gitHubFlavored,
    encodeHtml: false,
  ).parseLines(const LineSplitter().convert(markdown));
  return _blocks(nodes).join('\n\n').trim();
}

const Set<String> _blockTags = {
  'p',
  'h1',
  'h2',
  'h3',
  'h4',
  'h5',
  'h6',
  'blockquote',
  'pre',
  'ul',
  'ol',
  'li',
  'hr',
  'table',
  'section',
  'div',
};

List<String> _blocks(List<md.Node> nodes) {
  final out = <String>[];
  final words = StringBuffer();
  void flush() {
    final s = words.toString().trim();
    if (s.isNotEmpty) out.add(s);
    words.clear();
  }

  for (final node in nodes) {
    if (node is md.Element && _blockTags.contains(node.tag)) {
      flush();
      final s = _block(node);
      if (s.trim().isNotEmpty) out.add(s);
    } else {
      words.write(_inline([node]));
    }
  }
  flush();
  return out;
}

String _block(md.Element e) {
  final children = e.children ?? const <md.Node>[];
  switch (e.tag) {
    case 'pre':
      return e.textContent.replaceAll(RegExp(r'\n+$'), '');
    case 'hr':
      return '';
    case 'ul' || 'ol':
      var n = int.tryParse(e.attributes['start'] ?? '') ?? 1;
      return [
        for (final item in children.whereType<md.Element>())
          _item(item, e.tag == 'ol' ? '${n++}. ' : '• '),
      ].join('\n');
    case 'table':
      final rows = <String>[];
      void walk(md.Element x) {
        for (final c
            in (x.children ?? const <md.Node>[]).whereType<md.Element>()) {
          if (c.tag == 'tr') {
            rows.add(
              [
                for (final cell
                    in (c.children ?? const <md.Node>[])
                        .whereType<md.Element>())
                  _inline(cell.children ?? const []).trim(),
              ].join('\t'),
            );
          } else {
            walk(c);
          }
        }
      }
      walk(e);
      return rows.join('\n');
    default:
      return _blocks(children).join('\n\n');
  }
}

String _item(md.Element item, String mark) {
  final lines = _blocks(item.children ?? const []).join('\n').split('\n');
  final pad = ' ' * mark.length;
  return [
    for (var i = 0; i < lines.length; i++)
      i == 0
          ? '$mark${lines[i]}'
          : lines[i].isEmpty
          ? ''
          : '$pad${lines[i]}',
  ].join('\n');
}

String _inline(List<md.Node> nodes) {
  final out = StringBuffer();
  for (final node in nodes) {
    if (node is md.Text) {
      out.write(node.text);
    } else if (node is md.Element) {
      switch (node.tag) {
        case 'br':
          out.write('\n');
        case 'img':
          out.write(node.attributes['alt'] ?? '');
        case 'input':
          // a task list's box
          out.write(node.attributes.containsKey('checked') ? '[x] ' : '[ ] ');
        default:
          out.write(_inline(node.children ?? const []));
      }
    }
  }
  return out.toString();
}
