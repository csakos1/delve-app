import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../theme/delve_theme.dart';

/// Placeholder blocks that breathe between two surface levels (H1b, round
/// 16 Part 1, S2: up to surface-3 and back, 1400 ms a breath, a sine) – no
/// shimmer, no glow. Every skeleton on the screen breathes together (one
/// clock for the app); still when the system asks for reduced motion.
class SkeletonPulse extends StatefulWidget {
  const SkeletonPulse({super.key, required this.child});

  final Widget child;

  /// One breath.
  static const Duration breath = Duration(milliseconds: 1400);

  /// The app's breathing clock: every pulse takes its phase from it.
  static final Stopwatch _clock = Stopwatch()..start();

  /// How far up the breath is (0 rest – 1 surface-3) at phase [t] (0…1).
  static double depth(double t) => 0.5 - 0.5 * math.cos(2 * math.pi * t);

  @override
  State<SkeletonPulse> createState() => _SkeletonPulseState();
}

class _SkeletonPulseState extends State<SkeletonPulse>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: SkeletonPulse.breath,
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _c
        ..stop()
        ..value = 0;
    } else if (!_c.isAnimating) {
      // in step with every other skeleton
      final period = SkeletonPulse.breath.inMicroseconds;
      _c.value = (SkeletonPulse._clock.elapsedMicroseconds % period) / period;
      _c.repeat();
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: _c,
    builder: (context, child) =>
        _Breath(depth: SkeletonPulse.depth(_c.value), child: child!),
    child: widget.child,
  );
}

class _Breath extends InheritedWidget {
  const _Breath({required this.depth, required super.child});

  final double depth;

  static double? of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<_Breath>()?.depth;

  @override
  bool updateShouldNotify(_Breath old) => old.depth != depth;
}

/// One placeholder block.
class SkeletonBlock extends StatelessWidget {
  const SkeletonBlock({
    super.key,
    required this.width,
    required this.height,
    this.strong = true,
  });

  final double width;
  final double height;

  /// surface-2 (titles) instead of surface-1 (secondary lines).
  final bool strong;

  @override
  Widget build(BuildContext context) {
    final cs = context.colors;
    final rest = strong ? cs.surfaceContainer : cs.surfaceContainerLow;
    final depth = _Breath.of(context) ?? 0;
    return Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        color: Color.lerp(rest, cs.surfaceContainerHigh, depth),
        borderRadius: BorderRadius.circular(DelveTokens.rxs),
      ),
    );
  }
}
