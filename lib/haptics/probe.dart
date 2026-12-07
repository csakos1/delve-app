import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

/// H5-0 (Ákos 12-07: the exact measuring built into the lab): where a slow
/// frame's time goes. A [CostProbe] around a part of the screen times what
/// that part costs in the frame it happens – its build (the part inflated
/// or updated, with everything under it), its layout and its paint, each
/// inclusive – while the frame meter records ([Probe.active]); otherwise it
/// only passes through. The frame meter sets the parts beside the engine's
/// own time of its slowest frames (by `FrameTiming.frameNumber`).
///
/// A part rebuilt on its own (a dirty element deep inside) or laid out from
/// a relayout boundary inside it is not seen by the probe around it: probes
/// sit where the work starts – a list's items, a route's page, a tab.
/// H5a-1: [ProbeBinding] times each frame's phases beside them, so a frame
/// no probe explains still says where its time went.
abstract final class Probe {
  /// The frame meter records: the probes measure.
  static bool active = false;

  /// Frames kept at most (a minute at 120 Hz with room to spare).
  static const int maxFrames = 10000;

  static final Stopwatch _clock = Stopwatch()..start();
  static int _depth = 0;

  /// What the probes measured, by the engine's frame number (-1: the
  /// engine gave none).
  static final Map<int, ProbeFrame> frames = {};

  /// The clock the probes and the binding share (µs).
  static int get now => _clock.elapsedMicroseconds;

  /// A clean record (the meter starts).
  static void reset() {
    frames.clear();
    _depth = 0;
    _flushes.fillRange(0, _flushes.length, 0);
  }

  static ProbeFrame? _frame(int number) {
    final frame = frames[number];
    if (frame != null || frames.length >= maxFrames) return frame;
    return frames[number] = ProbeFrame();
  }

  // the frame's flushes so far (µs): layout, paint, semantics
  static final List<int> _flushes = [0, 0, 0];

  /// [ProbeBinding]: a frame's draw begins.
  static void drawBegins() => _flushes.fillRange(0, _flushes.length, 0);

  /// The root pipeline owner: a flush of [kind] took [micros].
  static void flushed(ProbeFlush kind, int micros) =>
      _flushes[kind.index] += micros;

  /// [ProbeBinding], as a frame ends: its phases from what it timed –
  /// [anim] the begin frame (tickers, animations), [micro] the microtasks
  /// before the draw, [draw] the draw frame (build, layout, paint, the
  /// scene, the disposal of what left), [handle] the whole draw handler
  /// (with the post-frame callbacks) – and the flushes in between.
  /// [number]: the engine's frame number (default: the current frame's).
  static void framePhases({
    required int anim,
    required int micro,
    required int draw,
    required int handle,
    int? number,
  }) {
    final layout = _flushes[ProbeFlush.layout.index];
    final paint = _flushes[ProbeFlush.paint.index];
    final semantics = _flushes[ProbeFlush.semantics.index];
    final frame = _frame(
      number ?? ui.PlatformDispatcher.instance.frameData.frameNumber,
    );
    frame?.phases = [
      anim,
      micro,
      math.max(0, draw - layout - paint - semantics),
      layout,
      paint,
      semantics + math.max(0, handle - draw),
    ];
  }

  /// Starts a measurement; null when the meter does not record.
  static int? begin() {
    if (!active) return null;
    _depth++;
    return _clock.elapsedMicroseconds;
  }

  /// Ends the measurement [started] (from [begin]) of [label]'s [phase].
  static void end(String label, ProbePhase phase, int? started) {
    if (started == null) return;
    _depth--;
    final us = _clock.elapsedMicroseconds - started;
    _frame(
      ui.PlatformDispatcher.instance.frameData.frameNumber,
    )?.add(label, phase, us, top: _depth <= 0);
  }

  /// [DepProbe]: something worth naming happened in this frame (counted).
  static void note(String what) {
    if (!active) return;
    _frame(ui.PlatformDispatcher.instance.frameData.frameNumber)?.note(what);
  }

  /// [run], measured as [label]'s build (a screen's own build method).
  static T timed<T>(String label, T Function() run) {
    final started = begin();
    try {
      return run();
    } finally {
      end(label, ProbePhase.build, started);
    }
  }
}

enum ProbePhase { build, layout, paint }

/// The root pipeline owner's flushes [ProbeBinding] times (paint: with the
/// compositing bits).
enum ProbeFlush { layout, paint, semantics }

/// A frame's phases, as [ProbeBinding] times them: the begin frame
/// (tickers, animations), the microtasks before the draw, build (with the
/// scene and the disposal of what left), layout, paint, and after the frame
/// went to the engine (semantics, post-frame callbacks).
enum FramePhase { anim, micro, build, layout, paint, post }

/// What one labelled part cost in one frame: how often each phase ran and
/// its time (µs), inclusive of everything under the part.
class ProbeCost {
  final List<int> runs = [0, 0, 0];
  final List<int> micros = [0, 0, 0];

  int get totalMicros => micros[0] + micros[1] + micros[2];
}

/// One frame's probes.
class ProbeFrame {
  final Map<String, ProbeCost> parts = {};

  /// The time of the probes that ran inside no other probe (µs): what the
  /// probes saw of the frame, counted once.
  int topMicros = 0;

  /// The frame's phases (µs, in [FramePhase] order); null: not timed (no
  /// [ProbeBinding]).
  List<int>? phases;

  /// `anim 0.2 · micro 0.1 · build 40.0 · …` (ms); null when not timed.
  String? phaseText() {
    final p = phases;
    if (p == null) return null;
    return [
      for (final phase in FramePhase.values)
        '${phase.name} ${(p[phase.index] / 1000).toStringAsFixed(1)}',
    ].join(' · ');
  }

  /// What [DepProbe]s named in the frame, with how often.
  final Map<String, int> notes = {};

  void note(String what) => notes[what] = (notes[what] ?? 0) + 1;

  /// `notes: files.ticker, shell.activate ×2`; null when none.
  String? noteText() {
    if (notes.isEmpty) return null;
    final names = notes.keys.toList()..sort();
    return 'notes: ${[for (final n in names) notes[n]! > 1 ? '$n ×${notes[n]}' : n].join(', ')}';
  }

  void add(String label, ProbePhase phase, int micros, {bool top = false}) {
    final cost = parts.putIfAbsent(label, ProbeCost.new);
    cost.runs[phase.index]++;
    cost.micros[phase.index] += micros;
    if (top) topMicros += micros;
  }

  /// `label ×builds build/layout/paint` (ms) for the costliest [max] parts.
  String text({int max = 9}) {
    final byCost = parts.entries.toList()
      ..sort((a, b) => b.value.totalMicros.compareTo(a.value.totalMicros));
    String ms(int us) => us == 0 ? '–' : (us / 1000).toStringAsFixed(1);
    return [
      for (final e in byCost.take(max))
        '${e.key}'
            '${e.value.runs[0] > 1 ? ' ×${e.value.runs[0]}' : ''} '
            '${ms(e.value.micros[0])}/${ms(e.value.micros[1])}/'
            '${ms(e.value.micros[2])}',
    ].join(' · ');
  }
}

/// Times [child]'s build, layout and paint as [label] while the frame meter
/// records ([Probe]); otherwise a plain pass-through.
class CostProbe extends SingleChildRenderObjectWidget {
  const CostProbe({super.key, required this.label, super.child});

  final String label;

  @override
  SingleChildRenderObjectElement createElement() => _CostProbeElement(this);

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderCostProbe(label);

  @override
  void updateRenderObject(BuildContext context, RenderObject renderObject) {
    (renderObject as _RenderCostProbe).label = label;
  }
}

class _CostProbeElement extends SingleChildRenderObjectElement {
  _CostProbeElement(CostProbe super.widget);

  String get _label => (widget as CostProbe).label;

  @override
  void mount(Element? parent, Object? newSlot) {
    final started = Probe.begin();
    try {
      super.mount(parent, newSlot);
    } finally {
      Probe.end(_label, ProbePhase.build, started);
    }
  }

  @override
  void update(CostProbe newWidget) {
    final started = Probe.begin();
    try {
      super.update(newWidget);
    } finally {
      Probe.end(_label, ProbePhase.build, started);
    }
  }
}

class _RenderCostProbe extends RenderProxyBox {
  _RenderCostProbe(this.label);

  String label;

  @override
  void performLayout() {
    final started = Probe.begin();
    try {
      super.performLayout();
    } finally {
      Probe.end(label, ProbePhase.layout, started);
    }
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    final started = Probe.begin();
    try {
      super.paint(context, offset);
    } finally {
      Probe.end(label, ProbePhase.paint, started);
    }
  }
}

/// H5-0e: why a part of the screen was rebuilt from outside its own state,
/// named while the frame meter records ([Probe.note], `label.kind`): `mq`
/// (its [MediaQuery] changed), `ticker` (its [TickerMode] – a tab or a page
/// went out of sight or came back), `route` (its [ModalRoute] or whether
/// that is on top), `focus` (its [Focus] gained or lost it), `deps` (an
/// inherited value it depends on changed, whichever), `activate` (its
/// element was moved and activated again – a [GlobalKey] taken elsewhere:
/// everything under it rebuilds and is laid out again). Otherwise it only
/// passes through.
class DepProbe extends StatefulWidget {
  const DepProbe({super.key, required this.label, required this.child});

  final String label;
  final Widget child;

  @override
  State<DepProbe> createState() => _DepProbeState();
}

class _DepProbeState extends State<DepProbe> {
  bool _seen = false;
  MediaQueryData? _mq;
  TickerModeData? _ticker;
  ModalRoute<Object?>? _route;
  bool? _current;
  bool? _focus;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final mq = MediaQuery.maybeOf(context);
    final ticker = TickerMode.valuesOf(context);
    final route = ModalRoute.of(context);
    final current = route?.isCurrent;
    final focus = Focus.maybeOf(context)?.hasFocus;
    if (_seen) {
      final l = widget.label;
      Probe.note('$l.deps');
      if (mq != _mq) Probe.note('$l.mq');
      if (ticker != _ticker) Probe.note('$l.ticker');
      if (route != _route || current != _current) Probe.note('$l.route');
      if (focus != _focus) Probe.note('$l.focus');
    }
    _seen = true;
    _mq = mq;
    _ticker = ticker;
    _route = route;
    _current = current;
    _focus = focus;
  }

  @override
  void activate() {
    super.activate();
    Probe.note('${widget.label}.activate');
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

/// The app's binding (H5a-1): while the frame meter records ([Probe.active])
/// it times each frame's phases ([FramePhase]) by the engine's frame number,
/// so a slow frame's time is accounted for where no [CostProbe] sits (a
/// part rebuilt or laid out from deep inside, a ticker, a stream's
/// microtasks); otherwise it is the plain [WidgetsFlutterBinding].
class ProbeBinding extends WidgetsFlutterBinding {
  ProbeBinding._();

  static ProbeBinding? _made;

  /// Makes the binding before anything else needs one (main).
  static WidgetsBinding ensureInitialized() {
    _made ??= ProbeBinding._();
    return WidgetsBinding.instance;
  }

  int? _beginStart;
  int _beginEnd = 0;
  int _draw = 0;

  @override
  PipelineOwner createRootPipelineOwner() => _ProbeRootOwner();

  @override
  void handleBeginFrame(Duration? rawTimeStamp) {
    if (!Probe.active) {
      _beginStart = null;
      super.handleBeginFrame(rawTimeStamp);
      return;
    }
    _beginStart = Probe.now;
    try {
      super.handleBeginFrame(rawTimeStamp);
    } finally {
      _beginEnd = Probe.now;
    }
  }

  @override
  void handleDrawFrame() {
    final begun = _beginStart;
    _beginStart = null;
    if (!Probe.active || begun == null) {
      super.handleDrawFrame();
      return;
    }
    final start = Probe.now;
    Probe.drawBegins();
    _draw = 0;
    try {
      super.handleDrawFrame();
    } finally {
      Probe.framePhases(
        anim: _beginEnd - begun,
        micro: start - _beginEnd,
        draw: _draw,
        handle: Probe.now - start,
      );
    }
  }

  @override
  void drawFrame() {
    if (!Probe.active) {
      super.drawFrame();
      return;
    }
    final start = Probe.now;
    try {
      super.drawFrame();
    } finally {
      _draw = Probe.now - start;
    }
  }
}

/// The root of the pipeline owners ([ProbeBinding]): its flushes run every
/// view's, so their time is the frame's layout, paint and semantics.
final class _ProbeRootOwner extends PipelineOwner {
  _ProbeRootOwner() : super(onSemanticsUpdate: _noSemantics);

  // never called: the root manages no render tree of its own
  static void _noSemantics(ui.SemanticsUpdate _) {}

  void _timed(ProbeFlush kind, VoidCallback flush) {
    if (!Probe.active) {
      flush();
      return;
    }
    final start = Probe.now;
    try {
      flush();
    } finally {
      Probe.flushed(kind, Probe.now - start);
    }
  }

  @override
  void flushLayout() => _timed(ProbeFlush.layout, super.flushLayout);

  @override
  void flushCompositingBits() =>
      _timed(ProbeFlush.paint, super.flushCompositingBits);

  @override
  void flushPaint() => _timed(ProbeFlush.paint, super.flushPaint);

  @override
  void flushSemantics() => _timed(ProbeFlush.semantics, super.flushSemantics);
}
