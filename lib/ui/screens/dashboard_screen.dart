import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../api/models/models.dart';
import '../../app/alerts.dart';
import '../../app/dashboard.dart';
import '../../app/inbox.dart';
import '../../app/jobs.dart';
import '../../app/layout.dart';
import '../../app/machine.dart';
import '../../app/news.dart';
import '../../app/router.dart';
import '../../app/system.dart';
import '../../app/timeline.dart';
import '../../app/watches.dart';
import '../../haptics/probe.dart';
import '../../l10n/app_localizations.dart';
import '../../sync/connection_status.dart';
import '../../sync/sync_providers.dart';
import '../../theme/delve_theme.dart';
import '../desktop/approvals_card.dart';
import '../desktop/desktop_page.dart';
import '../desktop/inbox_block.dart';
import '../format.dart';
import '../links.dart';
import '../schedule_text.dart';
import '../widgets/alerts_ui.dart';
import '../widgets/chart_paint.dart';
import '../widgets/clipboard_ui.dart';
import '../widgets/connection_ui.dart';
import '../widgets/delve_refresh.dart';
import '../widgets/hold_press.dart';
import '../widgets/jobs_ui.dart';
import '../widgets/machine_ui.dart';
import '../widgets/model_ui.dart';
import '../widgets/news_ui.dart';
import '../widgets/page_scaffolds.dart';
import '../widgets/status_ui.dart';
import '../widgets/system_ui.dart';
import '../widgets/watch_ui.dart' show openHit;
import '../widgets/water_chart.dart';

/// 12 Dashboard: connection, the clipboard's two buttons (DA1), the Lake
/// Balaton water level with its week (B2),
/// the morning brief (B4), the watches' newest hits (W3), the System card
/// (B3), the Machine card (C1) and, while something is wrong, the Alerts
/// card (C3).
class DashboardScreen extends ConsumerStatefulWidget {
  const DashboardScreen({super.key});

  @override
  ConsumerState<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends ConsumerState<DashboardScreen> {
  DateTime? _updated;
  late final PageCommandSlot _keys;

  @override
  void initState() {
    super.initState();
    _keys = ref.read(pageCommandSlotProvider);
    unawaited(_refresh(quiet: true)); // the stored cards show meanwhile
  }

  @override
  void dispose() {
    _keys.unregister(this);
    super.dispose();
  }

  /// False when it failed (the pull says so too).
  Future<bool> _refresh({bool quiet = false}) async {
    unawaited(_refreshSystem());
    unawaited(_refreshWatches());
    unawaited(_refreshNews());
    unawaited(_refreshJobs());
    unawaited(_refreshMachine());
    unawaited(_refreshAlerts());
    // the Inbox block is the desktop's (L2e)
    if (DesktopLayout.of(context)) unawaited(_refreshInbox());
    final service = ref.read(dashboardServiceProvider);
    if (service == null) return false;
    try {
      await service.refresh();
      if (mounted) setState(() => _updated = DateTime.now());
    } on Object catch (e) {
      if (quiet || !mounted) return false;
      final l = AppLocalizations.of(context);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(l.approvalsRefreshFailed(apiErrorText(l, e)))),
      );
      return false;
    }
    return true;
  }

  /// The Watches card keeps what it had when this fails.
  Future<void> _refreshWatches() async {
    try {
      await ref.read(watchesProvider.notifier).refresh();
    } on Object {
      // kept in WatchesView.error
    }
  }

  /// The News block stays hidden until the server answers (N2).
  Future<void> _refreshNews() async {
    try {
      await ref.read(newsProvider.notifier).refresh();
    } on Object {
      // kept in NewsView.error
    }
  }

  /// The running commands keep what they had when this fails.
  Future<void> _refreshJobs() async {
    try {
      await ref.read(jobsProvider.notifier).refresh();
    } on Object {
      // kept in JobsState.error
    }
  }

  /// The Machine card shows its own failure (what the server has now; a
  /// fresh reading is the Machine screen's).
  Future<void> _refreshMachine() async {
    try {
      await ref.read(machineProvider.notifier).refresh();
    } on Object {
      // kept in MachineView.error
    }
    // its last line: the newest row of the timeline (C2)
    await ref.read(timelineLatestProvider.notifier).refresh();
  }

  /// The Alerts card keeps what it had when this fails (C3).
  Future<void> _refreshAlerts() async {
    try {
      await ref.read(alertsProvider.notifier).refresh();
    } on Object {
      // kept in AlertsView.error
    }
  }

  /// The Inbox block keeps what it had when this fails.
  Future<void> _refreshInbox() async {
    try {
      await ref.read(inboxProvider.notifier).refresh();
    } on Object {
      // kept in InboxState.error
    }
  }

  /// The System card shows its own failure; no snackbar for it.
  Future<void> _refreshSystem() async {
    try {
      await ref.read(systemProvider.notifier).refresh();
    } on Object {
      // kept in SystemView.error
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final readings = ref.watch(waterReadingsProvider);
    // The brief's stream stays alive while the Dashboard is open. Only the
    // card listened to it, so a long scroll down disposed the card, and with
    // it the stream; scrolling back up rebuilt the card empty (0 dp) for a
    // frame and then at full height, and the list pushed everything under
    // it down by the brief's height - the page jumped.
    ref.listen(latestBriefProvider, (_, _) {});
    final updated = _updated;
    final water = switch (readings) {
      AsyncData(:final value) when value.isNotEmpty => WaterCard(
        readings: value,
        now: DateTime.now(),
      ),
      AsyncData() || AsyncError() => const _WaterEmpty(),
      _ => const SizedBox(height: 320),
    };
    if (DesktopLayout.of(context)) return _desktop(context, l, water);
    return TopLevelPage(
      title: l.navDashboard,
      large: true,
      actions: [
        if (updated != null)
          Padding(
            padding: const EdgeInsets.only(right: DelveTokens.space2),
            child: Text(
              l.dashUpdated(DateFormat('HH:mm').format(updated)),
              key: const Key('dashboard.updated'),
              style: context.text.bodyMedium!.copyWith(
                color: context.delve.textMuted,
              ),
            ),
          ),
      ],
      child: DelveRefresh(
        onRefresh: _refresh,
        child: ListView(
          padding: EdgeInsets.fromLTRB(
            DelveTokens.space4,
            0,
            DelveTokens.space4,
            // clear of the floating bar on the phone
            math.max(DelveTokens.space6, MediaQuery.paddingOf(context).bottom),
          ),
          // H5-0d: the lab's probes (each card)
          children: [
            const Align(
              alignment: Alignment.centerLeft,
              child: _ConnectionPill(),
            ),
            const SizedBox(height: DelveTokens.space4),
            const CostProbe(
              label: 'dash.clipboard',
              child: ClipboardQuickRow(),
            ),
            // what is wrong on the machine first; nothing while all is well
            const CostProbe(label: 'dash.alerts', child: AlertsCard()),
            CostProbe(label: 'dash.water', child: water),
            const CostProbe(label: 'dash.jobs', child: JobsCard()),
            const CostProbe(label: 'dash.brief', child: BriefCard()),
            // under the brief (the brief itself says nothing of the machine)
            const CostProbe(label: 'dash.machine', child: MachineCard()),
            const CostProbe(label: 'dash.news', child: NewsCard()),
            const CostProbe(label: 'dash.watches', child: WatchesCard()),
            const SizedBox(height: DelveTokens.space3),
            const CostProbe(label: 'dash.system', child: SystemCard()),
          ],
        ),
      ),
    );
  }

  /// The desktop's Dashboard (design 27W-4a): the 66 px header with the
  /// date, “Needs approval” over the cards, the cards in 1 – 4 columns in a
  /// page of at most 1840 – Machine and what runs under the Morning brief,
  /// the Inbox block under News, the Watches last there. Ctrl+R
  /// and the header's button refresh it; no pull-to-refresh, no connection
  /// pill (the status bar has it).
  Widget _desktop(BuildContext context, AppLocalizations l, Widget water) {
    _keys.register(this, PageCommands(refresh: () => unawaited(_refresh())));
    final cs = context.colors;
    final muted = context.delve.textMuted;
    final updated = _updated;
    const brief = BriefCard();
    // under the brief; nothing with a server that has no such view
    const machine = MachineCard();
    // under Machine; nothing while no command runs
    const jobs = JobsCard();
    const news = NewsCard();
    // under News; nothing with a server that has no Inbox
    const inbox = InboxBlock();
    const watches = WatchesCard();
    const system = SystemCard();
    final List<List<Widget>> columns = switch (dashboardColumns(
      MediaQuery.sizeOf(context).width,
    )) {
      1 => [
        [water, brief, machine, jobs, news, inbox, watches, system],
      ],
      2 => [
        [water, system],
        [brief, machine, jobs, news, inbox, watches],
      ],
      3 => [
        [water, system],
        [brief, machine, jobs],
        [news, inbox, watches],
      ],
      _ => [
        [water],
        [brief, machine, jobs],
        [news, inbox, watches],
        [system],
      ],
    };
    return Material(
      color: cs.surface,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            key: const Key('dashboard.header'),
            height: DelveDesktop.pageHeader,
            child: Padding(
              padding: const EdgeInsets.only(
                left: DelveDesktop.contentGutter,
                right: 10,
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Expanded(
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.baseline,
                      textBaseline: TextBaseline.alphabetic,
                      children: [
                        Semantics(
                          header: true,
                          child: Text(
                            l.navDashboard,
                            style: DelveDesktopText.pageTitle.copyWith(
                              color: cs.onSurface,
                            ),
                          ),
                        ),
                        const SizedBox(width: DelveTokens.space3),
                        Flexible(
                          child: Text(
                            DateFormat('EEEE d MMMM').format(DateTime.now()),
                            key: const Key('dashboard.date'),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: context.text.bodyMedium!.copyWith(
                              color: muted,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (updated != null)
                    Padding(
                      padding: const EdgeInsets.only(right: DelveTokens.space2),
                      child: Text(
                        l.dashUpdated(DateFormat('HH:mm').format(updated)),
                        key: const Key('dashboard.updated'),
                        style: context.text.bodySmall!.copyWith(color: muted),
                      ),
                    ),
                  DesktopRefreshButton(
                    buttonKey: const Key('dashboard.refresh'),
                    onPressed: () => unawaited(_refresh()),
                  ),
                ],
              ),
            ),
          ),
          Expanded(
            child: DesktopPageBody(
              top: 0,
              children: [
                const ClipboardQuickRow(),
                const NeedsApprovalCard(),
                // across the page like Needs approval; nothing while all is
                // well (C3)
                const AlertsCard(),
                DesktopColumns(columns: columns, selfSpaced: true),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// "Connected · tailnet" with a status dot, else the connection state's word.
class _ConnectionPill extends ConsumerWidget {
  const _ConnectionPill();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    final status =
        ref.watch(connectionStatusProvider).value ?? ConnectionStatus.initial;
    final view = ConnectionView.of(l, status);
    final c = context.status(view.kind);
    return Semantics(
      label: view.text,
      excludeSemantics: true,
      child: Container(
        height: DelveTokens.chip,
        padding: const EdgeInsets.symmetric(horizontal: DelveTokens.space3),
        decoration: BoxDecoration(
          color: context.colors.surfaceContainer,
          borderRadius: BorderRadius.circular(DelveTokens.chip / 2),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 8,
              height: 8,
              decoration: BoxDecoration(color: c.fg, shape: BoxShape.circle),
            ),
            const SizedBox(width: DelveTokens.space2),
            Flexible(
              child: Text(
                status.isLive ? l.dashConnected : view.chip,
                style: context.text.labelLarge,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Surface-1 card frame of the dashboard (radius 16).
class _DashCard extends StatelessWidget {
  const _DashCard({required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) => dashSpaced(
    context,
    Container(
      padding: cardPaddingOf(context),
      decoration: BoxDecoration(
        color: context.colors.surfaceContainerLow,
        borderRadius: BorderRadius.circular(cardRadiusOf(context)),
      ),
      child: child,
    ),
  );
}

/// "Lake Balaton water level": the latest reading (station and lake average),
/// the change against yesterday, and the week's chart.
class WaterCard extends StatelessWidget {
  const WaterCard({super.key, required this.readings, required this.now});

  /// Oldest first; the last one is shown.
  final List<WaterReading> readings;
  final DateTime now;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final last = readings.last;
    final local = last.cardTs.toLocal();
    final n = now.toLocal();
    final sameDay =
        local.year == n.year && local.month == n.month && local.day == n.day;
    final when = sameDay
        ? l.dashToday(DateFormat('HH:mm').format(local))
        : clockTime(last.cardTs, now);
    final trend = last.trendCm;
    final secondary = context.text.bodyMedium!.copyWith(
      color: context.colors.onSurfaceVariant,
    );

    Widget big(String label, double value) => Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: secondary, overflow: TextOverflow.ellipsis),
        Text.rich(
          TextSpan(
            children: [
              TextSpan(
                text: '${value.round()}',
                style: context.text.displaySmall,
              ),
              TextSpan(
                text: ' ${l.dashCm}',
                style: context.text.titleMedium!.copyWith(
                  color: context.colors.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
      ],
    );

    return _DashCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Text(l.dashWaterTitle, style: context.text.titleLarge),
              ),
              const SizedBox(width: DelveTokens.space2),
              Text(
                when,
                key: const Key('water.time'),
                style: context.text.bodyMedium!.copyWith(
                  color: context.delve.textMuted,
                ),
              ),
            ],
          ),
          const SizedBox(height: DelveTokens.space3),
          Row(
            // The readings keep their width and the trend ends on the right
            // edge: the unused share of the loose readings block goes between
            // them, not after the trend.
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Flexible(
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Flexible(child: big(last.station, last.levelCm)),
                    if (last.lakeAvgCm case final avg?) ...[
                      const SizedBox(width: DelveTokens.space6),
                      Flexible(child: big(l.dashLakeAverage, avg)),
                    ],
                  ],
                ),
              ),
              if (trend != null) ...[
                const SizedBox(width: DelveTokens.space3),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Text(
                        l.dashVsYesterday,
                        style: secondary,
                        textAlign: TextAlign.end,
                      ),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.end,
                        children: [
                          SymbolIcon(
                            trend < 0
                                ? DelveIcons.arrowDown
                                : trend > 0
                                ? DelveIcons.arrowUp
                                : DelveIcons.arrowFlat,
                            size: DelveTokens.iconMd,
                          ),
                          const SizedBox(width: DelveTokens.space1),
                          Flexible(
                            child: Text(
                              '${signedCm(trend)} ${l.dashCm}',
                              key: const Key('water.trend'),
                              style: context.text.titleMedium,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ],
          ),
          const SizedBox(height: DelveTokens.space4),
          WaterChart(days: waterDays(readings, now)),
          const SizedBox(height: DelveTokens.space2),
          Wrap(
            spacing: DelveTokens.space4,
            children: [
              ChartLegend(
                label: last.station,
                color: context.delve.signal,
                dashed: false,
                markKey: const Key('water.legend.solid'),
              ),
              if (last.lakeAvgCm != null)
                ChartLegend(
                  label: l.dashLakeAverage,
                  color: context.colors.onSurfaceVariant,
                  dashed: true,
                  markKey: const Key('water.legend.dashed'),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _WaterEmpty extends StatelessWidget {
  const _WaterEmpty();

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    return _DashCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(l.dashWaterTitle, style: context.text.titleLarge),
          const SizedBox(height: DelveTokens.space3),
          StatusBanner(
            kind: StatusKind.info,
            icon: DelveIcons.water,
            text: l.dashWaterEmpty,
          ),
        ],
      ),
    );
  }
}

/// System (design 12, 25a): Hermes and llama-server with their state, the
/// Model row that changes the loaded model, the GPUs (without power), and
/// the stop/start button with the same dialog as 13b. A model switch shows
/// here as on the System screen, in short (25e2); a failed one as one line
/// that leads there.
class SystemCard extends ConsumerWidget {
  const SystemCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final card = _card(context, ref);
    // nothing to show yet: no gap above it in the desktop's columns
    return card is SizedBox ? card : dashSpaced(context, card);
  }

  Widget _card(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    final view = ref.watch(systemProvider);
    final info = view.info;
    if (info == null) {
      final error = view.error;
      if (error == null) return const SizedBox.shrink();
      return SurfaceCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            CardHeader(title: l.systemTitle),
            StatusBanner(
              kind: StatusKind.warn,
              icon: DelveIcons.syncProblem,
              text: l.systemLoadFailed(apiErrorText(l, error)),
            ),
          ],
        ),
      );
    }
    final gpus = info.gpus;
    final ll = info.llama;
    final muted = DelveText.mono.copyWith(color: context.delve.textMuted);
    // the version or model, then the state last in the row
    Widget pair(String? text, Widget status) => Wrap(
      alignment: WrapAlignment.end,
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: DelveTokens.space3,
      children: [
        if (text != null) Text(text, style: muted),
        status,
      ],
    );
    return SurfaceCard(
      key: const Key('dashboard.system'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          CardHeader(
            title: l.systemTitle,
            note: gpus == null ? null : l.systemGpuCount(gpus.length),
          ),
          InfoRow(
            label: l.systemHermesShort,
            trailing: pair(
              info.hermes.version == null ? null : 'v${info.hermes.version}',
              hermesStatus(l, info.hermes.status),
            ),
          ),
          if (ll.models == null)
            // an older helper on the desktop: the model beside the state
            InfoRow(
              label: l.systemLlama,
              trailing: pair(ll.model, llamaStatus(l, ll.status)),
            )
          else ...[
            InfoRow(
              label: l.systemLlama,
              trailing: ll.switching
                  ? const SwitchingWord()
                  : pair(
                      ll.since == null
                          ? null
                          : l.systemSince(clockTime(ll.since!, DateTime.now())),
                      llamaStatus(l, ll.status),
                    ),
            ),
            if (ll.switching) SwitchingBlock(info: info),
            ModelRow(
              // H4: its motion outlives the lines that come and go
              // around it (a switch's block above, its failure below)
              key: const ValueKey('system.modelRow'),
              info: info,
            ),
          ],
          for (final g in gpus ?? const <GpuInfo>[])
            GpuRow(gpu: g, showPower: false),
          if (ll.switchState case final sw?)
            if (sw.state != 'switching')
              SwitchFailedLine(
                info: info,
                onTap: () => context.open(Routes.system),
              )
            else if (info.queue.queued > 0)
              SwitchLine(
                key: const Key('dashboard.switch.queue'),
                icon: DelveIcons.scheduleSend,
                color: context.colors.onSurfaceVariant,
                text: l.modelQueueWaits(info.queue.queued),
              ),
          if (info.llama.intent == 'stopped') ...[
            const SizedBox(height: DelveTokens.space2),
            StatusBanner(
              kind: StatusKind.info,
              icon: DelveIcons.hourglass,
              text: l.systemHeldQueue(info.queue.queued),
            ),
          ],
          const SizedBox(height: DelveTokens.space3),
          LlamaButton(info: info),
        ],
      ),
    );
  }
}

/// “2 active alerts · GPU 1 is at 91 °C, / is 93.9 % full” – the first
/// two by name, the rest as “+1”.
String briefAlertsText(AppLocalizations l, BriefAlerts alerts) {
  final named = alerts.items.take(2).map((a) => a.title).toList();
  final rest = alerts.firing - named.length;
  return [
    l.briefActiveAlerts(alerts.firing),
    if (named.isNotEmpty)
      [...named, if (rest > 0) l.briefAlertsMore(rest)].join(', '),
  ].join(' · ');
}

/// Morning brief (design 12): uptime, package updates and the cron
/// incidents nobody acknowledged in a recessed row, then llama-server and
/// the last boot, and what was wrong: the alerts firing when it was written
/// (C3: “2 active alerts · GPU 1 is at 91 °C, / is 93.9 % full, +1” in the
/// colour of the worst), or without any the first incident. Written by the
/// backend each morning; nothing shows before the first one.
class BriefCard extends ConsumerWidget {
  const BriefCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final reading = ref.watch(latestBriefProvider).value;
    if (reading == null) return const SizedBox.shrink();
    final l = AppLocalizations.of(context);
    final b = reading.brief;
    final now = DateTime.now();
    final open = b.openIncidents;
    final booted = b.bootedAt;
    final firstIncident = b.incidents.isEmpty ? null : b.incidents.first;
    // the alerts speak for the incidents too (an open one is an alert)
    final alerts = switch (b.alerts) {
      final a? when a.firing > 0 => a,
      _ => null,
    };
    return Padding(
      padding: EdgeInsets.only(
        top: DashSpacing.maybeOf(context) ?? DelveTokens.space3,
      ),
      child: SurfaceCard(
        key: const Key('dashboard.brief'),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            CardHeader(
              title: l.dashBriefTitle,
              note: switch (b.lateByS) {
                // written after the desktop was switched on (N74)
                final s? when s > 0 => l.dashBriefLate(
                  clockTime(reading.card.ts, now),
                  uptimeText(Duration(seconds: s)),
                ),
                _ => clockTime(reading.card.ts, now),
              },
            ),
            _BriefTiles(
              uptime: b.uptimeS == null
                  ? null
                  : uptimeText(Duration(seconds: b.uptimeS!)),
              updates: b.updatesCount,
              incidents: open,
            ),
            const SizedBox(height: DelveTokens.space2),
            if (b.llamaState case final state?)
              InfoRow(label: l.systemLlama, trailing: llamaStatus(l, state)),
            if (booted != null)
              InfoRow(
                label: l.dashBriefLastBoot,
                value: DateFormat('EEE d MMM HH:mm').format(booted.toLocal()),
              ),
            if (alerts != null) ...[
              const SizedBox(height: DelveTokens.space2),
              StatusBanner(
                key: const Key('brief.alerts'),
                kind: alerts.items.any((a) => a.severity == 'alert')
                    ? StatusKind.alert
                    : StatusKind.warn,
                icon: DelveIcons.warning,
                text: briefAlertsText(l, alerts),
              ),
            ] else if (firstIncident != null) ...[
              const SizedBox(height: DelveTokens.space2),
              StatusBanner(
                key: const Key('brief.incident'),
                kind: StatusKind.warn,
                icon: DelveIcons.warning,
                text: [
                  firstIncident.job ?? firstIncident.id,
                  ?firstIncident.error,
                ].join(' · '),
              ),
            ],
            if (b.missing.isNotEmpty) ...[
              const SizedBox(height: DelveTokens.space2),
              Text(
                l.dashBriefMissing(b.missing.join(', ')),
                key: const Key('brief.missing'),
                style: context.text.bodyMedium!.copyWith(
                  color: context.delve.textMuted,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// The three figures of the brief side by side in a recessed well.
class _BriefTiles extends StatelessWidget {
  const _BriefTiles({this.uptime, this.updates, this.incidents});
  final String? uptime;
  final int? updates;
  final int? incidents;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final divider = VerticalDivider(
      width: DelveTokens.space4,
      thickness: DelveTokens.hairline,
      color: context.colors.outlineVariant,
    );
    final inc = incidents;
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: DelveTokens.space4,
        vertical: DelveTokens.space3,
      ),
      decoration: BoxDecoration(
        color: context.colors.surfaceContainerLowest,
        borderRadius: BorderRadius.circular(DelveTokens.rmd),
      ),
      child: IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(
              child: _Tile(
                key: const Key('brief.uptime'),
                label: l.dashBriefUptime,
                value: uptime ?? '—',
              ),
            ),
            divider,
            Expanded(
              child: _Tile(
                key: const Key('brief.updates'),
                label: l.dashBriefUpdates,
                value: updates?.toString() ?? '—',
              ),
            ),
            divider,
            Expanded(
              child: _Tile(
                key: const Key('brief.incidents'),
                label: l.dashBriefIncidents,
                value: inc?.toString() ?? '—',
                status: inc == null
                    ? null
                    : inc == 0
                    ? StatusKind.ok
                    : StatusKind.warn,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Tile extends StatelessWidget {
  const _Tile({
    super.key,
    required this.label,
    required this.value,
    this.status,
  });
  final String label;
  final String value;
  final StatusKind? status;

  @override
  Widget build(BuildContext context) {
    final kind = status;
    final c = kind == null ? null : context.status(kind);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: context.text.bodyMedium!.copyWith(
            color: context.colors.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: DelveTokens.space1),
        Row(
          children: [
            Flexible(
              child: Text(
                value,
                style: context.text.titleLarge!.copyWith(
                  color: kind == StatusKind.warn ? c!.fg : null,
                ),
              ),
            ),
            if (c != null) ...[
              const SizedBox(width: DelveTokens.space2),
              SymbolIcon(
                kind == StatusKind.ok ? DelveIcons.ok : DelveIcons.warning,
                size: DelveTokens.iconMd,
                filled: true,
                color: c.fg,
              ),
            ],
          ],
        ),
      ],
    );
  }
}

/// Watches (design 21d), between the brief and System, when at least one
/// watch exists: how many are active and the newest hits with Open link, or
/// "No hits yet" and the next check. The header opens the list.
class WatchesCard extends ConsumerWidget {
  const WatchesCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final view = ref.watch(watchesProvider);
    final items = view.items;
    if (items == null || items.isEmpty) return const SizedBox.shrink();
    final l = AppLocalizations.of(context);
    final now = DateTime.now();
    final recent = view.recent ?? const <RecentHit>[];
    final muted = context.delve.textMuted;
    final next = [
      for (final w in items)
        if (!w.paused) ?w.nextRunAt,
    ]..sort();
    return Padding(
      padding: EdgeInsets.only(
        top: DashSpacing.maybeOf(context) ?? DelveTokens.space3,
      ),
      child: Container(
        key: const Key('dashboard.watches'),
        padding: const EdgeInsets.fromLTRB(
          DelveTokens.space4,
          DelveTokens.space3,
          DelveTokens.space4,
          DelveTokens.space1,
        ),
        decoration: BoxDecoration(
          color: context.colors.surfaceContainerLow,
          borderRadius: BorderRadius.circular(cardRadiusOf(context)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            InkWell(
              key: const Key('dashboard.watches.open'),
              onTap: () => context.open(Routes.watches),
              child: ConstrainedBox(
                constraints: const BoxConstraints(
                  minHeight: DelveTokens.touchTarget,
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        l.dashWatchesTitle,
                        style: context.text.titleMedium,
                      ),
                    ),
                    Text(
                      l.dashWatchesActive(view.active),
                      style: context.text.labelMedium!.copyWith(color: muted),
                    ),
                    const SizedBox(width: DelveTokens.space1),
                    SymbolIcon(DelveIcons.chevronRight, size: 22, color: muted),
                  ],
                ),
              ),
            ),
            if (recent.isEmpty)
              Padding(
                key: const Key('dashboard.watches.empty'),
                padding: const EdgeInsets.only(bottom: DelveTokens.space3),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(l.watchNoHitsYet, style: context.text.bodyMedium),
                    if (next.isNotEmpty)
                      Text(
                        l.dashWatchesNext(aheadText(l, next.first, now)),
                        style: context.text.bodySmall!.copyWith(color: muted),
                      ),
                  ],
                ),
              )
            else
              for (final r in recent) _RecentHitLine(hit: r, now: now),
          ],
        ),
      ),
    );
  }
}

/// One hit on the Dashboard card: title, "price · watch" (or the marker
/// word), time, Open link.
class _RecentHitLine extends ConsumerWidget {
  const _RecentHitLine({required this.hit, required this.now});

  final RecentHit hit;
  final DateTime now;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    final i = hit.item;
    final secondary = context.colors.onSurfaceVariant;
    final meta = context.text.labelMedium!.copyWith(color: secondary);
    final (word, color) = i.reserved
        ? (l.watchItemOnHold, context.delve.warnFg)
        : i.availableAgain
        ? (l.watchItemAvailable, context.delve.okFg)
        : (hit.watchName, secondary);
    // H4: held, the link is copied (charge, then copy)
    return HoldToCopy(
      url: i.url,
      child: InkWell(
        key: Key('dashboard.watches.hit.${i.id}'),
        onTap: () => openHit(context, ref, i),
        onLongPress: () => copyLink(context, i.url),
        child: Container(
          constraints: const BoxConstraints(minHeight: 56),
          decoration: BoxDecoration(
            border: Border(
              top: BorderSide(color: context.colors.outlineVariant),
            ),
          ),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      i.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: context.text.bodyMedium,
                    ),
                    Text.rich(
                      TextSpan(
                        children: [
                          if (i.price case final p? when p.isNotEmpty)
                            TextSpan(text: '$p · '),
                          TextSpan(
                            text: word,
                            style: TextStyle(color: color),
                          ),
                        ],
                      ),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: meta,
                    ),
                  ],
                ),
              ),
              const SizedBox(width: DelveTokens.space2),
              Text(
                listTime(i.seenAt, now),
                style: context.text.labelMedium!.copyWith(
                  color: context.delve.textMuted,
                ),
              ),
              IconButton(
                tooltip: l.watchOpenLink,
                onPressed: () => openHit(context, ref, i),
                icon: SymbolIcon(
                  DelveIcons.openLink,
                  size: DelveTokens.iconMd,
                  color: secondary,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
