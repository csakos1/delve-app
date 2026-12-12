import 'dart:math' as math;

import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

/// The Notes grid (N1, N1103): columns of one width, each card as tall as
/// its content; each card goes to the shortest column so far (the left one
/// of equals), in the order given. Every card is laid out (a list of notes
/// is short), so nothing jumps while it scrolls – two grids (Pinned,
/// Others) stand in one scroll view.
class NotesMasonry extends MultiChildRenderObjectWidget {
  const NotesMasonry({
    super.key,
    this.columns = 2,
    this.gap = 8,
    this.spacing = 8,
    super.children,
  }) : assert(columns > 0);

  final int columns;

  /// Between the columns.
  final double gap;

  /// Between two cards of a column.
  final double spacing;

  @override
  RenderNotesMasonry createRenderObject(BuildContext context) =>
      RenderNotesMasonry(columns: columns, gap: gap, spacing: spacing);

  @override
  void updateRenderObject(
    BuildContext context,
    RenderNotesMasonry renderObject,
  ) {
    renderObject
      ..columns = columns
      ..gap = gap
      ..spacing = spacing;
  }
}

class NotesMasonryParentData extends ContainerBoxParentData<RenderBox> {}

class RenderNotesMasonry extends RenderBox
    with
        ContainerRenderObjectMixin<RenderBox, NotesMasonryParentData>,
        RenderBoxContainerDefaultsMixin<RenderBox, NotesMasonryParentData> {
  RenderNotesMasonry({
    required int columns,
    required double gap,
    required double spacing,
  }) : _columns = columns,
       _gap = gap,
       _spacing = spacing;

  int get columns => _columns;
  int _columns;
  set columns(int value) {
    if (value == _columns) return;
    _columns = value;
    markNeedsLayout();
  }

  double get gap => _gap;
  double _gap;
  set gap(double value) {
    if (value == _gap) return;
    _gap = value;
    markNeedsLayout();
  }

  double get spacing => _spacing;
  double _spacing;
  set spacing(double value) {
    if (value == _spacing) return;
    _spacing = value;
    markNeedsLayout();
  }

  @override
  void setupParentData(RenderBox child) {
    if (child.parentData is! NotesMasonryParentData) {
      child.parentData = NotesMasonryParentData();
    }
  }

  /// The column a card goes to: the shortest, the left one of equals.
  static int _shortest(List<double> heights) {
    var col = 0;
    for (var c = 1; c < heights.length; c++) {
      if (heights[c] + 0.5 < heights[col]) col = c;
    }
    return col;
  }

  Size _layout(BoxConstraints constraints, {required bool dry}) {
    final width = constraints.maxWidth.isFinite
        ? constraints.maxWidth
        : constraints.minWidth;
    final column = math.max(0.0, (width - gap * (columns - 1)) / columns);
    final heights = List<double>.filled(columns, 0);
    final cards = BoxConstraints.tightFor(width: column);
    var child = firstChild;
    while (child != null) {
      final col = _shortest(heights);
      final double height;
      if (dry) {
        height = child.getDryLayout(cards).height;
      } else {
        child.layout(cards, parentUsesSize: true);
        height = child.size.height;
        (child.parentData! as NotesMasonryParentData).offset = Offset(
          col * (column + gap),
          heights[col],
        );
      }
      heights[col] += height + spacing;
      child = childAfter(child);
    }
    final tallest = heights.reduce(math.max);
    return constraints.constrain(
      Size(width, tallest > 0 ? tallest - spacing : 0),
    );
  }

  @override
  void performLayout() => size = _layout(constraints, dry: false);

  @override
  Size computeDryLayout(covariant BoxConstraints constraints) =>
      _layout(constraints, dry: true);

  @override
  void paint(PaintingContext context, Offset offset) =>
      defaultPaint(context, offset);

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) =>
      defaultHitTestChildren(result, position: position);
}
