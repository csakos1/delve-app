import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:xterm/xterm.dart';

import '../../app/layout.dart';
import '../../app/platform.dart';
import '../../app/router.dart';
import '../../haptics/haptics.dart';
import '../../haptics/probe.dart';
import '../../l10n/app_localizations.dart';
import '../../share/share_channel.dart';
import '../../terminal/secrets.dart';
import '../../terminal/terminal_connection.dart';
import '../../terminal/terminal_lock.dart';
import '../../terminal/terminal_providers.dart';
import '../../terminal/terminal_service.dart';
import '../../terminal/terminal_tabs.dart';
import '../../terminal/terminal_theme.dart';
import '../../terminal/terminal_trace.dart';
import '../../theme/delve_theme.dart';
import '../desktop/dock.dart';
import '../desktop/pane_focus.dart';
import '../shell/nav_bar.dart' show NavBarInsets;
import '../widgets/page_scaffolds.dart';
import '../widgets/status_ui.dart';
import '../widgets/terminal_scroll.dart';
import '../widgets/terminal_selection.dart';
import '../widgets/terminal_tabs_ui.dart';
import '../widgets/terminal_ui.dart';

/// 22 Terminal tab: setup (22d/22e), the tabs – each a tmux session – with
/// the state line (22a, 22c), the sessions sheet (22g), the biometric lock
/// (22f). [dock]: the desktop's dock panel (27W-2i, L2c4b) – the same tabs
/// under another area's content: a 34 px tab row, the terminal at 12.5,
/// no autofocus (it takes the focus on Ctrl+` or a click), and setup or
/// the lock only as a line that leads to the Terminal area.
class TerminalScreen extends ConsumerStatefulWidget {
  const TerminalScreen({super.key, this.dock = false});

  final bool dock;

  @override
  ConsumerState<TerminalScreen> createState() => _TerminalScreenState();
}

class _TerminalScreenState extends ConsumerState<TerminalScreen>
    with WidgetsBindingObserver {
  late final TerminalService _service = ref.read(terminalServiceProvider);
  final _focus = FocusNode(debugLabel: 'terminal');
  final _bodyKey = GlobalKey(debugLabel: 'terminal.body');

  /// Each tab's view: a fresh [TerminalView] (and its scroll position) per
  /// tab, kept while the tab is open.
  final _views = <int, _TabView>{};

  _TabView _viewOf(TerminalTab tab) => _views.putIfAbsent(tab.id, _TabView.new);

  /// The tab in front and its view (null: no tab open).
  TerminalConnection? get _conn => _service.current?.connection;
  _TabView? get _front {
    final t = _service.current;
    return t == null ? null : _viewOf(t);
  }

  /// Space between the terminal body's bottom and the screen's bottom (the
  /// bottom navigation): the keyboard overlaps the body only by the rest.
  double _gap = 0;

  /// The keyboard overlap the terminal is laid out for. The keyboard slides
  /// in over ~250 ms and the inset changes every frame; following it would
  /// resize the pty every frame (T1), waiting for the end left the rows
  /// lagging ~0.7 s behind (T2a). So the layout jumps to where the keyboard
  /// will end, at its first frame: 0 when it starts to close, the height it
  /// had last time when it starts to open. A height not seen before is
  /// taken when the inset stops changing.
  double _layout = 0;
  double _live = 0;
  Timer? _settle;

  /// Leaving the app closes the keyboard, coming back opens it again: two
  /// resizes and two tmux redraws for nothing, each a visible jump (T2a
  /// phone test). While the app is away the layout stays as it was; on
  /// return it waits (up to [_thawAfter]) for the keyboard to come back.
  bool _frozen = false;
  Timer? _thaw;
  static const _thawAfter = Duration(milliseconds: 800);

  bool _visible = true;
  bool _imeUp = false;
  bool _restoreIme = false;
  bool _promptLock = true;
  bool _unlocking = false;
  String? _unlockProblem;

  /// Where the long press that started the selection went down.
  Offset? _pressAt;

  /// The dock's controller (only in the dock).
  DockController? _dock;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    unawaited(_service.start());
    if (widget.dock) {
      final dock = ref.read(dockProvider.notifier);
      _dock = dock;
      dock.focusRequests.addListener(_dockFocus);
      // opened by Ctrl+` (or dock_to_bottom): the focus comes in now
      if (dock.takeFocusRequest()) {
        WidgetsBinding.instance.addPostFrameCallback((_) => _showKeyboard());
      }
    }
  }

  void _dockFocus() {
    if (_dock?.takeFocusRequest() ?? false) _showKeyboard();
  }

  /// In the dock, Shift+Esc gives the focus back to the pane above (the
  /// dock stays open); Esc itself is the terminal's (vim, less).
  KeyEventResult _dockKey(FocusNode node, KeyEvent event) {
    if (event is KeyDownEvent &&
        event.logicalKey == LogicalKeyboardKey.escape &&
        HardwareKeyboard.instance.isShiftPressed) {
      _dock?.returnFocus();
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  /// The tab in front and nothing pushed over it – listened to, not depended
  /// on (H5a-4): a page pushed over the Terminal no longer rebuilds it; it
  /// rebuilds as it comes back in sight (the lock's prompt).
  ValueListenable<TickerModeData>? _mode;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final mode = TickerMode.getValuesNotifier(context);
    if (mode != _mode) {
      _mode?.removeListener(_visibilityChanged);
      _mode = mode..addListener(_visibilityChanged);
      _visibilityChanged();
    }
  }

  void _visibilityChanged() {
    if (!mounted) return;
    final visible = _mode?.value.enabled ?? true;
    if (visible == _visible) return;
    _visible = visible;
    if (visible) setState(() => _promptLock = true);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    terminalTrace.add('app', state.name);
    switch (state) {
      case AppLifecycleState.resumed:
        _service.setForeground(foreground: true);
        if (!mounted) return;
        setState(() => _promptLock = true);
        final restore = _restoreIme && _visible;
        if (restore) {
          WidgetsBinding.instance.addPostFrameCallback((_) => _showKeyboard());
        }
        _restoreIme = false;
        _thaw?.cancel();
        _thaw = Timer(restore ? _thawAfter : Duration.zero, _unfreeze);
      case AppLifecycleState.inactive:
        _restoreIme = _restoreIme || _imeUp;
        _freeze();
      case AppLifecycleState.hidden || AppLifecycleState.paused:
        _freeze();
        _service.setForeground(foreground: false);
        final copied = _copied;
        _copied = null;
        if (copied != null &&
            DateTime.now().difference(_copiedAt) < _copiedFor) {
          unawaited(
            Future<void>.delayed(
              _inputCloses,
              () => Clipboard.setData(ClipboardData(text: copied)),
            ),
          );
        }
      case AppLifecycleState.detached:
        break;
    }
  }

  @override
  void dispose() {
    _mode?.removeListener(_visibilityChanged);
    _dock?.focusRequests.removeListener(_dockFocus);
    WidgetsBinding.instance.removeObserver(this);
    _chipTimer?.cancel();
    _settle?.cancel();
    _thaw?.cancel();
    _focus.dispose();
    for (final v in _views.values) {
      v.dispose();
    }
    super.dispose();
  }

  /// The iPad: touched, with the on-screen keyboard (I1c, 2457).
  bool get _touchPad =>
      ref.read(platformCapsProvider).kind == DeviceKind.tablet;

  void _showKeyboard() {
    if (!mounted) return;
    _focus.requestFocus();
    _front?.viewKey.currentState?.requestKeyboard();
  }

  /// I1 (iOS): the extra keys' keyboard-down key – the input closes, the
  /// focus stays; a tap on the terminal opens the keyboard again.
  void _hideKeyboard() {
    context.haptic(HapticRecipe.keypress);
    _front?.viewKey.currentState?.closeKeyboard();
  }

  /// Another tab to the front; the keyboard stays as it was.
  void _select(int index) {
    final ime = _imeUp;
    // H3: a tab comes to the front
    if (index != _service.activeIndex) context.haptic(HapticRecipe.segment);
    _service.select(index);
    if (ime) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _showKeyboard());
    }
  }

  /// `+`: a new app session in a new tab.
  void _newTab() {
    final ime = _imeUp;
    unawaited(
      _service.newTab().then((_) {
        if (ime) {
          WidgetsBinding.instance.addPostFrameCallback((_) => _showKeyboard());
        }
      }),
    );
  }

  void _sessions() {
    final router = GoRouter.of(context);
    if (DesktopLayout.of(context)) {
      // the desktop has no sheet: the sessions are the Terminal area's
      // list column (L2d3)
      if (widget.dock) {
        router.go(Routes.terminal);
      } else {
        PaneFocus.focus(PaneRole.list);
      }
      return;
    }
    unawaited(
      showTerminalSessions(
        context,
        service: _service,
        onSettings: () => unawaited(router.push(Routes.terminalSettings)),
      ),
    );
  }

  /// Views of closed tabs go.
  void _prune() {
    final open = {for (final t in _service.tabs) t.id};
    final gone = _views.keys.where((id) => !open.contains(id)).toList();
    for (final id in gone) {
      _views.remove(id)!.dispose();
    }
  }

  /// The pinch chip (design 22-0): the size and the new columns × rows,
  /// for a second after the last step.
  bool _chip = false;
  Timer? _chipTimer;

  void _pinchFont(double size) {
    unawaited(_service.setFontSize(size));
    // H3: a step of the size, lighter than a segment
    context.haptic(HapticRecipe.segment, strength: 0.5);
    _chipTimer?.cancel();
    setState(() => _chip = true);
    _chipTimer = Timer(DelveTokens.pinchChip, () {
      if (mounted) setState(() => _chip = false);
    });
    // the columns and rows are known after the next layout
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) setState(() {});
    });
  }

  /// A tap on the terminal: ends a selection; otherwise a click for tmux
  /// (pane focus, a program that wants the mouse) and the keyboard.
  void _tap(Offset global) {
    final c = _conn;
    if (c == null) return;
    if (c.hasSelection) {
      c.clearSelection();
      return;
    }
    final view = _front?.viewKey.currentState;
    if (view != null) {
      final render = view.renderTerminal;
      final at = render.globalToLocal(global);
      render
        ..mouseEvent(
          TerminalMouseButton.left,
          TerminalMouseButtonState.down,
          at,
        )
        ..mouseEvent(TerminalMouseButton.left, TerminalMouseButtonState.up, at);
    }
    _showKeyboard();
  }

  /// A long press selects the word under the finger (22j3): no keyboard,
  /// nothing for tmux.
  void _selectStart(Offset global) {
    _pressAt = global;
    final c = _conn;
    if (c == null) return;
    // H3: the long press fires as the word is taken
    if (selectWordAt(_front?.viewKey.currentState, c.selection, global)) {
      context.haptic(HapticRecipe.fire);
    }
  }

  void _selectMove(Offset global) {
    final from = _pressAt;
    final c = _conn;
    if (from == null || c == null) return;
    final before = c.selection.selection;
    selectWordAt(_front?.viewKey.currentState, c.selection, from, global);
    // H3: the selection grows (or gives back) a word: a grain
    if (c.selection.selection != before) context.haptic(HapticRecipe.grain);
  }

  /// The desktop: a mouse drag selects the cells it passes (L2c4a).
  void _dragStart(Offset global) {
    _pressAt = global;
    _conn?.clearSelection();
  }

  void _dragMove(Offset global) {
    final from = _pressAt;
    final c = _conn;
    if (from == null || c == null) return;
    selectCellsAt(_front?.viewKey.currentState, c.selection, from, global);
  }

  Future<void> _copySelection() async {
    final c = _conn;
    if (c == null) return;
    final text = c.selectedText();
    c.clearSelection();
    if (text == null) return;
    final l = AppLocalizations.of(context);
    context.haptic(HapticRecipe.copy);
    await _copyForKeyboard(text);
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(l.termSelCopied('\n'.allMatches(text).length + 1)),
        ),
      );
  }

  /// The copy the terminal made while the keyboard was up: made once more
  /// when the app leaves the screen ([_copyForKeyboard]).
  String? _copied;
  DateTime _copiedAt = DateTime(0);

  /// Left later than this, the clipboard may hold something newer.
  static const _copiedFor = Duration(minutes: 1);

  /// To the clipboard so that the keyboard offers it in the next app too.
  ///
  /// The terminal's text input asks the keyboard not to learn from it (a
  /// password typed at sudo), and Gboard keeps what is copied meanwhile out
  /// of its clipboard strip: text copied here was not offered above the keys
  /// in another app (phone, 2026-11). With the keyboard down the input is
  /// closed first (the next tap opens it again); with the keyboard up it
  /// stays, and the copy is made once more when the app is left.
  Future<void> _copyForKeyboard(String text) async {
    final view = _front?.viewKey.currentState;
    if (_imeUp) {
      _copied = text;
      _copiedAt = DateTime.now();
    } else if (view != null && view.hasInputConnection) {
      view.closeKeyboard();
      await Future<void>.delayed(_inputCloses);
    }
    await Clipboard.setData(ClipboardData(text: text));
  }

  /// The keyboard learns that the input is closed before the copy is made.
  static const _inputCloses = Duration(milliseconds: 120);

  /// The clipboard's text to the shell, as a paste (bracketed when the
  /// program asked for it); ends the selection.
  Future<void> _pasteClipboard() async {
    final c = _conn;
    if (c == null) return;
    c.clearSelection();
    final data = await Clipboard.getData(Clipboard.kTextPlain);
    final text = data?.text;
    if (!mounted || text == null || text.isEmpty) return;
    context.haptic(HapticRecipe.copy);
    c.terminal.paste(text);
  }

  /// To the Share to Delve screen's chat picker (17): the selection as a
  /// fenced code block, the cursor on an empty line above it, not sent.
  void _sendSelection() {
    final c = _conn;
    if (c == null) return;
    final text = c.selectedText();
    c.clearSelection();
    if (text == null) return;
    ref
        .read(pendingShareProvider.notifier)
        .offer(SharedPayload(text: '\n```\n$text\n```', caretAtStart: true));
  }

  /// The keyboard's overlap with the body this frame → [_layout]. Called
  /// from build: [_layout] is used by the same build.
  void _trackInset(double live, String slot) {
    final prev = _live;
    if (live == prev) return;
    _live = live;
    if (_frozen) {
      // the keyboard is back where the layout already is: nothing to do
      if (live > 0 && (live - _layout).abs() < 1) {
        _frozen = false;
        _thaw?.cancel();
      }
      return;
    }
    if (live > prev) {
      // opening (or growing): straight to its end, when it is known
      final known = _service.imeHeight(slot);
      if (prev == 0 && known != null && known > live) _layout = known;
    } else {
      // closing: straight to the bottom
      _layout = 0;
    }
    _settle?.cancel();
    _settle = Timer(_service.timing.resizeSettle, () {
      if (!mounted) return;
      final end = _live;
      if (end > 0) _service.rememberImeHeight(slot, end);
      if (_layout != end) setState(() => _layout = end);
    });
  }

  void _freeze() {
    _frozen = true;
    _thaw?.cancel();
    _settle?.cancel();
  }

  /// Back, and the keyboard did not return (or was not open): the layout
  /// follows what is there now.
  void _unfreeze() {
    if (!mounted || !_frozen) return;
    setState(() {
      _frozen = false;
      _layout = _live;
    });
  }

  static String _slot(BuildContext context) =>
      MediaQuery.orientationOf(context) == Orientation.portrait
      ? 'portrait'
      : 'landscape';

  void _measureGap() {
    if (!mounted) return;
    final box = _bodyKey.currentContext?.findRenderObject();
    if (box is! RenderBox || !box.hasSize) return;
    final bottom = box.localToGlobal(Offset(0, box.size.height)).dy;
    final gap = math.max(0, MediaQuery.sizeOf(context).height - bottom);
    if ((gap - _gap).abs() > 0.5) setState(() => _gap = gap.toDouble());
  }

  Future<void> _unlock() async {
    if (_unlocking) return;
    final l = AppLocalizations.of(context);
    setState(() {
      _unlocking = true;
      _unlockProblem = null;
    });
    terminalTrace.add('app', 'fingerprint asked');
    final out = await _service.unlock(l.termUnlockReason);
    terminalTrace.add('app', 'fingerprint: ${out.result.name}');
    if (!mounted) return;
    setState(() {
      _unlocking = false;
      _unlockProblem = out.result == UnlockResult.failed
          ? l.termUnlockFailed(out.detail ?? '')
          : null;
    });
    if (!_service.lock.locked) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _showKeyboard());
    }
  }

  @override
  Widget build(BuildContext context) {
    final service = _service;
    return Scaffold(
      resizeToAvoidBottomInset: false,
      // the floating bar's room: the terminal ends 6 above it (none in the
      // desktop layout); the keyboard covers both. The shell's bottom
      // padding (the bar's room for lists) stays out: the terminal makes
      // its own, and it must not change when the keyboard comes and goes
      body: MediaQuery.removePadding(
        context: context,
        removeBottom: true,
        child: Padding(
          padding: EdgeInsets.only(
            bottom: NavBarInsets.maybeOf(context)?.terminal ?? 0,
          ),
          child: ListenableBuilder(
            // every tab: their dots show in the tab bar
            listenable: Listenable.merge([
              service,
              for (final t in service.tabs) t.connection,
            ]),
            builder: (context, _) {
              final c = service.current?.connection;
              if (!service.ready) {
                return const Center(child: CircularProgressIndicator());
              }
              WidgetsBinding.instance.addPostFrameCallback((_) {
                if (mounted) _prune();
              });
              final setupDone =
                  service.config.verified || c?.phase == TermPhase.live;
              final setup =
                  c != null &&
                  (!setupDone ||
                      c.phase == TermPhase.denied ||
                      c.phase == TermPhase.verifying);
              if (widget.dock) {
                // setup and the lock live in the Terminal area
                if (setup || service.lock.locked) {
                  return DockNotReady(
                    onOpen: () => undockTerminal(context, ref),
                  );
                }
                return _dockSession(service);
              }
              if (setup) {
                return _Setup(service: service);
              }
              if (service.lock.locked) {
                if (_promptLock && _visible && !_unlocking) {
                  _promptLock = false;
                  WidgetsBinding.instance.addPostFrameCallback((_) {
                    if (mounted) unawaited(_unlock());
                  });
                }
                return _Locked(
                  service: service,
                  busy: _unlocking,
                  problem: _unlockProblem,
                  onUnlock: _unlock,
                );
              }
              return _session(context, service);
            },
          ),
        ),
      ),
    );
  }

  Widget _tabBar(TerminalService service) => TerminalTabBar(
    tabs: service.tabs,
    active: service.activeIndex,
    onSelect: _select,
    onMove: service.moveTab,
    onMenu: (i, at) => unawaited(
      showTabMenu(context, service: service, tab: service.tabs[i], at: at),
    ),
    trailing: [
      IconButton(
        key: const Key('terminal.newTab'),
        tooltip: AppLocalizations.of(context).termNewTab,
        icon: const SymbolIcon(DelveIcons.add, size: 22),
        onPressed: _newTab,
      ),
      // the desktop's Terminal area: the tab goes to the dock (L2c4b)
      if (DesktopLayout.of(context))
        IconButton(
          key: const Key('terminal.dock'),
          tooltip: AppLocalizations.of(context).desktopDockToBottom,
          icon: const SymbolIcon(DelveIcons.dockToBottom, size: 22),
          onPressed: () => dockTerminal(context, ref),
        ),
      _Menu(service: service, onSessions: _sessions),
    ],
  );

  /// The dock (27W-2i): its tab row, the state line while not connected,
  /// the terminal at 12.5 with 6 / 10 padding.
  Widget _dockSession(TerminalService service) {
    final tab = service.current;
    final c = tab?.connection;
    void focusSoon() =>
        WidgetsBinding.instance.addPostFrameCallback((_) => _showKeyboard());
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        DockTabRow(
          service: service,
          onSelect: (i) {
            service.select(i);
            focusSoon();
          },
          onNew: () => unawaited(service.newTab().then((_) => focusSoon())),
          onOpenInFull: () => undockTerminal(context, ref),
          onClose: () => ref.read(dockProvider.notifier).hide(),
        ),
        if (tab == null || c == null)
          Expanded(
            child: _NoTabs(
              onNew: () => unawaited(service.newTab().then((_) => focusSoon())),
              onSessions: _sessions,
            ),
          )
        else ...[
          TerminalStateLine(connection: c),
          Expanded(
            child: ColoredBox(
              key: const Key('dock.body'),
              color: delveTerminalTheme.background,
              child: c.phase == TermPhase.refused
                  ? HostKeyChangedPanel(connection: c)
                  : KeyedSubtree(
                      key: ValueKey('dock.view.${tab.id}'),
                      child: _view(service, tab),
                    ),
            ),
          ),
        ],
      ],
    );
  }

  Widget _session(BuildContext context, TerminalService service) {
    final tab = service.current;
    if (tab == null) {
      return SafeArea(
        bottom: false,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _tabBar(service),
            Expanded(
              child: _NoTabs(onNew: _newTab, onSessions: _sessions),
            ),
          ],
        ),
      );
    }
    final c = tab.connection;
    // I1c: the iPad (touch only, 2457) has the phone's Terminal in the
    // desktop shell – the extra keys over the on-screen keyboard
    final touchPad = DesktopLayout.of(context) && _touchPad && !widget.dock;
    if (DesktopLayout.of(context) && !touchPad) return _desktop(service, tab);
    final inset = MediaQuery.viewInsetsOf(context).bottom;
    // the iPad: the shell already took the status bar row off the keyboard,
    // and the Terminal ends at the area's bottom edge – nothing to measure
    final live = math.max(0, touchPad ? inset : inset - _gap).toDouble();
    _trackInset(live, _slot(context));
    _imeUp = live > 0 && _focus.hasFocus;
    if (!touchPad) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _measureGap());
    }
    return SafeArea(
      bottom: false,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _tabBar(service),
          TerminalStateLine(connection: c),
          Expanded(
            // the terminal's colour under everything: while the keyboard
            // moves, the strip between the rows and the extra keys is not
            // the page's lighter surface (T2a)
            child: ColoredBox(
              key: const Key('terminal.body'),
              color: delveTerminalTheme.background,
              child: LayoutBuilder(
                // a remembered keyboard taller than this window (split
                // screen) must not push the rows below zero
                builder: (context, box) => Stack(
                  key: _bodyKey,
                  children: [
                    Positioned(
                      left: 0,
                      right: 0,
                      top: 0,
                      bottom:
                          math.min(
                            _layout,
                            math.max(
                              0.0,
                              box.maxHeight - 2 * DelveTokens.terminalExtraKeys,
                            ),
                          ) +
                          DelveTokens.terminalExtraKeys,
                      child: c.phase == TermPhase.refused
                          ? HostKeyChangedPanel(connection: c)
                          : KeyedSubtree(
                              // a fresh view per tab
                              key: ValueKey('terminal.view.${tab.id}'),
                              child: _view(service, tab),
                            ),
                    ),
                    Positioned(
                      left: 0,
                      right: 0,
                      bottom: live,
                      height: DelveTokens.terminalExtraKeys,
                      child: ExtraKeys(
                        connection: c,
                        page: service.extraKeysPage,
                        onPage: (p) => service.extraKeysPage = p,
                        onHideKeyboard:
                            ref.watch(platformCapsProvider).hideKeyboardKey
                            ? _hideKeyboard
                            : null,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// The desktop (27W-12): the tab row, the state line and the terminal on
  /// `surface-lowest`; no extra keys and no on-screen keyboard to make room
  /// for. The wheel scrolls, a drag selects (Ctrl+Shift+C copies it).
  Widget _desktop(TerminalService service, TerminalTab tab) {
    final c = tab.connection;
    _imeUp = false;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _tabBar(service),
        TerminalStateLine(connection: c),
        Expanded(
          child: ColoredBox(
            key: const Key('terminal.body'),
            color: delveTerminalTheme.background,
            child: c.phase == TermPhase.refused
                ? HostKeyChangedPanel(connection: c)
                : KeyedSubtree(
                    key: ValueKey('terminal.view.${tab.id}'),
                    child: _view(service, tab),
                  ),
          ),
        ),
      ],
    );
  }

  Widget _view(TerminalService service, TerminalTab tab) {
    final c = tab.connection;
    final v = _viewOf(tab);
    final desktop = DesktopLayout.of(context);
    final dock = widget.dock;
    final fontSize = dock ? DelveDesktop.dockFontSize : service.fontSize;
    return ColoredBox(
      color: delveTerminalTheme.background,
      child: AnimatedOpacity(
        // the last screen stays, dimmed, while not connected (22c)
        opacity: c.live ? 1 : 0.5,
        duration: DelveTokens.short,
        child: Stack(
          children: [
            Positioned.fill(
              child: TerminalScrollLayer(
                key: const Key('terminal.scroll'),
                connection: c,
                viewKey: v.viewKey,
                scrollController: v.scroll,
                onTap: _tap,
                onLongPressStart: _selectStart,
                onLongPressMove: _selectMove,
                fontSize: fontSize,
                // the dock keeps its own size (Settings → Terminal is the
                // Terminal area's)
                onFontSize: dock ? null : _pinchFont,
                // a finger scrolls on the iPad too: a drag selects only
                // with a mouse
                mouse: desktop && !_touchPad,
                onDragSelectStart: _dragStart,
                onDragSelectMove: _dragMove,
                // every touch is the layer's: xterm's own long press opened
                // the keyboard and clicked into tmux (T2a phone test)
                child: IgnorePointer(
                  // H5-0d: the lab's probe (the terminal's own view)
                  child: CostProbe(
                    label: 'terminal.view',
                    child: TerminalView(
                      c.terminal,
                      key: v.viewKey,
                      controller: c.selection,
                      focusNode: _focus,
                      scrollController: v.scroll,
                      theme: delveTerminalViewTheme,
                      textStyle: delveTerminalStyle(fontSize),
                      padding: dock
                          ? DelveDesktop.dockPadding
                          : const EdgeInsets.all(DelveTokens.terminalPadding),
                      // the dock is built under every area: it must not take
                      // the focus from the page (Ctrl+` or a click does)
                      autofocus: !dock,
                      onKeyEvent: dock ? _dockKey : null,
                      deleteDetection: true,
                      // the scroll layer sends the wheel (xterm's own report
                      // is Shift+wheel, and arrow keys would page the shell
                      // history)
                      simulateScroll: false,
                    ),
                  ),
                ),
              ),
            ),
            Positioned.fill(
              child: TerminalSelectionLayer(
                connection: c,
                viewKey: v.viewKey,
                scrollController: v.scroll,
                onCopy: () => unawaited(_copySelection()),
                onSendToChat: _sendSelection,
                onPaste: () => unawaited(_pasteClipboard()),
                textStyle: delveTerminalStyle(fontSize),
                focusNode: _focus,
              ),
            ),
            Positioned(
              left: 0,
              right: 0,
              top: DelveTokens.space2,
              child: IgnorePointer(
                child: Center(
                  child: AnimatedOpacity(
                    opacity: _chip ? 1 : 0,
                    duration: DelveTokens.short,
                    child: _PinchChip(
                      size: service.fontSize.round(),
                      columns: c.terminal.viewWidth,
                      rows: c.terminal.viewHeight,
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// ⋯ in the tab bar: settings, disconnect / reconnect. A plain menu, so the
/// choice does not depend on the button staying mounted while it is open.
class _Menu extends StatelessWidget {
  const _Menu({required this.service, required this.onSessions});

  final TerminalService service;
  final VoidCallback onSessions;

  Future<void> _open(BuildContext context) async {
    final l = AppLocalizations.of(context);
    final c = service.current?.connection;
    final router = GoRouter.of(context);
    final desktop = DesktopLayout.of(context);
    final box = context.findRenderObject()! as RenderBox;
    final overlay =
        Overlay.of(context).context.findRenderObject()! as RenderBox;
    final position = RelativeRect.fromRect(
      Rect.fromPoints(
        box.localToGlobal(Offset.zero, ancestor: overlay),
        box.localToGlobal(box.size.bottomRight(Offset.zero), ancestor: overlay),
      ),
      Offset.zero & overlay.size,
    );
    final choice = await showMenu<String>(
      context: context,
      position: position,
      items: [
        // the desktop lists the sessions in the list column
        if (!desktop)
          PopupMenuItem(
            key: const Key('terminal.menu.sessions'),
            value: 'sessions',
            child: Text(
              l.termMenuSessions(service.config.host.split('.').first),
            ),
          ),
        PopupMenuItem(value: 'settings', child: Text(l.termMenuSettings)),
        PopupMenuItem(
          key: const Key('terminal.menu.trace'),
          value: 'trace',
          child: Text(l.termMenuCopyTrace),
        ),
        if (c != null && c.live)
          PopupMenuItem(value: 'disconnect', child: Text(l.termMenuDisconnect))
        else if (c != null && c.phase != TermPhase.refused)
          PopupMenuItem(value: 'reconnect', child: Text(l.termMenuReconnect)),
      ],
    );
    switch (choice) {
      case 'sessions':
        onSessions();
      case 'settings':
        unawaited(router.push(Routes.terminalSettings));
      case 'disconnect':
        unawaited(c?.disconnect());
      case 'reconnect':
        c?.retryNow();
      case 'trace':
        final lines = terminalTrace.lines;
        if (context.mounted) context.haptic(HapticRecipe.copy);
        await Clipboard.setData(ClipboardData(text: terminalTrace.text));
        if (!context.mounted) return;
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(
            SnackBar(content: Text(l.termTraceCopied(lines.length))),
          );
    }
  }

  @override
  Widget build(BuildContext context) => IconButton(
    key: const Key('terminal.menu'),
    tooltip: AppLocalizations.of(context).termMenu,
    icon: const SymbolIcon(DelveIcons.more),
    onPressed: () => unawaited(_open(context)),
  );
}

/// 22f: nothing of the session is drawn while locked.
class _Locked extends StatelessWidget {
  const _Locked({
    required this.service,
    required this.busy,
    required this.problem,
    required this.onUnlock,
  });

  final TerminalService service;
  final bool busy;
  final String? problem;
  final VoidCallback onUnlock;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final cs = context.colors;
    return SafeArea(
      bottom: false,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Opacity(
            opacity: DelveTokens.disabledContent,
            child: TerminalTabBar(
              tabs: service.tabs,
              active: service.activeIndex,
            ),
          ),
          Expanded(
            child: ColoredBox(
              key: const Key('terminal.locked'),
              color: delveTerminalTheme.background,
              child: Center(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.all(DelveTokens.space6),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      SymbolIcon(
                        DelveIcons.fingerprint,
                        size: 48,
                        color: cs.onSurfaceVariant,
                      ),
                      const SizedBox(height: DelveTokens.space4),
                      Text(
                        l.termLockTitle,
                        style: context.text.titleLarge,
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: DelveTokens.space2),
                      Text(
                        l.termLockBody,
                        textAlign: TextAlign.center,
                        style: context.text.bodyMedium!.copyWith(
                          color: cs.onSurfaceVariant,
                        ),
                      ),
                      if (problem != null) ...[
                        const SizedBox(height: DelveTokens.space3),
                        Text(
                          problem!,
                          textAlign: TextAlign.center,
                          style: context.text.bodySmall!.copyWith(
                            color: context.delve.alertFg,
                          ),
                        ),
                      ],
                      const SizedBox(height: DelveTokens.space5),
                      FilledButton.tonalIcon(
                        key: const Key('terminal.unlock'),
                        onPressed: busy ? null : onUnlock,
                        icon: const SymbolIcon(
                          DelveIcons.fingerprint,
                          size: DelveTokens.iconMd,
                        ),
                        label: Text(l.termUnlock),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// 22d / 22e: the phone's key, host and port, the host key to verify.
class _Setup extends StatefulWidget {
  const _Setup({required this.service});

  final TerminalService service;

  @override
  State<_Setup> createState() => _SetupState();
}

class _SetupState extends State<_Setup> {
  late final TextEditingController _host;
  late final TextEditingController _user;
  late final TextEditingController _port;
  final _scroll = ScrollController();
  TermPhase? _lastPhase;

  @override
  void initState() {
    super.initState();
    final config = widget.service.config;
    _host = TextEditingController(text: config.host);
    _user = TextEditingController(text: config.user);
    _port = TextEditingController(text: '${config.port}');
  }

  @override
  void dispose() {
    _host.dispose();
    _user.dispose();
    _port.dispose();
    _scroll.dispose();
    super.dispose();
  }

  TerminalConfig? get _config {
    final port = int.tryParse(_port.text.trim());
    final config = TerminalConfig(
      host: _host.text.trim(),
      user: _user.text.trim(),
      port: port ?? 0,
    );
    return config.complete && port != null && port < 65536 ? config : null;
  }

  void _connect() {
    final config = _config;
    if (config == null) return;
    FocusScope.of(context).unfocus();
    unawaited(widget.service.connectWith(config));
  }

  Future<void> _copy(String text) async {
    final l = AppLocalizations.of(context);
    context.haptic(HapticRecipe.copy);
    await Clipboard.setData(ClipboardData(text: text));
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(l.copied)));
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final service = widget.service;
    final c = service.connection;
    final key = service.key!;
    final phase = c.phase;
    final busy = phase == TermPhase.connecting;
    final verifying = phase == TermPhase.verifying;
    final question = c.question;

    // a problem shows at the top: bring it into view (Trust and Connect sit
    // at the bottom of the page)
    if (phase != _lastPhase) {
      _lastPhase = phase;
      final problem =
          phase == TermPhase.denied ||
          phase == TermPhase.failed ||
          (phase == TermPhase.idle && c.detail != null);
      if (problem) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (!_scroll.hasClients) return;
          unawaited(
            _scroll.animateTo(
              0,
              duration: DelveTokens.medium,
              curve: DelveTokens.standard,
            ),
          );
        });
      }
    }

    return TopLevelPage(
      title: l.termTitle,
      child: ListView(
        key: const Key('terminal.setup'),
        controller: _scroll,
        padding: const EdgeInsets.fromLTRB(
          DelveTokens.space4,
          0,
          DelveTokens.space4,
          DelveTokens.space8,
        ),
        children: [
          Text(
            l.termSetupSubtitle,
            style: context.text.labelMedium!.copyWith(
              color: context.delve.textMuted,
            ),
          ),
          const SizedBox(height: DelveTokens.space4),
          if (phase == TermPhase.denied) ...[
            _Denied(
              user: service.config.user,
              port: service.config.port,
              onCopy: () => _copy(key.authorizedKeysLine),
              onRetry: _connect,
            ),
            const SizedBox(height: DelveTokens.space4),
          ],
          if (phase == TermPhase.failed) ...[
            StatusBanner(
              key: const Key('terminal.failed'),
              kind: StatusKind.alert,
              icon: DelveIcons.cloudOff,
              text: l.termFailed(
                '${service.config.user}@${service.config.hostPort}',
                c.detail ?? '',
              ),
            ),
            const SizedBox(height: DelveTokens.space4),
          ],
          if (phase == TermPhase.idle && c.detail != null) ...[
            StatusBanner(
              kind: StatusKind.info,
              icon: DelveIcons.info,
              text: l.termNotTrusted,
            ),
            const SizedBox(height: DelveTokens.space4),
          ],
          SetupStep(
            number: 1,
            state: verifying ? SetupStepState.done : SetupStepState.current,
            title: l.termStepKey,
            children: [
              Text(l.termStepKeyBody, style: _body(context)),
              const SizedBox(height: DelveTokens.space3),
              KeyWell(
                key: const Key('terminal.keyLine'),
                label: l.termKeyLine,
                text: key.authorizedKeysLine,
                onCopy: () => _copy(key.authorizedKeysLine),
              ),
              const SizedBox(height: DelveTokens.space3),
              KeyWell(
                key: const Key('terminal.keyCommand'),
                label: l.termKeyCommand,
                text: key.installCommand,
                onCopy: () => _copy(key.installCommand),
              ),
            ],
          ),
          SetupStep(
            number: 2,
            state: verifying ? SetupStepState.done : SetupStepState.current,
            title: l.termStepHost,
            children: [
              Text(l.termStepHostBody, style: _body(context)),
              const SizedBox(height: DelveTokens.space3),
              TextField(
                key: const Key('terminal.host'),
                controller: _host,
                enabled: !busy && !verifying,
                style: DelveText.mono,
                keyboardType: TextInputType.url,
                autocorrect: false,
                decoration: InputDecoration(labelText: l.termHost),
                onChanged: (_) => setState(() {}),
              ),
              const SizedBox(height: DelveTokens.space3),
              Row(
                children: [
                  Expanded(
                    flex: 3,
                    child: TextField(
                      key: const Key('terminal.user'),
                      controller: _user,
                      enabled: !busy && !verifying,
                      style: DelveText.mono,
                      autocorrect: false,
                      decoration: InputDecoration(labelText: l.termUser),
                      onChanged: (_) => setState(() {}),
                    ),
                  ),
                  const SizedBox(width: DelveTokens.space3),
                  Expanded(
                    flex: 2,
                    child: TextField(
                      key: const Key('terminal.port'),
                      controller: _port,
                      enabled: !busy && !verifying,
                      style: DelveText.mono,
                      keyboardType: TextInputType.number,
                      decoration: InputDecoration(labelText: l.termPort),
                      onChanged: (_) => setState(() {}),
                    ),
                  ),
                ],
              ),
            ],
          ),
          SetupStep(
            number: 3,
            state: verifying ? SetupStepState.current : SetupStepState.upcoming,
            title: l.termStepVerify,
            last: true,
            children: [
              if (verifying && question != null)
                FingerprintBlock(
                  type: question.type,
                  fingerprint: question.fingerprint,
                  onTrust: () => c.answerHostKey(trust: true),
                  onCancel: () => c.answerHostKey(trust: false),
                )
              else
                Text(l.termStepVerifyBody, style: _body(context)),
            ],
          ),
          if (!verifying) ...[
            const SizedBox(height: DelveTokens.space4),
            Align(
              alignment: Alignment.centerRight,
              child: FilledButton.icon(
                key: const Key('terminal.connect'),
                onPressed: busy || _config == null ? null : _connect,
                icon: busy
                    ? const SizedBox.square(
                        dimension: DelveTokens.iconMd,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const SymbolIcon(
                        DelveIcons.link,
                        size: DelveTokens.iconMd,
                      ),
                label: Text(busy ? l.termConnecting : l.termConnect),
              ),
            ),
          ],
        ],
      ),
    );
  }

  static TextStyle _body(BuildContext context) =>
      context.text.bodyMedium!.copyWith(color: context.colors.onSurfaceVariant);
}

/// 22e2: the key was refused.
class _Denied extends StatelessWidget {
  const _Denied({
    required this.user,
    required this.port,
    required this.onCopy,
    required this.onRetry,
  });

  final String user;
  final int port;
  final VoidCallback onCopy;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final checks = [
      l.termCheckLine(user),
      l.termCheckModes,
      l.termCheckPort(port),
      l.termCheckTailnet,
    ];
    return Column(
      key: const Key('terminal.denied'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        StatusBanner(
          kind: StatusKind.alert,
          icon: DelveIcons.keyOff,
          text: l.termDenied,
        ),
        const SizedBox(height: DelveTokens.space3),
        for (final (i, check) in checks.indexed)
          Padding(
            padding: const EdgeInsets.only(bottom: DelveTokens.space1),
            child: Text(
              '${i + 1}. $check',
              style: context.text.bodySmall!.copyWith(
                color: context.colors.onSurfaceVariant,
              ),
            ),
          ),
        const SizedBox(height: DelveTokens.space2),
        Wrap(
          spacing: DelveTokens.space2,
          runSpacing: DelveTokens.space2,
          children: [
            FilledButton.tonal(onPressed: onCopy, child: Text(l.termCopyLine)),
            FilledButton(
              key: const Key('terminal.retry'),
              onPressed: onRetry,
              child: Text(l.termTryAgain),
            ),
          ],
        ),
      ],
    );
  }
}

/// The font size and the terminal's columns × rows while pinching
/// (design 22-0: "pinch feedback").
class _PinchChip extends StatelessWidget {
  const _PinchChip({
    required this.size,
    required this.columns,
    required this.rows,
  });

  final int size;
  final int columns;
  final int rows;

  @override
  Widget build(BuildContext context) {
    final cs = context.colors;
    return Container(
      key: const Key('terminal.pinch.chip'),
      height: DelveTokens.chip,
      padding: const EdgeInsets.symmetric(horizontal: DelveTokens.space3),
      decoration: BoxDecoration(
        color: cs.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(DelveTokens.chip),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          SymbolIcon(DelveIcons.textSize, size: 16, color: cs.onSurfaceVariant),
          const SizedBox(width: DelveTokens.space2),
          Text(
            AppLocalizations.of(context).termPinchChip(size, columns, rows),
            style: DelveText.monoSmall.copyWith(color: cs.onSurface),
          ),
        ],
      ),
    );
  }
}

/// One tab's view state: its [TerminalView]'s key and scroll position.
class _TabView {
  final viewKey = GlobalKey<TerminalViewState>();
  final scroll = ScrollController();

  void dispose() => scroll.dispose();
}

/// Every tab closed: the sessions keep running on the desktop.
class _NoTabs extends StatelessWidget {
  const _NoTabs({required this.onNew, required this.onSessions});

  final VoidCallback onNew;
  final VoidCallback onSessions;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final d = context.delve;
    return ColoredBox(
      key: const Key('terminal.noTabs'),
      color: delveTerminalTheme.background,
      child: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(DelveTokens.space6),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              SymbolIcon(DelveIcons.terminal, size: 40, color: d.textMuted),
              const SizedBox(height: DelveTokens.space4),
              Text(
                l.termNoTabsTitle,
                textAlign: TextAlign.center,
                style: context.text.titleMedium,
              ),
              const SizedBox(height: DelveTokens.space2),
              Text(
                l.termNoTabsBody,
                textAlign: TextAlign.center,
                style: context.text.bodyMedium!.copyWith(
                  color: context.colors.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: DelveTokens.space5),
              Wrap(
                alignment: WrapAlignment.center,
                spacing: DelveTokens.space2,
                runSpacing: DelveTokens.space2,
                children: [
                  FilledButton.icon(
                    key: const Key('terminal.noTabs.new'),
                    onPressed: onNew,
                    icon: const SymbolIcon(
                      DelveIcons.add,
                      size: DelveTokens.iconMd,
                    ),
                    label: Text(l.termSessionsNew),
                  ),
                  FilledButton.tonal(
                    key: const Key('terminal.noTabs.sessions'),
                    onPressed: onSessions,
                    child: Text(l.termSessionsButton),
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
