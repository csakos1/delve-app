import 'package:flutter/widgets.dart';

import 'delve_tokens.dart';

/// The computer's state as the power strip shows it (W2): from the app's
/// own connection, the Raspberry Pi's probe on the home LAN and whether the
/// phone reaches the Pi.
enum DelvePowerState { on, starting, notAnswering, shuttingDown, off, unknown }

/// The power strip at the top of More (P1) and the numbers the widget
/// shares with it (W3, 1×1).
///
/// Source: the Delve design system, round 18 phase 2a (“39 Power”),
/// `delve_tokens.json → power`; Components → Power components (39).
abstract final class DelvePower {
  // The strip: a B2a tile (1 dp outline around surface-1, radius 16).
  static const double stripTop = 2;
  static const double stripMinHeight = 64;
  static const double stripRadius = DelveTokens.rlg;
  static const EdgeInsets stripPadding = EdgeInsets.fromLTRB(14, 11, 12, 11);
  static const double stripGap = 12;
  static const double dot = 10;

  /// The two pills' distance (not in the brief; the drawing's).
  static const double pillGap = 8;

  // The pills. On is ink; Off is alert-fg at [offTrackAlpha] with an
  // alert-fg label.
  static const double buttonHeight = 40;
  static const double buttonRadius = 20;
  static const double buttonPaddingH = 16;
  static const double buttonIcon = 18;
  static const double offMinWidth = 72;
  static const double spinner = 16;
  static const double offTrackAlpha = 0.16;

  // The note row under the row (what ends, the Pi warning, a failed wake).
  static const double noteIndent = 36;
  static const double noteBottom = 11;
  static const Duration piWarning = Duration(minutes: 2);

  // The Off hold, as HoldToReboot.
  static const Duration hold = Duration(milliseconds: 1500);
  static const Duration holdEmpty = Duration(milliseconds: 250);
  static const double holdLabelFlip = 0.5;
  static const Duration powerOffDelay = Duration(seconds: 10);

  /// Starting turns into Not answering after this long without an answer
  /// from Delve.
  static const Duration notAnsweringAfter = Duration(minutes: 4);

  // Motion: the dot and the buttons tween, the line rolls (RollingLine), the
  // note row's height follows on DelveMotion's snappy spring.
  static const Duration tween = Duration(milliseconds: 260);
  static const Duration noteFade = Duration(milliseconds: 120);

  // The 1×1 Android tile (RemoteViews; drawn natively, these are for
  // reference).
  static const double tilePadding = 8;
  static const double tileIcon = 26;
  static const double tileGap = 6;
  static const double tileLabel = 12;
  static const double tileStateDot = 6;
  static const Duration tileArmed = Duration(seconds: 4);
  static const Duration tileRefresh = Duration(minutes: 15);

  /// The tile's "Checking…" at most this long; "Wake failed" this long.
  static const Duration tileChecking = Duration(seconds: 10);
  static const Duration tileWakeFailed = Duration(seconds: 4);

  /// Whether the On pill acts in [state].
  static bool canTurnOn(DelvePowerState state) => state == DelvePowerState.off;

  /// Whether the Off pill can be held in [state].
  static bool canTurnOff(DelvePowerState state) => state == DelvePowerState.on;
}
