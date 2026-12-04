import 'package:flutter/animation.dart';

/// The assistant surface opened over another app (V, direction A “Pill”).
///
/// Source: the Delve design system, round 12 / 12b (“28 Assistant – Pill”),
/// `delve_tokens.json → assistant`; Components → Assistant components (28).
abstract final class DelveAssistant {
  static const double scrimOpacity = 0.5;
  static const double sideMargin = 12;
  static const double gap = 10;
  static const double heightLimitFraction = 0.65;
  static const double pillHeight = 64;
  static const double pillMaxHeight = 160;
  static const double pillRadius = 32;
  static const double pillRadiusMultiline = 28;
  static const double pillPadding = 8;
  static const double action = 48; // microphone / send / stop
  static const double actionIcon = 26;
  static const double pillButton = 44; // "+" and the Thinking toggle
  static const double chipHeight = 36;
  static const double cardRadius = 24;
  static const double cardPadding = 14;
  static const double cardGap = 12;
  static const double noteRadius = 14;
  static const double stepLine = 28;

  /// The answer's meta line (model, context, Read aloud, Copy): its words
  /// end at its bottom, so they are as far from the card's bottom as
  /// from its side; the 48 dp buttons reach below it (Ákos, 12-04).
  static const double metaLine = 32;

  /// Its two buttons (Read aloud, Copy): 40 dp, their icons 20 dp apart
  /// (Ákos, 12-04).
  static const double metaButton = 40;

  /// … moved right into the card's padding, so that Copy's icon is as far
  /// from the card's right edge as from its bottom: its 20 dp box sits
  /// 12 dp above the bottom (the line's middle 22 dp up), and the glyph
  /// (content_copy: 120–800 × 80–880 of 960) is 1.7 dp inside it at the
  /// bottom, 3.3 at the right – so the box goes 10.3 dp from the right
  /// edge instead of 14 + 10.
  static const double metaButtonShift = 13.7;
  static const Size handle = Size(32, 4);
  static const double handleZone = 20;
  static const double bubbleMaxFraction = 0.86;

  // Opening: one 320 ms controller, started when the window shows its first
  // frame. Ákos (12-01): the pill opens the way it closes – out of the
  // microphone in the bottom-right corner, leftwards, nothing rises – and
  // the dim sweeps in from the right with a soft edge.
  static const Duration opening = Duration(milliseconds: 320);
  static const Interval scrimSweep = Interval(
    0,
    0.875,
    curve: Curves.easeOutCubic,
  ); // 0–280 ms, the dim's front from the right edge past the left
  static const double scrimFeather = 0.45; // the soft front, × the width
  static const Interval micScale = Interval(
    0,
    0.4375,
    curve: Curves.easeOutBack,
  ); // 0–140 ms, 0.6 → 1
  static const Interval micFade = Interval(0, 0.25); // 0–80 ms
  static const Interval pillFade = Interval(0.125, 0.3125); // 40–100 ms
  static const Interval pillOpen = Interval(
    0.125,
    0.8125,
    curve: Curves.easeOutCubic,
  ); // 40–260 ms, 64 dp → full width (the closing's easeInCubic reversed)
  static const Interval contentsFade = Interval(
    0.625,
    0.9375,
    curve: Curves.easeOut,
  ); // 200–300 ms
  static const Interval chipFade = Interval(
    0.625,
    0.9375,
    curve: Curves.easeOut,
  ); // 200–300 ms

  /// No first-frame signal from the activity by then: open anyway.
  static const Duration openFallback = Duration(milliseconds: 250);

  // Closing and growing.
  static const double closeDistance = 96;
  static const double closeVelocity = 700;
  static const double scrimDragSpan = 600;
  static const Duration closeOut = Duration(milliseconds: 150); // easeInCubic
  static const Duration closeReverse = Duration(milliseconds: 160);
  static const SpringDescription springBack = SpringDescription(
    mass: 1,
    stiffness: 500,
    damping: 38,
  );
  static const SpringDescription detentSpring = SpringDescription(
    mass: 1,
    stiffness: 380,
    damping: 34,
  ); // 65 % ↔ expanded
  static const double detentVelocity = 500;
  static const Duration cardAppear = Duration(
    milliseconds: 250,
  ); // easeOutCubic
  /// The card follows its content: its top edge and the text move together,
  /// a new line is uncovered at the bottom (nothing is cut at the top).
  static const Duration lineGrow = Duration(milliseconds: 150); // easeOutCubic
  static const Duration micToSend = Duration(milliseconds: 100);

  // Voice (28P-d, V3a): listening, transcribing, recognised.
  static const double voiceBar = 3; // wide, radius 1.5
  static const double voiceBarGap = 3;
  static const double voiceBarMin = 4;
  static const double voiceBarMax = 36;
  static const double voiceFlatOpacity = 0.55; // transcribing
  /// The field goes, “Listening…” and the bars come (the field fades in
  /// 80 ms, the bars in 100).
  static const Duration voiceSwap = Duration(milliseconds: 100);

  /// Transcribing: the bars fall to 4 dp.
  static const Duration voiceFlatten = Duration(milliseconds: 150);

  /// Recognised: the text fades in, a 2 dp line fills in 1 s, then it is
  /// sent (unless Undo or a tap on the text).
  static const Duration recognisedFade = Duration(milliseconds: 120);
  static const Duration recognisedSend = Duration(seconds: 1);
  static const double recognisedLine = 2;

  /// Listen when opened: listening starts at the opening's 160 ms, its last
  /// 160 ms are not waited for.
  static const Duration listenAfterOpen = Duration(milliseconds: 160);
  static const Duration reducedFade = Duration(milliseconds: 120);
  static const Duration reducedClose = Duration(milliseconds: 100);
}
