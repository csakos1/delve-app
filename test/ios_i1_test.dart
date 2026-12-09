import 'package:delve/api/models/models.dart';
import 'package:delve/app/platform.dart';
import 'package:delve/data/db/store.dart';
import 'package:delve/theme/delve_nav_bar.dart';
import 'package:delve/ui/shell/nav_bar.dart';
import 'package:delve/ui/widgets/terminal_scroll.dart';
import 'package:delve/ui/widgets/terminal_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:xterm/xterm.dart';

import 'support/harness.dart';
import 'support/terminal_fakes.dart';
import 'support/ws_fixtures.dart';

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

/// One chat, so the phone's Chats search can open (an empty list has none).
Future<void> _oneChat(TestEnv env) => env.db.putConversation(
  Conversation.fromJson(
    sample('conversation', {'id': 'c_1', 'title': 'Kernel'}),
  ),
);

/// The empty list under the one chat, above the nav bar: no button there.
const _emptyList = Offset(224, 600);

/// The phone's Chats search open, its field focused (the keyboard up).
Future<void> _searchFocused(WidgetTester t) async {
  await t.tap(find.byKey(const Key('chats.search')));
  await t.pumpAndSettle();
  await t.showKeyboard(find.byKey(const Key('chats.searchField')));
  await t.pumpAndSettle();
  expect(_searchFocus(t).hasFocus, isTrue);
}

FocusNode _searchFocus(WidgetTester t) => t
    .widget<EditableText>(
      find.descendant(
        of: find.byKey(const Key('chats.searchField')),
        matching: find.byType(EditableText),
      ),
    )
    .focusNode;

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

  group('I1c', () {
    test('the iOS caps: a touch outside puts the keyboard away, the nav bar '
        'over the home indicator', () {
      expect(_iphone.keyboardTapAway && _ipad.keyboardTapAway, isTrue);
      expect(_iphone.homeIndicator, isTrue);
      expect(PlatformCaps.android.keyboardTapAway, isFalse);
      expect(PlatformCaps.android.homeIndicator, isFalse);
      expect(_linux.keyboardTapAway || _linux.homeIndicator, isFalse);
    });

    test('the nav bar: 7 above the iPhone\'s home indicator, not 8 above '
        'its whole area; Android as it was', () {
      expect(DelveNavBar.bottomFor(34, homeIndicator: true), 20);
      expect(DelveNavBar.bottomFor(0, homeIndicator: true), 14);
      expect(DelveNavBar.bottomFor(34), 42);
      expect(DelveNavBar.bottomFor(24), 21);
    });

    testWidgets('the iPhone: the bar\'s bottom 20 above the screen\'s', (
      t,
    ) async {
      t.view.padding = const FakeViewPadding(top: 62 * 3, bottom: 34 * 3);
      t.view.viewPadding = const FakeViewPadding(top: 62 * 3, bottom: 34 * 3);
      addTearDown(t.view.resetPadding);
      addTearDown(t.view.resetViewPadding);
      await pumpDelve(t, caps: _iphone);
      final screen = t.view.physicalSize.height / t.view.devicePixelRatio;
      expect(
        t.getBottomLeft(find.byKey(const Key('nav.bar'))).dy,
        closeTo(screen - 20, 0.5),
      );
    });

    testWidgets('iOS: a touch outside the search field puts the keyboard '
        'away', (t) async {
      await pumpDelve(t, caps: _iphone, before: _oneChat);
      await _searchFocused(t);
      await t.tapAt(_emptyList);
      await t.pumpAndSettle();
      expect(_searchFocus(t).hasFocus, isFalse);
    });

    testWidgets('Android: the field keeps the keyboard (back puts it away)', (
      t,
    ) async {
      await pumpDelve(t, before: _oneChat);
      await _searchFocused(t);
      await t.tapAt(_emptyList);
      await t.pumpAndSettle();
      expect(_searchFocus(t).hasFocus, isTrue);
    });

    testWidgets('the iPad: the pages feel the keyboard less the status bar '
        'row it covers first', (t) async {
      t.view.viewInsets = const FakeViewPadding(bottom: 300);
      addTearDown(t.view.resetViewInsets);
      await pumpDelve(t, caps: _ipad, window: _ipadWide);
      expect(
        MediaQuery.viewInsetsOf(
          t.element(find.byKey(const Key('desktop.rail'))),
        ).bottom,
        300 - 24,
      );
    });

    testWidgets('the iPad: the Chats search is a finger\'s 40', (t) async {
      await pumpDelve(t, caps: _ipad, window: _ipadWide);
      await t.tap(find.byKey(const Key('chats.search')));
      await t.pumpAndSettle();
      expect(t.getSize(find.byKey(const Key('chats.searchField'))).height, 40);
    });

    testWidgets('the iPad: the Terminal has the extra keys; a drag scrolls '
        '(no mouse)', (t) async {
      final terminal = TerminalFakes();
      await pumpDelve(
        t,
        caps: _ipad,
        window: _ipadWide,
        settle: false,
        terminal: terminal,
        before: (_) => terminal.setUpDone(),
      );
      await _frames(t);
      await t.tap(find.byKey(const Key('rail.terminal')));
      await _frames(t, 20);
      expect(find.byKey(const Key('terminal.body')), findsOneWidget);
      expect(find.byType(ExtraKeys), findsOneWidget);
      expect(
        t
            .widget<TerminalScrollLayer>(
              find.byKey(const Key('terminal.scroll')),
            )
            .mouse,
        isFalse,
      );
    });
  });
}
