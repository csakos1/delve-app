import 'package:delve/theme/delve_theme.dart';
import 'package:delve/ui/widgets/delve_mark.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('the shapes match the icon geometry', () {
    // ic_launcher_foreground.xml: the front D x 39.42–81.79, y 32.89–81.04,
    // the back plane 3.85 up-left of it
    final front = DelveMarkPainter.front.getBounds();
    expect(front.left, closeTo(39.42, 0.01));
    expect(front.top, closeTo(32.89, 0.01));
    expect(front.right, closeTo(81.79, 0.01));
    expect(front.bottom, closeTo(81.04, 0.02));
    final back = DelveMarkPainter.backPlane.getBounds();
    expect(back.left, closeTo(35.57, 0.01));
    expect(back.top, closeTo(29.04, 0.01));
    expect(front.left - back.left, closeTo(3.85, 0.01));
    expect(front.top - back.top, closeTo(3.85, 0.01));
    // the counter and the cursor sit inside the front D
    final counter = DelveMarkPainter.counter.getBounds();
    expect(front.contains(counter.topLeft), isTrue);
    expect(front.contains(counter.bottomRight), isTrue);
    final cursor = DelveMarkPainter.cursorShape.outerRect;
    expect(counter.contains(cursor.topLeft), isTrue);
    expect(counter.contains(cursor.bottomRight), isTrue);
    // and the mark's box is the back plane's top left to the front's bottom right
    expect(DelveMark.bounds.left, closeTo(back.left, 0.01));
    expect(DelveMark.bounds.top, closeTo(back.top, 0.01));
    expect(DelveMark.bounds.right, closeTo(front.right, 0.01));
    expect(DelveMark.bounds.bottom, closeTo(front.bottom, 0.02));
  });

  testWidgets('the mark keeps its proportions; decorative unless labelled', (
    t,
  ) async {
    final semantics = t.ensureSemantics();
    await t.pumpWidget(
      MaterialApp(
        theme: buildDelveTheme(),
        home: const Scaffold(
          body: Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                DelveMark(key: Key('plain'), height: 52),
                DelveMark(key: Key('labelled'), semanticLabel: 'Delve'),
              ],
            ),
          ),
        ),
      ),
    );
    final plain = t.getSize(find.byKey(const Key('plain')));
    expect(plain.width, closeTo(46.22, 0.01));
    expect(plain.height, 52);
    expect(t.getSize(find.byKey(const Key('labelled'))).height, 32);
    expect(find.bySemanticsLabel('Delve'), findsOneWidget);
    expect(t.takeException(), isNull);
    semantics.dispose();
  });

  testWidgets('the mark paints in the icon colours', (t) async {
    await t.pumpWidget(
      MaterialApp(
        theme: buildDelveTheme(),
        home: const Scaffold(body: Center(child: DelveMark(height: 52))),
      ),
    );
    final paint = t.widget<CustomPaint>(
      find.descendant(
        of: find.byType(DelveMark),
        matching: find.byType(CustomPaint),
      ),
    );
    final painter = paint.painter! as DelveMarkPainter;
    expect(painter.back, const Color(0xFF1D386A));
    expect(painter.top, DelveMark.lavender);
    expect(painter.bottom, const Color(0xFF6394F0));
    expect(painter.cursor, const Color(0xFFD6E4FF));
  });
}
