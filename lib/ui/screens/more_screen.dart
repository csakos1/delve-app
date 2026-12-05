import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/layout.dart';
import '../../app/machine.dart';
import '../../app/platform.dart';
import '../../app/router.dart';
import '../../app/timeline.dart';
import '../../l10n/app_localizations.dart';
import '../../theme/delve_theme.dart';
import '../widgets/news_ui.dart';
import '../widgets/page_scaffolds.dart';

/// The sub-pages reachable from More.
enum MorePage {
  system('system', DelveIcons.system, Routes.system),
  machine('machine', DelveIcons.machine, Routes.machine),
  timeline('timeline', DelveIcons.history, Routes.timeline),
  schedules('schedules', DelveIcons.schedules, Routes.schedules),
  watches('watches', DelveIcons.watches, Routes.watches),
  news('news', NewsIcons.news, Routes.news),
  clipboard('clipboard', DelveIcons.paste, Routes.clipboard),
  mirroring('mirroring', DelveIcons.notifications, Routes.mirroring),
  about('about', DelveIcons.person, Routes.about),
  observability(
    'observability',
    DelveIcons.observability,
    Routes.observability,
  ),
  settings('settings', DelveIcons.settings, Routes.settings),
  archived('archived', DelveIcons.archive, Routes.archived);

  const MorePage(this.segment, this.icon, this.route);

  final String segment;
  final IconData icon;
  final String route;

  String title(AppLocalizations l) => switch (this) {
    MorePage.system => l.moreSystem,
    MorePage.machine => l.moreMachine,
    MorePage.timeline => l.timelineTitle,
    MorePage.schedules => l.moreSchedules,
    MorePage.watches => l.moreWatches,
    MorePage.news => l.newsTitle,
    MorePage.clipboard => l.moreClipboard,
    MorePage.mirroring => l.moreMirroring,
    MorePage.about => l.moreAbout,
    MorePage.observability => l.moreObservability,
    MorePage.settings => l.moreSettings,
    MorePage.archived => l.moreArchived,
  };

  String subtitle(AppLocalizations l) => switch (this) {
    MorePage.system => l.moreSystemSub,
    MorePage.machine => l.moreMachineSub,
    MorePage.timeline => l.moreTimelineSub,
    MorePage.schedules => l.moreSchedulesSub,
    MorePage.watches => l.moreWatchesSub,
    MorePage.news => l.moreNewsSub,
    MorePage.clipboard => l.moreClipboardSub,
    MorePage.mirroring => l.moreMirroringSub,
    MorePage.about => l.moreAboutSub,
    MorePage.observability => l.moreObservabilitySub,
    MorePage.settings => l.moreSettingsSub,
    MorePage.archived => l.moreArchivedSub,
  };

  /// Whether More lists it: the desktop's clipboard only with the desktop
  /// tools (it goes over SSH), Mirroring only on the phone, Machine only
  /// with a server that has the machine's state (API 26), Timeline only
  /// with one that has the timeline (API 27).
  bool shown({
    required PlatformCaps caps,
    required bool desktopTools,
    bool machine = true,
    bool timeline = true,
  }) => switch (this) {
    MorePage.clipboard => desktopTools,
    MorePage.mirroring => caps.notificationMirror,
    MorePage.machine => machine,
    MorePage.timeline => timeline,
    _ => true,
  };
}

/// 13-0 More — System, Machine, Timeline, Schedules, Watches, News, Clipboard, Mirroring, About me,
/// Observability, Settings, Archived chats.
class MoreScreen extends ConsumerWidget {
  const MoreScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    final caps = ref.watch(platformCapsProvider);
    final tools = ref.watch(desktopToolsProvider);
    final machine = ref.watch(machineSupportedProvider);
    final timeline = ref.watch(timelineSupportedProvider);
    return TopLevelPage(
      title: l.navMore,
      child: ListView(
        // clear of the floating bar
        padding: EdgeInsets.only(
          top: DelveTokens.space2,
          bottom: math.max(
            DelveTokens.space2,
            MediaQuery.paddingOf(context).bottom,
          ),
        ),
        children: [
          for (final page in MorePage.values)
            // the archive is a mode of the Chats list (H2, round 13e)
            if (page != MorePage.archived &&
                page.shown(
                  caps: caps,
                  desktopTools: tools,
                  machine: machine,
                  timeline: timeline,
                ))
              ListTile(
                minTileHeight: DelveTokens.listRow - DelveTokens.space4,
                leading: SymbolIcon(page.icon),
                title: Text(page.title(l), style: context.text.titleSmall),
                subtitle: Text(page.subtitle(l)),
                trailing: SymbolIcon(
                  DelveIcons.chevronRight,
                  size: DelveTokens.iconMd,
                  color: context.delve.textMuted,
                ),
                onTap: () => context.open(page.route),
              ),
        ],
      ),
    );
  }
}
