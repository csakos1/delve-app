import 'package:delve/haptics/haptics.dart';
import 'package:delve/terminal/secrets.dart';
import 'package:delve/terminal/ssh_link.dart';
import 'package:delve/terminal/sticky_keys.dart';
import 'package:delve/terminal/terminal_connection.dart';
import 'package:delve/terminal/terminal_lock.dart';
import 'package:delve/terminal/terminal_providers.dart';
import 'package:delve/terminal/terminal_service.dart';
import 'package:delve/terminal/terminal_theme.dart';
import 'package:delve/terminal/tmux_terminal.dart';
import 'package:delve/ui/screens/settings_screen.dart';
import 'package:delve/ui/screens/share_screen.dart';
import 'package:delve/ui/screens/terminal_screen.dart';
import 'package:delve/ui/shell/nav_bar.dart';
import 'package:delve/ui/widgets/page_scaffolds.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:xterm/xterm.dart';

import 'support/harness.dart';
import 'support/terminal_fakes.dart';

Future<void> frames(WidgetTester t, [int n = 10]) async {
  for (var i = 0; i < n; i++) {
    await t.pump(const Duration(milliseconds: 50));
  }
}

Finder navItem(String label) => find.descendant(
  of: find.byType(FloatingNavBar),
  matching: find.text(label),
);

/// Scrolls the setup page until [f] is on screen, and lets the list come to
/// rest first (the drag leaves it gliding, so a tap right away can miss).
Future<void> reveal(WidgetTester t, Finder f) async {
  await t.scrollUntilVisible(
    f,
    200,
    scrollable: find
        .descendant(
          of: find.byKey(const Key('terminal.setup')),
          matching: find.byType(Scrollable),
        )
        .first,
  );
  await frames(t, 6);
  await t.ensureVisible(f);
  await t.pump();
}

/// Pumps the app (with the terminal set up already when [setupDone]) and
/// opens the Terminal tab.
Future<TestEnv> openTerminal(
  WidgetTester t, {
  bool setupDone = false,
  TerminalFakes? fakes,
}) async {
  final terminal = fakes ?? TerminalFakes();
  final env = await pumpDelve(
    t,
    settle: false,
    terminal: terminal,
    before: setupDone ? (_) => terminal.setUpDone() : null,
  );
  await t.tap(navItem('Terminal'));
  await frames(t);
  return env;
}

void main() {
  testWidgets('the Terminal tab sits between Chats and Files', (t) async {
    await pumpDelve(t, settle: false);
    final labels = [
      for (final e in t.widgetList<NavBarItem>(find.byType(NavBarItem)))
        e.item.label,
    ];
    expect(labels, ['Chats', 'Terminal', 'Files', 'Dashboard', 'More']);
  });

  testWidgets('setup shows the key line, the paired host and port 2222', (
    t,
  ) async {
    final env = await openTerminal(t);
    expect(find.byKey(const Key('terminal.setup')), findsOneWidget);
    final key = await TerminalSecrets(env.terminal.store).loadOrCreateKey();
    expect(find.text(key.authorizedKeysLine), findsOneWidget);
    final host = t.widget<TextField>(find.byKey(const Key('terminal.host')));
    expect(host.controller!.text, 'archlinux.example.ts.net');
    final port = t.widget<TextField>(find.byKey(const Key('terminal.port')));
    expect(port.controller!.text, '2222');
    final user = t.widget<TextField>(find.byKey(const Key('terminal.user')));
    expect(user.controller!.text, 'csakos');
    expect(env.terminal.dialer.opens, isEmpty);
  });

  testWidgets('connect → fingerprint in groups → trust → the session', (
    t,
  ) async {
    final env = await openTerminal(t);
    await reveal(t, find.byKey(const Key('terminal.connect')));
    await t.tap(find.byKey(const Key('terminal.connect')));
    await frames(t);

    expect(find.byKey(const Key('terminal.fingerprint')), findsOneWidget);
    expect(find.text('lNXK'), findsOneWidget);
    expect(find.text(testHostKey), findsOneWidget);

    await reveal(t, find.byKey(const Key('terminal.trust')));
    await t.tap(find.byKey(const Key('terminal.trust')));
    await frames(t);

    expect(find.byKey(const Key('terminal.setup')), findsNothing);
    expect(find.byKey(const Key('terminal.tab.delve-1')), findsOneWidget);
    expect(find.byKey(const Key('terminal.dot.live')), findsOneWidget);
    expect(find.byKey(const Key('terminal.extraKeys')), findsOneWidget);
    final open = env.terminal.dialer.opens.single;
    expect(open.host, 'archlinux.example.ts.net');
    expect(open.port, 2222);
    expect(open.user, 'csakos');
    expect(open.command, contains("tmux -u new-session -d -s 'delve-1'"));
    final saved = await TerminalSecrets(env.terminal.store).loadConfig();
    expect(saved!.verified, isTrue);
  });

  testWidgets('a refused key shows the checks and Try again', (t) async {
    final fakes = TerminalFakes();
    fakes.dialer.failures.add(const SshAuthDenied('no more methods'));
    await openTerminal(t, fakes: fakes);
    await reveal(t, find.byKey(const Key('terminal.connect')));
    await t.tap(find.byKey(const Key('terminal.connect')));
    await frames(t);
    await reveal(t, find.byKey(const Key('terminal.trust')));
    await t.tap(find.byKey(const Key('terminal.trust')));
    await frames(t);

    expect(find.byKey(const Key('terminal.denied')), findsOneWidget);
    expect(
      find.text('Permission denied – is the line in authorized_keys?'),
      findsOneWidget,
    );
    await reveal(t, find.byKey(const Key('terminal.retry')));
    await t.tap(find.byKey(const Key('terminal.retry')));
    await frames(t);
    expect(find.byKey(const Key('terminal.tab.delve-1')), findsOneWidget);
    expect(fakes.dialer.opens, hasLength(2));
  });

  testWidgets('with setup done the tab unlocks with the fingerprint', (
    t,
  ) async {
    final env = await openTerminal(t, setupDone: true);
    expect(env.terminal.biometrics.calls, 1);
    expect(find.byKey(const Key('terminal.locked')), findsNothing);
    expect(find.byKey(const Key('terminal.dot.live')), findsOneWidget);
    expect(find.byKey(const Key('terminal.state.none')), findsOneWidget);
  });

  testWidgets('a cancelled unlock keeps the session hidden', (t) async {
    final fakes = TerminalFakes(
      biometrics: FakeBiometrics(UnlockResult.canceled),
    );
    await openTerminal(t, setupDone: true, fakes: fakes);
    expect(find.byKey(const Key('terminal.locked')), findsOneWidget);
    expect(find.byKey(const Key('terminal.extraKeys')), findsNothing);

    fakes.biometrics.result = UnlockResult.ok;
    await t.tap(find.byKey(const Key('terminal.unlock')));
    await frames(t);
    expect(find.byKey(const Key('terminal.locked')), findsNothing);
    expect(find.byKey(const Key('terminal.extraKeys')), findsOneWidget);
  });

  testWidgets('tmux asking at attach does not open the lock; a cancelled '
      'fingerprint keeps it shut (T2a phone test)', (t) async {
    final fakes = TerminalFakes(
      biometrics: FakeBiometrics(UnlockResult.canceled),
    );
    await openTerminal(t, setupDone: true, fakes: fakes);
    expect(find.byKey(const Key('terminal.locked')), findsOneWidget);
    final link = fakes.dialer.last; // connected behind the lock
    link.send('\x1b[c\x1b[>c');
    await frames(t, 4);
    expect(link.written, contains('c'), reason: 'xterm answered tmux');

    await t.tap(find.byKey(const Key('terminal.unlock')));
    await frames(t);
    expect(find.byKey(const Key('terminal.locked')), findsOneWidget);
    expect(find.byKey(const Key('terminal.extraKeys')), findsNothing);
  });

  testWidgets('airplane mode: Reconnecting at once, typed keys go nowhere, '
      'back as soon as the network is', (t) async {
    final env = await openTerminal(t, setupDone: true);
    final fakes = env.terminal;
    final first = fakes.dialer.last..alive = false;
    fakes.dialer.failures.addAll(const [
      SshUnreachable('Network is unreachable'),
      SshUnreachable('Network is unreachable'),
    ]);
    fakes.network.add(null); // airplane mode on
    await t.pump();
    await t.tap(find.byKey(const ValueKey('terminal.key.|')));
    await t.pump(const Duration(milliseconds: 70)); // > probeTimeout
    expect(
      find.byKey(const Key('terminal.state.reconnecting')),
      findsOneWidget,
    );
    expect(first.aborted, isTrue);
    expect(first.writes, isEmpty);
    expect(first.lost, isEmpty, reason: 'held, then dropped');

    final opens = fakes.dialer.opens.length;
    fakes.dialer.failures.clear();
    fakes.network.add(null); // airplane mode off
    await t.pump();
    await t.pump(const Duration(milliseconds: 5));
    expect(fakes.dialer.opens.length, opens + 1, reason: 'no backoff wait');
    await frames(t, 2);
    expect(find.byKey(const Key('terminal.state.none')), findsOneWidget);
    expect(fakes.dialer.last.writes, isEmpty);
  });

  testWidgets('a drag scrolls tmux with wheel steps (up and down)', (t) async {
    final env = await openTerminal(t, setupDone: true);
    final link = env.terminal.dialer.last;
    final view = find.byKey(const Key('terminal.scroll'));
    await t.drag(view, const Offset(0, 200));
    await frames(t, 4);
    expect(link.written, isNot(contains('\x1b[<')), reason: 'no mouse yet');

    link.send('\x1b[?1049h\x1b[?1000h\x1b[?1002h\x1b[?1006h');
    await frames(t, 2);
    await t.drag(view, const Offset(0, 200));
    await frames(t, 6);
    final up = RegExp(r'\x1b\[<64;\d+;\d+M').allMatches(link.written);
    // one step per line of drag (T2b: tmux scrolls one line per step in the
    // app's sessions); 200 px is about a dozen lines here, less the slop
    expect(up.length, greaterThanOrEqualTo(8));
    expect(link.written, isNot(contains('\x1b[<65;')));

    await t.drag(view, const Offset(0, -200));
    await frames(t, 6);
    expect(link.written, contains('\x1b[<65;'));
  });

  group('keyboard', () {
    double rows(WidgetTester t) =>
        t.getSize(find.byKey(const Key('terminal.scroll'))).height;

    /// The bottom navigation under the body: the keyboard covers it first.
    double gap(WidgetTester t) =>
        t.view.physicalSize.height / t.view.devicePixelRatio -
        t.getBottomLeft(find.byKey(const Key('terminal.body'))).dy;

    Future<void> inset(WidgetTester t, double over) async {
      t.view.viewInsets = FakeViewPadding(
        bottom: (gap(t) + over) * t.view.devicePixelRatio,
      );
      await t.pump();
    }

    Future<void> closed(WidgetTester t) async {
      t.view.viewInsets = FakeViewPadding.zero;
      await t.pump();
    }

    testWidgets('the body is the terminal colour, not the page surface', (
      t,
    ) async {
      await openTerminal(t, setupDone: true);
      final body = t.widget<ColoredBox>(find.byKey(const Key('terminal.body')));
      expect(body.color, delveTerminalTheme.background);
    });

    testWidgets('a known keyboard: the rows jump to its end at the first '
        'frame, and back to full at the first frame of closing', (t) async {
      addTearDown(t.view.resetViewInsets);
      final fakes = TerminalFakes();
      await TerminalSecrets(
        fakes.store,
      ).saveImeHeights({'portrait': 250, 'landscape': 250});
      await openTerminal(t, setupDone: true, fakes: fakes);
      final full = rows(t);

      await inset(t, 20); // the keyboard's first frame
      expect(rows(t), closeTo(full - 250, 0.5));
      await inset(t, 150);
      expect(rows(t), closeTo(full - 250, 0.5));
      await inset(t, 250);
      await t.pump(const Duration(milliseconds: 50)); // settled
      expect(rows(t), closeTo(full - 250, 0.5));

      await inset(t, 200); // closing starts
      expect(rows(t), closeTo(full, 0.5));
      await closed(t);
      await t.pump(const Duration(milliseconds: 50));
      expect(rows(t), closeTo(full, 0.5));
    });

    testWidgets('a short trip to the home screen does not resize: the '
        'layout waits for the keyboard to come back (T2a phone test)', (
      t,
    ) async {
      addTearDown(t.view.resetViewInsets);
      final fakes = TerminalFakes();
      await TerminalSecrets(
        fakes.store,
      ).saveImeHeights({'portrait': 250, 'landscape': 250});
      await openTerminal(t, setupDone: true, fakes: fakes);
      await t.tap(find.byKey(const Key('terminal.scroll'))); // focused
      await t.pump();
      final full = rows(t);
      await inset(t, 250);
      await t.pump(const Duration(milliseconds: 50));
      expect(rows(t), closeTo(full - 250, 0.5));
      final link = fakes.dialer.last;
      final sizes = link.resizes.length;

      void life(AppLifecycleState s) =>
          t.binding.handleAppLifecycleStateChanged(s);
      life(AppLifecycleState.inactive);
      life(AppLifecycleState.hidden);
      await closed(t); // Android hides the keyboard
      await t.pump(const Duration(milliseconds: 50));
      expect(rows(t), closeTo(full - 250, 0.5), reason: 'kept while away');
      life(AppLifecycleState.inactive);
      life(AppLifecycleState.resumed);
      await t.pump();
      await inset(t, 120); // the keyboard on its way back
      await inset(t, 250);
      await t.pump(const Duration(seconds: 1));
      expect(rows(t), closeTo(full - 250, 0.5));
      expect(link.resizes.length, sizes, reason: 'no resize at all');
    });

    testWidgets('back without the keyboard: the layout follows', (t) async {
      addTearDown(t.view.resetViewInsets);
      final fakes = TerminalFakes();
      await TerminalSecrets(
        fakes.store,
      ).saveImeHeights({'portrait': 250, 'landscape': 250});
      await openTerminal(t, setupDone: true, fakes: fakes);
      final full = rows(t);
      await inset(t, 250);
      await t.pump(const Duration(milliseconds: 50));
      void life(AppLifecycleState s) =>
          t.binding.handleAppLifecycleStateChanged(s);
      life(AppLifecycleState.inactive);
      life(AppLifecycleState.hidden);
      await closed(t);
      life(AppLifecycleState.inactive);
      life(AppLifecycleState.resumed);
      await t.pump(const Duration(seconds: 1));
      expect(rows(t), closeTo(full, 0.5));
    });

    testWidgets('a keyboard not seen before is taken when it settles, and '
        'kept', (t) async {
      addTearDown(t.view.resetViewInsets);
      final env = await openTerminal(t, setupDone: true);
      final full = rows(t);
      await inset(t, 120);
      expect(rows(t), closeTo(full, 0.5));
      await t.pump(const Duration(milliseconds: 50));
      await t.pump();
      expect(rows(t), closeTo(full - 120, 0.5));
      final kept = await TerminalSecrets(env.terminal.store).loadImeHeights();
      expect(kept.values.single, closeTo(120, 0.5));
      await closed(t);
      await t.pump(const Duration(milliseconds: 50));
    });
  });

  testWidgets('a changed host key stops with the details, no retry', (t) async {
    final fakes = TerminalFakes();
    fakes.dialer.hostKey = (testHostKeyType, otherHostKey);
    await openTerminal(t, setupDone: true, fakes: fakes);

    expect(find.byKey(const Key('terminal.refused')), findsOneWidget);
    expect(find.byKey(const Key('terminal.state.refused')), findsOneWidget);
    expect(find.byKey(const Key('terminal.dot.refused')), findsOneWidget);
    await frames(t, 20);
    expect(fakes.dialer.opens, hasLength(1));

    await t.tap(find.byKey(const Key('terminal.showDetails')));
    await frames(t);
    expect(find.text(testHostKey), findsOneWidget);
    expect(find.text(otherHostKey), findsOneWidget);
    await t.tap(find.byKey(const Key('terminal.forgetVerify')));
    // the redial after forgetting can lag under a full-suite load
    for (var i = 0; i < 40; i++) {
      await t.pump(const Duration(milliseconds: 50));
      if (find.byKey(const Key('terminal.fingerprint')).evaluate().isNotEmpty) {
        break;
      }
      await t.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 10)),
      );
    }
    expect(find.byKey(const Key('terminal.fingerprint')), findsOneWidget);
  });

  testWidgets('a dropped connection shows Reconnecting, then comes back', (
    t,
  ) async {
    final env = await openTerminal(t, setupDone: true);
    final fakes = env.terminal;
    fakes.dialer.failures.add(const SshUnreachable('timed out'));
    fakes.dialer.last.end(SshEnd.connectionLost);
    await t.pump();
    await t.pump(const Duration(milliseconds: 5));
    expect(
      find.byKey(const Key('terminal.state.reconnecting')),
      findsOneWidget,
    );
    expect(find.textContaining('Reconnecting · attempt'), findsOneWidget);
    await frames(t);
    expect(find.byKey(const Key('terminal.state.none')), findsOneWidget);
    expect(fakes.dialer.opens, hasLength(3));
  });

  testWidgets('Disconnect from ⋯, then tap the line to reconnect', (t) async {
    final env = await openTerminal(t, setupDone: true);
    await t.tap(find.byKey(const Key('terminal.menu')));
    await frames(t, 8);
    await t.tap(find.text('Disconnect'));
    await frames(t);
    final c = ProviderScope.containerOf(
      t.element(find.byType(TerminalScreen)),
    ).read(terminalServiceProvider).connection;
    expect(c.phase, TermPhase.offline);
    expect(c.offlineReason, OfflineReason.user);
    expect(find.text('Disconnected – tap to reconnect'), findsOneWidget);

    await t.tap(find.byKey(const Key('terminal.state.offline')));
    await frames(t);
    expect(find.byKey(const Key('terminal.state.none')), findsOneWidget);
    expect(env.terminal.dialer.opens, hasLength(2));
  });

  testWidgets('Ctrl on the extra row: armed, then locked', (t) async {
    await openTerminal(t, setupDone: true);
    final container = ProviderScope.containerOf(
      t.element(find.byType(TerminalScreen)),
    );
    final keys = container.read(terminalServiceProvider).connection.keys;
    await t.tap(find.byKey(const ValueKey('terminal.key.Ctrl')));
    await t.pump();
    expect(keys.ctrl, StickyState.armed);
    await t.tap(find.byKey(const ValueKey('terminal.key.Ctrl')));
    await t.pump();
    expect(keys.ctrl, StickyState.locked);
  });

  testWidgets('H3a: the extra row – a light tick per key, the key gives '
      'under the finger; sticky Ctrl says armed, locked and let go', (t) async {
    final env = await openTerminal(t, setupDone: true);
    Future<void> gap() =>
        t.runAsync(() => Future<void>.delayed(Haptics.minGap * 2));
    await gap();
    env.haptics.played.clear();
    await t.tap(find.byKey(const ValueKey('terminal.key.Esc')));
    await t.pump();
    expect(env.haptics.names, ['tick 0.35']);

    final ctrl = find.byKey(const ValueKey('terminal.key.Ctrl'));
    for (final said in ['tick 0.60', 'tick 0.60 + tick 0.80', 'lowTick 0.40']) {
      await gap();
      env.haptics.played.clear();
      await t.tap(ctrl);
      await t.pump();
      expect(env.haptics.names, [said]);
    }

    final tab = find.byKey(const ValueKey('terminal.key.Tab'));
    final g = await t.startGesture(t.getCenter(tab));
    await t.pump();
    await t.pump(const Duration(milliseconds: 100));
    final scale = t
        .widget<Transform>(
          find.descendant(of: tab, matching: find.byType(Transform)).first,
        )
        .transform
        .storage[0]; // x (getMaxScaleOnAxis counts z's 1)
    expect(scale, lessThan(1));
    await g.up();
    await frames(t);
  });

  testWidgets('keystrokes from the extra row reach the desktop', (t) async {
    final env = await openTerminal(t, setupDone: true);
    await t.tap(find.byKey(const ValueKey('terminal.key.Esc')));
    await t.tap(find.byKey(const ValueKey('terminal.key.|')));
    await t.pump();
    expect(env.terminal.dialer.last.written, '\x1b|');
  });

  TerminalService service(WidgetTester t) => ProviderScope.containerOf(
    t.element(find.byType(TerminalScreen)),
  ).read(terminalServiceProvider);

  testWidgets('the extra row: page 2 by a swipe, its keys reach the '
      'desktop, the row remembers its page (T2b-2)', (t) async {
    final env = await openTerminal(t, setupDone: true);
    final link = env.terminal.dialer.last;
    expect(find.byKey(const ValueKey('terminal.key.PgUp')), findsNothing);
    await t.fling(
      find.byKey(const Key('terminal.extraKeys.pages')),
      const Offset(-300, 0),
      1000,
    );
    await frames(t, 20);
    expect(find.byKey(const ValueKey('terminal.key.PgUp')), findsOneWidget);
    expect(find.byKey(const ValueKey('terminal.key.Tab')), findsNothing);
    expect(service(t).extraKeysPage, 1);
    for (final k in ['PgUp', 'F10', 'Del']) {
      await t.tap(find.byKey(ValueKey('terminal.key.$k')));
    }
    await t.tap(
      find.byKey(ValueKey('terminal.key.${DelveIcons.backspace.codePoint}')),
    );
    await t.pump();
    expect(link.written, '\x1b[5~\x1b[21~\x1b[3~\x7f');
  });

  testWidgets('a pinch sets the font size in whole steps up to 20 sp, shows '
      'the size and the columns × rows for a second, and is no tap (T2b-2)', (
    t,
  ) async {
    final env = await openTerminal(t, setupDone: true);
    final link = env.terminal.dialer.last;
    final mid = t.getCenter(find.byKey(const Key('terminal.scroll')));
    final a = await t.startGesture(mid - const Offset(40, 0), pointer: 7);
    final b = await t.startGesture(mid + const Offset(40, 0), pointer: 8);
    await t.pump();
    for (var i = 0; i < 4; i++) {
      await a.moveBy(const Offset(-10, 0));
      await b.moveBy(const Offset(10, 0));
      await t.pump();
    }
    // 80 px apart → 160: twice 13 sp, kept at 20
    expect(service(t).fontSize, 20);
    await frames(t, 2);
    final chip = find.byKey(const Key('terminal.pinch.chip'));
    final term = service(t).connection.terminal;
    expect(
      t
          .widget<Text>(find.descendant(of: chip, matching: find.byType(Text)))
          .data,
      '20 sp · ${term.viewWidth} × ${term.viewHeight}',
    );
    double opacity() => t
        .widget<AnimatedOpacity>(
          find.ancestor(of: chip, matching: find.byType(AnimatedOpacity)).first,
        )
        .opacity;
    expect(opacity(), 1);
    await a.up();
    await b.up();
    await frames(t, 4);
    expect(link.written, isNot(contains('\x1b[<')), reason: 'no click');
    await t.pump(const Duration(seconds: 1));
    await frames(t, 4);
    expect(opacity(), 0);
  });

  group('selection (T2b)', () {
    /// The middle of [cell] on the screen.
    Offset at(WidgetTester t, CellOffset cell) {
      final render = t
          .state<TerminalViewState>(find.byType(TerminalView))
          .renderTerminal;
      final size = render.cellSize;
      return render.localToGlobal(
        render.getOffset(cell) + Offset(size.width / 2, size.height / 2),
      );
    }

    TerminalView view(WidgetTester t) =>
        t.widget<TerminalView>(find.byType(TerminalView));

    String? selected(WidgetTester t) {
      final range = view(t).controller!.selection;
      return range == null ? null : view(t).terminal.buffer.getText(range);
    }

    int shows(WidgetTester t) =>
        t.testTextInput.log.where((c) => c.method == 'TextInput.show').length;

    /// tmux in its alternate screen, with the mouse on, showing [text].
    Future<FakeSshLink> tmux(WidgetTester t, String text) async {
      final env = await openTerminal(t, setupDone: true);
      final link = env.terminal.dialer.last;
      link.send('\x1b[?1049h\x1b[?1000h\x1b[?1006h$text');
      await frames(t, 2);
      return link;
    }

    Future<void> longPress(WidgetTester t, CellOffset cell) async {
      await t.longPressAt(at(t, cell));
      await frames(t, 4);
    }

    final toolbar = find.byKey(const Key('terminal.select.toolbar'));

    testWidgets('a long press selects the word: no keyboard, no click for '
        'tmux; Copy puts it on the clipboard', (t) async {
      final link = await tmux(t, 'hello world');
      final before = shows(t);
      await longPress(t, const CellOffset(1, 0));
      expect(selected(t), 'hello');
      expect(
        view(t).theme.selection.a,
        0,
        reason: 'drawn reversed, not by xterm',
      );
      expect(toolbar, findsOneWidget);
      expect(find.byKey(const Key('terminal.select.start')), findsOneWidget);
      expect(find.byKey(const Key('terminal.select.end')), findsOneWidget);
      expect(shows(t), before, reason: 'no keyboard');
      expect(link.written, isNot(contains('\x1b[<')), reason: 'no click');

      String? copied;
      t.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        (call) async {
          if (call.method == 'Clipboard.setData') {
            copied = (call.arguments as Map)['text'] as String?;
          }
          return null;
        },
      );
      addTearDown(
        () => t.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          SystemChannels.platform,
          null,
        ),
      );
      await t.tap(find.byKey(const Key('terminal.select.copy')));
      // the text input is closed first, so the keyboard offers the copy
      await frames(t, 4);
      expect(copied, 'hello');
      expect(find.text('Copied 1 line'), findsOneWidget);
      expect(toolbar, findsNothing);
      expect(selected(t), isNull);
    });

    testWidgets('dragging the end handle takes in the next word, nothing '
        'goes to tmux', (t) async {
      final link = await tmux(t, 'hello world');
      await longPress(t, const CellOffset(1, 0));
      final cell = t
          .state<TerminalViewState>(find.byType(TerminalView))
          .renderTerminal
          .cellSize;
      await t.drag(
        find.byKey(const Key('terminal.select.end')),
        Offset(cell.width * 6, 0),
      );
      await frames(t, 4);
      expect(selected(t), 'hello world');
      expect(toolbar, findsOneWidget);
      expect(link.written, isNot(contains('\x1b[<')));
    });

    testWidgets('a tap ends the selection without a click; the next tap '
        'clicks for tmux and brings the keyboard', (t) async {
      final link = await tmux(t, 'hello world');
      await longPress(t, const CellOffset(1, 0));
      final before = shows(t);
      await t.tapAt(at(t, const CellOffset(3, 12)));
      await frames(t, 2);
      expect(selected(t), isNull);
      expect(toolbar, findsNothing);
      expect(link.written, isNot(contains('\x1b[<')));
      expect(shows(t), before);

      await t.tapAt(at(t, const CellOffset(3, 12)));
      await frames(t, 2);
      expect(link.written, contains('\x1b[<0;'));
      expect(shows(t), greaterThan(before));
    });

    testWidgets('a scroll keeps the selection; it moves with its lines '
        '(T2b phone test)', (t) async {
      final link = await tmux(t, 'hello world');
      await longPress(t, const CellOffset(1, 0));
      expect(selected(t), 'hello');
      await t.drag(
        find.byKey(const Key('terminal.scroll')),
        const Offset(0, 200),
      );
      await frames(t, 4);
      expect(link.written, contains('\x1b[<64;'));
      expect(selected(t), 'hello');
      expect(toolbar, findsOneWidget);
      // tmux answers by scrolling the pane down two lines
      link.send('\x1b[1;20r\x1b[2T\x1b[r');
      await frames(t, 4);
      expect(selected(t), 'hello');
      expect(view(t).controller!.selection!.normalized.begin.y, 2);
      expect(toolbar, findsOneWidget);
      // and a long press on a line it moved still selects (it stayed
      // attached)
      await longPress(t, const CellOffset(8, 2));
      expect(selected(t), 'world');
    });

    testWidgets('the toolbar: Copy, Chat and Paste; Paste sends the '
        'clipboard to the shell and ends the selection', (t) async {
      final link = await tmux(t, 'hello world');
      await longPress(t, const CellOffset(1, 0));
      expect(find.text('Copy'), findsOneWidget);
      expect(find.text('Chat'), findsOneWidget);
      expect(find.text('Paste'), findsOneWidget);
      t.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        (call) async => call.method == 'Clipboard.getData'
            ? <String, dynamic>{'text': 'ls -la'}
            : null,
      );
      addTearDown(
        () => t.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          SystemChannels.platform,
          null,
        ),
      );
      await t.tap(find.byKey(const Key('terminal.select.paste')));
      await frames(t, 2);
      expect(link.written, contains('ls -la'));
      expect(toolbar, findsNothing);
      expect(selected(t), isNull);
    });

    testWidgets('H3a: the long press that takes a word fires; the end '
        'handle gives a grain as it moves on', (t) async {
      final env = await openTerminal(t, setupDone: true);
      env.terminal.dialer.last.send(
        '\x1b[?1049h\x1b[?1000h\x1b[?1006hhello world',
      );
      await frames(t, 2);
      Future<void> gap() =>
          t.runAsync(() => Future<void>.delayed(Haptics.minGap * 2));
      await gap();
      env.haptics.played.clear();
      await longPress(t, const CellOffset(1, 0));
      expect(env.haptics.names, ['click 1.00']);
      await gap();
      final cell = t
          .state<TerminalViewState>(find.byType(TerminalView))
          .renderTerminal
          .cellSize;
      await t.drag(
        find.byKey(const Key('terminal.select.end')),
        Offset(cell.width * 6, 0),
      );
      await frames(t, 4);
      expect(selected(t), 'hello world');
      expect(env.haptics.names.first, 'click 1.00');
      expect(env.haptics.names, contains('tick 0.25'));
    });

    testWidgets('Send to chat: the chat picker, the selection as a code '
        'block with the cursor on an empty line above it', (t) async {
      await tmux(t, 'hello world');
      await longPress(t, const CellOffset(7, 0));
      await t.tap(find.byKey(const Key('terminal.select.send')));
      await frames(t, 6);
      expect(find.byType(ShareScreen), findsOneWidget);
      final field = t.widget<TextField>(
        find.byKey(const Key('composer.field')),
      );
      expect(field.controller!.text, '\n```\nworld\n```');
      expect(
        field.controller!.selection,
        const TextSelection.collapsed(offset: 0),
      );
    });
  });

  group('settings', () {
    Future<void> openTerminalSettings(WidgetTester t) async {
      await t.tap(find.byKey(const Key('terminal.menu')));
      await frames(t, 8);
      await t.tap(find.text('Terminal settings'));
      await frames(t);
    }

    testWidgets('from More → Settings, with the port in the summary', (
      t,
    ) async {
      await pumpDelve(t, settle: false);
      await t.tap(navItem('More'));
      await frames(t);
      await t.tap(find.text('Settings'));
      await frames(t);
      final row = find.byKey(const Key('settings.terminal'));
      await t.scrollUntilVisible(
        row,
        200,
        scrollable: find
            .descendant(
              of: find.byType(SettingsScreen),
              matching: find.byType(Scrollable),
            )
            .first,
      );
      expect(
        find.text('Background connection off · port 2222'),
        findsOneWidget,
      );
      await t.ensureVisible(row);
      await frames(t);
      await t.tap(row);
      await frames(t);
      expect(find.byKey(const Key('terminalSettings.list')), findsOneWidget);
    });

    testWidgets('keep connected in background: the switch runs the service '
        'and asks about the battery; the warning row while not exempt', (
      t,
    ) async {
      final env = await openTerminal(t, setupDone: true);
      final keep = env.terminal.keepAlive;
      await openTerminalSettings(t);
      final toggle = find.byKey(const Key('terminalSettings.background'));
      expect(t.widget<SwitchListTile>(toggle).value, isFalse);
      expect(t.widget<SwitchListTile>(toggle).onChanged, isNotNull);
      await t.tap(toggle);
      await frames(t, 6);
      expect(t.widget<SwitchListTile>(toggle).value, isTrue);
      expect(keep.starts, ['Terminal connected · delve-1']);
      expect(keep.exemptRequests, 1);
      expect(find.byKey(const Key('terminalSettings.battery')), findsOneWidget);
      expect(
        await TerminalSecrets(env.terminal.store).loadKeepConnected(),
        isTrue,
      );

      keep.exempt = true;
      await t.tap(find.byKey(const Key('terminalSettings.battery')));
      await frames(t, 2);
      expect(keep.exemptRequests, 2);

      await t.tap(toggle);
      await frames(t, 6);
      expect(keep.running, isFalse);
    });

    testWidgets('font size steps and is kept', (t) async {
      final env = await openTerminal(t, setupDone: true);
      await openTerminalSettings(t);
      expect(find.text('13 sp'), findsOneWidget);
      await t.tap(find.byKey(const Key('terminalSettings.fontUp')));
      await frames(t, 4);
      expect(find.text('14 sp'), findsOneWidget);
      expect(await TerminalSecrets(env.terminal.store).loadFontSize(), 14);
    });

    testWidgets('the trusted host key and Forget', (t) async {
      final env = await openTerminal(t, setupDone: true);
      await openTerminalSettings(t);
      expect(find.text('Trusted since 3 Nov 2026'), findsOneWidget);
      expect(find.text(testHostKey), findsOneWidget);
      final forget = find.byKey(const Key('terminalSettings.forget'));
      await t.scrollUntilVisible(
        forget,
        200,
        scrollable: find
            .descendant(
              of: find.byKey(const Key('terminalSettings.list')),
              matching: find.byType(Scrollable),
            )
            .first,
      );
      await t.tap(forget);
      await frames(t, 4);
      await t.tap(find.byKey(const Key('terminalSettings.forget.confirm')));
      await frames(t);
      expect(find.text('Not verified yet'), findsOneWidget);
      final secrets = TerminalSecrets(env.terminal.store);
      expect(await secrets.pinned('archlinux.example.ts.net:2222'), isNull);
    });

    testWidgets('host & port change in a dialog', (t) async {
      final env = await openTerminal(t, setupDone: true);
      await openTerminalSettings(t);
      await t.tap(find.byKey(const Key('terminalSettings.target')));
      await frames(t, 4);
      await t.enterText(
        find.byKey(const Key('terminalSettings.dialog.port')),
        '2200',
      );
      await t.pump();
      await t.tap(find.byKey(const Key('terminalSettings.dialog.save')));
      await frames(t);
      expect(find.byType(AlertDialog), findsNothing, reason: 'dialog closed');
      final svc = ProviderScope.containerOf(
        t.element(find.byKey(const Key('terminalSettings.list'))),
      ).read(terminalServiceProvider);
      expect(svc.config.port, 2200, reason: 'the service took the port');
      expect(find.text('csakos@archlinux.example.ts.net:2200'), findsOneWidget);
      final saved = await TerminalSecrets(env.terminal.store).loadConfig();
      expect(saved!.port, 2200);
    });
  });

  testWidgets("after a scroll (tmux's copy mode) xterm draws no cursor and "
      'a key goes to the shell, `q` first; Tab is the first extra key '
      '(T2b phone test)', (t) async {
    final env = await openTerminal(t, setupDone: true);
    final link = env.terminal.dialer.last;
    // tmux with the mouse on; the shell's cursor at column 2 of row 2
    link.send('\x1b[?1049h\x1b[?1000h\x1b[?1006h\x1b[3;3H');
    await frames(t, 2);
    final term =
        t.widget<TerminalView>(find.byType(TerminalView)).terminal
            as TmuxTerminal;
    const text = '[2/50]';
    final from = term.viewWidth - text.length + 1;
    link.send('\x1b[1;${from}H\x1b[30;43m$text\x1b[0m\x1b[10;1H');
    await frames(t, 2);
    expect(term.inCopyMode, isTrue);
    expect(term.cursorVisibleMode, isFalse);
    expect(term.promptCursor, CellOffset(2, term.buffer.scrollBack + 4));

    await t.tap(find.byKey(const ValueKey('terminal.key.|')));
    await t.pump();
    expect(link.written, endsWith('q|'));
    expect(term.inCopyMode, isFalse);

    double left(String label) =>
        t.getTopLeft(find.byKey(ValueKey('terminal.key.$label'))).dx;
    for (final other in ['Esc', 'Ctrl', 'Alt']) {
      expect(left('Tab'), lessThan(left(other)), reason: other);
    }
    await t.tap(find.byKey(const ValueKey('terminal.key.Tab')));
    await t.pump();
    expect(link.written, endsWith('q|\t'));
  });

  testWidgets('a fling up with copy mode at the top of the history ends at '
      'once, so the next tap is a tap: a click and the keyboard (T3 phone '
      'test: after a flick in a new session, "[0/0]", the keyboard needed a '
      'second tap)', (t) async {
    final env = await openTerminal(t, setupDone: true);
    final link = env.terminal.dialer.last;
    link.send('\x1b[?1049h\x1b[?1000h\x1b[?1006h\x1b[1;1H~ > \x1b[1;5H');
    await frames(t, 2);
    final term = service(t).connection.terminal;
    // a new session: tmux's copy mode has nothing to go up to
    const text = '[0/0]';
    final from = term.viewWidth - text.length + 1;
    link.send('\x1b[1;${from}H\x1b[30;43m$text\x1b[0m\x1b[1;5H');
    await frames(t, 2);
    expect(term.copyAtTop, isTrue);
    final scroll = find.byKey(const Key('terminal.scroll'));
    await t.runAsync(() => Future<void>.delayed(Haptics.minGap * 2));
    await t.fling(scroll, const Offset(0, 300), 3000);
    await frames(t, 2);
    // H3a: the fling meets the end – a knock, about as strong as it gets
    final knocks = env.haptics.names.where((n) => n.startsWith('lowTick'));
    expect(knocks, hasLength(1));
    expect(double.parse(knocks.single.split(' ').last), greaterThan(0.6));
    final sent = link.written.length;
    await frames(t, 4);
    expect(link.written.length, sent, reason: 'no wheel steps after the drag');
    int shows() =>
        t.testTextInput.log.where((c) => c.method == 'TextInput.show').length;
    final before = shows();
    await t.tap(scroll);
    await frames(t, 2);
    expect(link.written.substring(sent), contains('\x1b[<0;'), reason: 'click');
    expect(shows(), greaterThan(before), reason: 'the keyboard');
  });
}
