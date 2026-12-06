import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/physics.dart';
import 'package:flutter/rendering.dart';

import '../../app/layout.dart';
import '../../app/router.dart';
import '../../haptics/haptics.dart';
import '../../l10n/app_localizations.dart';
import '../../terminal/ssh_link.dart';
import '../../terminal/terminal_service.dart';
import '../../terminal/terminal_tabs.dart';
import '../../theme/delve_theme.dart';
import '../desktop/desktop_row.dart';
import '../format.dart';
import 'delve_sheet.dart';
import 'page_scaffolds.dart';
import 'status_ui.dart';
import 'terminal_ui.dart';

/// 22a tab bar: one tab per tmux session (T3). Tap = switch; long press and
/// let go = the tab's menu; long press and drag = move it. [trailing]: `+`
/// and `⋯`, pinned right; the tabs scroll under a fade.
///
/// H3 (M6 · B “Tight”): a tab taken up lifts to 1.03 on the snappy spring
/// with `elevation-1` (`pickUp`), each tab it passes ticks (`segment` 0.5),
/// and it lands on the gentle curve, no bounce (`drop`, as it lands in its
/// new place). Reduced motion: no lift in size, the shadow stays.
///
/// N991: when another tab comes to the front, its underline glides there
/// from the one it left, on the snappy spring (the tabs' own lines wait
/// until it lands). Not when a tab is moved, closed or new to the bar's
/// left, and not with reduced motion: there the line is the tab's own at
/// once.
class TerminalTabBar extends StatefulWidget {
  const TerminalTabBar({
    super.key,
    required this.tabs,
    required this.active,
    this.onSelect,
    this.onMenu,
    this.onMove,
    this.trailing = const [],
  });

  final List<TerminalTab> tabs;
  final int active;
  final ValueChanged<int>? onSelect;

  /// Long press without a move: the tab's index and where it is on screen.
  final void Function(int index, Rect at)? onMenu;

  /// A drag: from an index to the final index. null: no reordering (the
  /// lock screen).
  final void Function(int from, int to)? onMove;
  final List<Widget> trailing;

  @override
  State<TerminalTabBar> createState() => _TerminalTabBarState();
}

class _TerminalTabBarState extends State<TerminalTabBar>
    with SingleTickerProviderStateMixin {
  /// Where each tab was built (not a GlobalKey: the drag shows the same
  /// widget in its proxy).
  final _places = <int, BuildContext>{};

  /// N991: each tab's box by its id, as it attaches (read as the glide
  /// paints – an element may be inactive by then, its box detached); the
  /// drag's proxy is a second box of the same tab.
  final _boxes = <int, Set<RenderBox>>{};

  /// N991: the underline's glide (0 → 1, snappy) from the tab [_glideFrom]
  /// (or, turned round in flight, from [_glideStart]) to [_glideTo]; the
  /// line it drew last ([_glideLast]), in the glide layer's coordinates.
  late final AnimationController _glide;
  int? _glideFrom;
  int? _glideTo;
  Rect? _glideStart;
  Rect? _glideLast;
  int? _dragFrom;
  Rect? _dragRect;

  /// The tabs' places as the drag began, where the finger went down, and
  /// the slot the dragged tab is over now (a tick at each change).
  List<Rect?> _starts = const [];
  double _downX = 0;
  int _slot = 0;

  /// The lift of a tab taken up (snappy) and its landing (gentle).
  static const double lift = 1.03;
  static const Duration _lifts = Duration(milliseconds: 250);
  static final Curve _up = SpringCurve(
    DelveMotion.snappy,
    _lifts.inMicroseconds / 1e6,
  );
  static final Curve _down = FlippedCurve(
    SpringCurve(DelveMotion.gentle, _lifts.inMicroseconds / 1e6),
  );

  @override
  void initState() {
    super.initState();
    _glide = AnimationController.unbounded(vsync: this)
      ..addStatusListener((s) {
        // landed: the tab's own line again
        if (s == AnimationStatus.completed && mounted) setState(() {});
      });
  }

  @override
  void dispose() {
    _glide.dispose();
    super.dispose();
  }

  bool get _gliding => _glide.isAnimating;

  @override
  void didUpdateWidget(TerminalTabBar old) {
    super.didUpdateWidget(old);
    int? idAt(List<TerminalTab> tabs, int i) =>
        i >= 0 && i < tabs.length ? tabs[i].id : null;
    final from = idAt(old.tabs, old.active);
    final to = idAt(widget.tabs, widget.active);
    // the same tab (moved, or nothing changed), or the one left is closed
    if (from == null || to == null || from == to) return;
    if (!widget.tabs.any((t) => t.id == from) ||
        _dragFrom != null ||
        MediaQuery.disableAnimationsOf(context)) {
      _glide.stop();
      return;
    }
    // turned round in flight: from where the line is now
    _glideStart = _gliding ? _glideLast : null;
    _glideFrom = from;
    _glideTo = to;
    _glide.value = 0;
    _glide.animateWith(
      SpringSimulation(DelveMotion.snappy, 0, 1, 0, snapToEnd: true),
    );
  }

  /// The underline of the tab [id] in [layer]'s coordinates; null if it is
  /// not laid out (scrolled out of the lazy list).
  Rect? _lineOf(int id, RenderBox layer) {
    final box = _boxes[id]?.where((b) => b.attached && b.hasSize).firstOrNull;
    if (box == null) return null;
    final at = layer.globalToLocal(box.localToGlobal(Offset.zero)) & box.size;
    return Rect.fromLTRB(
      at.left + _Tab.lineStart,
      at.bottom - DelveTokens.railWidth,
      at.right - _Tab.lineEnd,
      at.bottom,
    );
  }

  /// Where the gliding line is (read as it paints: the tabs are laid out by
  /// then, the list's scroll included); null: nothing to draw.
  Rect? _glideRect(RenderBox layer) {
    final to = _glideTo;
    if (!_gliding || to == null) return null;
    final end = _lineOf(to, layer);
    final from = _glideFrom;
    final start = _glideStart ?? (from == null ? null : _lineOf(from, layer));
    if (end == null) return null;
    final line = start == null ? end : Rect.lerp(start, end, _glide.value)!;
    _glideLast = line;
    return line;
  }

  Rect? _rectOf(int index) {
    final place = _places[widget.tabs[index].id];
    if (place == null || !place.mounted) return null;
    final box = place.findRenderObject();
    if (box is! RenderBox || !box.hasSize) return null;
    return box.localToGlobal(Offset.zero) & box.size;
  }

  void _started(int index) {
    // where the tab is before the drag takes it off the bar
    if (_gliding) setState(_glide.stop);
    _dragFrom = index;
    _dragRect = _rectOf(index);
    _starts = [for (var i = 0; i < widget.tabs.length; i++) _rectOf(i)];
    _slot = index;
    context.haptic(HapticRecipe.pickUp);
  }

  /// The finger moved while a tab is held: the slot it is over – a tab is
  /// passed when the dragged one's leading edge crosses its middle, as the
  /// list decides – ticks when it changes.
  void _dragged(PointerMoveEvent e) {
    final from = _dragFrom;
    final rect = _dragRect;
    if (from == null || rect == null) return;
    final dx = e.position.dx - _downX;
    var slot = from;
    for (var i = 0; i < _starts.length; i++) {
      final other = _starts[i];
      if (i == from || other == null) continue;
      if (i > from && rect.right + dx >= other.center.dx) slot++;
      if (i < from && rect.left + dx <= other.center.dx) slot--;
    }
    if (slot == _slot) return;
    _slot = slot;
    context.haptic(HapticRecipe.segment, strength: 0.5);
  }

  void _ended(int insert) {
    final from = _dragFrom;
    final rect = _dragRect;
    _dragFrom = null;
    _dragRect = null;
    _starts = const [];
    // let go where it was (the insert index counts the dragged tab, so one
    // more when it came back from the right): the menu, not a move
    if (from == null ||
        rect == null ||
        (insert != from && insert != from + 1)) {
      return;
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) widget.onMenu?.call(from, rect);
    });
  }

  @override
  Widget build(BuildContext context) {
    final cs = context.colors;
    final tabs = widget.tabs;
    _places.removeWhere((id, _) => !tabs.any((t) => t.id == id));

    Widget tab(int i) => Builder(
      builder: (place) {
        _places[tabs[i].id] = place;
        return _TabBox(
          id: tabs[i].id,
          boxes: _boxes,
          child: _Tab(
            tab: tabs[i],
            index: i,
            count: tabs.length,
            active: i == widget.active,
            // N991: while the line glides here, the tab's own waits
            underline: i == widget.active && !_gliding,
            onTap: widget.onSelect == null ? null : () => widget.onSelect!(i),
          ),
        );
      },
    );

    final onMove = widget.onMove;
    final list = onMove == null
        ? SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [for (var i = 0; i < tabs.length; i++) tab(i)],
            ),
          )
        : ReorderableListView.builder(
            key: const Key('terminal.tabs'),
            scrollDirection: Axis.horizontal,
            buildDefaultDragHandles: false,
            itemCount: tabs.length,
            onReorderStart: _started,
            onReorderEnd: _ended,
            // called as the tab lands in its new place
            onReorder: (from, to) {
              final at = to > from ? to - 1 : to;
              if (at != from) context.haptic(HapticRecipe.drop);
              onMove(from, at);
            },
            proxyDecorator: (child, _, animation) => _Lifted(
              animation: animation,
              child: Material(
                color: cs.surfaceContainerHighest,
                borderRadius: BorderRadius.circular(DelveTokens.rsm),
                child: child,
              ),
            ),
            itemBuilder: (context, i) => ReorderableDelayedDragStartListener(
              key: ValueKey(tabs[i].id),
              index: i,
              child: tab(i),
            ),
          );

    return SizedBox(
      height: DelveTokens.terminalTabBar,
      child: Row(
        children: [
          Expanded(
            child: Stack(
              children: [
                Positioned.fill(
                  // where a drag began and where it is (the slot's ticks)
                  child: Listener(
                    onPointerDown: (e) => _downX = e.position.dx,
                    onPointerMove: _dragged,
                    child: list,
                  ),
                ),
                // N991: the line that glides to the tab in front
                Positioned.fill(
                  child: IgnorePointer(
                    child: _GlideLayer(
                      key: const Key('terminal.tabs.glide'),
                      glide: _glide,
                      line: _glideRect,
                      color: context.delve.signal,
                    ),
                  ),
                ),
                Positioned(
                  top: 0,
                  bottom: 0,
                  right: 0,
                  width: DelveTokens.terminalTabFade,
                  child: IgnorePointer(
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          colors: [cs.surface.withAlpha(0), cs.surface],
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          ...widget.trailing,
        ],
      ),
    );
  }
}

/// A tab taken up: [animation] (the list's 0 → 1 as it lifts, back as it
/// drops) lifts it to [_TerminalTabBarState.lift] with `elevation-1` –
/// snappy up, gentle down; with reduced motion only the shadow.
class _Lifted extends StatelessWidget {
  const _Lifted({required this.animation, required this.child});

  final Animation<double> animation;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final reduced = MediaQuery.disableAnimationsOf(context);
    return AnimatedBuilder(
      animation: animation,
      builder: (context, child) {
        final t = animation.value;
        final a = animation.status.isForwardOrCompleted
            ? _TerminalTabBarState._up.transform(t)
            : _TerminalTabBarState._down.transform(t);
        final shadow = a.clamp(0.0, 1.0);
        return Transform.scale(
          scale: reduced ? 1 : 1 + (_TerminalTabBarState.lift - 1) * a,
          child: DecoratedBox(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(DelveTokens.rsm),
              boxShadow: [
                for (final s in DelveTokens.elevation1)
                  BoxShadow(
                    color: s.color.withValues(alpha: s.color.a * shadow),
                    blurRadius: s.blurRadius,
                    offset: s.offset,
                    spreadRadius: s.spreadRadius,
                  ),
              ],
            ),
            child: child,
          ),
        );
      },
      child: child,
    );
  }
}

/// N991: the layer the underline glides in, over the tabs: it paints where
/// [line] says (in its own coordinates) on each tick of [glide], and on
/// each rebuild (a glide stopped by a drag leaves nothing behind).
class _GlideLayer extends LeafRenderObjectWidget {
  const _GlideLayer({
    super.key,
    required this.glide,
    required this.line,
    required this.color,
  });

  final Animation<double> glide;
  final Rect? Function(RenderBox layer) line;
  final Color color;

  @override
  _RenderGlide createRenderObject(BuildContext context) =>
      _RenderGlide(glide, line, color);

  @override
  void updateRenderObject(BuildContext context, _RenderGlide box) {
    box
      ..glide = glide
      ..line = line
      ..color = color
      ..markNeedsPaint();
  }
}

class _RenderGlide extends RenderBox {
  _RenderGlide(this._glide, this.line, this.color);

  Animation<double> _glide;
  set glide(Animation<double> v) {
    if (identical(v, _glide)) return;
    if (attached) {
      _glide.removeListener(markNeedsPaint);
      v.addListener(markNeedsPaint);
    }
    _glide = v;
  }

  Rect? Function(RenderBox layer) line;
  Color color;

  @override
  bool get sizedByParent => true;

  @override
  Size computeDryLayout(BoxConstraints constraints) => constraints.biggest;

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    _glide.addListener(markNeedsPaint);
  }

  @override
  void detach() {
    _glide.removeListener(markNeedsPaint);
    super.detach();
  }

  @override
  bool hitTestSelf(Offset position) => false;

  @override
  void paint(PaintingContext context, Offset offset) {
    // read now: the tabs are laid out, the list's scroll included
    final r = line(this);
    if (r == null) return;
    context.canvas.drawRRect(
      RRect.fromRectAndRadius(r.shift(offset), const Radius.circular(1)),
      Paint()..color = color,
    );
  }
}

/// N991: a tab's box, which says where it is as it attaches and detaches
/// ([_TerminalTabBarState._boxes]).
class _TabBox extends SingleChildRenderObjectWidget {
  const _TabBox({required this.id, required this.boxes, required super.child});

  final int id;
  final Map<int, Set<RenderBox>> boxes;

  @override
  _RenderTabBox createRenderObject(BuildContext context) =>
      _RenderTabBox(id, boxes);

  @override
  void updateRenderObject(BuildContext context, _RenderTabBox box) =>
      box.id = id;
}

class _RenderTabBox extends RenderProxyBox {
  _RenderTabBox(this._id, this._boxes);

  final Map<int, Set<RenderBox>> _boxes;
  int _id;
  set id(int v) {
    if (v == _id) return;
    if (attached) _leave();
    _id = v;
    if (attached) _boxes.putIfAbsent(_id, () => {}).add(this);
  }

  void _leave() {
    final set = _boxes[_id];
    set?.remove(this);
    if (set != null && set.isEmpty) _boxes.remove(_id);
  }

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    _boxes.putIfAbsent(_id, () => {}).add(this);
  }

  @override
  void detach() {
    _leave();
    super.detach();
  }
}

class _Tab extends StatelessWidget {
  const _Tab({
    required this.tab,
    required this.index,
    required this.count,
    required this.active,
    required this.underline,
    this.onTap,
  });

  final TerminalTab tab;
  final int index;
  final int count;
  final bool active;

  /// Its signal line under it (the tab in front; not while the line glides
  /// to it – N991).
  final bool underline;
  final VoidCallback? onTap;

  /// The underline's insets from the tab's start and end.
  static const double lineStart = 10;
  static const double lineEnd = 12;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final cs = context.colors;
    final phase = tab.connection.phase;
    return Semantics(
      selected: active,
      button: onTap != null,
      label: l.termTabSemantics(
        tab.session,
        index + 1,
        count,
        connectionWord(l, phase),
      ),
      excludeSemantics: true,
      child: InkWell(
        onTap: onTap,
        child: Container(
          key: ValueKey('terminal.tab.${tab.session}'),
          height: DelveTokens.terminalTabBar,
          constraints: const BoxConstraints(
            minWidth: DelveTokens.terminalTabMinWidth,
          ),
          child: Stack(
            alignment: AlignmentDirectional.centerStart,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 0, 14, 0),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    ConnectionDot(phase: phase),
                    const SizedBox(width: 7),
                    Text(
                      tab.session,
                      style: DelveText.mono.copyWith(
                        color: active ? cs.onSurface : cs.onSurfaceVariant,
                        fontWeight: active ? FontWeight.w500 : FontWeight.w400,
                      ),
                    ),
                  ],
                ),
              ),
              if (underline)
                Positioned(
                  key: const Key('terminal.tab.underline'),
                  left: lineStart,
                  right: lineEnd,
                  bottom: 0,
                  height: DelveTokens.railWidth,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: context.delve.signal,
                      borderRadius: BorderRadius.circular(1),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// The tab's long-press tooltip (design 22): name · state · columns × rows.
String tabTooltip(AppLocalizations l, TerminalTab tab) {
  final c = tab.connection;
  final t = c.terminal;
  return l.termTabTooltip(
    tab.session,
    connectionWord(l, c.phase),
    t.viewWidth,
    t.viewHeight,
  );
}

/// The tab's menu under it: the tooltip line, Rename, Close tab, Kill
/// session… (design 22). In the desktop layout the desktop's context menu
/// (27W-14d) with the same three (L2d3, N533).
Future<void> showTabMenu(
  BuildContext context, {
  required TerminalService service,
  required TerminalTab tab,
  required Rect at,
}) async {
  final l = AppLocalizations.of(context);
  final d = context.delve;
  if (DesktopLayout.of(context)) {
    void run(String choice) =>
        unawaited(_tabChoice(context, service, tab, choice));
    await showDesktopMenu(context, at.bottomLeft, [
      DesktopMenuItem(
        key: const Key('terminal.tabMenu.rename'),
        icon: DelveIcons.rename,
        label: l.termTabRename,
        onSelected: () => run('rename'),
      ),
      DesktopMenuItem(
        key: const Key('terminal.tabMenu.close'),
        icon: DelveIcons.tabClose,
        label: l.termTabClose,
        onSelected: () => run('close'),
      ),
      DesktopMenuItem(
        key: const Key('terminal.tabMenu.kill'),
        icon: DelveIcons.kill,
        label: l.termTabKill,
        destructive: true,
        onSelected: () => run('kill'),
      ),
    ]);
    return;
  }
  final overlay = Overlay.of(context).context.findRenderObject()! as RenderBox;
  final choice = await showMenu<String>(
    context: context,
    position: RelativeRect.fromRect(
      Rect.fromLTWH(at.left, at.bottom, at.width, 0),
      Offset.zero & overlay.size,
    ),
    items: [
      PopupMenuItem(
        enabled: false,
        height: DelveTokens.terminalStateLine,
        child: Text(
          tabTooltip(l, tab),
          style: DelveText.monoSmall.copyWith(color: d.textMuted),
        ),
      ),
      const PopupMenuDivider(),
      PopupMenuItem(
        key: const Key('terminal.tabMenu.rename'),
        value: 'rename',
        child: _MenuRow(icon: DelveIcons.rename, text: l.termTabRename),
      ),
      PopupMenuItem(
        key: const Key('terminal.tabMenu.close'),
        value: 'close',
        child: _MenuRow(icon: DelveIcons.tabClose, text: l.termTabClose),
      ),
      PopupMenuItem(
        key: const Key('terminal.tabMenu.kill'),
        value: 'kill',
        child: _MenuRow(
          icon: DelveIcons.kill,
          text: l.termTabKill,
          color: d.alertFg,
        ),
      ),
    ],
  );
  if (choice == null || !context.mounted) return;
  await _tabChoice(context, service, tab, choice);
}

/// What the tab's menu does.
Future<void> _tabChoice(
  BuildContext context,
  TerminalService service,
  TerminalTab tab,
  String choice,
) async {
  switch (choice) {
    case 'rename':
      final name = await askSessionName(context, tab.session);
      if (name == null || !context.mounted) return;
      await _tmux(context, () => service.renameSession(tab.session, name));
    case 'close':
      await service.closeTab(tab);
    case 'kill':
      final yes = await confirmKillSession(context, tab.session);
      if (!yes || !context.mounted) return;
      await _tmux(context, () => service.killSession(tab.session));
  }
}

/// Runs a tmux command; a failure shows in a snackbar.
Future<void> _tmux(BuildContext context, Future<void> Function() run) async {
  final l = AppLocalizations.of(context);
  final messenger = ScaffoldMessenger.of(context);
  try {
    await run();
  } on Object catch (e) {
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(tmuxProblemText(l, e))));
  }
}

/// What went wrong with a tmux command or the session list, for the user.
String tmuxProblemText(AppLocalizations l, Object e) => switch (e) {
  TmuxCommandFailed(:final detail) => l.termTmuxFailed(detail),
  SshFailure(:final detail) => l.termSessionsFailed(detail),
  _ => l.termSessionsFailed('$e'),
};

class _MenuRow extends StatelessWidget {
  const _MenuRow({required this.icon, required this.text, this.color});

  final IconData icon;
  final String text;
  final Color? color;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      SymbolIcon(
        icon,
        size: DelveTokens.iconMd,
        color: color ?? context.colors.onSurfaceVariant,
      ),
      const SizedBox(width: DelveTokens.space3),
      Flexible(
        child: Text(text, style: TextStyle(color: color)),
      ),
    ],
  );
}

/// A new name for a session: null when cancelled. Only names tmux keeps as
/// they are ([cleanSessionName]).
Future<String?> askSessionName(BuildContext context, String current) =>
    showDialog<String>(
      context: context,
      builder: (_) => _RenameDialog(current: current),
    );

class _RenameDialog extends StatefulWidget {
  const _RenameDialog({required this.current});

  final String current;

  @override
  State<_RenameDialog> createState() => _RenameDialogState();
}

class _RenameDialogState extends State<_RenameDialog> {
  late final _field = TextEditingController(text: widget.current)
    ..selection = TextSelection(
      baseOffset: 0,
      extentOffset: widget.current.length,
    );

  @override
  void dispose() {
    _field.dispose();
    super.dispose();
  }

  /// Read when pressed, not when built (T2a: a closure built with the old
  /// text sent the old value).
  void _save() {
    final name = cleanSessionName(_field.text);
    if (name == null || name == widget.current) return;
    Navigator.of(context).pop(name);
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final text = _field.text;
    final name = cleanSessionName(text);
    final bad = text.trim().isNotEmpty && name == null;
    return AlertDialog(
      key: const Key('terminal.rename.dialog'),
      title: Text(l.termRenameTitle),
      content: TextField(
        key: const Key('terminal.rename.field'),
        controller: _field,
        autofocus: true,
        autocorrect: false,
        style: DelveText.mono,
        decoration: InputDecoration(
          labelText: l.termRenameLabel,
          helperText: bad ? null : l.termRenameHint,
          errorText: bad ? l.termRenameInvalid : null,
        ),
        onChanged: (_) => setState(() {}),
        onSubmitted: (_) => _save(),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(l.cancel),
        ),
        FilledButton(
          key: const Key('terminal.rename.save'),
          onPressed: name == null || name == widget.current ? null : _save,
          child: Text(l.termRenameSave),
        ),
      ],
    );
  }
}

/// 22g2: what a kill ends; true = kill.
Future<bool> confirmKillSession(BuildContext context, String name) async {
  final l = AppLocalizations.of(context);
  final d = context.delve;
  final yes = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      key: const Key('terminal.kill.dialog'),
      title: Text(l.termKillTitle(name)),
      content: Text(l.termKillBody),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(false),
          child: Text(l.cancel),
        ),
        FilledButton(
          key: const Key('terminal.kill.confirm'),
          style: FilledButton.styleFrom(
            backgroundColor: d.alertFg,
            foregroundColor: context.colors.surface,
          ),
          onPressed: () => Navigator.of(context).pop(true),
          child: Text(l.termKill),
        ),
      ],
    ),
  );
  return yes ?? false;
}

/// 22g1: the tmux sessions on the desktop. [onSettings]: the gear (the
/// sheet closes first).
Future<void> showTerminalSessions(
  BuildContext context, {
  required TerminalService service,
  required VoidCallback onSettings,
}) => showDelveSheet<void>(
  context: context,
  // over the floating bar (opened from the Terminal tab)
  useRootNavigator: true,
  isScrollControlled: true,
  useSafeArea: true,
  builder: (_) =>
      TerminalSessionsSheet(service: service, onSettings: onSettings),
);

class TerminalSessionsSheet extends StatefulWidget {
  const TerminalSessionsSheet({
    super.key,
    required this.service,
    required this.onSettings,
  });

  final TerminalService service;
  final VoidCallback onSettings;

  @override
  State<TerminalSessionsSheet> createState() => _TerminalSessionsSheetState();
}

class _TerminalSessionsSheetState extends State<TerminalSessionsSheet> {
  List<TmuxSession>? _sessions;
  Object? _problem;
  bool _loading = true;

  TerminalService get _service => widget.service;

  @override
  void initState() {
    super.initState();
    unawaited(_load());
  }

  /// [keepProblem]: after a failed command, its message stays.
  Future<void> _load({bool keepProblem = false}) async {
    if (!_loading) setState(() => _loading = true);
    try {
      final list = await _service.listSessions();
      if (!mounted) return;
      setState(() {
        _sessions = list;
        _loading = false;
        if (!keepProblem) _problem = null;
      });
    } on Object catch (e) {
      if (!mounted) return;
      setState(() {
        _problem = e;
        _loading = false;
      });
    }
  }

  /// A tmux command, then the list again; a failure shows above the list.
  Future<void> _act(Future<void> Function() run) async {
    setState(() => _problem = null);
    try {
      await run();
    } on Object catch (e) {
      if (mounted) setState(() => _problem = e);
    }
    if (mounted) await _load(keepProblem: true);
  }

  void _open(TmuxSession s) {
    _service.openSession(s);
    Navigator.of(context).pop();
  }

  void _new() {
    unawaited(_service.newTab());
    Navigator.of(context).pop();
  }

  Future<void> _rename(TmuxSession s) async {
    final name = await askSessionName(context, s.name);
    if (name == null || !mounted) return;
    await _act(() => _service.renameSession(s.name, name));
  }

  Future<void> _kill(TmuxSession s) async {
    if (!await confirmKillSession(context, s.name) || !mounted) return;
    await _act(() => _service.killSession(s.name));
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final d = context.delve;
    final host = _service.config.host.split('.').first;
    return ListenableBuilder(
      listenable: Listenable.merge([
        _service,
        for (final t in _service.tabs) t.connection,
      ]),
      builder: (context, _) {
        final sessions = _sessions;
        final open = sessions == null
            ? 0
            : sessions.where((s) => _tabOf(s.name) != null).length;
        return Column(
          key: const Key('terminal.sessions'),
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(
                DelveTokens.space5,
                DelveTokens.space2,
                DelveTokens.space2,
                DelveTokens.space2,
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          l.termSessionsTitle(host),
                          style: context.text.titleLarge,
                        ),
                        if (sessions != null)
                          Text(
                            l.termSessionsSummary(sessions.length, open),
                            style: context.text.labelMedium!.copyWith(
                              color: d.textMuted,
                            ),
                          ),
                      ],
                    ),
                  ),
                  IconButton(
                    key: const Key('terminal.sessions.settings'),
                    tooltip: l.termMenuSettings,
                    icon: const SymbolIcon(DelveIcons.settings),
                    onPressed: () {
                      Navigator.of(context).pop();
                      widget.onSettings();
                    },
                  ),
                ],
              ),
            ),
            if (_loading)
              const LinearProgressIndicator(minHeight: 2)
            else
              const SizedBox(height: 2),
            Flexible(
              child: ListView(
                shrinkWrap: true,
                padding: const EdgeInsets.only(bottom: DelveTokens.space4),
                children: [
                  _NewSessionRow(onTap: _new),
                  if (_problem case final p?)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(
                        DelveTokens.space4,
                        DelveTokens.space2,
                        DelveTokens.space4,
                        DelveTokens.space2,
                      ),
                      child: StatusBanner(
                        key: const Key('terminal.sessions.problem'),
                        kind: StatusKind.alert,
                        icon: DelveIcons.warning,
                        text: tmuxProblemText(l, p),
                        actionLabel: l.retry,
                        onAction: () => unawaited(_load()),
                      ),
                    ),
                  if (sessions != null && sessions.isEmpty)
                    const _NoSessions()
                  else if (sessions != null)
                    for (final s in sessions)
                      _SessionRow(
                        session: s,
                        status: _status(l, s),
                        open: _tabOf(s.name) != null,
                        onOpen: () => _open(s),
                        onRename: () => unawaited(_rename(s)),
                        onKill: () => unawaited(_kill(s)),
                      ),
                ],
              ),
            ),
          ],
        );
      },
    );
  }

  TerminalTab? _tabOf(String name) {
    for (final t in _service.tabs) {
      if (t.session == name) return t;
    }
    return null;
  }

  String _status(AppLocalizations l, TmuxSession s) =>
      tmuxSessionStatus(l, _service, s);
}

/// Attached here (a live tab) and/or on the desktop (the other clients).
String tmuxSessionStatus(
  AppLocalizations l,
  TerminalService service,
  TmuxSession s,
) {
  final here = service.tabs
      .where((t) => t.session == s.name && t.connection.live)
      .length;
  final elsewhere = s.attached - here > 0;
  return switch ((here > 0, elsewhere)) {
    (true, true) => l.termSessionAttachedBoth,
    (true, false) => l.termSessionAttachedHere,
    (false, true) => l.termSessionAttachedDesktop,
    (false, false) => l.termSessionDetached,
  };
}

/// The desktop's list column of the Terminal area (27W-12): New session
/// first, then the machine's tmux sessions as 52 px rows – the one in front
/// selected, a tag on those open in a tab; a click opens (or brings
/// forward) its tab, right-click has Rename and Kill. The list is read
/// again when the tabs change and from the header's refresh.
class TerminalSessionsPane extends StatefulWidget {
  const TerminalSessionsPane({super.key, required this.service});

  final TerminalService service;

  @override
  State<TerminalSessionsPane> createState() => _TerminalSessionsPaneState();
}

class _TerminalSessionsPaneState extends State<TerminalSessionsPane> {
  List<TmuxSession>? _sessions;
  Object? _problem;
  bool _loading = false;

  /// The tabs' sessions the list was read for.
  String _seen = '';

  TerminalService get _service => widget.service;

  @override
  void initState() {
    super.initState();
    _service.addListener(_changed);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _changed();
    });
  }

  @override
  void dispose() {
    _service.removeListener(_changed);
    super.dispose();
  }

  /// A tab opened, closed or renamed: the list again (not on every redraw
  /// of a connection).
  void _changed() {
    if (!_service.ready) return;
    final now = [for (final t in _service.tabs) t.session].join('\u0000');
    if (now == _seen && _sessions != null) {
      setState(() {}); // the selection follows the tab in front
      return;
    }
    _seen = now;
    unawaited(_load());
  }

  Future<void> _load({bool keepProblem = false}) async {
    if (_loading) return;
    setState(() => _loading = true);
    try {
      final list = await _service.listSessions();
      if (!mounted) return;
      setState(() {
        _sessions = list;
        _loading = false;
        if (!keepProblem) _problem = null;
      });
    } on Object catch (e) {
      if (!mounted) return;
      setState(() {
        _problem = e;
        _loading = false;
      });
    }
  }

  Future<void> _act(Future<void> Function() run) async {
    setState(() => _problem = null);
    try {
      await run();
    } on Object catch (e) {
      if (mounted) setState(() => _problem = e);
    }
    if (mounted) await _load(keepProblem: true);
  }

  Future<void> _rename(TmuxSession s) async {
    final name = await askSessionName(context, s.name);
    if (name == null || !mounted) return;
    await _act(() => _service.renameSession(s.name, name));
  }

  Future<void> _kill(TmuxSession s) async {
    if (!await confirmKillSession(context, s.name) || !mounted) return;
    await _act(() => _service.killSession(s.name));
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final cs = context.colors;
    final d = context.delve;
    final sessions = _sessions;
    final front = _service.current?.session;
    final open = {for (final t in _service.tabs) t.session};
    return TopLevelPage(
      key: const Key('terminal.sessionsPane'),
      title: l.navTerminal,
      background: cs.surfaceContainerLow,
      actions: [
        IconButton(
          key: const Key('terminal.sessions.refresh'),
          tooltip: l.desktopRefresh,
          onPressed: () => unawaited(_load()),
          icon: const SymbolIcon(
            DelveIcons.refresh,
            size: DelveDesktop.iconButtonIcon,
          ),
        ),
        IconButton(
          key: const Key('terminal.sessions.settings'),
          tooltip: l.termMenuSettings,
          onPressed: () => context.open(Routes.terminalSettings),
          icon: const SymbolIcon(
            DelveIcons.settings,
            size: DelveDesktop.iconButtonIcon,
          ),
        ),
      ],
      child: ListView(
        padding: const EdgeInsets.only(bottom: DelveTokens.space4),
        children: [
          if (_loading)
            const LinearProgressIndicator(minHeight: 2)
          else
            const SizedBox(height: 2),
          DesktopRowFrame(
            key: const Key('terminal.sessions.new'),
            onTap: () => unawaited(_service.newTab()),
            child: Row(
              children: [
                SymbolIcon(
                  DelveIcons.add,
                  size: 16,
                  color: context.delve.signal,
                ),
                const SizedBox(width: 9),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        l.termSessionsNew,
                        style: DelveDesktopText.rowTitle.copyWith(
                          color: context.delve.signal,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        l.termSessionsNewSub,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: DelveDesktopText.rowSecondary.copyWith(
                          color: d.textMuted,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          if (_problem case final p?)
            Padding(
              padding: const EdgeInsets.fromLTRB(10, 8, 10, 8),
              child: StatusBanner(
                key: const Key('terminal.sessions.problem'),
                kind: StatusKind.alert,
                icon: DelveIcons.warning,
                text: tmuxProblemText(l, p),
                actionLabel: l.retry,
                onAction: () => unawaited(_load()),
              ),
            ),
          if (sessions != null && sessions.isEmpty)
            const _NoSessions()
          else if (sessions != null)
            for (final s in sessions)
              DesktopRowFrame(
                key: ValueKey('terminal.session.${s.name}'),
                selected: s.name == front,
                onTap: () => _service.openSession(s),
                menu: [
                  DesktopMenuItem(
                    key: const Key('terminal.sessionMenu.rename'),
                    icon: DelveIcons.rename,
                    label: l.termTabRename,
                    onSelected: () => unawaited(_rename(s)),
                  ),
                  DesktopMenuItem(
                    key: const Key('terminal.sessionMenu.kill'),
                    icon: DelveIcons.kill,
                    label: l.termKill,
                    destructive: true,
                    onSelected: () => unawaited(_kill(s)),
                  ),
                ],
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Padding(
                      padding: const EdgeInsets.only(top: 1),
                      child: SymbolIcon(
                        open.contains(s.name)
                            ? DelveIcons.tab
                            : DelveIcons.terminal,
                        size: 16,
                        color: s.name == front
                            ? cs.onSurface
                            : cs.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(width: 9),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Text(
                            s.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: DelveText.mono.copyWith(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w600,
                              color: cs.onSurface,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            [
                              tmuxSessionStatus(l, _service, s),
                              l.termSessionWindows(s.windows),
                            ].join(' · '),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: DelveDesktopText.rowSecondary.copyWith(
                              color: cs.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
        ],
      ),
    );
  }
}

class _NewSessionRow extends StatelessWidget {
  const _NewSessionRow({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final cs = context.colors;
    return InkWell(
      key: const Key('terminal.sessions.new'),
      onTap: onTap,
      child: ConstrainedBox(
        constraints: const BoxConstraints(
          minHeight: DelveTokens.terminalSessionRow,
        ),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 8, 16, 8),
          child: Row(
            children: [
              SymbolIcon(DelveIcons.add, color: context.delve.signal),
              const SizedBox(width: DelveTokens.space5),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(l.termSessionsNew, style: context.text.titleSmall),
                    Text(
                      l.termSessionsNewSub,
                      style: context.text.bodySmall!.copyWith(
                        color: cs.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SessionRow extends StatelessWidget {
  const _SessionRow({
    required this.session,
    required this.status,
    required this.open,
    required this.onOpen,
    required this.onRename,
    required this.onKill,
  });

  final TmuxSession session;
  final String status;

  /// A tab shows it here.
  final bool open;
  final VoidCallback onOpen;
  final VoidCallback onRename;
  final VoidCallback onKill;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final cs = context.colors;
    final d = context.delve;
    final s = session;
    final created = s.created;
    final meta = created == null
        ? l.termSessionWindows(s.windows)
        : l.termSessionMeta(
            s.windows,
            agoText(DateTime.now().difference(created)),
          );
    return InkWell(
      key: ValueKey('terminal.session.${s.name}'),
      onTap: onOpen,
      child: ConstrainedBox(
        constraints: const BoxConstraints(
          minHeight: DelveTokens.terminalSessionRow,
        ),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 8, 4, 8),
          child: Row(
            children: [
              SymbolIcon(
                open ? DelveIcons.tab : DelveIcons.terminal,
                color: cs.onSurfaceVariant,
              ),
              const SizedBox(width: DelveTokens.space5),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Wrap(
                      spacing: DelveTokens.space2,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Text(
                          s.name,
                          style: DelveText.mono.copyWith(
                            fontSize: 14,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                        if (open)
                          _TabTag(
                            key: ValueKey('terminal.session.${s.name}.tag'),
                          ),
                      ],
                    ),
                    Text(
                      status,
                      style: context.text.bodySmall!.copyWith(
                        color: cs.onSurfaceVariant,
                      ),
                    ),
                    Text(
                      meta,
                      style: context.text.bodySmall!.copyWith(
                        color: d.textMuted,
                      ),
                    ),
                  ],
                ),
              ),
              if (!open)
                TextButton(
                  key: ValueKey('terminal.session.${s.name}.open'),
                  onPressed: onOpen,
                  child: Text(l.termSessionOpen),
                ),
              PopupMenuButton<String>(
                key: ValueKey('terminal.session.${s.name}.menu'),
                icon: const SymbolIcon(DelveIcons.moreVert),
                onSelected: (v) {
                  switch (v) {
                    case 'open':
                      onOpen();
                    case 'rename':
                      onRename();
                    default:
                      onKill();
                  }
                },
                itemBuilder: (_) => [
                  if (!open)
                    PopupMenuItem(
                      value: 'open',
                      child: _MenuRow(
                        icon: DelveIcons.tab,
                        text: l.termSessionOpen,
                      ),
                    ),
                  PopupMenuItem(
                    key: const Key('terminal.sessionMenu.rename'),
                    value: 'rename',
                    child: _MenuRow(
                      icon: DelveIcons.rename,
                      text: l.termTabRename,
                    ),
                  ),
                  PopupMenuItem(
                    key: const Key('terminal.sessionMenu.kill'),
                    value: 'kill',
                    child: _MenuRow(
                      icon: DelveIcons.kill,
                      text: l.termTabKill,
                      color: d.alertFg,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// The “tab” tag next to a session open here.
class _TabTag extends StatelessWidget {
  const _TabTag({super.key});

  @override
  Widget build(BuildContext context) {
    final cs = context.colors;
    return Container(
      height: 20,
      padding: const EdgeInsets.symmetric(horizontal: 6),
      decoration: BoxDecoration(
        color: cs.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(DelveTokens.rxs),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          SymbolIcon(DelveIcons.check, size: 14, color: cs.onSurfaceVariant),
          const SizedBox(width: 4),
          Text(
            AppLocalizations.of(context).termSessionTag,
            style: context.text.labelSmall!.copyWith(
              color: cs.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }
}

class _NoSessions extends StatelessWidget {
  const _NoSessions();

  @override
  Widget build(BuildContext context) {
    final d = context.delve;
    return Padding(
      key: const Key('terminal.sessions.empty'),
      padding: const EdgeInsets.all(DelveTokens.space6),
      child: Column(
        children: [
          SymbolIcon(DelveIcons.terminal, size: 40, color: d.textMuted),
          const SizedBox(height: DelveTokens.space3),
          Text(
            AppLocalizations.of(context).termSessionsEmpty,
            textAlign: TextAlign.center,
            style: context.text.bodyMedium!.copyWith(
              color: context.colors.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }
}
