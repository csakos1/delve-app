import 'package:delve/l10n/app_localizations.dart';
import 'package:delve/theme/delve_theme.dart';
import 'package:delve/ui/chat/markdown.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

const _command =
    'xdg-mime default qbittorrent-arnatious_qbittorrent.desktop '
    'x-scheme-handler/magnet';

/// An answer with a bash block and a block without a language; in the
/// desktop chat's selection area when [area].
Widget _answer({required bool area}) {
  final body = DelveMarkdown(
    data:
        'Register it:\n\n```bash\n$_command\n```\n\nThen:\n\n```\nplain\n```\n',
  );
  return MaterialApp(
    theme: delveDesktopTheme(buildDelveTheme()),
    localizationsDelegates: AppLocalizations.localizationsDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
    home: Scaffold(
      body: SizedBox(
        width: 420,
        child: area
            ? SelectionArea(contextMenuBuilder: null, child: body)
            : body,
      ),
    ),
  );
}

/// The platform's clipboard: [onSet] gets what is copied.
void _installClipboard(WidgetTester t, void Function(String?) onSet) {
  t.binding.defaultBinaryMessenger.setMockMethodCallHandler(
    SystemChannels.platform,
    (call) async {
      if (call.method == 'Clipboard.setData') {
        onSet((call.arguments as Map)['text'] as String?);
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
}

void main() {
  testWidgets('a code block: the language, a copy button, the code', (t) async {
    String? copied;
    _installClipboard(t, (v) => copied = v);
    await t.pumpWidget(_answer(area: false));
    final blocks = find.byKey(const Key('codeBlock'));
    expect(blocks, findsNWidgets(2));
    final languages = t
        .widgetList<Text>(find.byKey(const Key('codeBlock.language')))
        .map((w) => w.data)
        .toList();
    expect(languages, ['bash', 'code']);
    // the head is above the code
    final head = t.getRect(find.byKey(const Key('codeBlock.head')).first);
    final code = t.getRect(find.byKey(const Key('codeBlock.code')).first);
    expect(head.bottom <= code.top, isTrue);

    await t.tap(find.byKey(const Key('codeBlock.copy')).first);
    await t.pump();
    expect(copied, _command);
    expect(find.byTooltip('Copied'), findsOneWidget);
    await t.pump(const Duration(seconds: 3));
    expect(find.byTooltip('Copied'), findsNothing);
    expect(find.byTooltip('Copy code'), findsNWidgets(2));
  });

  testWidgets('in the chat selection area the code can be selected and '
      'copied with Ctrl+C', (t) async {
    String? copied;
    _installClipboard(t, (v) => copied = v);
    await t.pumpWidget(_answer(area: true));
    final code = find.byKey(const Key('codeBlock.code')).first;
    final rect = t.getRect(code);
    // a mouse drag over the first characters of the command
    final gesture = await t.startGesture(
      rect.centerLeft + const Offset(1, 0),
      kind: PointerDeviceKind.mouse,
    );
    await t.pump();
    await gesture.moveTo(rect.centerLeft + const Offset(80, 0));
    await t.pump();
    await gesture.up();
    await t.pumpAndSettle();
    await t.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
    await t.sendKeyEvent(LogicalKeyboardKey.keyC);
    await t.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
    await t.pump();
    expect(copied, isNotNull);
    expect(copied, isNotEmpty);
    expect(_command.startsWith(copied!), isTrue);
    // the head is never part of a selection
    expect(copied, isNot(contains('bash')));
  });
}
