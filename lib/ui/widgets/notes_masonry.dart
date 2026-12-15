import 'dart:math' as math;

import 'package:flutter/physics.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

import '../../theme/delve_motion.dart';

/// The Notes grid (N1, N1103): columns of one width, each card as tall as
/// its content; each card goes to the shortest column so far (the left one
/// of equals), in the order given. Every card is laid out (a list of notes
/// is short), so nothing jumps while it scrolls – two grids (Pinned,
/// Others) stand in one scroll view.
///
/// [glide] (#110, N1138; N1129): when the grid changes – a card leaves, one
/// comes, the order changes – the cards that stay glide from where they
/// were to their new places and the grid's height follows, on the
/// `snappy` spring; a new card is at its place at once. Keyed children keep
/// their cards. Off with reduced motion.
///
/// [handle] (J8b-1b): where the grid's render object is found from outside
/// – the cards a dragged card goes onto.
class NotesMasonry extends StatefulWidget {
  const NotesMasonry({
    super.key,
    this.columns = 2,
    this.gap = 8,
    this.spacing = 8,
    this.glide = false,
    this.handle,
    this.children = const [],
  }) : assert(columns > 0);

  final int columns;

  /// Between the columns.
  final double gap;

  /// Between two cards of a column.
  final double spacing;

  final bool glide;
  final NotesMasonryHandle? handle;
  final List<Widget> children;

  @override
  State<NotesMasonry> createState() => _NotesMasonryState();
}

/// J8b-1b: a [NotesMasonry]'s render object, from outside – null while the
/// grid is not on the screen.
class NotesMasonryHandle {
  RenderNotesMasonry? _box;

  RenderNotesMasonry? get box {
    final b = _box;
    return b != null && b.attached && b.hasSize ? b : null;
  }
}

class _NotesMasonryState extends State<NotesMasonry>
    with SingleTickerProviderStateMixin {
  // made in initState: a lazy one would be made (a ticker!) in dispose
  late final AnimationController _glide;

  @override
  void initState() {
    super.initState();
    _glide = AnimationController.unbounded(vsync: this, value: 1);
  }

  @override
  void dispose() {
    _glide.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final glide =
        widget.glide &&
        !(MediaQuery.maybeDisableAnimationsOf(context) ?? false);
    return _MasonryLayout(
      columns: widget.columns,
      gap: widget.gap,
      spacing: widget.spacing,
      glide: glide ? _glide : null,
      handle: widget.handle,
      children: widget.children,
    );
  }
}

class _MasonryLayout extends MultiChildRenderObjectWidget {
  const _MasonryLayout({
    required this.columns,
    required this.gap,
    required this.spacing,
    required this.glide,
    required this.handle,
    super.children,
  });

  final int columns;
  final double gap;
  final double spacing;
  final AnimationController? glide;
  final NotesMasonryHandle? handle;

  @override
  RenderNotesMasonry createRenderObject(BuildContext context) =>
      RenderNotesMasonry(
        columns: columns,
        gap: gap,
        spacing: spacing,
        glide: glide,
        handle: handle,
      );

  @override
  void updateRenderObject(
    BuildContext context,
    RenderNotesMasonry renderObject,
  ) {
    renderObject
      ..columns = columns
      ..gap = gap
      ..spacing = spacing
      ..glide = glide
      ..handle = handle;
  }
}

class NotesMasonryParentData extends ContainerBoxParentData<RenderBox> {
  /// Where the card glides from and to (null `to`: not placed yet).
  Offset from = Offset.zero;
  Offset? to;
}

class RenderNotesMasonry extends RenderBox
    with
        ContainerRenderObjectMixin<RenderBox, NotesMasonryParentData>,
        RenderBoxContainerDefaultsMixin<RenderBox, NotesMasonryParentData> {
  RenderNotesMasonry({
    required int columns,
    required double gap,
    required double spacing,
    AnimationController? glide,
    NotesMasonryHandle? handle,
  }) : _columns = columns,
       _gap = gap,
       _spacing = spacing,
       _glide = glide,
       _handle = handle;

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

  /// The glide's run, 0 → 1 on the spring (null: no glide).
  AnimationController? get glide => _glide;
  AnimationController? _glide;
  set glide(AnimationController? value) {
    if (value == _glide) return;
    if (attached) _unlisten();
    _glide = value;
    if (attached) _listen();
    markNeedsLayout();
  }

  /// Where this is found from outside (J8b-1b).
  NotesMasonryHandle? get handle => _handle;
  NotesMasonryHandle? _handle;
  set handle(NotesMasonryHandle? value) {
    if (identical(value, _handle)) return;
    if (identical(_handle?._box, this)) _handle!._box = null;
    _handle = value;
    if (attached) value?._box = this;
  }

  /// The grid's height: from, to (null: not laid out yet).
  double _fromHeight = 0;
  double? _toHeight;
  bool _laying = false;

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    _listen();
    _handle?._box = this;
  }

  @override
  void detach() {
    _unlisten();
    if (identical(_handle?._box, this)) _handle!._box = null;
    super.detach();
  }

  void _listen() => _glide
    ?..addListener(_tick)
    ..addStatusListener(_settled);

  void _unlisten() => _glide
    ?..removeListener(_tick)
    ..removeStatusListener(_settled);

  void _tick() {
    if (!_laying) markNeedsLayout();
  }

  /// The spring came to rest (a little short of 1): exactly in place.
  void _settled(AnimationStatus _) => _tick();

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

  /// J8b-1b-fix4: where cards as tall as [heights] would stand in this grid,
  /// in that order (the grid's own top left; as [performLayout] places them)
  /// – a dragged card's place before it moves there.
  List<Offset> placesFor(List<double> heights) {
    final width = hasSize ? size.width : 0.0;
    final column = math.max(0.0, (width - gap * (columns - 1)) / columns);
    final tops = List<double>.filled(columns, 0);
    final places = <Offset>[];
    for (final h in heights) {
      final col = _shortest(tops);
      places.add(Offset(col * (column + gap), tops[col]));
      tops[col] += h + spacing;
    }
    return places;
  }

  /// Where the glide is: 0 → 1 (a spring may pass 1 a little).
  double get _t {
    final g = _glide;
    return g == null || !g.isAnimating ? 1.0 : g.value;
  }

  Size _layout(BoxConstraints constraints, {required bool dry}) {
    final width = constraints.maxWidth.isFinite
        ? constraints.maxWidth
        : constraints.minWidth;
    final column = math.max(0.0, (width - gap * (columns - 1)) / columns);
    final heights = List<double>.filled(columns, 0);
    final cards = BoxConstraints.tightFor(width: column);
    final places = <RenderBox, Offset>{};
    var child = firstChild;
    while (child != null) {
      final col = _shortest(heights);
      final double height;
      if (dry) {
        height = child.getDryLayout(cards).height;
      } else {
        child.layout(cards, parentUsesSize: true);
        height = child.size.height;
        places[child] = Offset(col * (column + gap), heights[col]);
      }
      heights[col] += height + spacing;
      child = childAfter(child);
    }
    final tallest = heights.reduce(math.max);
    final height = tallest > 0 ? tallest - spacing : 0.0;
    if (dry) return constraints.constrain(Size(width, height));
    return constraints.constrain(Size(width, _place(places, height)));
  }

  /// Puts every card where the glide has it; a change of places starts a new
  /// glide from where they are now. Returns the height to take.
  double _place(Map<RenderBox, Offset> places, double height) {
    final glide = _glide;
    final t = _t;
    var moved = false;
    for (final MapEntry(key: child, value: to) in places.entries) {
      final pd = child.parentData! as NotesMasonryParentData;
      final was = pd.to;
      if (glide == null || was == null) {
        pd
          ..from = to
          ..to = to;
      } else if (was != to) {
        pd
          ..from = Offset.lerp(pd.from, was, t)!
          ..to = to;
        moved = true;
      }
    }
    final wasHeight = _toHeight;
    if (glide == null || wasHeight == null) {
      _fromHeight = height;
      _toHeight = height;
    } else if ((wasHeight - height).abs() > 0.01) {
      _fromHeight = _lerp(_fromHeight, wasHeight, t);
      _toHeight = height;
      moved = true;
    }
    var now = t;
    if (moved && glide != null) {
      _laying = true;
      glide
        ..value = 0
        ..animateWith(SpringSimulation(DelveMotion.snappy, 0, 1, 0));
      _laying = false;
      now = 0;
    }
    for (final MapEntry(key: child) in places.entries) {
      final pd = child.parentData! as NotesMasonryParentData;
      pd.offset = Offset.lerp(pd.from, pd.to, now)!;
    }
    return math.max(0, _lerp(_fromHeight, _toHeight!, now));
  }

  static double _lerp(double a, double b, double t) => a + (b - a) * t;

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
