import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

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
  });

  /// From each frame's build and raster time (ms); a frame is over the
  /// budget when either is longer than one refresh.
  factory FrameReport.of(
    List<({double build, double raster})> frames, {
    required double refreshRate,
    required double seconds,
  }) {
    final budget = 1000 / refreshRate;
    final worst = [for (final f in frames) math.max(f.build, f.raster)]
      ..sort((a, b) => b.compareTo(a));
    return FrameReport(
      frames: frames.length,
      seconds: seconds,
      refreshRate: refreshRate,
      buildMs: spread(frames.map((f) => f.build)),
      rasterMs: spread(frames.map((f) => f.raster)),
      over: worst.where((w) => w > budget).length,
      worstMs: worst.take(3).toList(),
    );
  }

  final int frames;
  final double seconds;
  final double refreshRate;
  final ({double p50, double p90, double max}) buildMs;
  final ({double p50, double p90, double max}) rasterMs;

  /// Frames whose build or raster took longer than one refresh.
  final int over;
  final List<double> worstMs;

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
        '${worstMs.isEmpty ? '' : ' · worst ${worstMs.map(_ms).join(' / ')} ms'}';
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
      ),
    );
  }

  void _on(List<FrameTiming> timings) {
    for (final t in timings) {
      _frames.add((
        build: t.buildDuration.inMicroseconds / 1000,
        raster: t.rasterDuration.inMicroseconds / 1000,
      ));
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
