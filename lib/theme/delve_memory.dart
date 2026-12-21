import 'package:flutter/widgets.dart';

/// A project's memory on the phone (PR2b-1): the suggestions' card, the
/// entries, their chips and how they come and go.
///
/// Source: the Delve design system, round 20 phase 2a (“40 Projects”),
/// `delve_tokens.json → projects.memory`; Components → Projects components
/// (40) → Memory.
abstract final class DelveMemory {
  // The kind chip.
  static const double chipHeight = 22;
  static const double chipRadius = 6;
  static const double chipGlyph = 14;

  // An entry's row.
  static const EdgeInsets entryPadding = EdgeInsets.symmetric(
    horizontal: 16,
    vertical: 10,
  );
  static const double cloud = 15;

  // The suggestions' card: outlined in `signal`.
  static const double cardMargin = 14;
  static const double cardRadius = 16;
  static const double cardCollapsed = 52;
  static const double cardHead = 48;
  static const double cardGlyph = 20;
  static const double control = 36;
  static const double controlGlyph = 20;

  /// The collapsed row of the closed entries.
  static const double closedRow = 44;

  // How a row goes: it slides out and fades, then its room closes.
  static const Duration leave = Duration(milliseconds: 450);
  static const double leaveOut = 0.45;
  static const double leaveClose = 0.4;

  /// Accept all: a row after the other.
  static const Duration stagger = Duration(milliseconds: 30);

  /// How a row comes, or folds where it was.
  static const Duration fold = Duration(milliseconds: 220);

  /// What has just come is lit this long.
  static const Duration light = Duration(milliseconds: 600);
}
