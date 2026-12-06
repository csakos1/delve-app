import 'dart:ui' show lerpDouble;

import 'package:flutter/material.dart';
import 'package:flutter/physics.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/scheduler.dart';

import '../../app/layout.dart';
import '../../theme/delve_theme.dart';

/// M3 · A "Text rises" (H2b): what is sent leaves the field and travels to
/// its bubble on the gentle spring; the bubble's fill comes up under it
/// (whole by 60 % of the way), and the real bubble shows once it has
/// landed. The phone only; with reduced motion the bubble just appears.
///
/// The composer takes off ([takeOff]); a bubble with the same text that
/// appears while it flies is where it lands ([SendLanding]) – the agent's
/// outbox bubble, the server's message that replaces it, the General
/// chat's own, alike; of several, the lowest. The way follows the bubble
/// frame by frame: when the chat moves under it (the run that unfolds
/// below, a line that goes), the words still land on it, and the bubble
/// shows exactly where they are. Hidden while the flight is on, every
/// such bubble shows when it is over. Nothing appears in [wait]: it goes.
/// The flight runs on the composer's ticker and ends with it ([cancel]).
abstract final class SendFlight {
  static _Flight? _current;

  /// How long a flight waits for its bubble.
  static const Duration wait = Duration(milliseconds: 600);

  /// The way, on the gentle spring (it settles in about this).
  static const Duration length = Duration(milliseconds: 320);

  /// The composer sent [text]: it leaves [field] (the message field's box)
  /// in [style], on [vsync]'s ticker.
  static void takeOff({
    required BuildContext field,
    required String text,
    required TextStyle style,
    required TickerProvider vsync,
  }) {
    _current?._end();
    _current = null;
    final words = text.trim();
    if (words.isEmpty ||
        DesktopLayout.of(field) ||
        MediaQuery.disableAnimationsOf(field)) {
      return;
    }
    final box = field.findRenderObject();
    final overlay = Overlay.maybeOf(field, rootOverlay: true);
    if (box is! RenderBox || !box.attached || !box.hasSize || overlay == null) {
      return;
    }
    final origin = box.localToGlobal(Offset.zero);
    // the bubble's text sits 14 / 10 in from its edge, the field's 14 / 6
    _current = _Flight(
      text: words,
      from: Rect.fromLTWH(
        origin.dx,
        origin.dy - 4,
        box.size.width,
        box.size.height,
      ),
      style: style,
      overlay: overlay,
      vsync: vsync,
    );
  }

  /// The composer of [vsync] goes: so does its flight.
  static void cancel(TickerProvider vsync) {
    final f = _current;
    if (f != null && identical(f.vsync, vsync)) f._end();
  }

  /// A flight is on its way to a bubble of [text] (it stays hidden).
  static bool flies(String text) {
    final f = _current;
    return f != null && !f.done && f.text == text.trim();
  }
}

class _Flight extends ChangeNotifier {
  _Flight({
    required this.text,
    required this.from,
    required this.style,
    required this.overlay,
    required this.vsync,
  }) {
    _entry = OverlayEntry(builder: _build);
    overlay.insert(_entry!);
    // one ticker: the wait for the bubble, then the way
    _ticker = vsync.createTicker(_tick)..start();
  }

  final String text;
  final Rect from;
  final TextStyle style;
  final OverlayState overlay;
  final TickerProvider vsync;
  bool done = false;

  OverlayEntry? _entry;
  Ticker? _ticker;

  /// The bubbles of [text] that appeared while it flies (laid out or not).
  final List<_SendLandingState> _landings = [];

  /// Where the bubble was last seen (global): kept when it goes for a frame
  /// (a list that swaps it for the server's message).
  Rect? _last;

  /// When the way started (on the ticker's clock).
  Duration? _start;

  /// The way so far (0…1) and the frame (the overlay is placed every
  /// frame: the bubble can move while [t] barely does).
  double t = 0;
  final _frames = ValueNotifier<int>(0);
  static final _spring = SpringSimulation(DelveMotion.gentle, 0, 1, 0);

  /// Where the bubble is laid out now (global), the lowest of them; the
  /// last one seen when none is. Read after layout (a tick, a paint): a
  /// box's size is not to be read while another is laid out.
  Rect? target() {
    Rect? lowest;
    for (final l in _landings) {
      final box = l.box;
      if (box == null || !box.attached || !box.hasSize) continue;
      final r = box.localToGlobal(Offset.zero) & box.size;
      if (lowest == null || r.bottom > lowest.bottom) lowest = r;
    }
    if (lowest != null) _last = lowest;
    return _last;
  }

  void _tick(Duration elapsed) {
    if (_start == null) {
      if (target() == null) {
        if (elapsed >= SendFlight.wait) _end();
        return;
      }
      _start = elapsed;
    }
    final s = (elapsed - _start!).inMicroseconds / 1e6;
    final seconds = SendFlight.length.inMicroseconds / 1e6;
    if (s >= seconds || _spring.isDone(s)) {
      t = 1;
      _end();
      return;
    }
    t = _spring.x(s).clamp(0.0, 1.0);
    _frames.value++;
  }

  void _end() {
    if (done) return;
    done = true;
    _ticker?.dispose();
    _ticker = null;
    _entry?.remove();
    _entry?.dispose();
    _entry = null;
    if (identical(SendFlight._current, this)) SendFlight._current = null;
    notifyListeners();
    _frames.dispose();
  }

  Widget _build(BuildContext context) {
    final cs = context.colors;
    final bubble = context.text.bodyLarge!;
    return ListenableBuilder(
      listenable: _frames,
      builder: (context, _) => IgnorePointer(
        child: _FlightPlace(
          flight: this,
          t: t,
          child: Container(
            key: const Key('send.flight'),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            decoration: BoxDecoration(
              color: cs.surfaceContainer.withValues(
                alpha: (t / 0.6).clamp(0.0, 1.0),
              ),
              borderRadius: const BorderRadius.only(
                topLeft: Radius.circular(DelveTokens.rlg),
                topRight: Radius.circular(DelveTokens.rlg),
                bottomLeft: Radius.circular(DelveTokens.rlg),
                bottomRight: Radius.circular(4),
              ),
            ),
            child: Text(
              text,
              style: TextStyle.lerp(
                style,
                bubble,
                t,
              )!.copyWith(color: cs.onSurface),
            ),
          ),
        ),
      ),
    );
  }
}

/// The flying bubble over the whole screen: laid out at the way's width,
/// painted where the way is in this very frame – between the field and
/// where its bubble is laid out now (read at paint, after every layout).
class _FlightPlace extends SingleChildRenderObjectWidget {
  const _FlightPlace({
    required this.flight,
    required this.t,
    required super.child,
  });

  final _Flight flight;
  final double t;

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderFlightPlace(flight, t);

  @override
  void updateRenderObject(BuildContext context, _RenderFlightPlace r) {
    r
      ..flight = flight
      ..t = t
      // the bubble may have moved even if the way did not
      ..markNeedsPaint();
  }
}

class _RenderFlightPlace extends RenderBox
    with RenderObjectWithChildMixin<RenderBox> {
  _RenderFlightPlace(this._flight, this._t);

  _Flight _flight;
  set flight(_Flight v) {
    if (identical(v, _flight)) return;
    _flight = v;
    markNeedsLayout();
  }

  double _t;
  set t(double v) {
    if (v == _t) return;
    _t = v;
    markNeedsLayout();
  }

  @override
  bool get isRepaintBoundary => true;

  @override
  bool get sizedByParent => true;

  @override
  Size computeDryLayout(BoxConstraints constraints) => constraints.biggest;

  @override
  void performLayout() {
    // the width the bubble had when last seen (not read now: it may not be
    // laid out yet in this frame)
    final to = _flight._last ?? _flight.from;
    child?.layout(
      BoxConstraints.tightFor(
        width: lerpDouble(_flight.from.width, to.width, _t),
      ),
    );
  }

  /// The bubble's top left now, in this box.
  Offset _at() {
    final to = _flight.target() ?? _flight.from;
    return globalToLocal(Offset.lerp(_flight.from.topLeft, to.topLeft, _t)!);
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    final c = child;
    if (c != null) context.paintChild(c, offset + _at());
  }

  @override
  void applyPaintTransform(RenderBox child, Matrix4 transform) {
    final at = _at();
    transform.multiply(Matrix4.translationValues(at.dx, at.dy, 0));
  }

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) =>
      false;
}

/// Where a sent message lands (the bubble's body): hidden while its flight
/// is on the way; the flight follows it wherever the list moves it.
class SendLanding extends StatefulWidget {
  const SendLanding({super.key, required this.text, required this.child});

  final String text;
  final Widget child;

  @override
  State<SendLanding> createState() => _SendLandingState();
}

class _SendLandingState extends State<SendLanding> {
  _Flight? _flight;

  /// This bubble's box while it is in the render tree (set and cleared by
  /// the box itself: a deactivated element cannot be asked for it).
  RenderBox? box;

  @override
  void initState() {
    super.initState();
    if (!SendFlight.flies(widget.text)) return;
    final f = SendFlight._current!;
    _flight = f..addListener(_landed);
    f._landings.add(this);
  }

  /// The flight is over: the bubble shows. It can end as the composer goes
  /// (the tree is locked then): the bubble shows after that frame.
  void _landed() {
    if (!mounted) return;
    final binding = SchedulerBinding.instance;
    if (binding.schedulerPhase == SchedulerPhase.persistentCallbacks) {
      binding.addPostFrameCallback((_) {
        if (mounted) setState(() {});
      });
      return;
    }
    setState(() {});
  }

  @override
  void dispose() {
    _flight
      ?..removeListener(_landed)
      .._landings.remove(this);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final f = _flight;
    final hidden = f != null && !f.done;
    return _LandingBox(
      landing: this,
      child: Opacity(opacity: hidden ? 0 : 1, child: widget.child),
    );
  }
}

/// The bubble's box, telling its [SendLanding] while it is attached.
class _LandingBox extends SingleChildRenderObjectWidget {
  const _LandingBox({required this.landing, required super.child});

  final _SendLandingState landing;

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderLandingBox(landing);

  @override
  void updateRenderObject(BuildContext context, _RenderLandingBox r) =>
      r.landing = landing;
}

class _RenderLandingBox extends RenderProxyBox {
  _RenderLandingBox(this._landing);

  _SendLandingState _landing;
  set landing(_SendLandingState v) {
    if (identical(v, _landing)) return;
    if (identical(_landing.box, this)) _landing.box = null;
    _landing = v;
    if (attached) v.box = this;
  }

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    _landing.box = this;
  }

  @override
  void detach() {
    if (identical(_landing.box, this)) _landing.box = null;
    super.detach();
  }
}
