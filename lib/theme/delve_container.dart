import 'dart:ui' show lerpDouble;

import 'package:flutter/material.dart';
import 'package:flutter/physics.dart';
import 'package:flutter/rendering.dart';

import 'delve_motion.dart';
import 'delve_page_transition.dart';
import 'delve_tokens.dart';

/// The container transform (H5a-6, DS 36 M6 · A; Ákos 12-08): a page opened
/// from a [ContainerSource] (a More tile; H5a-8: a file's icon tile, a Now
/// card, New watch) grows out of it – a rounded window opens from the
/// source's rectangle to the whole screen on the gentle spring, over a
/// surface that turns from the source's colour to the page's; the page's
/// content comes in from 40 %; the screen behind goes back (0.97 and
/// darker) – and goes back into it:
///
/// - by the back button (or the router), the same spring played back from
///   where it is (2312);
/// - after a back gesture, which is followed as Android's own as on every
///   page, from where the finger let go (2311);
/// - the source is found again by its id where it is then – when it is not
///   on screen any more, the page leaves as any page does (2313); a page
///   can move to another source meanwhile ([DelvePageRoute.retarget]).
///
/// The parts: [ContainerSource] (where a page grows from), [DelvePage] /
/// [DelvePageRoute] (a page that can open as a container),
/// [ContainerOrigins] (which source a tap opened a page from),
/// [ContainerFrame] (the window, in [DelveBackTransition]'s one chain),
/// [ContainerTitle] (the source's and the page's title: it flies between
/// them, H5a-7), [ContainerGlyph] (a source's icon: it grows with the
/// window, H5a-8), [ContainerText] (a source's text that flies to the
/// page's, with the source's own line breaks – a note's card, J5b-4) and
/// [ContainerLanding] (a source that a page goes back into is already a
/// little smaller when the window closes on it, then grows back – N1141).
class ContainerSource extends SingleChildRenderObjectWidget {
  const ContainerSource({
    super.key,
    required this.id,
    required this.radius,
    required this.color,
    this.border,
    this.enabled = true,
    super.child,
  });

  /// What it is (`more.system`): a page opened from it finds it by this.
  final String id;

  /// Off: it does not report itself – a copy of a source drawn for a moment
  /// (a neighbouring Notes folder's card while a swipe moves, J5b-3) must
  /// not take the place of the real one.
  final bool enabled;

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

  /// The sources whose title a page is flying now, with how many pages fly
  /// it (H5a-7): their own titles hide meanwhile.
  static final Map<String, int> _flights = {};

  /// The sources whose icon a page draws now as it grows (H5a-8): their own
  /// icons hide meanwhile.
  static final Map<String, int> _glides = {};

  /// The sources' texts a page is flying now ([ContainerText], J5b-4), by
  /// `id` + `\n` + slot, with how many pages fly each: they hide meanwhile.
  static final Map<String, int> _textFlights = {};

  /// The sources that give as a page goes back into them and grow back
  /// when it has landed ([ContainerLanding], N1141), by id (the last one
  /// attached wins).
  static final Map<String, _ContainerLandingState> _landings = {};

  static String _textKey(String id, String slot) => '$id\n$slot';

  static void _flyText(String id, String slot, int by) {
    final key = _textKey(id, slot);
    final was = _textFlights[key] ?? 0;
    final now = was + by;
    if (now > 0) {
      _textFlights[key] = now;
    } else {
      _textFlights.remove(key);
    }
    if ((was > 0) != (now > 0)) _shown[id]?._texts[slot]?.markNeedsPaint();
  }

  /// A page has just gone back into the source [id] (N1141).
  static void _land(String id) => _landings[id]?._land();

  static void _fly(String id, int by) =>
      _count(_flights, id, by, (source) => source._title);

  static void _glide(String id, int by) =>
      _count(_glides, id, by, (source) => source._glyph);

  static void _count(
    Map<String, int> counts,
    String id,
    int by,
    _RenderTitle? Function(_RenderSource source) part,
  ) {
    final was = counts[id] ?? 0;
    final now = was + by;
    if (now > 0) {
      counts[id] = now;
    } else {
      counts.remove(id);
    }
    if ((was > 0) == (now > 0)) return;
    final source = _shown[id];
    if (source != null) part(source)?.markNeedsPaint();
  }

  /// Where the source [id] is on a [screen] of that size, in global
  /// coordinates – null when it is not to be seen there: not laid out, on a
  /// hidden tab, or less than half of it on the screen.
  static Rect? onScreen(String id, Size screen) => _shown[id]?.onScreen(screen);

  /// Whether a page going back now can go into the source [id] (2313): it
  /// is [onScreen] – null when that cannot be told yet (H5a-8): it is not
  /// laid out, or not there at all, while the page under it has been
  /// covered. That page lays out again (a list builds its rows as it lays
  /// them out) in the first frame of the way back: a chat that moved from
  /// Now to Recent while it was open has its row only then (2334).
  static bool? seen(String id, Size screen) {
    final source = _shown[id];
    if (source == null) return null;
    return source.seen(screen);
  }

  @override
  RenderObject createRenderObject(BuildContext context) => _RenderSource(
    id: id,
    radius: radius,
    color: color,
    border: border,
    enabled: enabled,
  );

  @override
  void updateRenderObject(BuildContext context, RenderObject renderObject) {
    (renderObject as _RenderSource)
      ..id = id
      ..enabled = enabled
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
    bool enabled = true,
  }) : _id = id,
       _enabled = enabled;

  String _id;
  set id(String value) {
    if (value == _id) return;
    if (attached) _leave();
    _id = value;
    if (attached) _enter();
  }

  bool _enabled;
  set enabled(bool value) {
    if (value == _enabled) return;
    if (attached) _leave();
    _enabled = value;
    if (attached) _enter();
  }

  double radius;
  Color color;
  Color? border;

  /// Its title (H5a-7), if it has one.
  _RenderTitle? _title;

  /// Its icon (H5a-8, a file's tile), if it has one.
  _RenderTitle? _glyph;

  /// Its texts that fly to a page's ([ContainerText], J5b-4), by slot.
  final Map<String, _RenderText> _texts = {};

  void _enter() {
    if (_enabled) ContainerSource._shown[_id] = this;
  }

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
    if (rect == null || _offstage) return null;
    final visible = rect.intersect(Offset.zero & screen);
    if (visible.isEmpty) return null;
    final whole = rect.width * rect.height;
    if (whole <= 0 || visible.width * visible.height < whole / 2) return null;
    return rect;
  }

  bool? seen(Size screen) {
    if (!attached || _offstage) return false;
    if (!hasSize) return null;
    return onScreen(screen) != null;
  }

  /// On a hidden tab (go_router's branches) or a hidden page.
  bool get _offstage {
    for (RenderObject? o = parent; o != null; o = o.parent) {
      if (o is RenderOffstage && o.offstage) return true;
    }
    return false;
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
      target = page.origin,
      super(settings: page, allowSnapshotting: page.allowSnapshotting);

  /// The [ContainerSource] it was opened from.
  final String? origin;

  /// The source it goes back into (H5a-8): [origin], or the one the page
  /// moved it to since ([retarget]) – found where it is then (2313).
  String? target;

  /// The page of [context], opened as a container, now belongs to the
  /// source [id] (H5a-8, 2333: a preview paged to another image goes back
  /// into that image's row): it goes back into that one if it is on screen
  /// then, else as any page (2313). A page not opened from a source stays
  /// as it is.
  static void retarget(BuildContext context, String id) {
    final route = ModalRoute.of(context);
    if (route is DelvePageRoute && route.origin != null) route.target = id;
  }

  DelvePage<T> get _page => settings as DelvePage<T>;

  @override
  Widget buildContent(BuildContext context) => _page.child;

  @override
  bool get maintainState => _page.maintainState;

  @override
  bool get fullscreenDialog => _page.fullscreenDialog;

  @override
  String get debugLabel => '${super.debugLabel}(${_page.name})';

  /// The spring's run, both ways: the gentle spring played ~1.35× faster
  /// than its own pace (Ákos 12-08, H5a-7b: a bit quicker than its ~300 ms)
  /// – within 1 % by ~217 ms.
  static const Duration duration = Duration(milliseconds: 260);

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
    if (container) {
      _byTrain[controller!] = this;
      controller!.addStatusListener(_landed);
    }
  }

  /// Gone back all the way into its source (not leaving as any page): the
  /// source gives a little (N1141, [ContainerLanding]).
  void _landed(AnimationStatus status) {
    if (status != AnimationStatus.dismissed || fades) return;
    final id = target;
    if (id != null) ContainerSource._land(id);
  }

  @override
  void dispose() {
    _grown?.dispose();
    ContainerOrigins._release(_page.key);
    super.dispose();
  }
}

/// [DelveMotion.gentle] from rest to rest – the first [_seconds] of its own
/// time, played over [DelvePageRoute.duration] (H5a-7b: faster than its
/// own pace, same shape) – ending exactly at 1.
class _Gentle extends Curve {
  const _Gentle();

  static final SpringSimulation _spring = SpringSimulation(
    DelveMotion.gentle,
    0,
    1,
    0,
  );

  /// The spring's own time the curve covers (it is at 99.8 % by then).
  static const double _seconds = 0.35;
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
///
/// While it grows or goes back, the source's title and the page's
/// ([ContainerTitle]) hide, and it draws the title on its way between them
/// above everything (H5a-7) – where [title]: not while the page is
/// offstage (the heroes measure it in the push's first frame: nothing of
/// it is drawn then, so the source's title must not hide). A source's icon
/// ([ContainerGlyph], H5a-8) hides the same way, and it draws the icon in
/// the window: it moves with the window's middle and grows to [glyphSize],
/// giving way to the page's content as it comes in.
///
/// J5b-4 (DS 38 (a)): the texts the source and the page share
/// ([ContainerText], by slot – a note's title, its text, its first items)
/// hide on both, and it draws each on its way – the source's face with the
/// source's line breaks, growing to the page's size; from 70 % it gives way
/// to the page's face, in the page's lines; an item's box goes with it.
class ContainerFrame extends SingleChildRenderObjectWidget {
  const ContainerFrame({
    super.key,
    required this.grown,
    required this.source,
    required this.page,
    this.dim = 0,
    this.title = true,
    this.landing = false,
    super.child,
  });

  final double grown;
  final String? source;
  final Color page;
  final double dim;
  final bool title;

  /// It is going back into its source (N1141): a [ContainerLanding] source
  /// gives with the way – at 0 it is [ContainerLanding.give] small, so the
  /// window (and the flying texts) close on the smaller source.
  final bool landing;

  /// How dark the screen behind goes at most (DS: brightness 0.7).
  static const double dimmed = 0.3;

  /// How large a source's icon grows (DS M6 · A, file → preview: 22 → 72).
  static const double glyphSize = 72;

  @override
  RenderContainerFrame createRenderObject(BuildContext context) =>
      RenderContainerFrame(
        grown: grown,
        source: source,
        page: page,
        dim: dim,
        title: title,
        landing: landing,
      );

  @override
  void updateRenderObject(
    BuildContext context,
    RenderContainerFrame renderObject,
  ) {
    renderObject
      ..grown = grown
      ..source = source
      ..page = page
      ..dim = dim
      ..title = title
      ..landing = landing;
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
    bool title = true,
    bool landing = false,
  }) : _grown = grown,
       _source = source,
       _page = page,
       _dim = dim,
       _flight = title,
       _landing = landing;

  double _grown;
  set grown(double value) {
    if (value == _grown) return;
    final had = alwaysNeedsCompositing;
    _grown = value;
    if (had != alwaysNeedsCompositing) markNeedsCompositingBitsUpdate();
    markNeedsPaint();
    _updateFlight();
    _updateLanding();
  }

  String? _source;
  set source(String? value) {
    if (value == _source) return;
    final had = alwaysNeedsCompositing;
    _source = value;
    if (had != alwaysNeedsCompositing) markNeedsCompositingBitsUpdate();
    markNeedsPaint();
    _updateFlight();
    _updateLanding();
  }

  bool _landing;
  set landing(bool value) {
    if (value == _landing) return;
    _landing = value;
    _updateLanding();
  }

  /// The source it closes into now, giving with the way (N1141).
  String? _closingInto;

  /// N1141: going back into a [ContainerLanding] source, the source gives
  /// with the way ([_grown] → its size); otherwise it is let go.
  void _updateLanding() {
    final into = attached && _landing && _growing ? _source : null;
    final was = _closingInto;
    if (was != null && was != into) {
      ContainerSource._landings[was]?._close(null);
    }
    _closingInto = into;
    if (into != null) ContainerSource._landings[into]?._close(_grown);
  }

  bool _flight;
  set title(bool value) {
    if (value == _flight) return;
    _flight = value;
    _updateFlight();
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

  /// Where the flying title was last drawn (its top-left, local
  /// coordinates; H5a-7) – null when it did not fly.
  @visibleForTesting
  Offset? debugTitleAt;

  /// How much of the flying title showed the page's face (0 the source's).
  @visibleForTesting
  double debugTitleFace = 0;

  /// Where the source's icon was last drawn (its middle, local
  /// coordinates; H5a-8) – null when it was not drawn in the last frame.
  @visibleForTesting
  Offset? debugGlyphAt;

  /// How high the icon was drawn, and how much of it showed.
  @visibleForTesting
  double debugGlyphSize = 0;
  @visibleForTesting
  double debugGlyphAlpha = 0;

  // H5a-7: the page's title (its bar's), the source it flies the title of
  // now, and the two faces as text painters
  _RenderTitle? _title;
  String? _flown;
  _Face? _fromFace;
  _Face? _toFace;

  // H5a-8: the source whose icon it draws now, and the icon's face
  String? _glided;
  _Face? _glyphFace;

  // J5b-4: the page's texts by slot, the source whose texts fly now and
  // which, and their faces
  final Map<String, _RenderText> _texts = {};
  String? _texted;
  Set<String> _flyingTexts = const <String>{};
  final Map<String, _TextFaces> _textFaces = {};

  /// Where each flying text was last drawn (its top-left, local
  /// coordinates) and how much of the page's face showed (J5b-4).
  @visibleForTesting
  final Map<String, Offset> debugTextAt = {};
  @visibleForTesting
  double debugTextFace = 0;

  /// Whether the title flies now: the page grows or goes back, it is not
  /// offstage, and both it and its source have a title.
  bool get _flies => _flown != null;

  /// Whether it draws the source's icon now: it grows or goes back, it is
  /// not offstage, and the source has an icon.
  bool get _glides => _glided != null;

  void _updateFlight() {
    final source = _source;
    final shown = source == null ? null : ContainerSource._shown[source];
    final moving = attached && _flight && _growing;
    final flies = moving && _title != null && shown?._title != null;
    final glides = moving && shown?._glyph != null;
    _setFlight(flies ? source : null);
    _setGlide(glides ? source : null);
    final texts = <String>{
      if (moving && shown != null)
        for (final slot in _texts.keys)
          if (shown._texts[slot]?.shows(slot) ?? false) slot,
    };
    _setTexts(texts.isEmpty ? null : source, texts);
  }

  void _setTexts(String? to, Set<String> slots) {
    final was = _texted;
    final had = _flyingTexts;
    if (to == was && slots.length == had.length && slots.containsAll(had)) {
      return;
    }
    if (was != null) {
      for (final slot in had) {
        ContainerSource._flyText(was, slot, -1);
      }
    }
    _texted = to;
    _flyingTexts = to == null ? const <String>{} : slots;
    if (to != null) {
      for (final slot in slots) {
        ContainerSource._flyText(to, slot, 1);
      }
    }
    for (final slot in {...had, ...slots}) {
      _texts[slot]?.markNeedsPaint();
    }
    for (final slot in [..._textFaces.keys]) {
      if (!_flyingTexts.contains(slot)) _textFaces.remove(slot)?.dispose();
    }
    if (_flyingTexts.isEmpty) {
      debugTextAt.clear();
      debugTextFace = 0;
    }
    if (attached) markNeedsPaint();
  }

  void _setFlight(String? to) {
    final flown = _flown;
    if (to == flown) return;
    if (flown != null) ContainerSource._fly(flown, -1);
    _flown = to;
    if (to != null) {
      ContainerSource._fly(to, 1);
    } else {
      _forgetFaces();
    }
    _title?.markNeedsPaint();
    if (attached) markNeedsPaint();
  }

  void _setGlide(String? to) {
    final glided = _glided;
    if (to == glided) return;
    if (glided != null) ContainerSource._glide(glided, -1);
    _glided = to;
    if (to != null) {
      ContainerSource._glide(to, 1);
    } else {
      _forgetGlyph();
    }
    if (attached) markNeedsPaint();
  }

  void _forgetFaces() {
    _fromFace?.painter.dispose();
    _toFace?.painter.dispose();
    _fromFace = _toFace = null;
    debugTitleAt = null;
    debugTitleFace = 0;
  }

  void _forgetGlyph() {
    _glyphFace?.painter.dispose();
    _glyphFace = null;
    debugGlyphAt = null;
    debugGlyphSize = 0;
    debugGlyphAlpha = 0;
  }

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    _updateFlight();
    _updateLanding();
  }

  @override
  void detach() {
    super.detach();
    _updateFlight();
    _updateLanding();
  }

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
    debugGlyphAt = null;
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
        if (_glides) {
          _paintGlyph(canvas, offset, from, window, c, 1 - content);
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
    if (_flies) _paintTitle(context, offset);
    if (_flyingTexts.isNotEmpty) _paintTexts(context.canvas, offset);
  }

  /// The shared texts on their way (J5b-4, DS 38 (a)): each from where it
  /// is in the source to where it is in the page, with the spring – the
  /// source's face (its own line breaks) growing to the page's size, then,
  /// over the last 30 %, giving way to the page's face (the page's lines);
  /// an item's box between its two boxes. Above everything, as the title.
  void _paintTexts(Canvas canvas, Offset offset) {
    final shown = ContainerSource._shown[_texted];
    final into = Matrix4.tryInvert(getTransformTo(null));
    if (shown == null || into == null) return;
    final t = _grown;
    final c = t.clamp(0.0, 1.0);
    final face = ((c - 0.7) / 0.3).clamp(0.0, 1.0);
    debugTextFace = face;
    Rect? fromRect(RenderBox? box, [Rect? part]) {
      if (box == null || !box.attached || !box.hasSize) return null;
      return MatrixUtils.transformRect(
        into,
        MatrixUtils.transformRect(
          box.getTransformTo(null),
          part ?? Offset.zero & box.size,
        ),
      );
    }

    Rect? toRect(RenderBox? box) {
      if (box == null || !box.attached || !box.hasSize) return null;
      return MatrixUtils.transformRect(
        box.getTransformTo(this),
        Offset.zero & box.size,
      );
    }

    for (final slot in _flyingTexts) {
      final from = shown._texts[slot];
      final to = _texts[slot];
      if (from == null || to == null) continue;
      // an item's box
      final boxA = fromRect(from.mark);
      final boxZ = toRect(to.mark);
      final decoration = from.decoration;
      if (boxA != null && boxZ != null && decoration != null) {
        _paintMark(canvas, offset, decoration, boxA, boxZ, t, c);
      }
      final a = from.text;
      final z = to.text;
      final whole = fromRect(a);
      final rz = toRect(z);
      if (a == null || z == null || whole == null || rz == null) continue;
      if (a.size.height <= 0 || z.size.height <= 0) continue;
      final faces = _textFaces.putIfAbsent(slot, _TextFaces.new);
      final fa = faces.from = _Face.of(a, faces.from);
      final fz = faces.to = _Face.of(z, faces.to);
      // N1150: a part of the source's paragraph – its own lines only
      final range = from.rangeOf(slot);
      final band = range == null ? null : fa.band(range.$1, range.$2);
      if (range != null && band == null) continue;
      final ra = band == null ? whole : fromRect(a, band)!;
      final k = _Face.ratio(fa, fz);
      // each face's own size where it is (a page under a gesture's shrink,
      // the page under going back)
      final sa = ra.height / (band?.height ?? a.size.height);
      final sz = rz.height / z.size.height;
      final scale = lerpDouble(sa, k * sz, c)!;
      final at = Offset.lerp(ra.topLeft, rz.topLeft, t)!;
      fa.paint(canvas, offset + at, scale, 1 - face, band: band);
      fz.paint(canvas, offset + at, scale / k, face);
      debugTextAt[slot] = at;
    }
  }

  /// An item's box on its way: from the source's box to the page's, in the
  /// source's colours, its stroke and corners as they grow.
  void _paintMark(
    Canvas canvas,
    Offset offset,
    BoxDecoration decoration,
    Rect a,
    Rect z,
    double t,
    double c,
  ) {
    final rect = Rect.lerp(a, z, t)!.shift(offset);
    final grow = a.width > 0 ? rect.width / a.width : 1.0;
    final corners = decoration.borderRadius?.resolve(TextDirection.ltr);
    final radius = (corners?.topLeft.x ?? 0) * grow;
    final shape = RRect.fromRectAndRadius(rect, Radius.circular(radius));
    final fill = decoration.color;
    if (fill != null) canvas.drawRRect(shape, Paint()..color = fill);
    final border = decoration.border;
    if (border is Border && border.top.style != BorderStyle.none) {
      final width = border.top.width * grow;
      canvas.drawRRect(
        shape.deflate(width / 2),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = width
          ..color = border.top.color,
      );
    }
  }

  /// The source's icon in the window (H5a-8, DS M6 · A, file → preview: the
  /// icon tile becomes the preview area): it starts where it is in the
  /// source ([from]), moves with the [window]'s middle and grows to
  /// [ContainerFrame.glyphSize] with the spring, [alpha] of it showing – it
  /// gives way to the page's content as that comes in.
  void _paintGlyph(
    Canvas canvas,
    Offset offset,
    Rect from,
    Rect window,
    double c,
    double alpha,
  ) {
    final glyph = ContainerSource._shown[_glided]?._glyph?.paragraph;
    final into = Matrix4.tryInvert(getTransformTo(null));
    if (glyph == null || into == null || !glyph.attached || !glyph.hasSize) {
      return;
    }
    // where it is in the source, in this page's coordinates
    final a = MatrixUtils.transformRect(
      into,
      MatrixUtils.transformRect(
        glyph.getTransformTo(null),
        Offset.zero & glyph.size,
      ),
    );
    final face = _glyphFace = _Face.of(glyph, _glyphFace);
    final own = face.painter.size;
    if (a.height <= 0 || own.height <= 0) return;
    final height = lerpDouble(a.height, ContainerFrame.glyphSize, c)!;
    final scale = height / own.height;
    final at = window.center + (a.center - from.center) * (1 - c);
    face.paint(
      canvas,
      offset + at - Offset(own.width, own.height) * (scale / 2),
      scale,
      alpha,
    );
    debugGlyphAt = at;
    debugGlyphSize = height;
    debugGlyphAlpha = alpha;
  }

  /// The title on its way (H5a-7, DS M6 · A): from the source's title to
  /// the page's, with the spring; it grows from the one's size to the
  /// other's, and the source's face gives way to the page's between 20 and
  /// 60 % – above the window and the screen behind.
  void _paintTitle(PaintingContext context, Offset offset) {
    final from = ContainerSource._shown[_flown]?._title?.paragraph;
    final to = _title?.paragraph;
    final into = Matrix4.tryInvert(getTransformTo(null));
    if (from == null || to == null || into == null) return;
    if (!from.attached || !from.hasSize || !to.hasSize) return;
    final a = MatrixUtils.transformRect(
      into,
      MatrixUtils.transformRect(
        from.getTransformTo(null),
        Offset.zero & from.size,
      ),
    );
    final z = MatrixUtils.transformRect(
      to.getTransformTo(this),
      Offset.zero & to.size,
    );
    if (a.height <= 0 || z.height <= 0) return;
    final t = _grown;
    final c = t.clamp(0.0, 1.0);
    final at = Offset.lerp(a.topLeft, z.topLeft, t)!;
    final grow = lerpDouble(1, z.height / a.height, c)!;
    final face = (c * 2.5 - 0.5).clamp(0.0, 1.0);
    final canvas = context.canvas;
    final fromFace = _fromFace = _Face.of(from, _fromFace);
    final toFace = _toFace = _Face.of(to, _toFace);
    fromFace.paint(canvas, offset + at, grow, 1 - face);
    toFace.paint(canvas, offset + at, grow * a.height / z.height, face);
    debugTitleAt = at;
    debugTitleFace = face;
  }

  @override
  void dispose() {
    _clip.layer = null;
    _fade.layer = null;
    _forgetFaces();
    _forgetGlyph();
    for (final f in _textFaces.values) {
      f.dispose();
    }
    _textFaces.clear();
    super.dispose();
  }
}

/// A flying text's two faces (J5b-4): the source's and the page's.
class _TextFaces {
  _Face? from;
  _Face? to;

  void dispose() {
    from?.painter.dispose();
    to?.painter.dispose();
    from = to = null;
  }
}

/// One face of a flying title: its paragraph's text, laid out as there.
class _Face {
  _Face(this.span, this.width, this.painter);

  final InlineSpan span;
  final double width;
  final TextPainter painter;

  /// The parts' lines as found ([band]).
  final Map<(int, int?), Rect?> _bands = {};

  /// A part of the text (N1150): the lines from the one [start] is on to
  /// the one before [next]'s (null: to the end), the face's full width;
  /// null when [start] is not laid out (past its last line).
  Rect? band(int start, int? next) => _bands.putIfAbsent((start, next), () {
    final top = _lineTop(start);
    if (top == null) return null;
    final bottom = next == null ? null : _lineTop(next);
    if (bottom != null && bottom <= top) return null;
    return Rect.fromLTRB(0, top, painter.width, bottom ?? painter.height);
  });

  /// The top of the line the character at [offset] is on; null when it is
  /// not laid out.
  double? _lineTop(int offset) {
    if (offset < 0 || offset >= painter.plainText.length) return null;
    final boxes = painter.getBoxesForSelection(
      TextSelection(baseOffset: offset, extentOffset: offset + 1),
    );
    if (boxes.isEmpty) return null;
    final y = (boxes.first.top + boxes.first.bottom) / 2;
    for (final line in painter.computeLineMetrics()) {
      final top = line.baseline - line.ascent;
      if (y < top + line.height) return top;
    }
    return null;
  }

  /// [box]'s face – a paragraph's, or an editable's (a field: its text as it
  /// lays it out, the caret's room off its width) – [had] again while the
  /// text and its width are the same.
  static _Face of(RenderBox box, _Face? had) {
    if (box is RenderEditable) return _ofField(box, had);
    final paragraph = box as RenderParagraph;
    final width = paragraph.size.width;
    if (had != null &&
        identical(had.span, paragraph.text) &&
        had.width == width) {
      return had;
    }
    had?.painter.dispose();
    final painter = TextPainter(
      text: paragraph.text,
      textAlign: paragraph.textAlign,
      textDirection: paragraph.textDirection,
      textScaler: paragraph.textScaler,
      maxLines: paragraph.maxLines,
      ellipsis: paragraph.overflow == TextOverflow.ellipsis ? '\u2026' : null,
      locale: paragraph.locale,
      strutStyle: paragraph.strutStyle,
      textWidthBasis: paragraph.textWidthBasis,
      textHeightBehavior: paragraph.textHeightBehavior,
    )..layout(maxWidth: width);
    return _Face(paragraph.text, width, painter);
  }

  static _Face _ofField(RenderEditable field, _Face? had) {
    final span = field.text ?? const TextSpan();
    // a field lays its text out without the caret's room at the end
    final width = (field.size.width - field.cursorWidth - 1).clamp(
      0.0,
      double.infinity,
    );
    if (had != null && identical(had.span, span) && had.width == width) {
      return had;
    }
    had?.painter.dispose();
    final painter = TextPainter(
      text: span,
      textAlign: field.textAlign,
      textDirection: field.textDirection,
      textScaler: field.textScaler,
      maxLines: field.maxLines,
      locale: field.locale,
      textWidthBasis: field.textWidthBasis,
      textHeightBehavior: field.textHeightBehavior,
    )..layout(maxWidth: width);
    return _Face(span, width, painter);
  }

  /// How much larger [z]'s letters are than [a]'s: their font sizes (the
  /// first size a span sets), else their line heights.
  static double ratio(_Face a, _Face z) {
    final fa = _fontSize(a.span);
    final fz = _fontSize(z.span);
    if (fa != null && fz != null && fa > 0) return fz / fa;
    final ha = a.painter.preferredLineHeight;
    return ha > 0 ? z.painter.preferredLineHeight / ha : 1;
  }

  static double? _fontSize(InlineSpan span) {
    double? found;
    span.visitChildren((s) {
      final size = s.style?.fontSize;
      if (size == null) return true;
      found = size;
      return false;
    });
    return found;
  }

  /// Draws it with its top-left at [at], [scale]d about there, [alpha] of
  /// it showing; a [band] of it only, its top-left at [at] (N1150).
  void paint(
    Canvas canvas,
    Offset at,
    double scale,
    double alpha, {
    Rect? band,
  }) {
    if (alpha <= 0) return;
    final shown = band ?? Offset.zero & painter.size;
    canvas
      ..save()
      ..translate(at.dx, at.dy)
      ..scale(scale);
    if (band != null) {
      // its lines only (a little to the sides: the glyphs' overhang)
      canvas.clipRect(Rect.fromLTRB(-4, 0, band.width + 4, band.height));
    }
    canvas.translate(-shown.left, -shown.top);
    if (alpha < 1) {
      canvas.saveLayer(
        shown.inflate(4),
        Paint()..color = Color.fromRGBO(0, 0, 0, alpha),
      );
    }
    painter.paint(canvas, Offset.zero);
    if (alpha < 1) canvas.restore();
    canvas.restore();
  }
}

/// A title that flies with a container (H5a-7, DS M6 · A): a source's (in
/// a [ContainerSource]: a More tile's) or a page's (its bar's, under the
/// page's [ContainerFrame]). While a page grows out of its source or goes
/// back into it, both hide, and the page's frame draws the title on its way
/// between them – from the source's face to the page's (Inter 600 → Jost
/// 500, cross-faded at 20–60 %). Its child is the title's text.
class ContainerTitle extends SingleChildRenderObjectWidget {
  const ContainerTitle({super.key, super.child});

  /// Whether the title [renderObject] (a [ContainerTitle]'s) is hidden now:
  /// its title is flying.
  @visibleForTesting
  static bool hidden(RenderObject renderObject) =>
      (renderObject as _RenderTitle)._hidden;

  @override
  RenderObject createRenderObject(BuildContext context) => _RenderTitle();
}

/// A source's icon (H5a-8, DS M6 · A: a file's 40 dp icon tile – "the icon
/// tile becomes the preview area"): in a [ContainerSource], its child is
/// the icon. While a page grows out of the source or goes back into it,
/// it hides, and the page's frame draws it in the window – growing to
/// [ContainerFrame.glyphSize] and giving way to the page's content.
class ContainerGlyph extends SingleChildRenderObjectWidget {
  const ContainerGlyph({super.key, super.child});

  /// Whether the icon [renderObject] (a [ContainerGlyph]'s) is hidden now:
  /// a page draws it.
  @visibleForTesting
  static bool hidden(RenderObject renderObject) =>
      (renderObject as _RenderTitle)._hidden;

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderTitle(glyph: true);
}

class _RenderTitle extends RenderProxyBox {
  _RenderTitle({this.glyph = false});

  /// A source's icon ([ContainerGlyph]), not a title.
  final bool glyph;

  // whose title it is: the nearest source above it, or else the nearest
  // frame (its page's); an icon is a source's only
  _RenderSource? _source;
  RenderContainerFrame? _frame;

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    for (RenderObject? o = parent; o != null; o = o.parent) {
      if (o is _RenderSource) {
        _source = o;
        if (glyph) {
          o._glyph = this;
        } else {
          o._title = this;
        }
        break;
      }
      if (o is RenderContainerFrame) {
        if (!glyph) {
          _frame = o.._title = this;
          o._updateFlight();
        }
        break;
      }
    }
  }

  @override
  void detach() {
    final source = _source;
    if (source != null) {
      if (glyph) {
        if (source._glyph == this) source._glyph = null;
      } else if (source._title == this) {
        source._title = null;
      }
    }
    final frame = _frame;
    _source = null;
    _frame = null;
    if (frame != null && frame._title == this) {
      frame._title = null;
      frame._updateFlight();
    }
    super.detach();
  }

  bool get _hidden {
    final source = _source;
    if (source != null) {
      final drawn = glyph ? ContainerSource._glides : ContainerSource._flights;
      return drawn.containsKey(source._id);
    }
    return _frame?._flies ?? false;
  }

  /// Its text (an icon's glyph), as laid out.
  RenderParagraph? get paragraph {
    RenderParagraph? found;
    void visit(RenderObject o) {
      if (found != null) return;
      if (o is RenderParagraph) {
        found = o;
      } else {
        o.visitChildren(visit);
      }
    }

    visitChildren(visit);
    return found;
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    if (!_hidden) super.paint(context, offset);
  }
}

/// A text a source and a page share, by [slot] (J5b-4, DS 38 (a): a note's
/// card and its editor – the title, the text, the first open items): in a
/// [ContainerSource] (the card's) or under a page's [ContainerFrame] (the
/// editor's). While the page grows out of the source or goes back into it,
/// both hide and the frame draws the text on its way – the source's face
/// with its own line breaks, giving way to the page's in its lines. A
/// field's text (an editable) counts before any paragraph in it (its hint,
/// its counter); [boxed]: a checklist item – its box (the first decorated
/// box in it) flies too.
///
/// [parts] (N1150; a source's paragraph only): the paragraph is several
/// texts of the page – each part from its offset in the paragraph's text
/// to the next one's flies by its own slot, its own lines of the paragraph
/// to its own text in the page; [slot] is what comes before the first. A
/// part with no line laid out (past the paragraph's last line) does not fly.
class ContainerText extends SingleChildRenderObjectWidget {
  const ContainerText({
    super.key,
    required this.slot,
    this.boxed = false,
    this.parts = const [],
    super.child,
  });

  final String slot;
  final bool boxed;

  /// Each part after the first: its slot and where it starts, in order.
  final List<(String, int)> parts;

  /// Whether the text [renderObject] (a [ContainerText]'s) is hidden now:
  /// a page draws it on its way.
  @visibleForTesting
  static bool hidden(RenderObject renderObject) =>
      (renderObject as _RenderText)._hidden;

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderText(slot: slot, boxed: boxed, parts: parts);

  @override
  void updateRenderObject(BuildContext context, RenderObject renderObject) {
    (renderObject as _RenderText)
      ..slot = slot
      ..boxed = boxed
      ..parts = parts;
  }
}

class _RenderText extends RenderProxyBox {
  _RenderText({
    required String slot,
    required this.boxed,
    required List<(String, int)> parts,
  }) : _slot = slot,
       _parts = parts;

  String _slot;
  set slot(String value) {
    if (value == _slot) return;
    if (attached) _leave();
    _slot = value;
    if (attached) _enter();
  }

  bool boxed;

  List<(String, int)> _parts;
  set parts(List<(String, int)> value) {
    if (_same(value, _parts)) return;
    if (attached) _leave();
    _parts = value;
    if (attached) _enter();
    markNeedsLayout();
  }

  static bool _same(List<(String, int)> a, List<(String, int)> b) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }

  /// The parts with a line laid out (N1150), as of its last layout.
  Set<String> _laidOut = const {};

  // whose text it is: the nearest source above it, or else the nearest
  // frame (its page's)
  _RenderSource? _source;
  RenderContainerFrame? _frame;

  void _enter() {
    for (RenderObject? o = parent; o != null; o = o.parent) {
      if (o is _RenderSource) {
        _source = o.._texts[_slot] = this;
        for (final (slot, _) in _parts) {
          o._texts[slot] = this;
        }
        break;
      }
      if (o is RenderContainerFrame) {
        _frame = o.._texts[_slot] = this;
        o._updateFlight();
        break;
      }
    }
  }

  void _leave() {
    final source = _source;
    if (source != null) {
      for (final slot in [_slot, for (final (s, _) in _parts) s]) {
        if (source._texts[slot] == this) source._texts.remove(slot);
      }
    }
    final frame = _frame;
    _source = null;
    _frame = null;
    if (frame != null && frame._texts[_slot] == this) {
      frame._texts.remove(_slot);
      frame._updateFlight();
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

  bool get _hidden {
    final source = _source;
    if (source != null) {
      // a paragraph of parts: while any of it flies (the window covers what
      // does not soon enough)
      bool flies(String slot) => ContainerSource._textFlights.containsKey(
        ContainerSource._textKey(source._id, slot),
      );
      return flies(_slot) || _parts.any((p) => flies(p.$1));
    }
    return _frame?._flyingTexts.contains(_slot) ?? false;
  }

  /// Whether [slot]'s text can fly from here: a part needs a line laid out.
  bool shows(String slot) =>
      slot == _slot || _parts.isEmpty || _laidOut.contains(slot);

  /// [slot]'s part of the paragraph's text: where it starts and where the
  /// next one does (null: to the end); null when it has no parts (all of
  /// it is [slot]'s).
  (int, int?)? rangeOf(String slot) {
    if (_parts.isEmpty) return null;
    if (slot == _slot) return (0, _parts.first.$2);
    for (var i = 0; i < _parts.length; i++) {
      if (_parts[i].$1 != slot) continue;
      return (_parts[i].$2, i + 1 < _parts.length ? _parts[i + 1].$2 : null);
    }
    return null;
  }

  @override
  void performLayout() {
    super.performLayout();
    _laidOut = _partsLaidOut();
  }

  Set<String> _partsLaidOut() {
    if (_parts.isEmpty) return const {};
    final paragraph = text;
    if (paragraph is! RenderParagraph) return const {};
    final length = paragraph.text.toPlainText().length;
    return {
      for (final (slot, start) in _parts)
        if (start < length &&
            paragraph
                .getBoxesForSelection(
                  TextSelection(baseOffset: start, extentOffset: start + 1),
                )
                .isNotEmpty)
          slot,
    };
  }

  /// Its text as laid out: a field's before any paragraph.
  RenderBox? get text {
    RenderEditable? field;
    RenderParagraph? paragraph;
    void visit(RenderObject o) {
      if (field != null) return;
      if (o is RenderEditable) {
        field = o;
      } else if (o is RenderParagraph) {
        paragraph ??= o;
      } else {
        o.visitChildren(visit);
      }
    }

    visitChildren(visit);
    return field ?? paragraph;
  }

  /// A checklist item's box: the first decorated box with a fill or a
  /// border in it.
  RenderDecoratedBox? get mark {
    if (!boxed) return null;
    RenderDecoratedBox? found;
    void visit(RenderObject o) {
      if (found != null) return;
      if (o is RenderDecoratedBox) {
        final d = o.decoration;
        if (d is BoxDecoration && (d.border != null || d.color != null)) {
          found = o;
          return;
        }
      }
      o.visitChildren(visit);
    }

    visitChildren(visit);
    return found;
  }

  /// [mark]'s decoration.
  BoxDecoration? get decoration {
    final d = mark?.decoration;
    return d is BoxDecoration ? d : null;
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    if (!_hidden) super.paint(context, offset);
  }
}

/// N1141 (J5b-4; Ákos, #111): a source that a page goes back into gives
/// with the way – the window closes on it at [give] of its size (about its
/// middle; the flying texts land in it so too) – and once the page has
/// landed it grows back to its size on the bouncy spring. Its child: the
/// source (a note's card). No haptic. Reduced motion: no container, nothing
/// here.
class ContainerLanding extends StatefulWidget {
  const ContainerLanding({super.key, required this.id, required this.child});

  /// The [ContainerSource] it is.
  final String id;
  final Widget child;

  /// How small it is when the window has closed on it.
  static const double give = 0.96;

  /// Its scale now (a [ContainerLanding]'s render object).
  @visibleForTesting
  static double scaleOf(RenderObject renderObject) =>
      (renderObject as _RenderLanding)._scale.value;

  @override
  State<ContainerLanding> createState() => _ContainerLandingState();
}

/// A landing source's scale: with the way of a page closing on it, else
/// its spring's.
class _LandingScale extends ChangeNotifier {
  double? _closing;
  double _spring = 1;

  double get value {
    final closing = _closing;
    if (closing == null) return _spring;
    return ContainerLanding.give +
        (1 - ContainerLanding.give) * closing.clamp(0.0, 1.0);
  }

  set closing(double? value) {
    if (value == _closing) return;
    _closing = value;
    notifyListeners();
  }

  set spring(double value) {
    if (value == _spring) return;
    _spring = value;
    notifyListeners();
  }
}

class _ContainerLandingState extends State<ContainerLanding>
    with SingleTickerProviderStateMixin {
  // made in initState: a lazy one would be made (a ticker!) in dispose
  late final AnimationController _spring;
  final _LandingScale _scale = _LandingScale();

  /// It has just landed (its spring goes): the frame that closed on it may
  /// say "closed" once more before it goes.
  bool _landed = false;

  @override
  void initState() {
    super.initState();
    _spring = AnimationController.unbounded(vsync: this, value: 1)
      ..addListener(() => _scale.spring = _spring.value);
    ContainerSource._landings[widget.id] = this;
  }

  @override
  void didUpdateWidget(ContainerLanding oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.id == widget.id) return;
    if (identical(ContainerSource._landings[oldWidget.id], this)) {
      ContainerSource._landings.remove(oldWidget.id);
    }
    ContainerSource._landings[widget.id] = this;
  }

  @override
  void dispose() {
    if (identical(ContainerSource._landings[widget.id], this)) {
      ContainerSource._landings.remove(widget.id);
    }
    _spring.dispose();
    _scale.dispose();
    super.dispose();
  }

  /// A page closes on it, [grown] of the way out (1 open, 0 closed); null:
  /// it does not any more (it turned round, it went).
  void _close(double? grown) {
    if (_landed && grown != null && grown <= 0) return;
    if (grown != null) _landed = false;
    _scale.closing = grown;
  }

  /// The page has landed in it: from [ContainerLanding.give] back to its
  /// size on the bouncy spring.
  void _land() {
    _scale.closing = null;
    _landed = true;
    if (!mounted) return;
    _spring
      ..stop()
      ..value = ContainerLanding.give;
    _spring.animateWith(
      SpringSimulation(
        DelveMotion.bouncy,
        ContainerLanding.give,
        1,
        0,
        snapToEnd: true,
      ),
    );
  }

  @override
  Widget build(BuildContext context) =>
      _LandingBox(scale: _scale, child: widget.child);
}

/// Scales its child about its middle by [scale] – as it paints, hits and
/// reports where its child is (a source's rectangle is read through it).
/// Its scale changes as the window closes, while the transition builds: it
/// only repaints.
class _LandingBox extends SingleChildRenderObjectWidget {
  const _LandingBox({required this.scale, super.child});

  final _LandingScale scale;

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderLanding(scale);

  @override
  void updateRenderObject(BuildContext context, RenderObject renderObject) {
    (renderObject as _RenderLanding).scale = scale;
  }
}

class _RenderLanding extends RenderProxyBox {
  _RenderLanding(this._scale);

  _LandingScale _scale;
  set scale(_LandingScale value) {
    if (identical(value, _scale)) return;
    if (attached) _scale.removeListener(_changed);
    _scale = value;
    if (attached) _scale.addListener(_changed);
    _changed();
  }

  final LayerHandle<TransformLayer> _layer = LayerHandle<TransformLayer>();

  void _changed() {
    markNeedsPaint();
    markNeedsSemanticsUpdate();
  }

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    _scale.addListener(_changed);
  }

  @override
  void detach() {
    _scale.removeListener(_changed);
    super.detach();
  }

  @override
  void dispose() {
    _layer.layer = null;
    super.dispose();
  }

  Matrix4 get _matrix {
    final s = _scale.value;
    final c = size.center(Offset.zero);
    return Matrix4.diagonal3Values(s, s, 1)
      ..setTranslationRaw(c.dx * (1 - s), c.dy * (1 - s), 0);
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    final child = this.child;
    if (child == null) return;
    if (_scale.value == 1) {
      _layer.layer = null;
      context.paintChild(child, offset);
      return;
    }
    _layer.layer = context.pushTransform(
      needsCompositing,
      offset,
      _matrix,
      (context, offset) => context.paintChild(child, offset),
      oldLayer: _layer.layer,
    );
  }

  @override
  void applyPaintTransform(RenderBox child, Matrix4 transform) {
    if (_scale.value != 1) transform.multiply(_matrix);
  }

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) {
    if (_scale.value == 1) {
      return super.hitTestChildren(result, position: position);
    }
    return result.addWithPaintTransform(
      transform: _matrix,
      position: position,
      hitTest: (result, position) =>
          super.hitTestChildren(result, position: position),
    );
  }
}
