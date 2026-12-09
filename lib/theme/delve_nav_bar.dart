import 'dart:math' as math;

import 'package:flutter/physics.dart';

/// The bottom navigation N2 · Float, variant S, playful (round 13e): a
/// floating bar with a companion button beside it. dp. Values:
/// `delve_tokens.json` → `nav`; spec: Components → Bottom navigation.
///
/// With the button (Chats, Files) the bar's left edge is [bottom] from the
/// screen's left and the button's right edge [bottom] from its right;
/// without it the bar is centred. On a screen narrower than the design's
/// 448 dp the bar gives up width so that the button still fits.
abstract final class DelveNavBar {
  static const double barWidth = 352;
  static const double barHeight = 60;
  static const double barRadius = 30;

  /// The bar and the button above the screen bottom without a system
  /// inset (and their side margin).
  static const double bottom = 14;

  /// With gesture navigation: the bar's bottom edge this far above the
  /// gesture handle (the reference bar: 7 dp; Ákos, 12-05).
  static const double handleGap = 7;

  /// The gesture handle: 4 dp high, centred in the gesture area.
  static const double handle = 4;

  /// iOS's home indicator: its top edge above the screen's bottom (5 high,
  /// 8 above the edge) – the bar's bottom is [handleGap] above it.
  static const double homeIndicatorTop = 13;
  static const double barPaddingH = 4;
  static const double border = 1;
  static const double capsuleHeight = 50;
  static const double capsuleRadius = 26;
  static const double capsuleInset = 4;
  static const double capsuleMinWidth = 24;
  static const double icon = 22;
  static const double iconLabelGap = 2;

  /// The labels' text scale is clamped to this (the icons carry the bar
  /// above it; the full names stay in the semantics).
  static const double labelScaleCap = 1.15;
  static const double button = 60;
  static const double buttonIcon = 24;

  /// Bar ↔ button; bar ↔ snackbar, paste bar and the end of a list.
  static const double gap = 8;

  /// The Terminal ends this far above the bar (50 rows on a 998 dp screen).
  static const double terminalGap = 6;
  static const double dot = 8;

  /// The bar's distance from the screen bottom for a system inset of
  /// [systemInset] (`MediaQuery.viewPadding.bottom`). Gesture navigation
  /// (an inset up to 32): 7 above the handle - 21 on a 24 dp gesture area,
  /// never less than 14 (no inset: the desktop, tests). Three-button
  /// navigation: 8 above the system bar. iOS ([homeIndicator], I1c): 7
  /// above the home indicator, whose top is [homeIndicatorTop] up whatever
  /// the inset (34 on the iPhone).
  static double bottomFor(double systemInset, {bool homeIndicator = false}) {
    if (homeIndicator && systemInset > 0) {
      return math.max(bottom, homeIndicatorTop + handleGap);
    }
    if (systemInset > 32) return systemInset + gap;
    final aboveHandle = systemInset / 2 + handle / 2 + handleGap;
    return math.max(bottom, aboveHandle);
  }

  /// The bar's width on a screen of [width]: 352, less where the button
  /// would not fit beside it.
  static double barWidthFor(double width) {
    final room = width - 2 * bottom - gap - button;
    return room < barWidth ? room : barWidth;
  }

  /// The bar's left edge on a screen of [width]: [bottom] with the button,
  /// centred without it.
  static double barLeft(double width, {required bool withButton}) =>
      withButton ? bottom : (width - barWidthFor(width)) / 2;

  /// The button's centre x when it is fully out (e = 1).
  static double buttonCentre(double width) => width - bottom - button / 2;

  /// The items' room inside a bar [barWidth] wide: less the border and the
  /// padding on both ends.
  static double innerWidth(double barWidth) =>
      barWidth - 2 * border - 2 * barPaddingH;

  /// The item widths: each label's width plus an equal share of what is
  /// left of [inner].
  static List<double> itemWidths(List<double> labelWidths, double inner) {
    if (labelWidths.isEmpty) return const [];
    final sum = labelWidths.fold<double>(0, (a, b) => a + b);
    final share = (inner - sum) / labelWidths.length;
    return [for (final w in labelWidths) w + share];
  }

  // springs (mass 1)
  static const SpringDescription barLeftSpring = SpringDescription(
    mass: 1,
    stiffness: 320,
    damping: 21.5,
  );
  static const SpringDescription barRightSpring = SpringDescription(
    mass: 1,
    stiffness: 400,
    damping: 24,
  );
  static const SpringDescription buttonSpring = SpringDescription(
    mass: 1,
    stiffness: 420,
    damping: 22.5,
  );
  static const SpringDescription capsuleSpring = SpringDescription(
    mass: 1,
    stiffness: 380,
    damping: 27.3,
  );
  static const SpringDescription beatSpring = SpringDescription(
    mass: 1,
    stiffness: 600,
    damping: 20,
  );

  /// Without → with: the button starts this long after the bar's edges.
  static const Duration buttonDelayOut = Duration(milliseconds: 40);

  /// With → without: the bar's edges start this long after the button.
  static const Duration barDelayIn = Duration(milliseconds: 60);

  /// The button's initial velocity (1/s) when it leaves: a small wind-up
  /// away from the bar.
  static const double buttonWindUp = 2.5;

  /// The velocity (1/s) the beat spring (at rest at 1) gets when the
  /// button's icon swaps or the button is pressed.
  static const double beatKick = -5.5;

  /// With → with: the old icon goes in [iconOut]; the new one's spring
  /// starts at [iconInDelay] and it fades in over [iconInFade].
  static const Duration iconOut = Duration(milliseconds: 70);
  static const Duration iconInDelay = Duration(milliseconds: 50);
  static const Duration iconInFade = Duration(milliseconds: 80);

  /// The button's scale: (0.82 + 0.18 · clamp(e, 0, 1.25)) · beat.
  static const double buttonScaleAtRest = 0.82;

  /// Stretch while it moves (vx in dp/s): scaleX × (1 + min(|vx| / 4000,
  /// 0.16)), scaleY × (1 − min(|vx| / 6400, 0.10)).
  static const double stretchXDivisor = 4000;
  static const double stretchXMax = 0.16;
  static const double stretchYDivisor = 6400;
  static const double stretchYMax = 0.10;

  /// The capsule lengthens along its travel by min(|ċ| · w̄ / 5000, 0.14) ·
  /// w̄ (ċ in tabs/s, w̄ the mean item width).
  static const double capsuleStretchDivisor = 5000;
  static const double capsuleStretchMax = 0.14;

  /// The button takes taps (and is in the semantics) from e above this.
  static const double buttonHitFrom = 0.6;

  /// Reduced motion: no springs; the button fades in or out in place.
  static const Duration reducedFade = Duration(milliseconds: 120);
}
