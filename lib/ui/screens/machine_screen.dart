import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../api/api_error.dart';
import '../../api/models/models.dart';
import '../../app/alerts.dart';
import '../../app/layout.dart';
import '../../app/machine.dart';
import '../../app/timeline.dart';
import '../../haptics/haptics.dart';
import '../../l10n/app_localizations.dart';
import '../../theme/delve_theme.dart';
import '../desktop/desktop_page.dart';
import '../desktop/layers.dart';
import '../format.dart';
import '../widgets/alerts_ui.dart';
import '../widgets/delve_refresh.dart';
import '../widgets/delve_sheet.dart';
import '../widgets/machine_ui.dart';
import '../widgets/page_scaffolds.dart';
import '../widgets/status_ui.dart';
import '../widgets/system_ui.dart';

/// Machine (C1): the desktop's own state – Services (the failed units and
/// the watched ones of the system and the two user managers), Disks (the
/// mounted file systems and every drive with its SMART summary) and Errors
/// (a day of the journal by source), and over them the alerts firing now
/// (C3, with a server that has them). A unit's row opens the last lines of
/// its journal. Opened from the Dashboard's Machine card and from More;
/// pulling down (the header's button on the desktop) makes the server ask
/// the desktop again. The summary's last line is the way to the Timeline
/// (C2) with a server that has it.
class MachineScreen extends ConsumerStatefulWidget {
  const MachineScreen({super.key});

  @override
  ConsumerState<MachineScreen> createState() => _MachineScreenState();
}

class _MachineScreenState extends ConsumerState<MachineScreen> {
  late final PageCommandSlot _keys;

  @override
  void initState() {
    super.initState();
    _keys = ref.read(pageCommandSlotProvider);
    // what the server has now; a fresh reading only when asked for
    unawaited(_refresh(quiet: true, fresh: false));
  }

  @override
  void dispose() {
    _keys.unregister(this);
    super.dispose();
  }

  /// False when it failed (the pull says so too).
  Future<bool> _refresh({bool quiet = false, bool fresh = true}) async {
    try {
      await ref.read(machineProvider.notifier).refresh(fresh: fresh);
      // the summary's last line: the newest row of the timeline (C2), which
      // read itself when the screen opened
      if (fresh) {
        unawaited(ref.read(timelineLatestProvider.notifier).refresh());
        if (ref.read(alertsSupportedProvider)) {
          unawaited(
            ref.read(alertsProvider.notifier).refresh().catchError((_) {}),
          );
        }
      }
    } on Object catch (e) {
      if (quiet || !mounted) return false;
      final l = AppLocalizations.of(context);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(l.machineLoadFailed(apiErrorText(l, e)))),
      );
      return false;
    } finally {
      // the errors' list after the view: a fresh view read the journal too
      if (mounted && fresh) ref.invalidate(machineErrorsProvider);
    }
    return true;
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final view = ref.watch(machineProvider);
    final machine = view.machine;
    final error = view.error;
    final desktop = DesktopLayout.of(context);
    if (desktop) {
      _keys.register(this, PageCommands(refresh: () => unawaited(_refresh())));
    }
    final Widget body = switch (machine) {
      null when error != null => Padding(
        padding: const EdgeInsets.all(DelveTokens.space4),
        child: Align(
          alignment: Alignment.topCenter,
          child: StatusBanner(
            kind: StatusKind.alert,
            icon: DelveIcons.error,
            text: l.machineLoadFailed(apiErrorText(l, error)),
            actionLabel: l.retry,
            onAction: _refresh,
          ),
        ),
      ),
      null when !ref.watch(machineSupportedProvider) => Padding(
        padding: const EdgeInsets.all(DelveTokens.space4),
        child: Align(
          alignment: Alignment.topCenter,
          child: StatusBanner(
            kind: StatusKind.info,
            icon: DelveIcons.updateServer,
            text: l.machineNotAvailable,
          ),
        ),
      ),
      null => const Center(child: CircularProgressIndicator()),
      final Machine data when desktop => _desktopBody(context, data),
      final Machine data => DelveRefresh(
        onRefresh: _refresh,
        child: ListView(
          key: const Key('machine.list'),
          padding: const EdgeInsets.fromLTRB(
            DelveTokens.space4,
            DelveTokens.space2,
            DelveTokens.space4,
            DelveTokens.space6,
          ),
          children: [
            _Summary(machine: data),
            // what fires now; nothing while all is well (C3)
            const ActiveAlertsCard(),
            const SizedBox(height: DelveTokens.space3),
            ServicesCard(units: data.units),
            const SizedBox(height: DelveTokens.space3),
            DisksCard(disks: data.disks),
            const SizedBox(height: DelveTokens.space3),
            ErrorsCard(machine: data),
          ],
        ),
      ),
    };
    if (desktop) {
      return DesktopPage(
        title: l.moreMachine,
        actions: [
          DesktopRefreshButton(
            buttonKey: const Key('machine.refresh'),
            onPressed: () => unawaited(_refresh()),
          ),
        ],
        child: body,
      );
    }
    return SubPage(
      title: l.moreMachine,
      actions: [
        IconButton(
          key: const Key('machine.refresh'),
          tooltip: l.retry,
          onPressed: _refresh,
          icon: const SymbolIcon(DelveIcons.refresh),
        ),
      ],
      child: body,
    );
  }

  /// The desktop's page: Services and Errors beside Disks from 1100 wide,
  /// one column of at most 680 below.
  Widget _desktopBody(BuildContext context, Machine data) {
    final two =
        MediaQuery.sizeOf(context).width >=
        DelveDesktop.dashboardTwoColumnsBelow;
    final summary = _Summary(machine: data);
    final services = ServicesCard(units: data.units);
    final disks = DisksCard(disks: data.disks);
    final errors = ErrorsCard(machine: data);
    return DesktopPageBody(
      maxWidth: two
          ? DelveDesktop.dashboardMaxWidth
          : DelveDesktop.detailColumn,
      children: [
        // across the page, like the Dashboard's Alerts card (C3)
        const ActiveAlertsCard(),
        DesktopColumns(
          columns: two
              ? [
                  [summary, services, errors],
                  [disks],
                ]
              : [
                  [summary, services, disks, errors],
                ],
        ),
      ],
    );
  }
}

/// The machine's verdict in a line: “Machine · warning”, when it was read,
/// and – when there are any – the disks that need attention without being
/// in use. Its footer is the Timeline's row (C2, only with a server that
/// has the timeline): what happened last, and a press opens the Timeline.
class _Summary extends ConsumerWidget {
  const _Summary({required this.machine});

  final Machine machine;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    final at = machine.checkedAt;
    final unused = machine.disks.unusedAttention;
    return FootedCard(
      key: const Key('machine.summary'),
      footer: ref.watch(timelineSupportedProvider)
          ? const MachineTimelineRow(name: 'machine.timeline')
          : null,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          InfoRow(
            label: at == null
                ? l.moreMachine
                : l.systemChecked(clockTime(at, DateTime.now())),
            trailing: machineStatus(
              l,
              machine.state,
              key: const Key('machine.state'),
            ),
          ),
          if (unused > 0)
            Text(
              l.machineUnusedAttention(unused),
              key: const Key('machine.unused'),
              style: context.text.bodyMedium!.copyWith(
                color: context.colors.onSurfaceVariant,
              ),
            ),
        ],
      ),
    );
  }
}

/// A small heading inside a card (a scope, “File systems”, “Drives”).
class _SubHead extends StatelessWidget {
  const _SubHead(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(
      top: DelveTokens.space3,
      bottom: DelveTokens.space1,
    ),
    child: Text(
      text,
      style: context.text.labelMedium!.copyWith(color: context.delve.textMuted),
    ),
  );
}

/// One line of a card under a hairline: the title (mono for a name), what
/// is known of it under it, the state on the right. With [onTap] it opens
/// something.
class _Line extends StatelessWidget {
  const _Line({
    super.key,
    required this.title,
    this.sub,
    this.trailing,
    this.below,
    this.onTap,
  });

  final String title;
  final String? sub;
  final Widget? trailing;

  /// Under the two text lines, across the whole width (a bar, reasons).
  final Widget? below;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final cs = context.colors;
    final content = Container(
      constraints: const BoxConstraints(minHeight: DelveTokens.touchTarget),
      padding: const EdgeInsets.symmetric(vertical: DelveTokens.space2),
      decoration: BoxDecoration(
        border: Border(top: BorderSide(color: cs.outlineVariant)),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: DelveText.mono.copyWith(color: cs.onSurface),
                    ),
                    if (sub case final s? when s.isNotEmpty)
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
              if (trailing case final t?) ...[
                const SizedBox(width: DelveTokens.space3),
                t,
              ],
            ],
          ),
          ?below,
        ],
      ),
    );
    if (onTap == null) return content;
    return InkWell(onTap: onTap, child: content);
  }
}

/// The reasons of a file system or a disk, one under the other, in the
/// colour of its verdict.
class _Reasons extends StatelessWidget {
  const _Reasons({required this.reasons, required this.state});

  final List<String> reasons;
  final MachineState state;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final fg = context.status(machineKind(state)).fg;
    return Padding(
      padding: const EdgeInsets.only(top: DelveTokens.space1),
      child: Text(
        [for (final r in reasons) machineReason(l, r)].join(' · '),
        style: context.text.bodyMedium!.copyWith(color: fg),
      ),
    );
  }
}

String _scopeName(AppLocalizations l, String scope) => switch (scope) {
  'system' => l.machineScopeSystem,
  'operator' => l.machineScopeOperator,
  'agent' => l.machineScopeAgent,
  _ => scope,
};

/// Services: per systemd manager the failed units nobody watches, then the
/// watched ones with systemd's word for their state, since when, and how
/// often they restarted in this boot. Every row opens the unit's log.
class ServicesCard extends StatelessWidget {
  const ServicesCard({super.key, required this.units});

  final MachineUnits units;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final now = DateTime.now();
    final at = units.checkedAt;
    final scopes = [
      for (final s in units.scopes)
        if (s.error != null || s.failed.isNotEmpty || s.watched.isNotEmpty) s,
    ];
    return SurfaceCard(
      key: const Key('machine.services'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          CardHeader(
            title: l.machineServices,
            note: at == null ? null : l.systemChecked(clockTime(at, now)),
          ),
          if (units.error case final e?)
            StatusBanner(
              kind: StatusKind.info,
              icon: DelveIcons.info,
              text: machinePartError(l, e),
            )
          else if (scopes.isEmpty)
            Text(
              l.machineNoUnits,
              style: context.text.bodyMedium!.copyWith(
                color: context.delve.textMuted,
              ),
            ),
          for (final s in scopes) ...[
            _SubHead(_scopeName(l, s.scope)),
            if (s.error case final e?)
              Text(
                l.machineScopeNoAnswer(machinePartError(l, e)),
                style: context.text.bodyMedium!.copyWith(
                  color: context.delve.textMuted,
                ),
              ),
            for (final f in s.unwatchedFailed)
              _Line(
                key: Key('machine.unit.${s.scope}.${f.unit}'),
                title: f.unit,
                sub: f.description,
                trailing: StatusText(
                  kind: StatusKind.warn,
                  label: l.machineFailedWord,
                ),
                onTap: () =>
                    showMachineLog(context, scope: s.scope, unit: f.unit),
              ),
            for (final u in s.watched)
              _Line(
                key: Key('machine.unit.${s.scope}.${u.unit}'),
                title: u.unit,
                sub: [
                  if (u.since case final since?)
                    l.systemSince(clockTime(since, now)),
                  if (u.restarts case final n? when n > 0) l.machineRestarts(n),
                ].join(' · '),
                trailing: StatusText(kind: machineKind(u.state), label: u.word),
                onTap: () =>
                    showMachineLog(context, scope: s.scope, unit: u.unit),
              ),
          ],
        ],
      ),
    );
  }
}

/// Disks: the mounted file systems with their fill (btrfs with its own
/// figures), then every drive – in use or not – with its verdict and why.
/// A drive's row opens its SMART summary.
class DisksCard extends StatelessWidget {
  const DisksCard({super.key, required this.disks});

  final MachineDisks disks;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final now = DateTime.now();
    final smartAt = disks.smartAt;
    return SurfaceCard(
      key: const Key('machine.disks'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          CardHeader(
            title: l.machineDisks,
            note: smartAt == null
                ? null
                : l.machineSmartRead(clockTime(smartAt, now)),
          ),
          if (disks.error case final e?)
            StatusBanner(
              kind: StatusKind.info,
              icon: DelveIcons.info,
              text: machinePartError(l, e),
            ),
          if (disks.filesystems.isNotEmpty) _SubHead(l.machineFilesystems),
          for (final f in disks.filesystems) _FilesystemLine(fs: f),
          if (disks.disks.isNotEmpty) _SubHead(l.machineDrives),
          for (final d in disks.disks) _DiskLine(disk: d),
        ],
      ),
    );
  }
}

class _FilesystemLine extends StatelessWidget {
  const _FilesystemLine({required this.fs});

  final MachineFilesystem fs;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final cs = context.colors;
    final meta = context.text.labelMedium!.copyWith(color: cs.onSurfaceVariant);
    final pct = fs.usedPct;
    final used = fs.usedBytes;
    final size = fs.sizeBytes;
    final avail = fs.availBytes;
    final also = [
      for (final m in fs.mounts)
        if (m != fs.mount) m,
    ];
    final bt = fs.btrfs;
    final barColor = switch (fs.state) {
      MachineState.warn ||
      MachineState.alert => context.status(machineKind(fs.state)).fg,
      _ => context.delve.signal,
    };
    String pair(double? a, double? b) => a == null || b == null
        ? '—'
        : l.machineFsUsed(diskSize(a), diskSize(b));
    return _Line(
      key: Key('machine.fs.${fs.mount}'),
      title: fs.mount ?? fs.source ?? '',
      sub: [
        ?fs.fstype,
        if (used != null && size != null)
          l.machineFsUsed(diskSize(used), diskSize(size)),
        if (avail != null) l.machineFsFree(diskSize(avail)),
      ].join(' · '),
      trailing: pct == null
          ? machineStatus(l, fs.state)
          : StatusText(kind: machineKind(fs.state), label: '${pctText(pct)} %'),
      below: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (pct != null) ...[
            const SizedBox(height: DelveTokens.space2),
            ClipRRect(
              borderRadius: BorderRadius.circular(2),
              child: LinearProgressIndicator(
                value: (pct / 100).clamp(0.0, 1.0),
                minHeight: 4,
                color: barColor,
                backgroundColor: cs.surfaceContainerHighest,
              ),
            ),
          ],
          if (fs.reasons.isNotEmpty)
            _Reasons(reasons: fs.reasons, state: fs.state),
          if (also.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: DelveTokens.space1),
              child: Text(l.machineFsAlso(also.join(', ')), style: meta),
            ),
          if (bt != null)
            Padding(
              padding: const EdgeInsets.only(top: DelveTokens.space1),
              child: Text(
                [
                  '${l.machineBtrfsData} ${pair(bt.dataUsed, bt.dataTotal)}',
                  '${l.machineBtrfsMetadata} '
                      '${pair(bt.metadataUsed, bt.metadataTotal)}',
                  if (bt.unallocatedBytes case final u?)
                    '${l.machineBtrfsUnallocated} ${diskSize(u)}',
                  if (bt.errors case final n? when n > 0)
                    '${l.machineBtrfsErrors} $n',
                ].join(' · '),
                key: Key('machine.fs.${fs.mount}.btrfs'),
                style: meta,
              ),
            ),
        ],
      ),
    );
  }
}

/// “1.0 TB · NVMe · 41 °C · in use” for a drive.
String _diskFacts(AppLocalizations l, MachineDisk d) {
  final smart = d.smart;
  final kind = switch (d.transport) {
    'nvme' => 'NVMe',
    final String t when d.rotational == true => '${t.toUpperCase()} HDD',
    final String t when d.rotational == false => '${t.toUpperCase()} SSD',
    final String t => t.toUpperCase(),
    null => null,
  };
  return [
    if (d.sizeBytes case final s? when s > 0) diskSize(s),
    ?kind,
    if (d.tempC case final t?) '${t.round()} °C',
    if (smart != null && smart.standby) l.machineDiskAsleep,
    d.mounted ? l.machineDiskInUse : l.machineDiskUnused,
  ].join(' · ');
}

class _DiskLine extends StatelessWidget {
  const _DiskLine({required this.disk});

  final MachineDisk disk;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final model = disk.model;
    return _Line(
      key: Key('machine.disk.${disk.name}'),
      title: model == null || model.isEmpty
          ? disk.name
          : '${disk.name} · $model',
      sub: _diskFacts(l, disk),
      trailing: machineStatus(l, disk.state),
      below: disk.reasons.isEmpty
          ? null
          : _Reasons(reasons: disk.reasons, state: disk.state),
      onTap: () => showMachineDisk(context, disk),
    );
  }
}

/// Errors: how many lines of priority err and worse the journal took in a
/// day, then their sources, the latest first – how often, when last, and
/// the last message. A row opens that message whole, with the unit's log
/// where the server gives one (watched and failed units).
class ErrorsCard extends ConsumerWidget {
  const ErrorsCard({super.key, required this.machine});

  final Machine machine;

  /// Whether the server answers for [source]'s log: a watched unit or one
  /// that is in the failed state, in one of the three managers.
  bool _hasLog(String? scope, String source) {
    for (final s in machine.units.scopes) {
      if (s.scope != scope) continue;
      return s.watched.any((u) => u.unit == source) ||
          s.failed.any((f) => f.unit == source);
    }
    return false;
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    final now = DateTime.now();
    final summary = machine.errors;
    final list = ref.watch(machineErrorsProvider);
    final muted = context.text.bodyMedium!.copyWith(
      color: context.delve.textMuted,
    );
    final data = list.value;
    final entries = data?.entries ?? summary.entries;
    final truncated = data?.truncated ?? summary.truncated;
    final partError = data?.error ?? summary.error;
    return SurfaceCard(
      key: const Key('machine.errors'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          CardHeader(
            title: l.machineErrors,
            note: switch (data?.checkedAt ?? summary.checkedAt) {
              final at? => l.systemChecked(clockTime(at, now)),
              null => null,
            },
          ),
          if (partError != null)
            StatusBanner(
              kind: StatusKind.info,
              icon: DelveIcons.info,
              text: machinePartError(l, partError),
            )
          else if (entries != null)
            Text(
              l.machineErrorsSummary(entries),
              key: const Key('machine.errors.summary'),
              style: context.text.bodyMedium,
            ),
          if (truncated)
            Padding(
              padding: const EdgeInsets.only(top: DelveTokens.space1),
              child: Text(l.machineErrorsTruncated, style: muted),
            ),
          if (data == null && list.hasError)
            Padding(
              padding: const EdgeInsets.only(top: DelveTokens.space2),
              child: Text(
                l.machineErrorsLoadFailed(apiErrorText(l, list.error!)),
                key: const Key('machine.errors.failed'),
                style: muted,
              ),
            )
          else if (data == null)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: DelveTokens.space4),
              child: Center(
                child: SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator(strokeWidth: 2),
                ),
              ),
            )
          else ...[
            if (data.groups.isNotEmpty)
              const SizedBox(height: DelveTokens.space2),
            for (final (i, g) in data.groups.indexed)
              _Line(
                key: Key('machine.error.$i'),
                title: g.source,
                sub: [
                  if (g.scope case final String s when s != 'system')
                    _scopeName(l, s),
                  l.machineErrorTimes(g.count),
                  if (g.lastAt case final at?) clockTime(at, now),
                ].join(' · '),
                below: switch (g.lastMessage) {
                  final String m when m.isNotEmpty => Padding(
                    padding: const EdgeInsets.only(top: DelveTokens.space1),
                    child: Text(
                      m,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: DelveText.monoSmall.copyWith(
                        color: context.colors.onSurfaceVariant,
                      ),
                    ),
                  ),
                  _ => null,
                },
                onTap: () => showMachineError(
                  context,
                  g,
                  hasLog: _hasLog(g.scope, g.source),
                ),
              ),
          ],
        ],
      ),
    );
  }
}

/// A sheet's frame: the title (a unit's or a drive's name, mono) with the
/// close button, then [child].
class _Sheet extends StatelessWidget {
  const _Sheet({
    required this.title,
    required this.child,
    this.subtitle,
    this.actions = const [],
  });

  final String title;
  final String? subtitle;
  final Widget child;

  /// Buttons before the close button (the log's Copy).
  final List<Widget> actions;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    return SafeArea(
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
                        title,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: DelveText.mono.copyWith(
                          color: context.colors.onSurface,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                      if (subtitle case final s? when s.isNotEmpty)
                        Text(
                          s,
                          style: context.text.labelMedium!.copyWith(
                            color: context.colors.onSurfaceVariant,
                          ),
                        ),
                    ],
                  ),
                ),
                ...actions,
                IconButton(
                  key: const Key('machine.sheet.close'),
                  tooltip: l.close,
                  onPressed: () => Navigator.of(context).pop(),
                  icon: const SymbolIcon(DelveIcons.close),
                ),
              ],
            ),
            Flexible(
              child: Padding(
                padding: const EdgeInsets.only(right: DelveTokens.space2),
                child: child,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// A bottom sheet on the phone; in the desktop layout a dialog (27
/// “Layers”), [width] wide – Esc or a click outside closes it.
Future<void> _showSheet(
  BuildContext context,
  Widget sheet, {
  double width = DelveDesktop.dialogWidth,
}) {
  if (DesktopLayout.of(context)) {
    return showDesktopDialog<void>(
      context,
      width: width,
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

/// The last lines of [unit]'s journal in [scope].
Future<void> showMachineLog(
  BuildContext context, {
  required String scope,
  required String unit,
}) => _showSheet(
  context,
  MachineLogSheet(scope: scope, unit: unit),
  // a journal line is long: the detail column's width
  width: DelveDesktop.detailColumn,
);

/// How often an open log sheet reads the unit's journal again (C4, N666).
const Duration kMachineLogRefresh = Duration(seconds: 10);

/// A log as text, one line each: the time, then the message (Copy).
String machineLogText(MachineLog log) => [
  for (final line in log.lines)
    [
      if (line.at case final at?) DateFormat('HH:mm:ss').format(at.toLocal()),
      line.message,
    ].join('  '),
].join('\n');

/// The last lines of one unit's journal, the newest at the bottom (where
/// the sheet opens): the time, then the message – mono, wrapped; warnings
/// and errors in their colour. Read again every [kMachineLogRefresh] while
/// open (the lines shown stay until the new ones come); Copy takes them all
/// (C4, N666).
class MachineLogSheet extends ConsumerStatefulWidget {
  const MachineLogSheet({super.key, required this.scope, required this.unit});

  final String scope;
  final String unit;

  @override
  ConsumerState<MachineLogSheet> createState() => _MachineLogSheetState();
}

class _MachineLogSheetState extends ConsumerState<MachineLogSheet> {
  Timer? _again;

  ({String scope, String unit}) get _key =>
      (scope: widget.scope, unit: widget.unit);

  @override
  void initState() {
    super.initState();
    _again = Timer.periodic(kMachineLogRefresh, (_) {
      if (mounted) ref.invalidate(machineLogProvider(_key));
    });
  }

  @override
  void dispose() {
    _again?.cancel();
    super.dispose();
  }

  void _copy(MachineLog log) {
    unawaited(Clipboard.setData(ClipboardData(text: machineLogText(log))));
    context.haptic(HapticRecipe.copy);
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final scope = widget.scope;
    final unit = widget.unit;
    final log = ref.watch(machineLogProvider(_key));
    final muted = context.text.bodyMedium!.copyWith(
      color: context.delve.textMuted,
    );
    // a reload keeps what was shown (it comes back as loading with it)
    final shown = log.value;
    final error = log.error;
    final Widget body = switch (shown) {
      final value? when value.lines.isEmpty => Padding(
        padding: const EdgeInsets.symmetric(vertical: DelveTokens.space4),
        child: Text(l.machineLogEmpty, style: muted),
      ),
      final value? => ListView.builder(
        key: const Key('machine.log.lines'),
        shrinkWrap: true,
        reverse: true,
        itemCount: value.lines.length,
        itemBuilder: (context, i) =>
            _LogLine(line: value.lines[value.lines.length - 1 - i]),
      ),
      null when error != null => Padding(
        padding: const EdgeInsets.symmetric(vertical: DelveTokens.space4),
        child: Text(
          switch (error) {
            ApiRequestError(code: 'unit_not_found') => l.machineLogWatchedOnly,
            _ => l.machineLogFailed(apiErrorText(l, error)),
          },
          key: const Key('machine.log.failed'),
          style: muted,
        ),
      ),
      _ => const Padding(
        padding: EdgeInsets.symmetric(vertical: DelveTokens.space6),
        child: Center(child: CircularProgressIndicator()),
      ),
    };
    return ConstrainedBox(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.sizeOf(context).height * 0.8,
      ),
      child: _Sheet(
        title: unit,
        subtitle: _scopeName(l, scope),
        actions: [
          if (shown case final value? when value.lines.isNotEmpty)
            IconButton(
              key: const Key('machine.log.copy'),
              tooltip: l.copy,
              onPressed: () => _copy(value),
              icon: const SymbolIcon(DelveIcons.copy),
            ),
        ],
        child: body,
      ),
    );
  }
}

class _LogLine extends StatelessWidget {
  const _LogLine({required this.line});

  final MachineLogLine line;

  @override
  Widget build(BuildContext context) {
    final at = line.at;
    final color = switch (line.priority) {
      final int p when p <= 3 => context.delve.alertFg,
      4 => context.delve.warnFg,
      _ => context.colors.onSurface,
    };
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Text.rich(
        TextSpan(
          children: [
            if (at != null)
              TextSpan(
                text: '${DateFormat('HH:mm:ss').format(at.toLocal())}  ',
                style: TextStyle(color: context.delve.textMuted),
              ),
            TextSpan(text: line.message),
          ],
        ),
        style: DelveText.monoSmall.copyWith(color: color),
      ),
    );
  }
}

/// One source's last error message, whole; with [hasLog] a button to the
/// unit's log, else a line saying why there is none.
Future<void> showMachineError(
  BuildContext context,
  MachineError error, {
  required bool hasLog,
}) {
  final l = AppLocalizations.of(context);
  final scope = error.scope;
  return _showSheet(
    context,
    Builder(
      builder: (sheet) => _Sheet(
        title: error.source,
        subtitle: [
          if (scope != null) _scopeName(l, scope),
          l.machineErrorTimes(error.count),
          if (error.lastAt case final at?) clockTime(at, DateTime.now()),
        ].join(' · '),
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const SizedBox(height: DelveTokens.space2),
              Text(
                l.machineLastMessage,
                style: sheet.text.labelMedium!.copyWith(
                  color: sheet.delve.textMuted,
                ),
              ),
              const SizedBox(height: DelveTokens.space1),
              SelectableText(
                error.lastMessage ?? '—',
                key: const Key('machine.error.message'),
                style: DelveText.mono.copyWith(color: sheet.colors.onSurface),
              ),
              const SizedBox(height: DelveTokens.space4),
              if (hasLog && scope != null)
                Align(
                  alignment: Alignment.centerLeft,
                  child: OutlinedButton.icon(
                    key: const Key('machine.error.log'),
                    onPressed: () {
                      Navigator.of(sheet).pop();
                      unawaited(
                        showMachineLog(
                          context,
                          scope: scope,
                          unit: error.source,
                        ),
                      );
                    },
                    icon: const SymbolIcon(
                      DelveIcons.log,
                      size: DelveTokens.iconMd,
                    ),
                    label: Text(l.machineOpenLog),
                  ),
                )
              else
                Text(
                  l.machineLogWatchedOnly,
                  key: const Key('machine.error.nolog'),
                  style: sheet.text.bodyMedium!.copyWith(
                    color: sheet.delve.textMuted,
                  ),
                ),
            ],
          ),
        ),
      ),
    ),
  );
}

/// A drive's SMART summary: what `delve-smart` read of it, the figures
/// that are there.
Future<void> showMachineDisk(BuildContext context, MachineDisk disk) {
  final l = AppLocalizations.of(context);
  final s = disk.smart;
  final now = DateTime.now();
  String? count(int? n) => n?.toString();
  final rows = <(String, String?)>[
    (l.machineSmartModel, disk.model),
    (l.machineSmartFirmware, s?.firmware),
    (
      l.machineSmartSize,
      switch (disk.sizeBytes) {
        final double b when b > 0 => diskSize(b),
        _ => null,
      },
    ),
    (
      l.machineSmartTemp,
      switch (disk.tempC ?? s?.tempC) {
        final double t => '${t.round()} °C',
        null => null,
      },
    ),
    (
      l.machineSmartCheck,
      switch (s?.passed) {
        true => l.machineSmartPassed,
        false => l.machineFailedWord,
        null => null,
      },
    ),
    (
      l.machineSmartPowerOn,
      switch (s?.powerOnHours) {
        final int h => uptimeText(Duration(hours: h)),
        null => null,
      },
    ),
    (l.machineSmartCycles, count(s?.powerCycles)),
    (
      l.machineSmartWear,
      switch (s?.percentUsed) {
        final int p => '$p %',
        null => null,
      },
    ),
    (
      l.machineSmartSpare,
      switch (s?.sparePct) {
        final int p => '$p %',
        null => null,
      },
    ),
    (l.machineSmartMediaErrors, count(s?.mediaErrors)),
    (l.machineSmartErrorLog, count(s?.errorLogEntries)),
    (l.machineSmartUnsafe, count(s?.unsafeShutdowns)),
    (l.machineSmartReallocated, count(s?.reallocated)),
    (l.machineSmartPending, count(s?.pending)),
    (l.machineSmartOffline, count(s?.offlineUncorrectable)),
    (l.machineSmartReported, count(s?.reportedUncorrectable)),
    (l.machineSmartCrc, count(s?.crcErrors)),
  ];
  final rpm = s?.rotationRpm;
  return _showSheet(
    context,
    Builder(
      builder: (sheet) => _Sheet(
        title: disk.name,
        subtitle: [
          _diskFacts(l, disk),
          if (rpm != null && rpm > 0) l.machineSmartRpm(rpm),
        ].join(' · '),
        child: SingleChildScrollView(
          child: Column(
            key: const Key('machine.disk.sheet'),
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const SizedBox(height: DelveTokens.space2),
              InfoRow(
                label: l.moreMachine,
                trailing: machineStatus(l, disk.state),
              ),
              if (disk.reasons.isNotEmpty)
                _Reasons(reasons: disk.reasons, state: disk.state),
              if (s?.error case final e?)
                Padding(
                  padding: const EdgeInsets.only(top: DelveTokens.space1),
                  child: Text(
                    e,
                    style: DelveText.monoSmall.copyWith(
                      color: sheet.colors.onSurfaceVariant,
                    ),
                  ),
                ),
              const SizedBox(height: DelveTokens.space2),
              for (final (label, value) in rows)
                if (value != null && value.isNotEmpty)
                  InfoRow(label: label, value: value),
              if (s?.checkedAt case final at?)
                Padding(
                  padding: const EdgeInsets.only(top: DelveTokens.space2),
                  child: Text(
                    l.machineSmartRead(clockTime(at, now)),
                    style: sheet.text.labelMedium!.copyWith(
                      color: sheet.delve.textMuted,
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
