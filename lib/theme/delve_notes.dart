import 'package:flutter/widgets.dart';

import 'delve_tokens.dart';

/// Notes (N1, round 18 phase 2b): the page, the card, the editor and the
/// assistant's folder pills.
///
/// Source: the Delve design system, “38 Notes”, `delve_tokens.json → notes`
/// (and `more.notesTile`); Components → Notes components (38). The values
/// the DS's `DelveNotes` has are its, the rest (the search's and the
/// chips' places, the new-note button, the card's marks) come from the same
/// token group.
abstract final class DelveNotes {
  // The page.
  static const double searchHeight = 48;
  static const double searchRadius = DelveTokens.rmd;
  static const double searchMargin = 16;
  static const double searchTop = 4;
  static const double searchIcon = 20;
  static const double chipsTop = 10;
  static const double chipHeight = 32;
  static const double chipGap = 8;
  static const double chipGlyph = 15;
  static const double sectionLeft = 18;
  static const double sectionBottom = 8;
  static const int gridColumns = 2;
  static const double gridMargin = 8;
  static const double gridGap = 8;
  static const double doneRow = 44;
  static const double quickAddHeight = 52;

  /// The quick-add row's room under the chips: the DS has 6, here it is as
  /// far from the chips as the first card is without it, and the cards
  /// come as far under it (Ákos, #110).
  static const double quickAddTop = DelveTokens.space3;
  static const double quickAddRing = 26;

  // A sideways swipe on the notes (J5b-3, N1139; values set here – the DS
  // has no swipe): the next folder's page this far from the chosen one;
  // let go past this share of the width, or flung faster than this (dp/s),
  // it goes over; past the first or the last chip a rubber band of this
  // stiffness (the iOS one: f(x) = (1 − 1 / (x · c / w + 1)) · w).
  static const double swipeGap = 16;
  static const double swipeCommit = 0.33;
  static const double swipeFling = 400;
  static const double swipeRubber = 0.55;

  /// The chip row keeps a chip it reveals this far from the edges.
  static const double chipReveal = 16;

  // The folders (J4b): the manager's rows, the Move to sheet's rows.
  static const double managerRow = 56;
  static const double moveRow = 52;
  static const double typeCardRadius = DelveTokens.rmd;

  /// The new-note button: the ink FAB, round.
  static const double fab = 60;
  static const double fabRight = 16;
  static const double fabBottom = 28;

  // The card: a 1 dp outline, no fill.
  static const double cardRadius = DelveTokens.rmd;
  static const EdgeInsets cardPadding = EdgeInsets.symmetric(
    horizontal: 16,
    vertical: 14,
  );
  static const double cardTitleBottom = 4;
  static const int previewMaxLines = 9;
  static const double cardBox = 16;
  static const double cardBoxRadius = 4;
  static const double cardBoxStroke = 1.5;
  static const double cardItemGap = 4;
  static const double cardItemsTop = 6;
  static const double pinIcon = 16;
  static const double pinInset = 10;

  /// The title keeps this clear of the pin.
  static const double pinClear = 18;
  static const double agentIcon = 13;
  static const double agentTop = 8;
  static const double hitRadius = 3;
  static const double taskCheck = 26;
  static const double taskCheckStroke = 2;
  static const double taskGap = 12;
  static const EdgeInsets taskPadding = EdgeInsets.all(14);
  static const double selectBox = 18;
  static const double selectBoxRadius = 3;
  static const double liftedScale = 1.02;

  static const TextStyle cardTitle = TextStyle(
    fontFamily: 'Inter',
    fontWeight: FontWeight.w600,
    fontSize: 14,
    height: 20 / 14,
  );
  static const TextStyle cardPreview = TextStyle(
    fontFamily: 'Inter',
    fontWeight: FontWeight.w400,
    fontSize: 14,
    height: 20 / 14,
  );

  /// “+ 2 checked”: 13 / 18, text-muted.
  static const TextStyle cardMore = TextStyle(
    fontFamily: 'Inter',
    fontWeight: FontWeight.w400,
    fontSize: 13,
    height: 18 / 13,
  );

  // The More tile (`more.notesTile`): full width, under the power strip.
  static const double tileGap = 10;

  // The editor.
  static const double editorBar = 56;
  static const double editorMargin = 20;
  static const double editorTitleTop = 10;
  static const double folderPillHeight = 32;
  static const double itemBox = 20;
  static const double itemGap = 12;
  static const double checkedRow = 36;
  static const double toolbarHeight = 48;
  static const double paragraphGap = 10;
  static const double footBottom = 36;

  static const TextStyle editorTitle = TextStyle(
    fontFamily: 'Inter',
    fontWeight: FontWeight.w600,
    fontSize: 20,
    height: 28 / 20,
  );
  static const TextStyle editorBody = TextStyle(
    fontFamily: 'Inter',
    fontWeight: FontWeight.w400,
    fontSize: 16,
    height: 24 / 16,
  );

  /// Deleted notes stay in the Trash this long.
  static const Duration trash = Duration(days: 30);

  // Motion. The open and the new note use the system's container (260 ms).
  /// Until this share of the way the card's outline and the new-note button
  /// fade out.
  static const double openOutlineOutBy = 0.3;

  /// From this share the bar and the rest of the body fade in.
  static const double openRestFrom = 0.4;

  /// From this share the card's line breaks cross-fade into the editor's.
  static const double openCrossFadeFrom = 0.7;

  /// The preview's scale at the end of the flight (16 sp over 14 sp).
  static const double previewScale = 16 / 14;

  static const double checkPopFrom = 0.6; // on the bouncy spring
  static const Duration strike = Duration(milliseconds: 180);
  static const Duration checkedRest = Duration(milliseconds: 400);
  static const Duration taskLeave = Duration(milliseconds: 450);

  // The assistant: hold Send, the folders' pills spring out of the disc.
  static const int assistantMaxPills = 6;
  static const double assistantPillHeight = 40;
  static const double assistantPillGap = 8;
  static const double assistantPillRight = 20;
  static const double assistantHotScale = 1.08;
  static const double assistantDiscGive = 0.96;
  static const Duration assistantStagger = Duration(milliseconds: 30);
  static const Duration assistantRetractStagger = Duration(milliseconds: 20);
  static const Duration assistantTextFlight = Duration(milliseconds: 180);
  static const Duration assistantSavedCard = Duration(seconds: 4);

  /// The temporary editor (J4a) writes this long after the last keystroke.
  static const Duration editorSave = Duration(milliseconds: 500);

  // The desktop (J7a; `notes.desktop`, Components → Notes → “Desktop
  // (Workbench)”, 38-27): the list pane – its search, its chips that wrap,
  // one column of cards 12 from the sides with at most 4 lines of preview
  // at 13 / 18 – and the editor in the reading column. The values the DS
  // does not give (the cards' padding, their boxes and checks, the
  // section labels, the editor's top) are set here from 38-27.
  static const double deskSearch = 36;
  static const double deskSearchIcon = 16;
  static const double deskSearchTop = 4;
  static const double deskChip = 28;
  static const double deskChipGap = 6;
  static const double deskChipsTop = 8;
  static const int deskColumns = 1;
  static const double deskMargin = 12;
  static const double deskCardGap = 8;
  static const int deskPreviewLines = 4;

  /// A card shows at most this many open items on the desktop.
  static const int deskCardItems = 4;
  static const EdgeInsets deskCardPadding = EdgeInsets.all(12);
  static const double deskCardBox = 14;
  static const double deskItemGap = 2;
  static const double deskTaskCheck = 20;
  static const double deskTaskGap = 10;
  static const double deskSectionLeft = 16;
  static const double deskEditorTop = 24;

  static const TextStyle deskCardTitle = TextStyle(
    fontFamily: 'Inter',
    fontWeight: FontWeight.w600,
    fontSize: 13,
    height: 18 / 13,
  );
  static const TextStyle deskCardPreview = TextStyle(
    fontFamily: 'Inter',
    fontWeight: FontWeight.w400,
    fontSize: 13,
    height: 18 / 13,
  );
}
