import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

/// A page of [FolderPages]: [place] is where it stands in pages from the
/// chosen one (0; -1 the one before, 1 the one after).
@immutable
class FolderPage {
  const FolderPage({
    required this.id,
    required this.place,
    required this.child,
  });

  /// What keeps its widgets as it changes role (made of the folder's id).
  final String id;
  final double place;
  final Widget child;
}

/// J5b-3 (N1139): the Notes folders side by side, [gap] apart, as far along
/// as [shift] says (in pages; + toward the next) – a swipe moves them with
/// the finger. The first page is the chosen one: it decides the height,
/// and only it can be touched; the others (the neighbours, while a swipe is
/// on) are laid out as wide and drawn over the same top, as tall as they
/// are (the scroll view clips them). Moving only repaints: a page is laid
/// out when it changes.
///
/// J8a: only the pages in view are built – the chosen one always – so a
/// tap's run past many folders builds their pages one by one as they come
/// in, and drops them as they go.
class FolderPages extends StatelessWidget {
  const FolderPages({
    super.key,
    required this.shift,
    required this.gap,
    required this.pages,
  }) : assert(pages.length > 0);

  final Animation<double> shift;
  final double gap;
  final List<FolderPage> pages;

  @override
  Widget build(BuildContext context) {
    // made once here: every tick below hands the same widgets on
    final children = [
      for (final p in pages) KeyedSubtree(key: ValueKey(p.id), child: p.child),
    ];
    return AnimatedBuilder(
      animation: shift,
      builder: (context, _) {
        final at = shift.value;
        final shown = <Widget>[];
        final places = <double>[];
        for (final (i, p) in pages.indexed) {
          // a page a whole page or more away is out of view
          if (i > 0 && (p.place - at).abs() >= 1) continue;
          shown.add(children[i]);
          places.add(p.place);
        }
        return _PagesLayout(
          shift: at,
          places: places,
          gap: gap,
          children: shown,
        );
      },
    );
  }
}

class _PagesLayout extends MultiChildRenderObjectWidget {
  const _PagesLayout({
    required this.shift,
    required this.places,
    required this.gap,
    required super.children,
  });

  final double shift;
  final List<double> places;
  final double gap;

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderPages(shift: shift, places: places, gap: gap);

  @override
  void updateRenderObject(BuildContext context, _RenderPages renderObject) {
    renderObject
      ..places = places
      ..gap = gap
      ..shift = shift;
  }
}

class _PagesData extends ContainerBoxParentData<RenderBox> {}

class _RenderPages extends RenderBox
    with
        ContainerRenderObjectMixin<RenderBox, _PagesData>,
        RenderBoxContainerDefaultsMixin<RenderBox, _PagesData> {
  _RenderPages({
    required double shift,
    required List<double> places,
    required double gap,
  }) : _shift = shift,
       _places = places,
       _gap = gap;

  double _shift;
  set shift(double value) {
    if (value == _shift) return;
    _shift = value;
    _moved();
  }

  List<double> _places;
  set places(List<double> value) {
    if (_same(value, _places)) return;
    _places = value;
    _moved();
  }

  double _gap;
  set gap(double value) {
    if (value == _gap) return;
    _gap = value;
    _moved();
  }

  static bool _same(List<double> a, List<double> b) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }

  /// The pages stand elsewhere: no new layout, only a new paint.
  void _moved() {
    if (!hasSize) return;
    _place();
    markNeedsPaint();
    markNeedsSemanticsUpdate();
  }

  @override
  void setupParentData(RenderBox child) {
    if (child.parentData is! _PagesData) child.parentData = _PagesData();
  }

  @override
  void performLayout() {
    final width = constraints.maxWidth;
    final each = BoxConstraints.tightFor(width: width);
    var height = 0.0;
    var child = firstChild;
    var first = true;
    while (child != null) {
      child.layout(each, parentUsesSize: true);
      if (first) height = child.size.height;
      first = false;
      child = childAfter(child);
    }
    size = constraints.constrain(Size(width, height));
    _place();
  }

  void _place() {
    final pitch = size.width + _gap;
    var child = firstChild;
    var i = 0;
    while (child != null) {
      final place = i < _places.length ? _places[i] : 0.0;
      (child.parentData! as _PagesData).offset = Offset(
        (place - _shift) * pitch,
        0,
      );
      i++;
      child = childAfter(child);
    }
  }

  @override
  void paint(PaintingContext context, Offset offset) =>
      defaultPaint(context, offset);

  // only the chosen page answers a touch
  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) {
    final child = firstChild;
    if (child == null) return false;
    final data = child.parentData! as _PagesData;
    return result.addWithPaintOffset(
      offset: data.offset,
      position: position,
      hitTest: (result, transformed) =>
          child.hitTest(result, position: transformed),
    );
  }

  @override
  Size computeDryLayout(BoxConstraints constraints) {
    final child = firstChild;
    final width = constraints.maxWidth;
    if (child == null) return constraints.constrain(Size(width, 0));
    final h = child.getDryLayout(BoxConstraints.tightFor(width: width)).height;
    return constraints.constrain(Size(width, h));
  }
}

/// The sideways drag of [FolderPages] (N1139): a finger (or a pen), and
/// only where [allowAt] says (not on the chips or the search, not in the
/// screen's system-gesture edges, not while the page cannot swipe) – a drag
/// that starts elsewhere never enters the arena.
class FolderSwipeRecognizer extends HorizontalDragGestureRecognizer {
  FolderSwipeRecognizer({super.debugOwner})
    : super(
        supportedDevices: const {
          PointerDeviceKind.touch,
          PointerDeviceKind.stylus,
          PointerDeviceKind.invertedStylus,
          PointerDeviceKind.unknown,
        },
      );

  /// Whether a drag may start at this point (global).
  bool Function(Offset position)? allowAt;

  @override
  bool isPointerAllowed(PointerEvent event) =>
      super.isPointerAllowed(event) && (allowAt?.call(event.position) ?? false);
}
