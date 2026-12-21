/// Projects on the phone (PR2a): the third segment of the Chats kind switch
/// and the list of projects.
///
/// Source: the Delve design system, round 20 phase 2a (“40 Projects”),
/// `delve_tokens.json → projects`; Components → Projects components (40).
abstract final class DelveProjects {
  /// The kind switch with three segments: Agent · General · Projects (104
  /// each); with two it keeps the header's own width.
  static const double kindSwitchWidth = 324;

  // A project's row in the list.
  static const double rowHeight = 68;
  static const double rowPaddingLeft = 16;
  static const double rowPaddingRight = 12;
  static const double rowIcon = 24;
  static const double rowGap = 14;
  static const double rowChevron = 22;
  static const double liveDot = 8;

  /// The empty list's icon.
  static const double emptyIcon = 48;

  /// The ink button where it adds something (`add`); where it starts a chat
  /// it keeps the bar's own size.
  static const double inkIconAdd = 26;
}
