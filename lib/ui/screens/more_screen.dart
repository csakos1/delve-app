import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../app/actions.dart';
import '../../app/layout.dart';
import '../../app/machine.dart';
import '../../app/news.dart';
import '../../app/observability.dart';
import '../../app/platform.dart';
import '../../app/power.dart';
import '../../app/router.dart';
import '../../app/schedules.dart';
import '../../app/session.dart';
import '../../app/system.dart';
import '../../app/timeline.dart';
import '../../app/watches.dart';
import '../../l10n/app_localizations.dart';
import '../../mirror/mirror_controller.dart';
import '../../notes/notes_list.dart';
import '../../persona/persona_controller.dart';
import '../../sync/sync_providers.dart';
import '../../terminal/desktop_clipboard.dart';
import '../../theme/delve_notes.dart';
import '../../theme/delve_power.dart';
import '../../theme/delve_theme.dart';
import '../widgets/delve_refresh.dart';
import '../widgets/more_tiles.dart';
import '../widgets/news_ui.dart';
import '../widgets/page_scaffolds.dart';
import '../widgets/power_strip.dart';

/// The sub-pages reachable from More, with the tiles' icons (B2a, round
/// 13e).
enum MorePage {
  system('system', Symbols.dns_rounded, Routes.system),
  machine('machine', Symbols.developer_board_rounded, Routes.machine),
  timeline('timeline', DelveIcons.history, Routes.timeline),

  /// The quick actions (C4): restart, check, clean, reboot.
  actions('actions', DelveIcons.actions, Routes.actions),
  schedules('schedules', Symbols.event_repeat_rounded, Routes.schedules),
  watches('watches', DelveIcons.watches, Routes.watches),
  news('news', NewsIcons.news, Routes.news),
  clipboard('clipboard', DelveIcons.paste, Routes.clipboard),
  mirroring('mirroring', DelveIcons.screenShare, Routes.mirroring),
  about('about', DelveIcons.person, Routes.about),
  observability(
    'observability',
    DelveIcons.observability,
    Routes.observability,
  ),
  settings('settings', DelveIcons.settings, Routes.settings),
  archived('archived', DelveIcons.archive, Routes.archived),

  /// Notes (J4a): a tile of its own under the power strip, above the
  /// sections.
  notes('notes', DelveIcons.note, Routes.notes);

  const MorePage(this.segment, this.icon, this.route);

  final String segment;
  final IconData icon;
  final String route;

  String title(AppLocalizations l) => switch (this) {
    MorePage.system => l.moreSystem,
    MorePage.machine => l.moreMachine,
    MorePage.timeline => l.timelineTitle,
    MorePage.actions => l.moreActions,
    MorePage.schedules => l.moreSchedules,
    MorePage.watches => l.moreWatches,
    MorePage.news => l.newsTitle,
    MorePage.clipboard => l.moreClipboard,
    MorePage.mirroring => l.moreMirroring,
    MorePage.about => l.moreAbout,
    MorePage.observability => l.moreObservability,
    MorePage.settings => l.moreSettings,
    MorePage.archived => l.moreArchived,
    MorePage.notes => l.notesTitle,
  };

  String subtitle(AppLocalizations l) => switch (this) {
    MorePage.system => l.moreSystemSub,
    MorePage.machine => l.moreMachineSub,
    MorePage.timeline => l.moreTimelineSub,
    MorePage.actions => l.moreActionsSub,
    MorePage.schedules => l.moreSchedulesSub,
    MorePage.watches => l.moreWatchesSub,
    MorePage.news => l.moreNewsSub,
    MorePage.clipboard => l.moreClipboardSub,
    MorePage.mirroring => l.moreMirroringSub,
    MorePage.about => l.moreAboutSub,
    MorePage.observability => l.moreObservabilitySub,
    MorePage.settings => l.moreSettingsSub,
    MorePage.archived => l.moreArchivedSub,
    MorePage.notes => l.moreNotesSub,
  };

  /// Whether More lists it: the desktop's clipboard only with the desktop
  /// tools (it goes over SSH), Mirroring only on the phone, Machine only
  /// with a server that has the machine's state (API 26), Timeline only
  /// with one that has the timeline (API 27), Actions only with one that
  /// has the quick actions (API 32).
  bool shown({
    required PlatformCaps caps,
    required bool desktopTools,
    bool machine = true,
    bool timeline = true,
    bool actions = true,
  }) => switch (this) {
    MorePage.clipboard => desktopTools,
    MorePage.mirroring => caps.notificationMirror,
    MorePage.machine => machine,
    MorePage.timeline => timeline,
    MorePage.actions => actions,
    _ => true,
  };
}

/// How long More's lines stay fresh: shown again after this, it asks the
/// server again (a pull always does).
const Duration kMoreRefreshAfter = Duration(seconds: 30);

/// More's sections, top to bottom (B2a): a tile whose feature the server or
/// the phone does not have is left out, and a section left empty is hidden.
List<({String label, List<MorePage> pages})> moreSections(AppLocalizations l) =>
    [
      (
        label: l.moreSectionDesktop,
        pages: const [
          MorePage.system,
          MorePage.machine,
          MorePage.timeline,
          MorePage.observability,
          MorePage.actions,
        ],
      ),
      (
        label: l.moreSectionAgent,
        pages: const [
          MorePage.schedules,
          MorePage.watches,
          MorePage.news,
          MorePage.about,
        ],
      ),
      (
        label: l.moreSectionBetween,
        pages: const [MorePage.clipboard, MorePage.mirroring],
      ),
      (label: l.moreSectionApp, pages: const [MorePage.settings]),
    ];

/// 30F More (B2a · Outline, round 13e): sections of outlined tiles in two
/// columns, each with a live second line (or its description while the
/// value is unknown); the odd tile of a section takes the full width.
/// Archived chats is no longer here (the Chats header has it).
///
/// The lines come from what the app already keeps (the System, Machine,
/// Watches … views); each time More shows (at most every
/// [kMoreRefreshAfter]) and on a pull they are asked for again, quietly.
class MoreScreen extends ConsumerStatefulWidget {
  const MoreScreen({super.key});

  @override
  ConsumerState<MoreScreen> createState() => _MoreScreenState();
}

class _MoreScreenState extends ConsumerState<MoreScreen> {
  bool _shown = false;
  DateTime? _asked;

  /// The tab in front and nothing pushed over it – listened to, not depended
  /// on (H5a-4): a page pushed over More or popped off it does not rebuild
  /// the page.
  ValueListenable<TickerModeData>? _mode;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final mode = TickerMode.getValuesNotifier(context);
    if (mode != _mode) {
      _mode?.removeListener(_shownChanged);
      _mode = mode..addListener(_shownChanged);
      _shownChanged();
    }
  }

  @override
  void dispose() {
    _mode?.removeListener(_shownChanged);
    super.dispose();
  }

  void _shownChanged() {
    if (!mounted) return;
    final shown = _mode?.value.enabled ?? false;
    if (shown && !_shown) {
      final asked = _asked;
      if (asked == null ||
          DateTime.now().difference(asked) >= kMoreRefreshAfter) {
        _asked = DateTime.now();
        // not while building: the views change as they load
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) unawaited(_refresh());
        });
      }
    }
    _shown = shown;
  }

  /// Asks every view a line comes from again; a failure leaves the line it
  /// had (or the description).
  Future<void> _refresh({bool all = false}) async {
    _asked = DateTime.now();
    Future<void> quiet(Future<void> Function() load) async {
      try {
        await load();
      } on Object {
        // the tile keeps what it showed
      }
    }

    final mirror = ref.read(platformCapsProvider).notificationMirror;
    await Future.wait([
      quiet(ref.read(systemProvider.notifier).refresh),
      quiet(ref.read(machineProvider.notifier).refresh),
      quiet(ref.read(timelineLatestProvider.notifier).refresh),
      quiet(ref.read(observabilityProvider.notifier).refresh),
      quiet(ref.read(schedulesProvider.notifier).refresh),
      quiet(ref.read(watchesProvider.notifier).refresh),
      quiet(ref.read(newsProvider.notifier).refresh),
      quiet(ref.read(personaProvider.notifier).refresh),
      quiet(ref.read(actionsProvider.notifier).refresh),
      if (ref.read(powerProvider).shown)
        quiet(ref.read(powerProvider.notifier).check),
      if (mirror) quiet(ref.read(mirrorProvider.notifier).refresh),
    ]);
    if (all && mounted) ref.invalidate(deviceInfoProvider);
  }

  MoreLine? _line(AppLocalizations l, MorePage page, DateTime now) =>
      switch (page) {
        MorePage.system => systemLine(l, ref.watch(systemProvider).info),
        MorePage.machine => machineLine(l, ref.watch(machineProvider).machine),
        MorePage.timeline => timelineLine(
          l,
          ref.watch(timelineLatestProvider),
          now,
        ),
        MorePage.observability => observabilityLine(
          l,
          ref.watch(systemProvider.select((v) => v.info?.llama.genTps)),
          ref.watch(
            observabilityProvider.select((v) => v.stats?.tokensPerDay.value),
          ),
        ),
        MorePage.schedules => schedulesLine(
          l,
          ref.watch(schedulesProvider).items,
          now,
        ),
        MorePage.actions => actionsLine(
          l,
          ref.watch(actionsProvider.select((v) => v.list)),
          now,
        ),
        MorePage.watches => watchesLine(l, ref.watch(watchesProvider).items),
        MorePage.news => newsLine(l, ref.watch(newsProvider).sections),
        MorePage.about => personaLine(l, ref.watch(personaProvider).persona),
        MorePage.clipboard => clipboardLine(
          l,
          ref.watch(clipboardSyncProvider).last,
          now,
        ),
        MorePage.mirroring => mirrorLine(l, ref.watch(mirrorProvider)),
        MorePage.settings => settingsLine(
          l,
          device: ref.watch(deviceInfoProvider).value?.name,
          version: switch (ref.watch(sessionProvider)) {
            SessionPaired(:final meta) => meta?.serverVersion,
            _ => null,
          },
          status: ref.watch(connectionStatusProvider).value,
        ),
        MorePage.archived => null,
        MorePage.notes => notesLine(l, ref.watch(notesOverviewProvider)),
      };

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final caps = ref.watch(platformCapsProvider);
    final tools = ref.watch(desktopToolsProvider);
    final machine = ref.watch(machineSupportedProvider);
    final timeline = ref.watch(timelineSupportedProvider);
    final actions = ref.watch(actionsSupportedProvider);
    final now = DateTime.now();
    final children = <Widget>[
      // W2: the computer's state and its On / Off, above the sections (it
      // took the W1 Wake banner's place here; the Connection log keeps it)
      if (ref.watch(powerProvider.select((v) => v.shown)))
        const Padding(
          padding: EdgeInsets.only(top: DelvePower.stripTop),
          child: PowerStrip(key: Key('more.power')),
        ),
    ];
    // H5a-6: a tile is where its page grows from and goes back into; J5b-5
    // (N1141): the page closes into it a little smaller, and once it has
    // landed the tile grows back – as a note's card (no haptic)
    Widget tile(MorePage page, {bool wide = false}) => ContainerLanding(
      id: moreSource(page),
      child: ContainerSource(
        id: moreSource(page),
        radius: MoreTile.radius,
        color: context.colors.surfaceContainerLow,
        border: context.colors.outline,
        child: MoreTile(
          key: Key('more.tile.${page.segment}'),
          lineKey: Key('more.line.${page.segment}'),
          icon: page.icon,
          title: page.title(l),
          description: page.subtitle(l),
          line: _line(l, page, now),
          wide: wide,
          onTap: () => context.open(page.route, from: moreSource(page)),
        ),
      ),
    );
    // J4a: the notes, full width under the strip (`more.notesTile`)
    children.add(
      Padding(
        padding: EdgeInsets.only(
          top: children.isEmpty ? DelvePower.stripTop : DelveNotes.tileGap,
        ),
        child: tile(MorePage.notes, wide: true),
      ),
    );
    for (final section in moreSections(l)) {
      final pages = [
        for (final page in section.pages)
          if (page.shown(
            caps: caps,
            desktopTools: tools,
            machine: machine,
            timeline: timeline,
            actions: actions,
          ))
            page,
      ];
      if (pages.isEmpty) continue;
      children.add(
        Padding(
          padding: EdgeInsets.fromLTRB(
            DelveTokens.space1,
            children.isEmpty ? 2 : 18,
            DelveTokens.space1,
            DelveTokens.space2,
          ),
          child: Semantics(
            header: true,
            child: Text(
              section.label,
              style: context.text.labelMedium!.copyWith(
                color: context.delve.textMuted,
              ),
            ),
          ),
        ),
      );
      for (var i = 0; i < pages.length; i += 2) {
        if (i > 0) children.add(const SizedBox(height: kMoreGap));
        children.add(
          i + 1 < pages.length
              ? IntrinsicHeight(
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Expanded(child: tile(pages[i])),
                      const SizedBox(width: kMoreGap),
                      Expanded(child: tile(pages[i + 1])),
                    ],
                  ),
                )
              : tile(pages[i], wide: true),
        );
      }
    }
    return TopLevelPage(
      title: l.navMore,
      large: true,
      child: DelveRefresh(
        onRefresh: () => _refresh(all: true),
        child: ListView(
          key: const Key('more.list'),
          physics: const AlwaysScrollableScrollPhysics(),
          // clear of the floating bar
          padding: EdgeInsets.fromLTRB(
            kMorePageMargin,
            0,
            kMorePageMargin,
            math.max(DelveTokens.space2, MediaQuery.paddingOf(context).bottom),
          ),
          children: children,
        ),
      ),
    );
  }
}

/// The [ContainerSource] id of [page]'s More tile (H5a-6).
String moreSource(MorePage page) => 'more.${page.segment}';

/// More's page margin and the gap between its tiles (B2a).
const double kMorePageMargin = 14;
const double kMoreGap = 10;
