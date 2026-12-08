import 'dart:ui' show lerpDouble;

import 'package:flutter/material.dart';
import 'package:flutter/physics.dart';
import 'package:flutter/rendering.dart';

import 'delve_motion.dart';
import 'delve_page_transition.dart';
import 'delve_tokens.dart';

/// The container transform (H5a-6, DS 36 M6 · A; Ákos 12-08): a page opened
/// from a [ContainerSource] (a More tile) grows out of it – a rounded window
/// opens from the source's rectangle to the whole screen on the gentle
/// spring, over a surface that turns from the source's colour to the
/// page's; the page's content comes in from 40 %; the screen behind goes
/// back (0.97 and darker) – and goes back into it:
///
/// - by the back button (or the router), the same spring played back from
///   where it is (2312);
/// - after a back gesture, which is followed as Android's own as on every
///   page, from where the finger let go (2311);
/// - the source is found again by its id where it is then – when it is not
///   on screen any more, the page leaves as any page does (2313).
///
/// The parts: [ContainerSource] (where a page grows from), [DelvePage] /
/// [DelvePageRoute] (a page that can open as a container),
/// [ContainerOrigins] (which source a tap opened a page from) and
/// [ContainerFrame] (the window, in [DelveBackTransition]'s one chain).
class ContainerSource extends SingleChildRenderObjectWidget {
  const ContainerSource({
    super.key,
    required this.id,
    required this.radius,
    required this.color,
    this.border,
    super.child,
  });

  /// What it is (`more.system`): a page opened from it finds it by this.
  final String id;

  /// Its corners: the window starts with them.
  final double radius;

  /// Its surface: the container starts in this colour.
  final Color color;

  /// Its hairline outline, if it has one.
  final Color? border;

  /// The sources laid out now, by id (the last one attached wins). Each
  /// reports itself as it is attached and detached – a page that grows out
  /// of one reads where it is as it paints.
  static final Map<String, _RenderSource> _shown = {};

  /// Where the source [id] is on a [screen] of that size, in global
  /// coordinates – null when it is not to be seen there: not laid out, on a
  /// hidden tab, or less than half of it on the screen.
  static Rect? onScreen(String id, Size screen) => _shown[id]?.onScreen(screen);

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderSource(id: id, radius: radius, color: color, border: border);

  @override
  void updateRenderObject(BuildContext context, RenderObject renderObject) {
    (renderObject as _RenderSource)
      ..id = id
      ..radius = radius
      ..color = color
      ..border = border;
  }
}

class _RenderSource extends RenderProxyBox {
  _RenderSource({
    required String id,
    required this.radius,
    required this.color,
    this.border,
  }) : _id = id;

  String _id;
  set id(String value) {
    if (value == _id) return;
    if (attached) _leave();
    _id = value;
    if (attached) _enter();
  }

  double radius;
  Color color;
  Color? border;

  void _enter() => ContainerSource._shown[_id] = this;

  void _leave() {
    if (ContainerSource._shown[_id] == this) {
      ContainerSource._shown.remove(_id);
    }
  }

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    _enter();
  }

  @override
  void detach() {
    _leave();
    super.detach();
  }

  /// Its rectangle in global coordinates, as last laid out.
  Rect? get global {
    if (!attached || !hasSize) return null;
    return MatrixUtils.transformRect(getTransformTo(null), Offset.zero & size);
  }

  Rect? onScreen(Size screen) {
    final rect = global;
    if (rect == null) return null;
    // not on a hidden tab (go_router's branches) or a hidden page
    for (RenderObject? o = parent; o != null; o = o.parent) {
      if (o is RenderOffstage && o.offstage) return null;
    }
    final seen = rect.intersect(Offset.zero & screen);
    if (seen.isEmpty) return null;
    final whole = rect.width * rect.height;
    if (whole <= 0 || seen.width * seen.height < whole / 2) return null;
    return rect;
  }
}

/// Which source a tap opens a page from: set just before the page is pushed
/// ([open]), claimed by the page built for that location ([claim]) – the
/// router builds it a frame later.
abstract final class ContainerOrigins {
  static _Pending? _pending;

  /// Each page's claimed source, by the page's key: the router builds a
  /// page again on every change, and the route is made from the first one.
  static final Map<LocalKey, String> _claimed = {};

  /// A tap on the source [id] opens [location].
  static void open(String location, String id) {
    final pending = _pending = _Pending(Uri.parse(location).path, id);
    // forgotten a frame later when no page took it (a redirect)
    final binding = WidgetsBinding.instance;
    binding.addPostFrameCallback((_) {
      binding.addPostFrameCallback((_) {
        if (identical(_pending, pending)) _pending = null;
      });
    });
  }

  /// The source the page [page] at [uri] opens from, if it was just tapped.
  static String? claim(LocalKey page, Uri uri) {
    final had = _claimed[page];
    if (had != null) return had;
    final pending = _pending;
    if (pending == null || pending.path != uri.path) return null;
    _pending = null;
    return _claimed[page] = pending.id;
  }

  static void _release(LocalKey? page) {
    if (page != null) _claimed.remove(page);
  }
}

class _Pending {
  _Pending(this.path, this.id);

  final String path;
  final String id;
}

/// A [MaterialPage] that can open as a container: from the source [origin]
/// (the router claims it: [ContainerOrigins.claim]); without one, as any
/// page.
class DelvePage<T> extends MaterialPage<T> {
  const DelvePage({
    required super.child,
    this.origin,
    super.key,
    super.name,
    super.arguments,
    super.restorationId,
  });

  final String? origin;

  @override
  Route<T> createRoute(BuildContext context) => DelvePageRoute<T>(page: this);
}

/// The route of a [DelvePage] (a page-based material route, as
/// [MaterialPage]'s own). Opened from a source on the phone it opens and
/// closes as a container ([container]); its transition ([DelveBackTransition])
/// draws it, and the page under it goes back while it grows ([cover]).
class DelvePageRoute<T> extends PageRoute<T>
    with MaterialRouteTransitionMixin<T> {
  DelvePageRoute({required DelvePage<T> page})
    : origin = page.origin,
      super(settings: page, allowSnapshotting: page.allowSnapshotting);

  /// The [ContainerSource] it was opened from.
  final String? origin;

  DelvePage<T> get _page => settings as DelvePage<T>;

  @override
  Widget buildContent(BuildContext context) => _page.child;

  @override
  bool get maintainState => _page.maintainState;

  @override
  bool get fullscreenDialog => _page.fullscreenDialog;

  @override
  String get debugLabel => '${super.debugLabel}(${_page.name})';

  /// The spring's run, both ways: the gentle spring settles in ~300 ms.
  static const Duration duration = Duration(milliseconds: 350);

  /// The gentle spring over [duration], from rest to rest.
  static const Curve curve = _Gentle();

  /// Whether it opens and closes as a container: opened from a source, with
  /// Delve's Android transition (not the desktop's), motion not reduced.
  /// Settled as it is pushed.
  late final bool container = _container();

  bool _container() {
    final navigator = this.navigator;
    if (origin == null || navigator == null) return false;
    final context = navigator.context;
    final theme = Theme.of(context);
    final builder = theme.pageTransitionsTheme.builders[theme.platform];
    return builder is DelveBackTransitionsBuilder &&
        !(MediaQuery.maybeDisableAnimationsOf(context) ?? false);
  }

  @override
  Duration get transitionDuration =>
      container ? duration : super.transitionDuration;

  @override
  Duration get reverseTransitionDuration =>
      container ? duration : super.reverseTransitionDuration;

  CurvedAnimation? _grown;

  /// How far it has grown out of its source: opening on the gentle spring;
  /// going back (a button, the router) the same spring played back from
  /// where it is – turned round mid-way, it keeps the curve it started on.
  ///
  /// On the route's own animation (the controller, as the page under it
  /// has it), not [animation]: that is a proxy the heroes hold at 1 for the
  /// push's first frame (the page offstage, measured) – the page under went
  /// back to 0.97 for that one frame (H5a-6b).
  Animation<double> get grown => _grown ??= CurvedAnimation(
    parent: controller!,
    curve: curve,
    reverseCurve: curve.flipped,
  );

  /// Held by its transition: a back gesture took it (the page under waits
  /// whole, as under any page – and after the finger lets go too).
  bool followed = false;

  /// Held by its transition: it leaves as any page does (its source is not
  /// on screen).
  bool fades = false;

  /// Whether the page under it goes back as it grows (not after a back
  /// gesture took it, not when it leaves as any page).
  bool get covers => !followed && !fades;

  /// How far the page under it has gone back (0.97 and darker at 1).
  double get cover => covers ? grown.value : 0;

  /// The container routes by their animation – the page under one finds it
  /// at the bottom of its secondary animation's proxies.
  static final Expando<DelvePageRoute<dynamic>> _byTrain = Expando(
    'delve.container',
  );

  /// The container route whose animation [train] is.
  static DelvePageRoute<dynamic>? ofTrain(Animation<double>? train) =>
      train == null ? null : _byTrain[train];

  @override
  void install() {
    super.install();
    if (container) _byTrain[controller!] = this;
  }

  @override
  void dispose() {
    _grown?.dispose();
    ContainerOrigins._release(_page.key);
    super.dispose();
  }
}

/// [DelveMotion.gentle] from rest to rest over [DelvePageRoute.duration],
/// ending exactly at 1.
class _Gentle extends Curve {
  const _Gentle();

  static final SpringSimulation _spring = SpringSimulation(
    DelveMotion.gentle,
    0,
    1,
    0,
  );
  static final double _seconds =
      DelvePageRoute.duration.inMicroseconds / Duration.microsecondsPerSecond;
  static final double _end = _spring.x(_seconds);

  @override
  double transformInternal(double t) => _spring.x(t * _seconds) / _end;
}

/// The container's part of a page's transition ([DelveBackTransition]'s
/// chain, on every page): at [grown] 1 the page whole – nothing drawn, no
/// layer. Below 1 the page shows through a rounded window between the
/// [source]'s rectangle (where it is now) and the whole page, over a
/// surface that turns from the source's colour to [page]'s; the content
/// comes in from 40 %, and the screen behind darkens with it ([dimmed] at
/// most) – by [dim]: 1, or 0 where the page under stays as it is (after a
/// back gesture, or a page leaving as any page).
class ContainerFrame extends SingleChildRenderObjectWidget {
  const ContainerFrame({
    super.key,
    required this.grown,
    required this.source,
    required this.page,
    this.dim = 0,
    super.child,
  });

  final double grown;
  final String? source;
  final Color page;
  final double dim;

  /// How dark the screen behind goes at most (DS: brightness 0.7).
  static const double dimmed = 0.3;

  @override
  RenderContainerFrame createRenderObject(BuildContext context) =>
      RenderContainerFrame(grown: grown, source: source, page: page, dim: dim);

  @override
  void updateRenderObject(
    BuildContext context,
    RenderContainerFrame renderObject,
  ) {
    renderObject
      ..grown = grown
      ..source = source
      ..page = page
      ..dim = dim;
  }
}

/// The render object of [ContainerFrame]: it reads the source's place as it
/// paints (both pages are laid out by then).
class RenderContainerFrame extends RenderProxyBox {
  RenderContainerFrame({
    required double grown,
    required String? source,
    required Color page,
    required double dim,
  }) : _grown = grown,
       _source = source,
       _page = page,
       _dim = dim;

  double _grown;
  set grown(double value) {
    if (value == _grown) return;
    final had = alwaysNeedsCompositing;
    _grown = value;
    if (had != alwaysNeedsCompositing) markNeedsCompositingBitsUpdate();
    markNeedsPaint();
  }

  String? _source;
  set source(String? value) {
    if (value == _source) return;
    final had = alwaysNeedsCompositing;
    _source = value;
    if (had != alwaysNeedsCompositing) markNeedsCompositingBitsUpdate();
    markNeedsPaint();
  }

  Color _page;
  set page(Color value) {
    if (value == _page) return;
    _page = value;
    markNeedsPaint();
  }

  double _dim;
  set dim(double value) {
    if (value == _dim) return;
    _dim = value;
    markNeedsPaint();
  }

  bool get _growing => _grown < 1 && _source != null;

  @override
  bool get alwaysNeedsCompositing => child != null && _growing;

  // the source as last seen in this run (it may go away mid-way)
  Rect? _from;
  double _radius = 0;
  Color _color = const Color(0x00000000);
  Color? _border;

  final LayerHandle<ClipRRectLayer> _clip = LayerHandle<ClipRRectLayer>();
  final LayerHandle<OpacityLayer> _fade = LayerHandle<OpacityLayer>();

  /// Where the window was last drawn (local coordinates); null when the
  /// page was drawn whole.
  @visibleForTesting
  Rect? debugWindow;

  /// How much of the page's content showed in the last frame.
  @visibleForTesting
  double debugContent = 1;

  /// The source's rectangle in this page's coordinates (with whatever
  /// moves this page now: a gesture's shrink), as it is now – or as it was
  /// last seen in this run.
  Rect? _sourceRect() {
    final found = ContainerSource._shown[_source];
    final global = found?.global;
    final to = Matrix4.tryInvert(getTransformTo(null));
    if (found != null && global != null && to != null) {
      _from = MatrixUtils.transformRect(to, global);
      _radius = found.radius;
      _color = found.color;
      _border = found.border;
    }
    return _from;
  }

  void _rest() {
    _clip.layer = null;
    _fade.layer = null;
    _from = null;
    debugWindow = null;
    debugContent = 1;
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    final child = this.child;
    if (child == null) return;
    final from = _growing ? _sourceRect() : null;
    if (from == null) {
      _rest();
      context.paintChild(child, offset);
      return;
    }
    final c = _grown.clamp(0.0, 1.0);
    final bounds = Offset.zero & size;
    // the corners as the source has them on screen (under a gesture's
    // shrink, this page is scaled)
    final scale = getTransformTo(null).storage[0];
    final corner = scale > 0 ? _radius / scale : _radius;
    final window = Rect.lerp(from, bounds, c)!;
    final rrect = RRect.fromRectAndRadius(
      window,
      Radius.circular(lerpDouble(corner, 0, c)!),
    );
    debugWindow = window;
    // the surface comes in over the first 12 % (going back: goes out over
    // the last), so the source's own content goes softly under it; it turns
    // to the page's colour by 62 %; the outline is gone by 40 %; the content
    // comes in from 42 % to 83 % (DS: from 40 %)
    final surface = (c / 0.12).clamp(0.0, 1.0);
    final fill = Color.lerp(_color, _page, (c * 1.6).clamp(0.0, 1.0))!;
    final border = _border;
    final edge = border == null ? 0.0 : surface * (1 - c / 0.4).clamp(0.0, 1.0);
    final content = (c * 2.4 - 1).clamp(0.0, 1.0);
    debugContent = content;
    if (_dim > 0) {
      context.canvas.drawRect(
        bounds.shift(offset),
        Paint()
          ..color = Color.fromRGBO(0, 0, 0, ContainerFrame.dimmed * _dim * c),
      );
    }
    _clip.layer = context.pushClipRRect(
      needsCompositing,
      offset,
      bounds,
      rrect,
      (context, offset) {
        final canvas = context.canvas;
        final shape = rrect.shift(offset);
        if (surface > 0) {
          canvas.drawRRect(
            shape,
            Paint()..color = fill.withValues(alpha: fill.a * surface),
          );
        }
        if (border != null && edge > 0) {
          final width = DelveTokens.hairline / (scale > 0 ? scale : 1);
          canvas.drawRRect(
            shape.deflate(width / 2),
            Paint()
              ..style = PaintingStyle.stroke
              ..strokeWidth = width
              ..color = border.withValues(alpha: border.a * edge),
          );
        }
        if (content >= 1) {
          _fade.layer = null;
          context.paintChild(child, offset);
        } else if (content > 0) {
          _fade.layer = context.pushOpacity(
            offset,
            (content * 255).round(),
            (context, offset) => context.paintChild(child, offset),
            oldLayer: _fade.layer,
          );
        } else {
          _fade.layer = null;
        }
      },
      oldLayer: _clip.layer,
    );
  }

  @override
  void dispose() {
    _clip.layer = null;
    _fade.layer = null;
    super.dispose();
  }
}
