import 'package:delve/app/layout.dart';
import 'package:delve/theme/delve_theme.dart';
import 'package:delve/ui/general/general_widgets.dart';
import 'package:delve/ui/widgets/page_scaffolds.dart';
import 'package:delve/ui/widgets/status_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

/// One rule for every bar (13e, then 13f): the bars keep the page colour,
/// and a 12 dp fade under them shows once content is scrolled under; Status
/// text instead of chips.
void main() {
  const page = Color(0xFF111213);

  Widget app(Widget home, {bool desktop = false}) {
    final theme = buildDelveTheme();
    return MaterialApp(
      theme: desktop ? delveDesktopTheme(theme) : theme,
      home: desktop ? DesktopLayout(child: home) : home,
    );
  }

  Widget subPage({Widget? body, bool fade = true}) => Scaffold(
    appBar: SubPageBar(
      title: 'System',
      fade: fade,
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
  double fade(WidgetTester t, [Key key = const Key('subPage.fade')]) => t
      .widget<AnimatedOpacity>(
        find.ancestor(
          of: find.byKey(key),
          matching: find.byType(AnimatedOpacity),
        ),
      )
      .opacity;

  group('SubPageBar', () {
    testWidgets('the page colour always; the fade under it shows while '
        'content is under it', (t) async {
      await t.pumpWidget(app(subPage()));
      expect(barColour(t), page);
      expect(fade(t), 0);

      await t.drag(find.byKey(const Key('list')), const Offset(0, -300));
      await t.pumpAndSettle();
      expect(barColour(t), page);
      expect(fade(t), 1);
      // right under the bar, 12 high, over the page
      final strip = find.byKey(const Key('subPage.fade'));
      expect(
        t.getTopLeft(strip).dy,
        t.getBottomLeft(find.byKey(const Key('subPage.bar'))).dy,
      );
      expect(t.getSize(strip).height, 12);
      final gradient =
          (t.widget<DecoratedBox>(strip).decoration as BoxDecoration).gradient!
              as LinearGradient;
      expect(gradient.colors.first, page);
      expect(gradient.colors.last.a, 0);

      await t.drag(find.byKey(const Key('list')), const Offset(0, 1000));
      await t.pumpAndSettle();
      expect(fade(t), 0);
    });

    testWidgets('a sideways scroller does not show it', (t) async {
      await t.pumpWidget(app(subPage()));
      await t.drag(find.byKey(const Key('chips')), const Offset(-300, 0));
      await t.pumpAndSettle();
      expect(fade(t), 0);
    });

    testWidgets('off: no fade under the bar (the page fades its list)', (
      t,
    ) async {
      await t.pumpWidget(
        app(
          subPage(
            fade: false,
            body: Column(
              children: [
                const SizedBox(height: 48, child: Text('fixed')),
                Expanded(
                  child: UnderBarFade(
                    whenScrolled: true,
                    child: ListView(
                      key: const Key('list'),
                      children: [
                        for (var i = 0; i < 60; i++)
                          SizedBox(height: 48, child: Text('row $i')),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
      expect(find.byKey(const Key('subPage.fade')), findsNothing);
      expect(fade(t, const Key('page.fade')), 0);
      await t.drag(find.byKey(const Key('list')), const Offset(0, -300));
      await t.pumpAndSettle();
      expect(fade(t, const Key('page.fade')), 1);
      // under the fixed part, not under the bar
      expect(
        t.getTopLeft(find.byKey(const Key('page.fade'))).dy,
        t.getBottomLeft(find.text('fixed')).dy,
      );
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
    });

    testWidgets('the desktop keeps its surface-2 bar, without a fade', (
      t,
    ) async {
      await t.pumpWidget(app(subPage(), desktop: true));
      final bar = t.widget<AppBar>(find.byKey(const Key('subPage.bar')));
      expect(bar.backgroundColor, isNull);
      expect(find.byKey(const Key('subPage.fade')), findsNothing);
    });
  });

  group('TopLevelPage', () {
    Widget top({bool large = false}) => Scaffold(
      body: TopLevelPage(
        title: 'Chats',
        large: large,
        child: ListView(
          key: const Key('list'),
          children: [
            for (var i = 0; i < 60; i++)
              SizedBox(height: 48, child: Text('row $i')),
          ],
        ),
      ),
    );

    testWidgets('the tabs\' title is Jost 34 / 42; the others keep 28', (
      t,
    ) async {
      await t.pumpWidget(app(top(large: true)));
      final big = t.widget<Text>(find.text('Chats')).style!;
      expect(big.fontSize, 34);
      expect(big.height! * 34, closeTo(42, 0.001));
      await t.pumpWidget(app(top()));
      expect(t.widget<Text>(find.text('Chats')).style!.fontSize, 28);
    });

    testWidgets('the header keeps the page colour; the fade shows while the '
        'list is scrolled', (t) async {
      await t.pumpWidget(app(top(large: true)));
      Color? header() =>
          (t
                      .widget<AnimatedContainer>(
                        find.byKey(const Key('page.header')),
                      )
                      .decoration!
                  as BoxDecoration)
              .color;
      expect(header(), page);
      expect(fade(t, const Key('page.fade')), 0);
      await t.drag(find.byKey(const Key('list')), const Offset(0, -300));
      await t.pumpAndSettle();
      expect(header(), page);
      expect(fade(t, const Key('page.fade')), 1);
    });

    testWidgets('a bar in the title\'s place keeps the header\'s height – a '
        'bigger font too; its buttons where the actions were', (t) async {
      addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
      // as Files' selection bar: 16 above, 8 below
      const selection = Padding(
        padding: EdgeInsets.fromLTRB(4, 16, 4, 8),
        child: Row(
          children: [
            IconButton(
              key: Key('bar.close'),
              onPressed: null,
              icon: Icon(Icons.close),
            ),
            Expanded(child: Text('1 selected')),
          ],
        ),
      );
      Widget withBar({Widget? bar}) => Scaffold(
        body: TopLevelPage(
          title: 'Files',
          large: true,
          bar: bar,
          actions: [
            IconButton(
              key: const Key('act'),
              onPressed: () {},
              icon: const Icon(Icons.more_vert),
            ),
          ],
          child: const SizedBox.expand(key: Key('body')),
        ),
      );
      double top() => t.getTopLeft(find.byKey(const Key('body'))).dy;
      for (final scale in [1.0, 1.5]) {
        t.platformDispatcher.textScaleFactorTestValue = scale;
        await t.pumpWidget(app(withBar()));
        final y = top();
        final act = t.getCenter(find.byKey(const Key('act'))).dy;
        if (scale == 1) expect(y, 72, reason: '16 + 48 + 8');
        await t.pumpWidget(app(withBar(bar: selection)));
        expect(top(), y, reason: 'at $scale×');
        expect(
          t.getCenter(find.byKey(const Key('bar.close'))).dy,
          closeTo(act, 0.01),
          reason: 'at $scale×',
        );
        // the title row is still laid out under it, but out of the finders
        expect(find.text('Files'), findsNothing);
        expect(find.byKey(const Key('act')), findsNothing);
        await t.pumpWidget(app(withBar()));
        expect(top(), y);
        expect(find.text('Files'), findsOneWidget);
      }
    });
  });

  group('switches on top: no check, the fill says it', () {
    test('no chip shows a check', () {
      expect(buildDelveTheme().chipTheme.showCheckmark, isFalse);
    });

    testWidgets('a filter chip that is on: its own icon filled, no check', (
      t,
    ) async {
      Widget chip({required bool on, IconData? icon}) => app(
        Scaffold(
          body: Center(
            child: DelveFilterChip(
              selected: on,
              icon: icon,
              label: 'System',
              semantics: 'System',
              onTap: () {},
            ),
          ),
        ),
      );
      await t.pumpWidget(chip(on: true, icon: DelveIcons.computer));
      expect(find.byIcon(DelveIcons.check), findsNothing);
      expect(t.widget<Icon>(find.byIcon(DelveIcons.computer)).fill, 1);
      await t.pumpWidget(chip(on: false, icon: DelveIcons.computer));
      expect(t.widget<Icon>(find.byIcon(DelveIcons.computer)).fill, 0);
      // without an icon nothing comes before the word, on or off
      await t.pumpWidget(chip(on: true));
      expect(find.byType(Icon), findsNothing);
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
