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

  // Opening (Ákos, 12-04): a grey disc – the pill's height and colour –
  // grows out of the power button while the phone gives its first, quiet
  // buzz, jumps out of it with the sharp one, flies on a gentle arc to the
  // pill's left end and lands with a small bounce; the pill opens out of it
  // rightwards, the microphone comes at its right end, then the contents
  // and the chips. The dim spreads from the button with the disc and covers
  // the rest once it has landed. All of it runs from the window's first
  // frame: AssistOpening (lib/assist/assist_opening.dart), 620 ms.
  // 12-04 (16:36, the phone's video): a third of the disc shows at the
  // button, not half; the jump took ~100 ms – 66 dp a frame at 120 Hz,
  // more than the disc itself, so it looked as if it just appeared at the
  // bottom – now it takes ~0.3 s (≤ 25 dp a frame). 16:53: it leaves the
  // button sooner, and it comes in with speed and is caught by a quick
  // spring (it crept 14 dp out and back over 0.3 s before). 17:10: the
  // flight 320 → 270 ms (≤ 29 dp a frame), the pill's opening 220 → 180;
  // 17:17: as much again – 220 ms (≤ 36 dp a frame, a little over half the
  // disc), 140 ms; the bounce dies out sooner, so the settling 300 → 200.

  /// The power button: on the right edge, this far down the screen's long
  /// side (Pixel 9 Pro XL, measured: 890 px of 2992).
  static const double powerButtonY = 890 / 2992;

  /// How much of the disc's width shows at the button (its centre is off
  /// the edge by the rest, so it grows out of the edge).
  static const double openPeek = 1 / 3;

  /// The disc grows at the button (from 0.2 of its size, fading in over the
  /// first 60 %); then it jumps.
  static const Duration openAppear = Duration(milliseconds: 140);

  /// The jump: out of the button with speed, fastest midway, into the
  /// pill's end with some speed left (not braked to a stop) this long
  /// after – the pill starts to open then …
  static const Duration openFlight = Duration(milliseconds: 220);

  /// … while a quick spring catches the disc: past the end and back in
  /// ~45 ms, a little the other way, still this long after the landing.
  static const Duration openSettle = Duration(milliseconds: 200);

  /// How far the way bends: 0 a straight line, 1 out to the corner of the
  /// button's height and the pill's end (leftwards first, then down); below
  /// 0 the other way (down first).
  static const double openArc = 0.5;

  /// 0: it arrives at rest, no bounce … 1: the most (past the pill's end
  /// by 4 → 21 dp, the landing spring's damping 0.7 → 0.2) – 0.6: 14 dp
  /// past, then ~4 dp the other way.
  static const double openBounce = 0.6;

  /// The disc swells by this much as it jumps (over the flight's first 40 %).
  static const double openPop = 0.1;

  /// The pill opens out of the landed disc, rightwards (easeOutCubic); the
  /// microphone's disc comes from its 70 %.
  static const Duration openPill = Duration(milliseconds: 140);

  /// Then the chips above the pill fade in.
  static const Duration openChips = Duration(milliseconds: 120);

  /// The dim's soft front, dp; from the landing it covers the rest of the
  /// screen in [scrimFinish].
  static const double scrimFeather = 150;
  static const Duration scrimFinish = Duration(milliseconds: 240);

  /// No first-frame signal from the activity by then: open anyway.
  static const Duration openFallback = Duration(milliseconds: 250);

  /// Where the power button is on a screen of [size] turned by [rotation]
  /// (Android's `Display.getRotation`: 1 – the phone turned left, the
  /// button on top; 2 – upside down; 3 – turned right, at the bottom).
  static Offset powerButton(Size size, int rotation) => switch (rotation) {
    1 => Offset(powerButtonY * size.width, 0),
    2 => Offset(0, (1 - powerButtonY) * size.height),
    3 => Offset((1 - powerButtonY) * size.width, size.height),
    _ => Offset(size.width, powerButtonY * size.height),
  };

  /// Where the disc's centre is while it grows at the button: off the edge
  /// so that [openPeek] of its width shows.
  static Offset discStart(Size size, int rotation) {
    const off = (0.5 - openPeek) * pillHeight;
    final b = powerButton(size, rotation);
    return switch (rotation) {
      1 => b.translate(0, -off),
      2 => b.translate(-off, 0),
      3 => b.translate(0, off),
      _ => b.translate(off, 0),
    };
  }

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
  /// Microphone ↔ Stop and the voice states: the icon swaps in 100 ms. With
  /// reduced motion, the roll below is this cross-fade too.
  static const Duration micToSend = Duration(milliseconds: 100);

  /// The disc rolls between its empty-field face (microphone or Stop) and
  /// Send (Ákos, 12-05, the live sample's choice: spring, shading, depth,
  /// 220 ms): a ball rolling away from you as the first letter comes – the
  /// face turns up and over the top, Send comes up from below – and back
  /// towards you when the field empties. A spring of ζ 0.6 that settles in
  /// ~220 ms (a little past and back); interruptible.
  static const SpringDescription discRoll = SpringDescription(
    mass: 1,
    stiffness: 1214,
    damping: 41.8,
  );

  /// The eye's distance from the ball's front, in its radii (the
  /// perspective of the turning faces).
  static const double discRollEye = 6;

  /// While it turns (most at half way): the ball's shading – its top and
  /// bottom darken, at most this much of the darkest stop …
  static const double discRollShade = 0.9;

  /// … and the disc dips by this much (it goes away a little).
  static const double discRollDip = 0.06;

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

  /// Reduced motion: the opening and the closing are fades (Listen when
  /// opened starts with the fade's end; else once the pill has opened).
  static const Duration reducedFade = Duration(milliseconds: 120);
  static const Duration reducedClose = Duration(milliseconds: 100);

  // --- hold Send to save a note (J6, DS 38 (e) – (g)) ------------------------

  /// The hold on the disc: from [holdCharge] it gives toward [holdGive]
  /// (`charge`), at [holdFire] it rolls to the note glyph (`fire`).
  static const Duration holdCharge = Duration(milliseconds: 100);
  static const Duration holdFire = Duration(milliseconds: 450);
  static const double holdGive = 0.96;

  /// The folders' pills: one column right-aligned to the disc, the first
  /// [folderGap] above the pill, [folderPitch] apart; at most [folders].
  static const int folders = 6;
  static const double folderHeight = 40;
  static const double folderRadius = 20;
  static const double folderGap = 8;
  static const double folderPitch = 48;
  static const double folderGlyph = 18;

  /// Out of the disc's centre (scale [folderFrom], faded), [folderStagger]
  /// apart, the nearest first, on the bouncy spring; back into it the
  /// farthest first, [folderBack] apart, on the snappy one.
  static const double folderFrom = 0.5;
  static const Duration folderStagger = Duration(milliseconds: 30);
  static const Duration folderBack = Duration(milliseconds: 20);

  /// The pill under the finger: lifted, ink.
  static const double folderHot = 1.08;

  /// N1152: a saved text flies into its pill – to [flyTo] of its size,
  /// fading – over [flyIn]; then the pills go back and the card comes.
  static const Duration flyIn = Duration(milliseconds: 180);
  static const double flyTo = 0.6;

  /// The saved card: a row of its own above the chips (or the pill),
  /// [gap] apart, as wide as the pill (J6b, Ákos 12-13), for [savedFor];
  /// it rises [savedRise] as it fades in, its row opening over [savedIn].
  static const double savedHeight = 48;
  static const double savedRadius = 16;
  static const double savedRise = 10;
  static const Duration savedFor = Duration(seconds: 4);
  static const Duration savedIn = Duration(milliseconds: 180);

  /// Send tapped with the computer off: the hint stands this long.
  static const Duration offlineHint = Duration(seconds: 4);
}
