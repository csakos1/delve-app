import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'probe.dart';

/// The measurements of Settings → Haptics (H0, Ákos 12-06: measure first,
/// so the motion slices can be built straight after): the frame meter, the
/// tap latency and the keyboard trace, as plain numbers for the report.

/// The median, the 90th percentile and the largest of [values] (0s when
/// empty).
({double p50, double p90, double max}) spread(Iterable<double> values) {
  final v = values.toList()..sort();
  if (v.isEmpty) return (p50: 0, p90: 0, max: 0);
  double at(double q) =>
      v[math.min(v.length - 1, (q * (v.length - 1)).round())];
  return (p50: at(0.5), p90: at(0.9), max: v.last);
}

String _ms(double v) => v.toStringAsFixed(1);

/// One of the slowest frames: the engine's times and what the probes saw
/// in it ([Probe], H5-0; null: no probe ran in it).
@immutable
class SlowFrame {
  const SlowFrame({required this.build, required this.raster, this.probes});

  final double build;
  final double raster;
  final ProbeFrame? probes;

  String text() {
    final p = probes;
    final head = '${_ms(build)} build / ${_ms(raster)} raster ms';
    if (p == null) return '$head · no probe';
    return [
      head,
      // H5a-1: the frame's phases, as the binding timed them
      ?p.phaseText(),
      if (p.parts.isEmpty)
        'no probe'
      else
        'probed ${_ms(p.topMicros / 1000)} – ${p.text()}',
      // H5-0e: why parts were rebuilt from outside
      ?p.noteText(),
    ].join(' · ');
  }
}

/// What the frame meter found.
@immutable
class FrameReport {
  const FrameReport({
    required this.frames,
    required this.seconds,
    required this.refreshRate,
    required this.buildMs,
    required this.rasterMs,
    required this.over,
    required this.worstMs,
    this.slow = const [],
    this.probedOnly = const [],
  });

  /// From each frame's build and raster time (ms); a frame is over the
  /// budget when either is longer than one refresh. [numbers]: the frames'
  /// numbers (`FrameTiming.frameNumber`, in the same order; empty: not
  /// known), which find what the [probes] measured in the slowest of them.
  factory FrameReport.of(
    List<({double build, double raster})> frames, {
    required double refreshRate,
    required double seconds,
    List<int> numbers = const [],
    Map<int, ProbeFrame> probes = const {},
  }) {
    final budget = 1000 / refreshRate;
    final worst = [for (final f in frames) math.max(f.build, f.raster)]
      ..sort((a, b) => b.compareTo(a));
    // the slowest frames over the budget, with what the probes saw in them
    final known = numbers.length == frames.length;
    final order = [for (var i = 0; i < frames.length; i++) i]
      ..sort((a, b) => frames[b].build.compareTo(frames[a].build));
    final slow = [
      for (final i in order.take(slowKept))
        if (frames[i].build > budget)
          SlowFrame(
            build: frames[i].build,
            raster: frames[i].raster,
            probes: known && numbers[i] >= 0 ? probes[numbers[i]] : null,
          ),
    ];
    // no frame numbers from the engine: the probes' own costliest frames
    final matched = slow.any((f) => f.probes != null);
    final probedOnly = matched || probes.isEmpty
        ? const <ProbeFrame>[]
        : (probes.values.where((p) => p.parts.isNotEmpty).toList()
                ..sort((a, b) => b.topMicros.compareTo(a.topMicros)))
              .take(slowKept)
              .toList();
    return FrameReport(
      frames: frames.length,
      seconds: seconds,
      refreshRate: refreshRate,
      buildMs: spread(frames.map((f) => f.build)),
      rasterMs: spread(frames.map((f) => f.raster)),
      over: worst.where((w) => w > budget).length,
      worstMs: worst.take(3).toList(),
      slow: slow,
      probedOnly: probedOnly,
    );
  }

  /// How many of the slowest frames the report takes apart.
  static const int slowKept = 6;

  final int frames;
  final double seconds;
  final double refreshRate;
  final ({double p50, double p90, double max}) buildMs;
  final ({double p50, double p90, double max}) rasterMs;

  /// Frames whose build or raster took longer than one refresh.
  final int over;
  final List<double> worstMs;

  /// The slowest frames over the budget, the slowest first.
  final List<SlowFrame> slow;

  /// When the engine gave no frame numbers: the frames the probes found
  /// costliest.
  final List<ProbeFrame> probedOnly;

  double get budgetMs => 1000 / refreshRate;

  String text() {
    final share = frames == 0 ? 0 : over * 100 / frames;
    return '${refreshRate.round()} Hz · $frames frames in '
        '${seconds.toStringAsFixed(0)} s\n'
        'build p50 ${_ms(buildMs.p50)} · p90 ${_ms(buildMs.p90)} · '
        'max ${_ms(buildMs.max)} ms\n'
        'raster p50 ${_ms(rasterMs.p50)} · p90 ${_ms(rasterMs.p90)} · '
        'max ${_ms(rasterMs.max)} ms\n'
        'over ${_ms(budgetMs)} ms: $over (${share.toStringAsFixed(1)} %)'
        '${worstMs.isEmpty ? '' : ' · worst ${worstMs.map(_ms).join(' / ')} ms'}'
        '${_slowText()}';
  }

  /// The probes' part (H5-0): the slowest frames taken apart, each part as
  /// `label ×builds build/layout/paint` ms, inclusive.
  String _slowText() {
    if (slow.isEmpty && probedOnly.isEmpty) return '';
    final lines = <String>[
      '',
      'slowest frames · phases in ms (build: with the scene and disposal; '
          'post: after the engine got the frame) · parts as ×builds '
          'build/layout/paint ms, inclusive',
      for (final f in slow) '- ${f.text()}',
      if (probedOnly.isNotEmpty) ...[
        'no frame numbers · the costliest probed frames',
        for (final p in probedOnly)
          '- probed ${_ms(p.topMicros / 1000)} – ${p.text()}',
      ],
    ];
    return lines.join('\n');
  }
}

@immutable
class FrameMeterState {
  const FrameMeterState({this.recording = false, this.frames = 0, this.report});

  final bool recording;

  /// Frames so far while recording.
  final int frames;

  /// The last finished recording.
  final FrameReport? report;
}

/// Records the engine's frame timings across the whole app, so the lab can
/// be left for the screens to measure: started in the lab, stopped there (or
/// after [limit]).
class FrameMeter extends Notifier<FrameMeterState> {
  static const Duration limit = Duration(seconds: 60);

  final _frames = <({double build, double raster})>[];

  /// The frames' numbers, in the order of [_frames] (the probes' key).
  final _numbers = <int>[];
  final _clock = Stopwatch();
  Timer? _limit;
  bool _attached = false;

  @override
  FrameMeterState build() {
    ref.onDispose(_detach);
    return const FrameMeterState();
  }

  void start() {
    _detach();
    _frames.clear();
    _numbers.clear();
    // H5-0: the probes measure while it records
    Probe.reset();
    Probe.active = true;
    _clock
      ..reset()
      ..start();
    SchedulerBinding.instance.addTimingsCallback(_on);
    _attached = true;
    _limit = Timer(limit, stop);
    state = FrameMeterState(report: state.report, recording: true);
  }

  void stop() {
    if (!_attached) return;
    _detach();
    _clock.stop();
    final rate =
        WidgetsBinding
            .instance
            .platformDispatcher
            .views
            .firstOrNull
            ?.display
            .refreshRate ??
        60;
    state = FrameMeterState(
      frames: _frames.length,
      report: FrameReport.of(
        List.of(_frames),
        refreshRate: rate > 0 ? rate : 60,
        seconds: _clock.elapsedMilliseconds / 1000,
        numbers: List.of(_numbers),
        probes: Map.of(Probe.frames),
      ),
    );
    Probe.reset();
  }

  void _on(List<FrameTiming> timings) {
    for (final t in timings) {
      _frames.add((
        build: t.buildDuration.inMicroseconds / 1000,
        raster: t.rasterDuration.inMicroseconds / 1000,
      ));
      _numbers.add(t.frameNumber);
    }
    if (ref.mounted) {
      state = FrameMeterState(
        recording: true,
        frames: _frames.length,
        report: state.report,
      );
    }
  }

  void _detach() {
    Probe.active = false;
    _limit?.cancel();
    _limit = null;
    if (_attached) SchedulerBinding.instance.removeTimingsCallback(_on);
    _attached = false;
  }
}

final frameMeterProvider = NotifierProvider<FrameMeter, FrameMeterState>(
  FrameMeter.new,
);

/// The keyboard's inset over the frames after it was asked to open or
/// close: whether the app's bottom moves with it frame by frame or jumps.
@immutable
class InsetTrace {
  const InsetTrace({
    required this.opening,
    required this.frames,
    required this.steps,
    required this.spanMs,
    required this.from,
    required this.to,
  });

  /// From the inset at each frame (dp) and its time (ms since the request).
  factory InsetTrace.of(
    List<({int ms, double inset})> samples, {
    required bool opening,
  }) {
    var steps = 0;
    int? first;
    int? last;
    for (var i = 1; i < samples.length; i++) {
      if ((samples[i].inset - samples[i - 1].inset).abs() > 0.5) {
        steps++;
        first ??= samples[i - 1].ms;
        last = samples[i].ms;
      }
    }
    return InsetTrace(
      opening: opening,
      frames: samples.length,
      steps: steps,
      spanMs: first == null || last == null ? 0 : last - first,
      from: samples.isEmpty ? 0 : samples.first.inset,
      to: samples.isEmpty ? 0 : samples.last.inset,
    );
  }

  final bool opening;
  final int frames;

  /// Frames in which the inset changed.
  final int steps;

  /// From the first change to the last (ms).
  final int spanMs;
  final double from;
  final double to;

  /// More than two changes: it followed the keyboard's animation.
  bool get animated => steps > 2;

  String text() =>
      '${opening ? 'open' : 'close'}: ${from.round()} → ${to.round()} dp, '
      '$steps steps over $spanMs ms in $frames frames · '
      '${animated ? 'moves with the keyboard' : 'jumps'}';
}
