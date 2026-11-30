import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../api/models/models.dart';
import '../../app/layout.dart';
import '../../app/machine.dart';
import '../../app/router.dart';
import '../../app/timeline.dart';
import '../../l10n/app_localizations.dart';
import '../../theme/delve_theme.dart';
import '../format.dart';
import 'page_scaffolds.dart';
import 'status_ui.dart';
import 'system_ui.dart';

/// The status family of a verdict: unknown is told as information, not as
/// trouble.
StatusKind machineKind(MachineState state) => switch (state) {
  MachineState.ok => StatusKind.ok,
  MachineState.warn => StatusKind.warn,
  MachineState.alert => StatusKind.alert,
  MachineState.unknown => StatusKind.info,
};

String machineWord(AppLocalizations l, MachineState state) => switch (state) {
  MachineState.ok => l.machineStateOk,
  MachineState.warn => l.machineStateWarn,
  MachineState.alert => l.machineStateAlert,
  MachineState.unknown => l.machineStateUnknown,
};

/// A verdict as a coloured word (never colour alone).
StatusText machineStatus(AppLocalizations l, MachineState state, {Key? key}) =>
    StatusText(
      key: key,
      kind: machineKind(state),
      label: machineWord(l, state),
    );

/// Why a file system or a disk needs attention, in words; a reason this
/// build does not know is shown as the server sent it.
String machineReason(AppLocalizations l, String reason) => switch (reason) {
  'dead' => l.machineReasonDead,
  'smart_failed' => l.machineReasonSmartFailed,
  'critical_warning' => l.machineReasonCriticalWarning,
  'spare_low' => l.machineReasonSpareLow,
  'worn_out' => l.machineReasonWornOut,
  'pending_sectors' => l.machineReasonPending,
  'uncorrectable' => l.machineReasonUncorrectable,
  'reallocated' => l.machineReasonReallocated,
  'read_errors' => l.machineReasonReadErrors,
  'wear_high' => l.machineReasonWearHigh,
  'hot' => l.machineReasonHot,
  'unreadable' => l.machineReasonUnreadable,
  'no_smart' => l.machineReasonNoSmart,
  'space_low' => l.machineReasonSpaceLow,
  'space_critical' => l.machineReasonSpaceCritical,
  'btrfs_errors' => l.machineReasonBtrfsErrors,
  'metadata_low' => l.machineReasonMetadataLow,
  _ => reason,
};

/// Why a part of the view is missing: the helper's trouble in words, any
/// other message as it came.
String machinePartError(AppLocalizations l, String error) => switch (error) {
  'helper_unavailable' => l.machineHelperUnavailable,
  'unknown_verb' => l.machineHelperOld,
  _ => error,
};

/// “12 of 12 running”, with the failed units of all managers when there
/// are any: “11 of 12 running · 2 failed”.
String machineUnitsText(AppLocalizations l, MachineUnits units) => [
  l.machineUnitsRunning(units.running, units.watched),
  if (units.failed > 0) l.machineUnitsFailed(units.failed),
].join(' · ');

/// Machine on the Dashboard (C1): one line each for the services, the disks
/// and the day's errors, with the machine's verdict in the header. A tap
/// opens the Machine screen. Nothing with a server that has no such view,
/// and nothing before its first answer.
class MachineCard extends ConsumerWidget {
  const MachineCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (!ref.watch(machineSupportedProvider)) return const SizedBox.shrink();
    final view = ref.watch(machineProvider);
    final machine = view.machine;
    final error = view.error;
    if (machine == null && error == null) return const SizedBox.shrink();
    final l = AppLocalizations.of(context);
    final muted = DelveText.mono.copyWith(color: context.delve.textMuted);
    // the figure, then the verdict last in the row
    Widget pair(String? text, MachineState state, String name) => Wrap(
      alignment: WrapAlignment.end,
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: DelveTokens.space3,
      children: [
        if (text != null) Text(text, style: muted),
        machineStatus(l, state, key: Key('dashboard.machine.$name')),
      ],
    );
    final Widget body;
    if (machine == null) {
      body = Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          CardHeader(title: l.moreMachine),
          StatusBanner(
            kind: StatusKind.warn,
            icon: DelveIcons.syncProblem,
            text: l.machineLoadFailed(apiErrorText(l, error!)),
          ),
        ],
      );
    } else {
      final units = machine.units;
      final disks = machine.disks;
      final errors = machine.errors;
      final root = disks.root?.usedPct;
      // C2: what happened last (nothing with a server that has no timeline)
      final last = ref.watch(timelineLatestProvider);
      body = Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.only(bottom: DelveTokens.space2),
            child: Row(
              children: [
                Expanded(
                  child: Text(l.moreMachine, style: context.text.titleLarge),
                ),
                machineStatus(
                  l,
                  machine.state,
                  key: const Key('dashboard.machine.state'),
                ),
                const SizedBox(width: DelveTokens.space1),
                SymbolIcon(
                  DelveIcons.chevronRight,
                  size: 22,
                  color: context.delve.textMuted,
                ),
              ],
            ),
          ),
          InfoRow(
            label: l.machineServices,
            trailing: pair(
              units.error == null
                  ? machineUnitsText(l, units)
                  : l.machineNotAvailable,
              units.state,
              'units',
            ),
          ),
          InfoRow(
            label: l.machineDisks,
            trailing: pair(
              disks.error != null
                  ? l.machineNotAvailable
                  : root == null
                  ? null
                  : '/ ${l.machineUsedPct(pctText(root))}',
              disks.state,
              'disks',
            ),
          ),
          InfoRow(
            key: const Key('dashboard.machine.errors'),
            label: l.machineErrors24h,
            value: errors.entries?.toString() ?? '—',
          ),
          if (disks.unusedAttention > 0)
            Padding(
              padding: const EdgeInsets.only(top: DelveTokens.space1),
              child: Row(
                children: [
                  SymbolIcon(
                    DelveIcons.warning,
                    size: DelveTokens.iconSm,
                    filled: true,
                    color: context.delve.warnFg,
                  ),
                  const SizedBox(width: DelveTokens.space2),
                  Expanded(
                    child: Text(
                      l.machineUnusedAttention(disks.unusedAttention),
                      key: const Key('dashboard.machine.unused'),
                      style: context.text.bodyMedium!.copyWith(
                        color: context.colors.onSurfaceVariant,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          if (last != null)
            Padding(
              padding: const EdgeInsets.only(top: DelveTokens.space2),
              child: Text(
                '${clockTime(last.at, DateTime.now())} · ${last.title}',
                key: const Key('dashboard.machine.event'),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: context.text.bodyMedium!.copyWith(
                  color: switch (last.severity) {
                    TimelineSeverity.alert => context.delve.alertFg,
                    TimelineSeverity.warn => context.delve.warnFg,
                    TimelineSeverity.info => context.colors.onSurfaceVariant,
                  },
                ),
              ),
            ),
        ],
      );
    }
    return Padding(
      padding: EdgeInsets.only(
        top: DashSpacing.maybeOf(context) ?? DelveTokens.space3,
      ),
      child: Semantics(
        button: true,
        child: InkWell(
          key: const Key('dashboard.machine'),
          borderRadius: BorderRadius.circular(cardRadiusOf(context)),
          onTap: () => context.open(Routes.machine),
          child: SurfaceCard(child: body),
        ),
      ),
    );
  }
}
