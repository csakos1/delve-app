import 'package:delve/app/layout.dart';
import 'package:delve/theme/delve_theme.dart';
import 'package:delve/ui/widgets/page_scaffolds.dart';
import 'package:delve/ui/widgets/status_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

/// Rule C (round 13e): one top bar for every sub-page – the page colour at
/// rest, surface-2 once content is under it, no fade; and Status text instead
/// of chips.
void main() {
  const page = Color(0xFF111213);
  const surface2 = Color(0xFF202124);

  Widget app(Widget home, {bool desktop = false}) {
    final theme = buildDelveTheme();
    return MaterialApp(
      theme: desktop ? delveDesktopTheme(theme) : theme,
      home: desktop ? DesktopLayout(child: home) : home,
    );
  }

  Widget subPage({Widget? body}) => Scaffold(
    appBar: SubPageBar(
      title: 'System',
      actions: [
        IconButton(
          key: const Key('act'),
          onPressed: () {},
          icon: const Icon(Icons.refresh),
        ),
      ],
    ),
    body:
        body ??
        ListView(
          key: const Key('list'),
          children: [
            // a sideways scroller first: it says nothing about the bar
            SizedBox(
              height: 48,
              child: ListView(
                key: const Key('chips'),
                scrollDirection: Axis.horizontal,
                children: [
                  for (var i = 0; i < 20; i++)
                    const SizedBox(width: 80, child: Text('chip')),
                ],
              ),
            ),
            for (var i = 0; i < 60; i++)
              SizedBox(height: 48, child: Text('row $i')),
          ],
        ),
  );

  Color barColour(WidgetTester t) =>
      t.widget<AppBar>(find.byKey(const Key('subPage.bar'))).backgroundColor!;

  group('SubPageBar', () {
    testWidgets('the page colour at rest, surface-2 with content under it, '
        'back to the page colour at the top', (t) async {
      await t.pumpWidget(app(subPage()));
      expect(barColour(t), page);
      // no fade under the bar
      expect(find.byType(UnderBarFade), findsNothing);

      await t.drag(find.byKey(const Key('list')), const Offset(0, -300));
      await t.pump();
      // the colour eases over 150 ms
      await t.pump(const Duration(milliseconds: 75));
      final half = barColour(t);
      expect(half, isNot(page));
      expect(half, isNot(surface2));
      await t.pumpAndSettle();
      expect(barColour(t), surface2);

      await t.drag(find.byKey(const Key('list')), const Offset(0, 1000));
      await t.pumpAndSettle();
      expect(barColour(t), page);
    });

    testWidgets('a sideways scroller does not tint it', (t) async {
      await t.pumpWidget(app(subPage()));
      await t.drag(find.byKey(const Key('chips')), const Offset(-300, 0));
      await t.pumpAndSettle();
      expect(barColour(t), page);
    });

    testWidgets('a page shorter than the screen never tints', (t) async {
      await t.pumpWidget(
        app(
          subPage(
            body: ListView(
              key: const Key('list'),
              children: const [SizedBox(height: 48, child: Text('one'))],
            ),
          ),
        ),
      );
      await t.drag(find.byKey(const Key('list')), const Offset(0, -300));
      await t.pumpAndSettle();
      expect(barColour(t), page);
    });

    testWidgets('with animations off the colour switches at once', (t) async {
      t.platformDispatcher.accessibilityFeaturesTestValue =
          const FakeAccessibilityFeatures(disableAnimations: true);
      addTearDown(t.platformDispatcher.clearAccessibilityFeaturesTestValue);
      await t.pumpWidget(app(subPage()));
      await t.drag(find.byKey(const Key('list')), const Offset(0, -300));
      await t.pump();
      await t.pump();
      expect(barColour(t), surface2);
    });

    testWidgets('56 dp; back 4 from the left, the title from 56, the last '
        'action 4 from the right', (t) async {
      await t.pumpWidget(app(subPage()));
      // (the test view has no status bar)
      expect(t.getSize(find.byKey(const Key('subPage.bar'))).height, 56);
      expect(t.getTopLeft(find.byType(BackButton)).dx, 4);
      expect(t.getTopLeft(find.text('System')).dx, 56);
      final width = t.getSize(find.byType(Scaffold)).width;
      expect(t.getTopRight(find.byKey(const Key('act'))).dx, width - 4);
      final title = t.widget<Text>(find.text('System'));
      expect(title.maxLines, 1);
      expect(title.overflow, TextOverflow.ellipsis);
    });

    testWidgets('the desktop keeps its surface-2 bar', (t) async {
      await t.pumpWidget(app(subPage(), desktop: true));
      final bar = t.widget<AppBar>(find.byKey(const Key('subPage.bar')));
      expect(bar.backgroundColor, isNull);
      final ctx = t.element(find.byKey(const Key('subPage.bar')));
      expect(Theme.of(ctx).appBarTheme.backgroundColor, surface2);
    });
  });

  testWidgets('Status text: mono 13 / 18, weight 500, the icon 16 FILL 1 '
      '5 dp before the word, no container', (t) async {
    await t.pumpWidget(
      app(
        const Scaffold(
          body: Center(
            child: StatusText(
              kind: StatusKind.alert,
              icon: DelveIcons.error,
              label: 'Check failed',
            ),
          ),
        ),
      ),
    );
    final text = t.widget<Text>(find.text('Check failed'));
    expect(text.style!.fontSize, 13);
    expect(text.style!.height! * 13, closeTo(18, 0.001));
    expect(text.style!.fontWeight, FontWeight.w500);
    expect(text.style!.color, DelveColors.dark.alertFg);
    expect(text.softWrap, isFalse);
    final icon = t.widget<Icon>(find.byType(Icon));
    expect(icon.size, 16);
    expect(icon.fill, 1);
    expect(
      t.getTopLeft(find.text('Check failed')).dx -
          t.getTopRight(find.byType(Icon)).dx,
      5,
    );
    expect(
      find.descendant(
        of: find.byType(StatusText),
        matching: find.byType(DecoratedBox),
      ),
      findsNothing,
    );
  });
}
