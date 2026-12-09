import 'package:delve/app/platform.dart';
import 'package:delve/ui/shell/nav_bar.dart';
import 'package:delve/ui/widgets/terminal_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:xterm/xterm.dart';

import 'support/harness.dart';
import 'support/terminal_fakes.dart';

final _iphone = PlatformCaps.ios(tablet: false);
final _ipad = PlatformCaps.ios(tablet: true);
final _linux = PlatformCaps.linux(host: 'archlinux');

/// The iPad Air (4th generation) on its side, in dp.
const _ipadWide = Size(1180, 820);

Future<void> _frames(WidgetTester t, [int n = 10]) async {
  for (var i = 0; i < n; i++) {
    await t.pump(const Duration(milliseconds: 50));
  }
}

/// The app paired, the terminal set up, the Terminal tab open (the phone).
Future<void> _terminal(WidgetTester t, PlatformCaps caps) async {
  final terminal = TerminalFakes();
  await pumpDelve(
    t,
    settle: false,
    caps: caps,
    terminal: terminal,
    before: (_) => terminal.setUpDone(),
  );
  await t.tap(
    find.descendant(
      of: find.byType(FloatingNavBar),
      matching: find.text('Terminal'),
    ),
  );
  await _frames(t);
}

void main() {
  group('the keyboard-down key (I1, N1087)', () {
    test('iOS only: Android has its back gesture, Linux no on-screen '
        'keyboard', () {
      expect(_iphone.hideKeyboardKey && _ipad.hideKeyboardKey, isTrue);
      expect(PlatformCaps.android.hideKeyboardKey, isFalse);
      expect(_linux.hideKeyboardKey, isFalse);
    });

    testWidgets('the iPhone: the extra keys end with it; it closes the '
        'input, a tap on the terminal opens it again', (t) async {
      await _terminal(t, _iphone);
      expect(find.byKey(const Key('terminal.extraKeys.hide')), findsOneWidget);
      final view = t.state<TerminalViewState>(find.byType(TerminalView));

      await t.tap(find.byKey(const Key('terminal.scroll')));
      await _frames(t, 2);
      expect(view.hasInputConnection, isTrue);

      t.widget<ExtraKeys>(find.byType(ExtraKeys)).onHideKeyboard!();
      await _frames(t, 2);
      expect(view.hasInputConnection, isFalse);

      await t.tap(find.byKey(const Key('terminal.scroll')));
      await _frames(t, 2);
      expect(view.hasInputConnection, isTrue);
    });

    testWidgets('Android: not there', (t) async {
      await _terminal(t, PlatformCaps.android);
      expect(find.byKey(const Key('terminal.extraKeys')), findsOneWidget);
      expect(find.byKey(const Key('terminal.extraKeys.hide')), findsNothing);
    });
  });

  group('the iPad (I1)', () {
    testWidgets('the shell keeps clear of the status bar; the status bar '
        'row stays at the bottom edge (I1b); the pages below see no padding', (
      t,
    ) async {
      t.view.padding = const FakeViewPadding(top: 24, bottom: 20);
      addTearDown(t.view.resetPadding);
      await pumpDelve(t, caps: _ipad, window: _ipadWide);

      expect(t.getTopLeft(find.byKey(const Key('desktop.rail'))).dy, 24);
      expect(
        t.getBottomLeft(find.byKey(const Key('desktop.statusBar'))).dy,
        _ipadWide.height,
      );
      expect(
        t
            .widget<ClipRRect>(find.byKey(const Key('desktop.content')))
            .borderRadius,
        const BorderRadius.only(
          topLeft: Radius.circular(14),
          bottomLeft: Radius.circular(14),
        ),
      );
      expect(
        MediaQuery.paddingOf(t.element(find.byKey(const Key('desktop.rail')))),
        EdgeInsets.zero,
      );
    });

    testWidgets('Linux: no padding, the content rounded at the bottom only', (
      t,
    ) async {
      await pumpDelve(t, caps: _linux, window: const Size(1440, 900));
      expect(t.getTopLeft(find.byKey(const Key('desktop.rail'))).dy, 0);
      expect(
        t.getBottomLeft(find.byKey(const Key('desktop.statusBar'))).dy,
        900,
      );
    });

    testWidgets('pairing: the phone\'s touch sizes, not the desktop\'s', (
      t,
    ) async {
      await pumpDelve(t, paired: false, caps: _ipad, window: _ipadWide);
      expect(find.text('Pair this iPad'), findsOneWidget);
      expect(
        t.getSize(find.byKey(const Key('pair.submit'))).height,
        greaterThanOrEqualTo(40),
      );
    });

    testWidgets('pairing on Linux keeps the desktop\'s controls', (t) async {
      await pumpDelve(
        t,
        paired: false,
        caps: _linux,
        window: const Size(1440, 900),
      );
      expect(
        t.getSize(find.byKey(const Key('pair.submit'))).height,
        lessThan(40),
      );
    });
  });
}
