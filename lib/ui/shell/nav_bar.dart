import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../haptics/haptics.dart';
import '../../theme/delve_theme.dart';
import '../widgets/page_scaffolds.dart';
import 'nav_motion.dart';

/// What the bottom bar takes from a top-level tab (N2 · Float, round 13e),
/// set by the shell; the desktop layout has none.
class NavBarInsets extends InheritedWidget {
  const NavBarInsets({
    super.key,
    required this.barBottom,
    required super.child,
  });

  /// The bar's distance from the screen bottom ([DelveNavBar.bottomFor]).
  final double barBottom;

  /// The bar's top edge, from the screen bottom.
  double get barTop => barBottom + DelveNavBar.barHeight;

  /// 8 above the bar: a list's bottom padding, the bottom edge of the
  /// snackbar and of the paste bar (82 with gesture navigation).
  double get aboveBar => barTop + DelveNavBar.gap;

  /// Where the Terminal ends: 6 above the bar (80).
  double get terminal => barTop + DelveNavBar.terminalGap;

  static NavBarInsets? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<NavBarInsets>();

  @override
  bool updateShouldNotify(NavBarInsets oldWidget) =>
      barBottom != oldWidget.barBottom;
}

/// Whether a tab offers the bar's button its action now, and what a press
/// does: Chats has none while it is empty (its page has the button), Files
/// none in selection mode, with the paste bar or in an empty folder. A tab
/// that has not said anything yet offers it.
class NavActions extends ChangeNotifier {
  final _off = <int>{};
  final _handlers = <int, VoidCallback>{};
  VoidCallback? _newProject;
  bool _disposed = false;

  bool offers(int branch) => !_off.contains(branch);

  VoidCallback? handler(int branch) => _handlers[branch];

  /// Chats with Projects on: its button makes a project, not a chat (round
  /// 20, 2805); null: New chat.
  VoidCallback? get newProject => _newProject;

  /// Chats lists the projects ([onPressed] makes one) or the chats (null).
  void offerNewProject(VoidCallback? onPressed) {
    if (_disposed) return;
    final changed = (_newProject == null) != (onPressed == null);
    _newProject = onPressed;
    if (changed) notifyListeners();
  }

  /// Branch [branch] offers the action ([on]); [onPressed] runs it.
  void set(int branch, {required bool on, VoidCallback? onPressed}) {
    if (_disposed) return;
    if (onPressed == null) {
      _handlers.remove(branch);
    } else {
      _handlers[branch] = onPressed;
    }
    final changed = on ? _off.remove(branch) : _off.add(branch);
    if (changed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}

final navActionsProvider = Provider<NavActions>((ref) {
  final actions = NavActions();
  ref.onDispose(actions.dispose);
  return actions;
});

/// A tap on the tab that is already open ([branch]; [count] tells taps
/// apart): Chats leaves its Archived mode.
class NavReselect extends Notifier<({int branch, int count})> {
  @override
  ({int branch, int count}) build() => (branch: -1, count: 0);

  void tapped(int branch) => state = (branch: branch, count: state.count + 1);
}

final navReselectProvider =
    NotifierProvider<NavReselect, ({int branch, int count})>(NavReselect.new);

/// One item of the bar.
@immutable
class NavItem {
  const NavItem({
    required this.icon,
    required this.label,
    this.dot = false,
    this.semantics,
  });

  final IconData icon;
  final String label;

  /// The warn dot (Chats while an approval waits): the bar's only mark.
  final bool dot;
  final String? semantics;
}

/// The [ContainerSource] id of the Chats tab's New chat button (Ákos 12-08:
/// the new chat grows out of it, as New watch's).
const navNewChatSource = 'nav.newChat';

/// The button's action beside the bar: Chats New chat – or New project with
/// Projects on –, Files Upload.
@immutable
class NavAction {
  const NavAction({
    required this.icon,
    required this.label,
    required this.key,
    required this.onPressed,
    this.source,
    this.iconSize = DelveNavBar.buttonIcon,
  });

  final IconData icon;
  final double iconSize;
  final String label;

  /// The button's key while it is out (a leaving button has none).
  final Key key;
  final VoidCallback onPressed;

  /// The [ContainerSource] id the button is while it is out – the page a
  /// press opens grows out of it (New chat, [navNewChatSource]); null: none.
  final String? source;
}

/// The bottom navigation N2 · Float (round 13e): a 352 × 60 bar floating
/// [barBottom] above the screen bottom, the active item in a capsule, and
/// the tab's action as a round ink button that springs out of the bar's
/// right end (the bar then stands at the left; without it, centred).
///
/// Every change runs on springs ([NavMotion]) and is interruptible; taps go
/// to what is under the finger in the current frame. With animations off
/// the end comes at once and the button fades.
class FloatingNavBar extends StatefulWidget {
  const FloatingNavBar({
    super.key,
    required this.items,
    required this.index,
    required this.action,
    required this.onSelect,
    required this.barBottom,
  });

  final List<NavItem> items;
  final int index;
  final NavAction? action;
  final ValueChanged<int> onSelect;
  final double barBottom;

  @override
  State<FloatingNavBar> createState() => _FloatingNavBarState();
}

class _FloatingNavBarState extends State<FloatingNavBar>
    with SingleTickerProviderStateMixin {
  /// Made on the first motion (not in dispose: a ticker reads its
  /// TickerMode from the tree).
  Ticker? _ticker;
  NavMotion? _motion;

  /// The bar's clock (s): frozen while nothing moves.
  double _now = 0;
  double _base = 0;
  double _width = 0;
  int _shownIndex = 0;
  NavAction? _shown;

  /// The icon that leaves while the new one comes in (with → with).
  IconData? _oldIcon;
  double _oldIconSize = DelveNavBar.buttonIcon;

  int? _pressed;
  bool _buttonPressed = false;
  int? _focused;
  bool _buttonFocused = false;

  List<double>? _labels;
  String _labelsKey = '';

  @override
  void initState() {
    super.initState();
    PaintingBinding.instance.systemFonts.addListener(_fontsChanged);
  }

  @override
  void dispose() {
    PaintingBinding.instance.systemFonts.removeListener(_fontsChanged);
    _ticker?.dispose();
    super.dispose();
  }

  void _fontsChanged() => setState(() => _labels = null);

  void _tick(Duration elapsed) {
    _now = _base + elapsed.inMicroseconds / 1e6;
    _land();
    if (_motion?.settled(_now) ?? true) _ticker?.stop();
    setState(() {});
  }

  /// H1a: the capsule settling on its item is a `segment`, the button
  /// springing out a `snap` as strong as its run was fast – at the moment
  /// each lands (its first overshoot peak), not at the tap.
  void _land() {
    final motion = _motion;
    if (motion == null) return;
    for (final l in motion.landings(_now)) {
      switch (l.kind) {
        case NavLandingKind.capsule:
          context.haptic(HapticRecipe.segment);
        case NavLandingKind.button:
          context.haptic(HapticRecipe.snap, strength: l.strength);
      }
    }
  }

  void _run() {
    final ticker = _ticker ??= createTicker(_tick);
    if (ticker.isActive) return;
    _base = _now;
    unawaited(ticker.start());
  }

  double _barWidth(double width) => DelveNavBar.barWidthFor(width);

  ({double left, double right}) _edges(double width, bool button) {
    final left = DelveNavBar.barLeft(width, withButton: button);
    return (left: left, right: left + _barWidth(width));
  }

  /// Brings the motion up to the widget: a new item, the button coming or
  /// going, its icon changing, a new width.
  void _sync(double width, bool reduced) {
    final action = widget.action;
    final button = action != null;
    final index = widget.index.clamp(0, widget.items.length - 1);
    final motion = _motion;
    if (motion == null) {
      final e = _edges(width, button);
      _motion = NavMotion(
        index: index,
        button: button,
        left: e.left,
        right: e.right,
      );
      _width = width;
      _shownIndex = index;
      _shown = action;
      return;
    }
    if (width != _width) {
      _width = width;
      final e = _edges(width, motion.button);
      motion.place(e.left, e.right);
    }
    final old = _shown;
    final swap =
        action != null &&
        motion.button &&
        old != null &&
        old.icon != action.icon;
    if (index == _shownIndex && button == motion.button && !swap) {
      if (button) _shown = action;
      return;
    }
    final e = _edges(width, button);
    if (swap) {
      _oldIcon = old.icon;
      _oldIconSize = old.iconSize;
    }
    motion.go(
      _now,
      index,
      button: button,
      left: e.left,
      right: e.right,
      swapIcon: swap,
      reduced: reduced,
    );
    _shownIndex = index;
    if (button) _shown = action;
    _run();
  }

  List<double> _measure(TextStyle style, TextScaler scaler) {
    final dir = Directionality.of(context);
    final key = [
      scaler.scale(100),
      dir,
      for (final i in widget.items) i.label,
    ].join('|');
    final cached = _labels;
    if (cached != null && key == _labelsKey) return cached;
    final widths = [
      for (final i in widget.items)
        (TextPainter(
          text: TextSpan(text: i.label, style: style),
          textDirection: dir,
          textScaler: scaler,
          maxLines: 1,
        )..layout()).width,
    ];
    _labelsKey = key;
    return _labels = widths;
  }

  void _press() {
    final action = widget.action;
    if (action == null) return;
    // #111 (N1147): the round ink buttons click
    context.haptic(HapticRecipe.press);
    _motion?.press(_now, reduced: MediaQuery.disableAnimationsOf(context));
    _run();
    action.onPressed();
  }

  @override
  Widget build(BuildContext context) {
    final cs = context.colors;
    final width = MediaQuery.sizeOf(context).width;
    final reduced = MediaQuery.disableAnimationsOf(context);
    _sync(width, reduced);
    final pose = _motion!.at(_now);
    final scaler = MediaQuery.textScalerOf(
      context,
    ).clamp(maxScaleFactor: DelveNavBar.labelScaleCap);
    final style = context.text.labelSmall!;
    final labels = _measure(style, scaler);
    final barWidth = pose.right - pose.left;
    final inner = DelveNavBar.innerWidth(barWidth);
    final widths = DelveNavBar.itemWidths(labels, inner);
    final capsule = navCapsule(
      pose.capsule,
      pose.capsuleVelocity,
      widths,
      inner,
    );
    const pad = DelveNavBar.border + DelveNavBar.barPaddingH;

    final bar = Positioned(
      key: const Key('nav.bar'),
      left: pose.left,
      width: barWidth,
      bottom: widget.barBottom,
      height: DelveNavBar.barHeight,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: cs.surfaceContainer,
          border: Border.all(color: cs.outline, width: DelveNavBar.border),
          borderRadius: BorderRadius.circular(DelveNavBar.barRadius),
          boxShadow: DelveTokens.elevation1,
        ),
        child: Stack(
          children: [
            Positioned(
              key: const Key('nav.capsule'),
              left: pad + capsule.left,
              width: capsule.width,
              top: DelveNavBar.border + DelveNavBar.capsuleInset,
              height: DelveNavBar.capsuleHeight,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: cs.primaryContainer,
                  borderRadius: BorderRadius.circular(
                    DelveNavBar.capsuleRadius,
                  ),
                ),
              ),
            ),
            Positioned(
              left: pad,
              right: pad,
              top: DelveNavBar.border,
              bottom: DelveNavBar.border,
              child: Row(
                children: [
                  for (var i = 0; i < widget.items.length; i++)
                    NavBarItem(
                      key: Key('nav.item.$i'),
                      item: widget.items[i],
                      width: widths[i],
                      active: navItemActive(pose.capsule, i),
                      selected: i == widget.index,
                      textScaler: scaler,
                      pressed: _pressed == i,
                      focused: _focused == i,
                      onTap: () => widget.onSelect(i),
                      onPressed: (on) =>
                          setState(() => _pressed = on ? i : null),
                      onFocus: (on) => setState(
                        () => _focused = on
                            ? i
                            : (_focused == i ? null : _focused),
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );

    return SizedBox(
      height: widget.barBottom + DelveNavBar.barHeight,
      child: Stack(
        clipBehavior: Clip.none,
        children: [?_button(pose, width), bar],
      ),
    );
  }

  /// The button, under the bar: out of the bar's right end and back.
  Widget? _button(NavPose pose, double width) {
    final shown = _shown;
    if (shown == null) return null;
    final fade = pose.fade;
    if (pose.e <= 0.02 && pose.leaving && fade == null) return null;
    final cs = context.colors;
    const half = DelveNavBar.button / 2;
    final out = DelveNavBar.buttonCentre(width);
    final e = pose.e;
    final from = pose.right - half;
    var centre = from * (1 - e) + out * e;
    final vx = pose.rightVelocity * (1 - e) + (out - from) * pose.eVelocity;
    final scale =
        (DelveNavBar.buttonScaleAtRest +
            (1 - DelveNavBar.buttonScaleAtRest) * e.clamp(0.0, 1.25)) *
        pose.beat;
    var sx =
        scale *
        (1 +
            math.min(
              vx.abs() / DelveNavBar.stretchXDivisor,
              DelveNavBar.stretchXMax,
            ));
    var sy =
        scale *
        (1 -
            math.min(
              vx.abs() / DelveNavBar.stretchYDivisor,
              DelveNavBar.stretchYMax,
            ));
    if (fade != null) {
      // reduced motion: it fades where it stands when it is out
      centre = out;
      sx = 1;
      sy = 1;
    }
    final shadow = 0.35 * ((e - 0.3) / 0.5).clamp(0.0, 1.0);
    final live = !pose.leaving && e > DelveNavBar.buttonHitFrom;
    Widget icon(IconData data, double size) =>
        SymbolIcon(data, size: size, color: cs.onPrimary);
    Widget face = Center(child: icon(shown.icon, shown.iconSize));
    final swap = pose.swap;
    final old = _oldIcon;
    if (swap != null && old != null) {
      final o1 = (1 - swap / _ms(DelveNavBar.iconOut)).clamp(0.0, 1.0);
      final o2 =
          ((swap - _ms(DelveNavBar.iconInDelay)) / _ms(DelveNavBar.iconInFade))
              .clamp(0.0, 1.0);
      final r = pose.iconIn;
      face = Stack(
        alignment: Alignment.center,
        children: [
          Opacity(
            opacity: o1,
            child: Transform.rotate(
              angle: -40 * (1 - o1) * math.pi / 180,
              child: Transform.scale(
                scale: 0.6 + 0.4 * o1,
                child: icon(old, _oldIconSize),
              ),
            ),
          ),
          Opacity(
            opacity: o2,
            child: Transform.rotate(
              angle: 40 * (1 - r) * math.pi / 180,
              child: Transform.scale(
                scale: 0.6 + 0.4 * r,
                child: icon(shown.icon, shown.iconSize),
              ),
            ),
          ),
        ],
      );
    }
    Widget button = DecoratedBox(
      decoration: BoxDecoration(
        color: cs.primary,
        shape: BoxShape.circle,
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: shadow),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Stack(
        fit: StackFit.expand,
        children: [
          face,
          if (_buttonPressed)
            DecoratedBox(
              decoration: BoxDecoration(
                color: cs.onPrimary.withValues(alpha: DelveTokens.statePressed),
                shape: BoxShape.circle,
              ),
            ),
        ],
      ),
    );
    final source = shown.source;
    if (source != null) {
      // 12-08: the page a press opens grows out of the button, the window
      // the page's colour at once (as New watch's, 2335)
      button = ContainerSource(
        id: source,
        radius: DelveNavBar.button / 2,
        color: cs.surface,
        child: button,
      );
    }
    if (_buttonFocused) {
      // the focus ring: 2 dp, 3 dp off the button
      const off = 3 + DelveTokens.focusRing;
      button = Stack(
        clipBehavior: Clip.none,
        children: [
          Positioned.fill(child: button),
          Positioned(
            left: -off,
            top: -off,
            right: -off,
            bottom: -off,
            child: DecoratedBox(
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(
                  color: context.delve.signal,
                  width: DelveTokens.focusRing,
                ),
              ),
            ),
          ),
        ],
      );
    }
    button = FocusableActionDetector(
      enabled: live,
      onShowFocusHighlight: (on) => setState(() => _buttonFocused = on),
      actions: {
        ActivateIntent: CallbackAction<ActivateIntent>(
          onInvoke: (_) {
            _press();
            return null;
          },
        ),
      },
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: (_) => setState(() => _buttonPressed = true),
        onTapCancel: () => setState(() => _buttonPressed = false),
        onTapUp: (_) => setState(() => _buttonPressed = false),
        onTap: _press,
        child: button,
      ),
    );
    return Positioned(
      key: live ? shown.key : const Key('nav.action.idle'),
      left: centre - half,
      bottom: widget.barBottom,
      width: DelveNavBar.button,
      height: DelveNavBar.button,
      child: IgnorePointer(
        ignoring: !live,
        child: ExcludeSemantics(
          excluding: !live,
          child: Semantics(
            button: true,
            label: shown.label,
            excludeSemantics: true,
            child: Opacity(
              opacity: fade ?? 1,
              child: Transform(
                alignment: Alignment.center,
                transform: Matrix4.diagonal3Values(sx, sy, 1),
                child: button,
              ),
            ),
          ),
        ),
      ),
    );
  }

  static double _ms(Duration d) => d.inMicroseconds / 1e6;
}

/// One item of the bar: icon 22 over its label, [active] 0…1 cross-fading
/// outlined → filled and text-secondary → the selection's colours.
class NavBarItem extends StatelessWidget {
  const NavBarItem({
    super.key,
    required this.item,
    required this.width,
    required this.active,
    required this.selected,
    required this.textScaler,
    required this.pressed,
    required this.focused,
    required this.onTap,
    required this.onPressed,
    required this.onFocus,
  });

  final NavItem item;
  final double width;
  final double active;
  final bool selected;
  final TextScaler textScaler;
  final bool pressed;
  final bool focused;
  final VoidCallback onTap;
  final ValueChanged<bool> onPressed;
  final ValueChanged<bool> onFocus;

  @override
  Widget build(BuildContext context) {
    final cs = context.colors;
    final a = active;
    Widget icon = Icon(
      item.icon,
      size: DelveNavBar.icon,
      fill: a,
      weight: 400,
      grade: 0,
      opticalSize: 24,
      color: Color.lerp(cs.onSurfaceVariant, cs.onPrimaryContainer, a),
    );
    if (item.dot) {
      icon = Stack(
        clipBehavior: Clip.none,
        children: [
          icon,
          Positioned(
            top: -2,
            right: -5,
            child: Container(
              key: const Key('nav.chats.dot'),
              width: DelveNavBar.dot,
              height: DelveNavBar.dot,
              decoration: BoxDecoration(
                color: context.delve.warnFg,
                shape: BoxShape.circle,
              ),
            ),
          ),
        ],
      );
    }
    final shape = BorderRadius.circular(DelveNavBar.capsuleRadius);
    const layerTop =
        DelveNavBar.capsuleInset; // the capsule's shape in the item
    return Semantics(
      button: true,
      selected: selected,
      inMutuallyExclusiveGroup: true,
      label: item.semantics ?? item.label,
      excludeSemantics: true,
      child: FocusableActionDetector(
        onShowFocusHighlight: onFocus,
        actions: {
          ActivateIntent: CallbackAction<ActivateIntent>(
            onInvoke: (_) {
              onTap();
              return null;
            },
          ),
        },
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTapDown: (_) => onPressed(true),
          onTapCancel: () => onPressed(false),
          onTapUp: (_) => onPressed(false),
          onTap: onTap,
          child: SizedBox(
            width: width,
            height: DelveNavBar.barHeight - 2 * DelveNavBar.border,
            child: Stack(
              children: [
                if (pressed || focused)
                  Positioned(
                    left: 0,
                    right: 0,
                    top: layerTop,
                    height: DelveNavBar.capsuleHeight,
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        color: pressed
                            ? cs.onSurface.withValues(
                                alpha: DelveTokens.statePressed,
                              )
                            : null,
                        borderRadius: shape,
                        border: focused
                            ? Border.all(
                                color: context.delve.signal,
                                width: DelveTokens.focusRing,
                              )
                            : null,
                      ),
                    ),
                  ),
                Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      icon,
                      const SizedBox(height: DelveNavBar.iconLabelGap),
                      Text(
                        item.label,
                        maxLines: 1,
                        softWrap: false,
                        overflow: TextOverflow.visible,
                        textScaler: textScaler,
                        style: context.text.labelSmall!.copyWith(
                          color: Color.lerp(
                            cs.onSurfaceVariant,
                            cs.onSurface,
                            a,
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
      ),
    );
  }
}
