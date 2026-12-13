import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/router.dart';
import '../../l10n/app_localizations.dart';
import '../widgets/news_ui.dart';
import '../widgets/note_card.dart' show NoteIcons;
import '../widgets/page_scaffolds.dart';

/// The areas of the desktop layout (design 27 Workbench), in rail order.
/// The Inbox (Ctrl+1, L2e) is there only with a server that has it (API
/// 23, `inboxSupportedProvider`): the rail, the palette, the shortcut sheet
/// and Ctrl+1 leave it out otherwise. Machine (C1) likewise only with a
/// server that has the machine's state (API 26, `machineSupportedProvider`);
/// it has no digit – the rail and the palette lead there. The Timeline (C2)
/// is an area of its own under it, only with a server that has the timeline
/// (API 27, `timelineSupportedProvider`), without a digit as well. Actions
/// (C4) closes the machine's group, only with a server that has them (API
/// 32, `actionsSupportedProvider`), without a digit. Notes (J7a) comes after
/// the Dashboard, in its group, without a digit: the notes are this
/// device's own, with or without the server.
enum DesktopArea {
  inbox(DelveIcons.inbox, Routes.inbox, digit: '1'),
  chats(DelveIcons.chats, Routes.chats, digit: '2'),
  approvals(DelveIcons.approvals, Routes.approvals, digit: '3'),
  dashboard(DelveIcons.dashboard, Routes.dashboard, digit: '4'),
  notes(NoteIcons.note, Routes.notes),
  news(NewsIcons.news, Routes.news, digit: '5'),
  watches(DelveIcons.watches, Routes.watches, digit: '6'),
  schedules(DelveIcons.schedules, Routes.schedules, digit: '7'),
  system(DelveIcons.system, Routes.system, digit: '8'),
  machine(DelveIcons.machine, Routes.machine),
  timeline(DelveIcons.history, Routes.timeline),
  observability(DelveIcons.observability, Routes.observability),
  actions(DelveIcons.actions, Routes.actions),
  terminal(DelveIcons.terminal, Routes.terminal, digit: '9', tool: true),
  files(DelveIcons.files, Routes.files, digit: '0', tool: true),
  about(DelveIcons.person, Routes.about),
  settings(DelveIcons.settings, Routes.settings);

  const DesktopArea(this.icon, this.route, {this.digit, this.tool = false});

  final IconData icon;

  /// Where the rail item goes (the area's first page).
  final String route;

  /// Ctrl+digit, if the area has one (Notes, Machine, Timeline,
  /// Observability and About me are in the rail and the palette only,
  /// Settings is Ctrl+,).
  final String? digit;

  /// Terminal and Files: only with the desktop tools.
  final bool tool;

  /// The rail's groups: needs you · talk · decide | look | the machine |
  /// the tools, then (after the spacer) the foot.
  static const List<List<DesktopArea>> groups = [
    [inbox, chats, approvals],
    [dashboard, notes, news, watches, schedules],
    [system, machine, timeline, observability, actions],
    [terminal, files],
  ];
  static const List<DesktopArea> foot = [about, settings];

  String title(AppLocalizations l) => switch (this) {
    inbox => l.navInbox,
    chats => l.navChats,
    approvals => l.navApprovals,
    dashboard => l.navDashboard,
    notes => l.notesTitle,
    news => l.newsTitle,
    watches => l.moreWatches,
    schedules => l.moreSchedules,
    system => l.moreSystem,
    machine => l.moreMachine,
    timeline => l.timelineTitle,
    observability => l.moreObservability,
    actions => l.moreActions,
    terminal => l.navTerminal,
    files => l.navFiles,
    about => l.moreAbout,
    settings => l.moreSettings,
  };

  /// The key shown in the rail's tooltip.
  String? keys(AppLocalizations l) => switch (this) {
    settings => l.desktopKeySettings,
    _ => switch (digit) {
      final d? => l.desktopKeyArea(d),
      null => null,
    },
  };

  /// The area a [location] belongs to (null: none, e.g. the clipboard).
  static DesktopArea? of(String location) {
    final path = Uri.parse(location).path;
    bool under(String route) => path == route || path.startsWith('$route/');
    if (under(Routes.approvals)) return approvals;
    if (under(Routes.chats) || under(Routes.archived)) return chats;
    for (final area in values) {
      if (area != chats && area != approvals && under(area.route)) {
        return area;
      }
    }
    return null;
  }

  /// The area with Ctrl+[digit].
  static DesktopArea? ofDigit(String digit) {
    for (final area in values) {
      if (area.digit == digit) return area;
    }
    return null;
  }
}

/// Where each area was left (L2b2): the rail and Ctrl+digit bring an area
/// back as it was – the open chat, a Settings page. The shell remembers
/// every location it shows; nothing listens.
class DesktopPlaces {
  final Map<DesktopArea, String> _last = {};
  String? _outsideTerminal;

  void remember(String location) {
    final area = DesktopArea.of(location);
    if (area == null) return;
    // the Inbox opens on its list: what was open in it may have left, and
    // opening a story is reading it
    _last[area] = area == DesktopArea.inbox ? area.route : location;
    if (area != DesktopArea.terminal) _outsideTerminal = location;
  }

  /// Where the Terminal area's `dock_to_bottom` goes: the place shown last
  /// outside it (L2c4b).
  String outsideTerminal() => _outsideTerminal ?? DesktopArea.chats.route;

  /// Where [area] opens from [location]: the place it was left; from inside
  /// it, its first page (Chats stays: the open chat is a selection, not a
  /// page under the list).
  String target(DesktopArea area, String location) {
    if (DesktopArea.of(location) == area) {
      return area == DesktopArea.chats ? location : area.route;
    }
    return _last[area] ?? area.route;
  }
}

final desktopPlacesProvider = Provider<DesktopPlaces>((ref) => DesktopPlaces());
