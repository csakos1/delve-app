import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../api/models/models.dart';
import '../../app/alerts.dart';
import '../../app/layout.dart';
import '../../app/router.dart';
import '../../app/timeline.dart';
import '../../l10n/app_localizations.dart';
import '../../theme/delve_theme.dart';
import '../desktop/desktop_page.dart';
import '../desktop/layers.dart';
import '../format.dart';
import '../general/general_widgets.dart';
import '../widgets/delve_refresh.dart';
import '../widgets/delve_sheet.dart';
import '../widgets/page_scaffolds.dart';
import '../widgets/skeleton.dart';
import '../widgets/status_ui.dart';
import '../widgets/system_ui.dart';

/// The status family of a row's severity: an ordinary row is plain.
StatusKind? timelineKind(TimelineSeverity severity) => switch (severity) {
  TimelineSeverity.info => null,
  TimelineSeverity.warn => StatusKind.warn,
  TimelineSeverity.alert => StatusKind.alert,
};

/// The icon of a row: by what happened, for a kind this build does not know
/// by its category.
IconData timelineIcon(TimelineEvent e) => switch (e.kind) {
  'boot' => DelveIcons.power,
  'backend_start' => DelveIcons.server,
  'unit_down' || 'unit_up' || 'unit_failed' => DelveIcons.machine,
  'llama_stop' => DelveIcons.stopped,
  'llama_start' => DelveIcons.play,
  'llama_switch' || 'llama_switch_failed' => DelveIcons.modelSwitch,
  'run_failed' => DelveIcons.forum,
  'schedule_missed' => DelveIcons.schedules,
  'packages' => DelveIcons.packages,
  'incident_opened' || 'incident_closed' => DelveIcons.warning,
  'alert_firing' => DelveIcons.warning,
  'alert_resolved' => DelveIcons.ok,
  'action' => DelveIcons.actions,
  'boot_report' => DelveIcons.power,
  _ => switch (e.category) {
    'llama' => DelveIcons.system,
    'runs' => DelveIcons.forum,
    'packages' => DelveIcons.packages,
    'incidents' || 'alerts' => DelveIcons.warning,
    _ => DelveIcons.info,
  },
};

String timelineCategoryName(AppLocalizations l, TimelineCategory? c) =>
    switch (c) {
      null => l.timelineFilterAll,
      TimelineCategory.system => l.timelineFilterSystem,
      TimelineCategory.llama => l.timelineFilterLlama,
      TimelineCategory.runs => l.timelineFilterRuns,
      TimelineCategory.packages => l.timelineFilterPackages,
      TimelineCategory.incidents => l.timelineFilterIncidents,
      TimelineCategory.alerts => l.timelineFilterAlerts,
    };

/// A press on the row opens something: a transaction's packages, a failed
/// run's chat, where an alert points (C3) – but not an alert that points
/// at the Timeline itself.
bool timelineRowOpens(TimelineEvent e) =>
    e.isPackages ||
    e.conversationId != null ||
    switch (e.alert) {
      final a? => a.target != AlertTarget.timeline,
      null => false,
    };

/// A day's heading: Today, Yesterday, else “Monday 19 October” (with the
/// year when it is not this one). Local time.
String timelineDay(AppLocalizations l, DateTime day, DateTime now) {
  final d = day.toLocal();
  final n = now.toLocal();
  final days = DateTime.utc(
    n.year,
    n.month,
    n.day,
  ).difference(DateTime.utc(d.year, d.month, d.day)).inDays;
  if (days == 0) return l.timelineToday;
  if (days == 1) return l.timelineYesterday;
  return DateFormat(
    d.year == n.year ? 'EEEE d MMMM' : 'EEEE d MMMM y',
  ).format(d);
}

/// The rows by local day, the days and the rows in the order they came
/// (newest first).
List<(DateTime, List<TimelineEvent>)> timelineDays(List<TimelineEvent> events) {
  final out = <(DateTime, List<TimelineEvent>)>[];
  for (final e in events) {
    final at = e.at.toLocal();
    final day = DateTime(at.year, at.month, at.day);
    if (out.isEmpty || out.last.$1 != day) out.add((day, []));
    out.last.$2.add(e);
  }
  return out;
}

/// Timeline (C2): what happened on the machine, newest first, a card per
/// day – boots, the backend's starts, units that went down or came back,
/// what an app asked of llama-server, failed runs, missed schedules, package
/// transactions, the agent's cron incidents. The chips narrow it to one
/// category. A transaction's row opens its packages, a failed run's its
/// chat. Opened from the Timeline row of the Machine card and of the
/// Machine screen and from More; in the desktop layout an area of the rail.
class TimelineScreen extends ConsumerStatefulWidget {
  const TimelineScreen({super.key});

  @override
  ConsumerState<TimelineScreen> createState() => _TimelineScreenState();
}

class _TimelineScreenState extends ConsumerState<TimelineScreen> {
  late final PageCommandSlot _keys;

  @override
  void initState() {
    super.initState();
    _keys = ref.read(pageCommandSlotProvider);
    unawaited(_refresh(quiet: true));
  }

  @override
  void dispose() {
    _keys.unregister(this);
    super.dispose();
  }

  /// False when it failed (the pull says so too).
  Future<bool> _refresh({bool quiet = false}) async {
    try {
      await ref.read(timelineProvider.notifier).refresh();
    } on Object catch (e) {
      if (quiet || !mounted) return false;
      _say(e);
      return false;
    }
    return true;
  }

  Future<void> _more() async {
    try {
      await ref.read(timelineProvider.notifier).loadMore();
    } on Object catch (e) {
      if (mounted) _say(e);
    }
  }

  void _say(Object error) {
    final l = AppLocalizations.of(context);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(l.timelineLoadFailed(apiErrorText(l, error)))),
    );
  }

  void _open(TimelineEvent e) {
    if (e.isPackages) {
      unawaited(showTimelinePackages(context, e));
    } else if (e.conversationId case final id?) {
      context.open(Routes.chat(id));
    } else if (e.alert case final a? when a.target != AlertTarget.timeline) {
      context.open(alertRoute(a.target));
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final view = ref.watch(timelineProvider);
    final supported = ref.watch(timelineSupportedProvider);
    final desktop = DesktopLayout.of(context);
    if (desktop) {
      _keys.register(this, PageCommands(refresh: () => unawaited(_refresh())));
    }
    final now = DateTime.now();
    final days = timelineDays(view.events);
    final error = view.error;

    Widget notice(Widget child) => ListView(
      padding: const EdgeInsets.all(DelveTokens.space4),
      children: [child],
    );

    final Widget list;
    if (!supported) {
      list = notice(
        StatusBanner(
          kind: StatusKind.info,
          icon: DelveIcons.updateServer,
          text: l.machineNotAvailable,
        ),
      );
    } else if (view.events.isEmpty && error != null) {
      list = notice(
        StatusBanner(
          kind: StatusKind.alert,
          icon: DelveIcons.error,
          text: l.timelineLoadFailed(apiErrorText(l, error)),
          actionLabel: l.retry,
          onAction: _refresh,
        ),
      );
    } else if (!view.loaded) {
      list = const Center(child: CircularProgressIndicator());
    } else if (view.events.isEmpty) {
      list = notice(
        Padding(
          padding: const EdgeInsets.only(top: DelveTokens.space6),
          child: Text(
            view.category == null ? l.timelineEmpty : l.timelineEmptyFiltered,
            key: const Key('timeline.empty'),
            textAlign: TextAlign.center,
            style: context.text.bodyLarge!.copyWith(
              color: context.delve.textMuted,
            ),
          ),
        ),
      );
    } else {
      list = ListView.builder(
        key: const Key('timeline.list'),
        padding: EdgeInsets.fromLTRB(
          desktop ? DelveDesktop.contentGutter : DelveTokens.space4,
          DelveTokens.space2,
          desktop ? DelveDesktop.contentGutter : DelveTokens.space4,
          DelveTokens.space6,
        ),
        itemCount: days.length + 1,
        itemBuilder: (context, i) {
          if (i == days.length) {
            return _Foot(view: view, onMore: _more);
          }
          final (day, events) = days[i];
          return Padding(
            padding: EdgeInsets.only(top: i == 0 ? 0 : DelveTokens.space3),
            child: _DayCard(
              title: timelineDay(l, day, now),
              events: events,
              onOpen: _open,
            ),
          );
        },
      );
    }

    final filters = TimelineFilterChips(
      value: view.category,
      // the alerts' chip only with a server that has them (C3)
      categories: [
        for (final c in TimelineCategory.values)
          if (c != TimelineCategory.alerts ||
              ref.watch(alertsSupportedProvider))
            c,
      ],
      onChanged: (c) =>
          unawaited(ref.read(timelineProvider.notifier).select(c)),
    );
    final body = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (supported) filters,
        Expanded(
          child: desktop
              ? list
              // the chips stay put: the fade is under them
              : UnderBarFade(
                  whenScrolled: true,
                  child: DelveRefresh(
                    onRefresh: _refresh,
                    items: () =>
                        ref.read(timelineProvider).events.map((e) => e.id),
                    child: list,
                  ),
                ),
        ),
      ],
    );
    if (desktop) {
      return DesktopPage(
        title: l.timelineTitle,
        actions: [
          DesktopRefreshButton(
            buttonKey: const Key('timeline.refresh'),
            onPressed: () => unawaited(_refresh()),
          ),
        ],
        child: Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            key: const Key('timeline.column'),
            constraints: const BoxConstraints(
              maxWidth:
                  DelveDesktop.detailColumn + 2 * DelveDesktop.contentGutter,
            ),
            child: body,
          ),
        ),
      );
    }
    return SubPage(
      title: l.timelineTitle,
      fade: false,
      actions: [
        IconButton(
          key: const Key('timeline.refresh'),
          tooltip: l.retry,
          onPressed: _refresh,
          icon: const SymbolIcon(DelveIcons.refresh),
        ),
      ],
      child: body,
    );
  }
}

/// All, then the categories (the alerts' with a server that has them);
/// one is on at a time.
class TimelineFilterChips extends StatelessWidget {
  const TimelineFilterChips({
    super.key,
    required this.value,
    required this.onChanged,
    this.categories = TimelineCategory.values,
  });

  final TimelineCategory? value;

  /// The categories offered after All, in this order.
  final List<TimelineCategory> categories;
  final ValueChanged<TimelineCategory?> onChanged;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final desktop = DesktopLayout.of(context);
    // a row, not a lazy list: every chip is there to be found and scrolled to
    return SizedBox(
      height: desktop ? 38 : 48,
      child: SingleChildScrollView(
        key: const Key('timeline.filters'),
        scrollDirection: Axis.horizontal,
        padding: EdgeInsets.symmetric(
          horizontal: desktop ? DelveDesktop.contentGutter : DelveTokens.space4,
        ),
        child: Row(
          children: [
            for (final TimelineCategory? c in [null, ...categories]) ...[
              if (c != null) const SizedBox(width: DelveTokens.space2),
              DelveFilterChip(
                key: Key('timeline.filter.${c?.name ?? 'all'}'),
                selected: value == c,
                icon: null,
                label: timelineCategoryName(l, c),
                semantics: l.timelineFilterLabel(timelineCategoryName(l, c)),
                onTap: () => onChanged(c),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// One day of the timeline: its heading, then its rows under hairlines.
class _DayCard extends StatelessWidget {
  const _DayCard({
    required this.title,
    required this.events,
    required this.onOpen,
  });

  final String title;
  final List<TimelineEvent> events;
  final ValueChanged<TimelineEvent> onOpen;

  @override
  Widget build(BuildContext context) => SurfaceCard(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        CardHeader(title: title),
        for (final e in events)
          TimelineRow(
            key: Key('timeline.event.${e.id}'),
            event: e,
            onTap: timelineRowOpens(e) ? () => onOpen(e) : null,
          ),
      ],
    ),
  );
}

/// A row: the icon in the colour of its severity, the title with what is
/// known of it under it, the time of day on the right.
class TimelineRow extends StatelessWidget {
  const TimelineRow({super.key, required this.event, this.onTap});

  final TimelineEvent event;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final cs = context.colors;
    final kind = timelineKind(event.severity);
    final tint = kind == null
        ? context.delve.textMuted
        : context.status(kind).fg;
    final content = Container(
      constraints: const BoxConstraints(minHeight: DelveTokens.touchTarget),
      padding: const EdgeInsets.symmetric(vertical: DelveTokens.space2),
      decoration: BoxDecoration(
        border: Border(top: BorderSide(color: cs.outlineVariant)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(top: 2, right: DelveTokens.space3),
            child: SymbolIcon(
              timelineIcon(event),
              size: DelveTokens.iconMd,
              filled: kind != null,
              color: tint,
            ),
          ),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  event.title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: context.text.bodyLarge!.copyWith(
                    color: kind == null ? cs.onSurface : tint,
                  ),
                ),
                if (event.subtitle case final s? when s.isNotEmpty)
                  Text(
                    s,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: context.text.labelMedium!.copyWith(
                      color: cs.onSurfaceVariant,
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(width: DelveTokens.space3),
          Padding(
            padding: const EdgeInsets.only(top: 2),
            child: Text(
              DateFormat('HH:mm').format(event.at.toLocal()),
              style: DelveText.monoSmall.copyWith(
                color: context.delve.textMuted,
              ),
            ),
          ),
          if (onTap != null)
            Padding(
              padding: const EdgeInsets.only(left: DelveTokens.space1),
              child: SymbolIcon(
                DelveIcons.chevronRight,
                size: DelveTokens.iconMd,
                color: context.delve.textMuted,
              ),
            ),
        ],
      ),
    );
    if (onTap == null) return content;
    return InkWell(onTap: onTap, child: content);
  }
}

/// Under the last day: the button for older rows, or its progress.
class _Foot extends StatelessWidget {
  const _Foot({required this.view, required this.onMore});

  final TimelineView view;
  final VoidCallback onMore;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    if (!view.more) return const SizedBox(height: DelveTokens.space2);
    return Padding(
      padding: const EdgeInsets.only(top: DelveTokens.space3),
      child: Center(
        child: view.loadingMore
            ? const SizedBox(
                width: 20,
                height: 20,
                child: CircularProgressIndicator(strokeWidth: 2),
              )
            : OutlinedButton(
                key: const Key('timeline.more'),
                onPressed: onMore,
                child: Text(l.timelineLoadOlder),
              ),
      ),
    );
  }
}

/// The packages of one transaction: a bottom sheet on the phone, a dialog
/// in the desktop layout (Esc or a click outside closes it).
Future<void> showTimelinePackages(BuildContext context, TimelineEvent event) {
  final sheet = TimelinePackagesSheet(event: event);
  if (DesktopLayout.of(context)) {
    return showDesktopDialog<void>(
      context,
      width: DelveDesktop.detailColumn,
      builder: (_) => sheet,
    );
  }
  return showDelveSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (_) => sheet,
  );
}

/// A transaction whole: what it did, the command, then every package with
/// its versions (read from the server when the sheet opens – the list has
/// only the counts), and how many warnings and `.pacnew` files it left.
/// While the packages are on their way a placeholder stands for each of
/// them (the counts say how many), so the sheet opens as tall as it stays.
class TimelinePackagesSheet extends ConsumerWidget {
  const TimelinePackagesSheet({super.key, required this.event});

  final TimelineEvent event;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    final cs = context.colors;
    final whole = ref.watch(timelineEventProvider(event.id));
    final muted = context.text.bodyMedium!.copyWith(
      color: context.delve.textMuted,
    );
    final tx = (whole.value ?? event).packages;
    final notes = [
      if (tx.warnings > 0) l.timelineWarnings(tx.warnings),
      if (tx.pacnew > 0) l.timelinePacnew(tx.pacnew),
      if (tx.hasPackages && tx.packagesTruncated) l.timelinePackagesTruncated,
    ];
    final Widget body = switch (whole) {
      AsyncData() when tx.packages.isEmpty => Padding(
        padding: const EdgeInsets.symmetric(vertical: DelveTokens.space4),
        child: Text(l.timelinePackagesNone, style: muted),
      ),
      AsyncData() => ListView.builder(
        key: const Key('timeline.packages'),
        shrinkWrap: true,
        itemCount: tx.packages.length,
        itemBuilder: (context, i) => _PackageLine(package: tx.packages[i]),
      ),
      AsyncError(:final error) => Padding(
        padding: const EdgeInsets.symmetric(vertical: DelveTokens.space4),
        child: Text(
          l.timelinePackagesFailed(apiErrorText(l, error)),
          key: const Key('timeline.packages.failed'),
          style: muted,
        ),
      ),
      // as many lines as there will be: no room is taken that is given back
      _ => SkeletonPulse(
        key: const Key('timeline.packages.loading'),
        child: ListView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          itemCount: tx.total.clamp(1, _ghostLines).toInt(),
          itemBuilder: (context, i) => _PackageGhost(wide: i.isEven),
        ),
      ),
    };
    // what is left of a difference (no package named, a failure) eases in
    return AnimatedSize(
      duration: DelveTokens.short,
      curve: DelveTokens.shortCurve,
      alignment: Alignment.topCenter,
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(context).height * 0.8,
        ),
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(
              DelveTokens.space4,
              DelveTokens.space2,
              DelveTokens.space2,
              DelveTokens.space4,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            event.title,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: context.text.titleLarge,
                          ),
                          Text(
                            clockTime(event.at, DateTime.now()),
                            style: context.text.labelMedium!.copyWith(
                              color: cs.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      key: const Key('timeline.sheet.close'),
                      tooltip: l.close,
                      onPressed: () => Navigator.of(context).pop(),
                      icon: const SymbolIcon(DelveIcons.close),
                    ),
                  ],
                ),
                Flexible(
                  child: Padding(
                    padding: const EdgeInsets.only(right: DelveTokens.space2),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        if (tx.command case final c? when c.isNotEmpty)
                          Padding(
                            padding: const EdgeInsets.only(
                              top: DelveTokens.space2,
                            ),
                            child: SelectableText(
                              c,
                              key: const Key('timeline.packages.command'),
                              style: DelveText.monoSmall.copyWith(
                                color: cs.onSurfaceVariant,
                              ),
                            ),
                          ),
                        if (notes.isNotEmpty)
                          Padding(
                            padding: const EdgeInsets.only(
                              top: DelveTokens.space2,
                            ),
                            child: Text(
                              notes.join(' · '),
                              key: const Key('timeline.packages.notes'),
                              style: muted,
                            ),
                          ),
                        const SizedBox(height: DelveTokens.space2),
                        Flexible(child: body),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// More placeholders than a screen holds are not built.
const int _ghostLines = 40;

/// A package's line before it is known: two blocks where the name and the
/// versions will be, as tall as the texts they stand for at any text size.
class _PackageGhost extends StatelessWidget {
  const _PackageGhost({required this.wide});

  /// Every other line is longer, as names are.
  final bool wide;

  @override
  Widget build(BuildContext context) {
    final cs = context.colors;
    // the text gives the line its height, the block is what shows
    Widget line(TextStyle style, double width, {required bool strong}) => Stack(
      alignment: Alignment.centerLeft,
      children: [
        ExcludeSemantics(
          child: Opacity(opacity: 0, child: Text('0', style: style)),
        ),
        // on the sheet's and on the dialog's surface alike
        Container(
          width: width,
          height: 10,
          decoration: BoxDecoration(
            color: cs.onSurface.withValues(alpha: strong ? 0.12 : 0.07),
            borderRadius: BorderRadius.circular(DelveTokens.rxs),
          ),
        ),
      ],
    );
    return Container(
      padding: const EdgeInsets.symmetric(vertical: DelveTokens.space2),
      decoration: BoxDecoration(
        border: Border(top: BorderSide(color: cs.outlineVariant)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          line(DelveText.mono, wide ? 150 : 110, strong: true),
          line(context.text.labelMedium!, wide ? 210 : 180, strong: false),
        ],
      ),
    );
  }
}

/// “linux” with “upgraded · 6.17.8 → 6.17.9” under it.
class _PackageLine extends StatelessWidget {
  const _PackageLine({required this.package});

  final TimelinePackage package;

  @override
  Widget build(BuildContext context) {
    final cs = context.colors;
    final from = package.oldVersion;
    final to = package.newVersion;
    final versions = switch ((from, to)) {
      (final String a, final String b) => '$a → $b',
      (final String a, null) => a,
      (null, final String b) => b,
      (null, null) => null,
    };
    return Container(
      padding: const EdgeInsets.symmetric(vertical: DelveTokens.space2),
      decoration: BoxDecoration(
        border: Border(top: BorderSide(color: cs.outlineVariant)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            package.name,
            style: DelveText.mono.copyWith(color: cs.onSurface),
          ),
          Text(
            [package.action, ?versions].join(' · '),
            style: context.text.labelMedium!.copyWith(
              color: cs.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }
}
