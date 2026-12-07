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

  /// A clean record (the meter starts).
  static void reset() {
    frames.clear();
    _depth = 0;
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
    final number = ui.PlatformDispatcher.instance.frameData.frameNumber;
    var frame = frames[number];
    if (frame == null) {
      if (frames.length >= maxFrames) return;
      frame = frames[number] = ProbeFrame();
    }
    frame.add(label, phase, us, top: _depth <= 0);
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

  void add(String label, ProbePhase phase, int micros, {bool top = false}) {
    final cost = parts.putIfAbsent(label, ProbeCost.new);
    cost.runs[phase.index]++;
    cost.micros[phase.index] += micros;
    if (top) topMicros += micros;
  }

  /// `label ×builds build/layout/paint` (ms) for the costliest [max] parts.
  String text({int max = 7}) {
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
