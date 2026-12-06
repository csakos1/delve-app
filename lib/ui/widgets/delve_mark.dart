import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../../theme/delve_theme.dart';

/// The Delve mark (design "App icon", F1a "the D in two planes"): a navy back
/// plane 3.85 up-left of a front D whose fill runs from lavender at the top to
/// the signal blue at the bottom; the counter shows the back plane and holds
/// the light cursor. The same geometry as the launcher icon, in the same four
/// colours (the design keeps them on the app's dark background too). [height]
/// is the mark's height; it is 46.22 × 52 wide.
class DelveMark extends StatelessWidget {
  const DelveMark({super.key, this.height = 32, this.semanticLabel});

  final double height;

  /// Null: decorative (the wordmark next to it says "Delve").
  final String? semanticLabel;

  /// The mark's box in the icon's 108 × 108 canvas: the back plane's top
  /// left to the front D's bottom right.
  static const Rect bounds = Rect.fromLTRB(35.57, 29.04, 81.79, 81.04);

  /// The gradient's top: the one colour of the icon that is not a token (the
  /// design's "App icon" README is its home).
  static const Color lavender = Color(0xFFA8A8FF);

  @override
  Widget build(BuildContext context) {
    final cs = context.colors;
    final mark = SizedBox(
      width: height * bounds.width / bounds.height,
      height: height,
      child: CustomPaint(
        painter: DelveMarkPainter(
          back: cs.primaryContainer,
          top: lavender,
          bottom: context.delve.signal,
          cursor: cs.onPrimaryContainer,
        ),
      ),
    );
    final label = semanticLabel;
    if (label == null) return ExcludeSemantics(child: mark);
    return Semantics(label: label, image: true, child: mark);
  }
}

/// A D: a straight top and bottom from [left] to [right], a half circle of
/// [radius] on the right, rounded left corners ([corner]).
@visibleForTesting
Path dContour(
  double left,
  double top,
  double right,
  double radius,
  double corner,
) {
  final bottom = top + 2 * radius;
  return Path()
    ..moveTo(left + corner, top)
    ..lineTo(right, top)
    ..arcToPoint(Offset(right, bottom), radius: Radius.circular(radius))
    ..lineTo(left + corner, bottom)
    ..arcToPoint(Offset(left, bottom - corner), radius: Radius.circular(corner))
    ..lineTo(left, top + corner)
    ..arcToPoint(Offset(left + corner, top), radius: Radius.circular(corner))
    ..close();
}

class DelveMarkPainter extends CustomPainter {
  DelveMarkPainter({
    required this.back,
    required this.top,
    required this.bottom,
    required this.cursor,
  });

  /// The back plane and the counter.
  final Color back;

  /// The front D's gradient, top and bottom.
  final Color top;
  final Color bottom;
  final Color cursor;

  // the paths of ic_launcher_foreground.xml
  @visibleForTesting
  static final backPlane = dContour(35.57, 29.04, 53.87, 24.07, 5.78);
  @visibleForTesting
  static final front = dContour(39.42, 32.89, 57.72, 24.07, 5.78);
  @visibleForTesting
  static final counter = dContour(50.01, 43.1, 56.95, 13.87, 2.89);
  @visibleForTesting
  static final cursorShape = RRect.fromLTRBR(
    53.87,
    61.2,
    63.49,
    65.63,
    const Radius.circular(2.215),
  );

  @override
  void paint(Canvas canvas, Size size) {
    const b = DelveMark.bounds;
    canvas
      ..save()
      ..scale(size.width / b.width, size.height / b.height)
      ..translate(-b.left, -b.top);
    final paint = Paint()..isAntiAlias = true;
    canvas
      ..drawPath(backPlane, paint..color = back)
      ..drawPath(
        front,
        Paint()
          ..isAntiAlias = true
          ..shader = ui.Gradient.linear(
            const Offset(60.61, 32.89),
            const Offset(60.61, 81.04),
            [top, bottom],
          ),
      )
      ..drawPath(counter, paint..color = back)
      ..drawRRect(cursorShape, paint..color = cursor)
      ..restore();
  }

  @override
  bool shouldRepaint(DelveMarkPainter old) =>
      old.back != back ||
      old.top != top ||
      old.bottom != bottom ||
      old.cursor != cursor;
}
