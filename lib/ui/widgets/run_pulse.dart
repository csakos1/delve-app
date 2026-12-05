import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../l10n/app_localizations.dart';
import '../../theme/delve_theme.dart';
import '../format.dart';

/// The words a working run is shown with; [runPulseLabel] picks one per run.
List<String> runPulseLabels(AppLocalizations l) => [
  l.runPulseDelving,
  l.runPulseDiggingIn,
  l.runPulsePondering,
  l.runPulseMulling,
  l.runPulseConnecting,
  l.runPulseTinkering,
  l.runPulseBrewing,
];

/// The word of the run [seed] (its id): the same every time it is asked –
/// it does not change while the run goes, nor when the list is rebuilt.
String runPulseLabel(AppLocalizations l, String seed) {
  final labels = runPulseLabels(l);
  // a fixed spread over the ids (String.hashCode may differ between runs)
  var h = 7;
  for (final c in seed.codeUnits) {
    h = (h * 31 + c) % 1000003;
  }
  return labels[h % labels.length];
}

/// A run that is working (Ákos, 12-04, the B2 sample): three dots turning
/// round a centre, each in turn brightening and moving out from it, then a
/// word for the run and its time (`12s`, `1m 05s`). The dots stand still
/// with reduced motion.
class RunPulse extends StatefulWidget {
  const RunPulse({super.key, required this.since, required this.seed});

  /// The run's start: the clock counts from here.
  final DateTime since;

  /// What picks the word ([runPulseLabel]): the run's id.
  final String seed;

  /// The dots' square, a dot, and how far a dot is from the centre – dim
  /// and bright.
  static const double box = 22;
  static const double dot = 5;
  static const double near = 3.5;
  static const double far = 7;

  /// One turn per 1.5 s, one breath per 1.2 s: both fit 6 s.
  static const Duration loop = Duration(seconds: 6);
  static const int turns = 4;
  static const int breaths = 5;

  @override
  State<RunPulse> createState() => _RunPulseState();
}

class _RunPulseState extends State<RunPulse>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: RunPulse.loop,
  );
  Timer? _tick;
  bool _still = false;

  @override
  void initState() {
    super.initState();
    _tick = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _still = MediaQuery.disableAnimationsOf(context);
    if (_still) {
      _c.stop();
    } else if (!_c.isAnimating) {
      unawaited(_c.repeat());
    }
  }

  @override
  void dispose() {
    _tick?.cancel();
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final cs = context.colors;
    final muted = DelveText.mono.copyWith(color: context.delve.textMuted);
    return Row(
      key: const Key('run.pulse'),
      mainAxisSize: MainAxisSize.min,
      children: [
        SizedBox.square(
          dimension: RunPulse.box,
          child: CustomPaint(
            painter: RunDotsPainter(_c, context.delve.signal, still: _still),
          ),
        ),
        const SizedBox(width: DelveTokens.space2 + 2),
        Flexible(
          child: Text(
            runPulseLabel(l, widget.seed),
            key: const Key('run.pulse.label'),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: context.text.bodyMedium!.copyWith(color: cs.onSurface),
          ),
        ),
        const SizedBox(width: DelveTokens.space2 + 2),
        Text(
          elapsedText(DateTime.now().toUtc().difference(widget.since.toUtc())),
          key: const Key('run.pulse.clock'),
          style: muted,
        ),
      ],
    );
  }
}

/// The three dots of [RunPulse] at [loop]'s place in its 6 s: dot k stands
/// at k × 120° plus the turn, its breath a third ahead of the one before;
/// a breath (ease in-out, out and back) takes it from [RunPulse.near], dim,
/// to [RunPulse.far], bright and a little larger.
class RunDotsPainter extends CustomPainter {
  RunDotsPainter(this.loop, this.color, {this.still = false})
    : super(repaint: loop);

  final Animation<double> loop;
  final Color color;
  final bool still;

  /// How bright (and far) a dot is at [phase] of its breath: 0 … 1 … 0.
  static double breath(double phase) {
    final p = phase - phase.floorToDouble();
    return Curves.easeInOut.transform(p < 0.5 ? p * 2 : (1 - p) * 2);
  }

  @override
  void paint(Canvas canvas, Size size) {
    final centre = size.center(Offset.zero);
    final v = still ? 0.0 : loop.value;
    final dim = Color.lerp(color, Colors.black, 0.18)!;
    final bright = Color.lerp(color, Colors.white, 0.45)!;
    final paint = Paint()..isAntiAlias = true;
    for (var k = 0; k < 3; k++) {
      final e = still ? 0.5 : breath(v * RunPulse.breaths + k / 3);
      final angle = 2 * math.pi * (v * RunPulse.turns + k / 3);
      final r = RunPulse.near + (RunPulse.far - RunPulse.near) * e;
      paint.color = Color.lerp(
        dim,
        bright,
        e,
      )!.withValues(alpha: 0.5 + 0.5 * e);
      canvas.drawCircle(
        centre + Offset(math.sin(angle) * r, -math.cos(angle) * r),
        RunPulse.dot / 2 * (0.85 + 0.25 * e),
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(RunDotsPainter old) =>
      old.loop != loop || old.color != color || old.still != still;
}
