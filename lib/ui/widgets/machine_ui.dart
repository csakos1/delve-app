import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../api/models/models.dart';
import '../../app/alerts.dart';
import '../../app/layout.dart';
import '../../app/machine.dart';
import '../../app/router.dart';
import '../../app/timeline.dart';
import '../../l10n/app_localizations.dart';
import '../../theme/delve_theme.dart';
import '../format.dart';
import 'page_scaffolds.dart';
import 'pressable.dart';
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

/// A card whose last line is a row of its own under a hairline (as wide as
/// the content; the row itself is pressed edge to edge): the card ([onTap]) and the [footer] are two places to press.
/// H4 (N934): a card that opens something gives under the finger as a whole
/// ([Pressable]), wherever it is pressed.
class FootedCard extends StatelessWidget {
  const FootedCard({super.key, required this.child, this.onTap, this.footer});

  final Widget child;

  /// What a press on the card above the footer does (null: nothing).
  final VoidCallback? onTap;
  final Widget? footer;

  @override
  Widget build(BuildContext context) {
    final pad = cardPaddingOf(context);
    final top = Padding(
      padding: footer == null ? pad : pad.copyWith(bottom: DelveTokens.space2),
      child: child,
    );
    return Pressable(
      enabled: onTap != null,
      child: Material(
        color: context.colors.surfaceContainerLow,
        borderRadius: BorderRadius.circular(cardRadiusOf(context)),
        clipBehavior: Clip.antiAlias,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (onTap == null)
              top
            else
              Semantics(
                button: true,
                child: InkWell(onTap: onTap, child: top),
              ),
            if (footer case final f?) ...[
              // as wide as the card's content, like the lines of the others
              Padding(
                padding: EdgeInsets.only(left: pad.left, right: pad.right),
                child: Container(
                  height: DelveTokens.hairline,
                  color: context.colors.outlineVariant,
                ),
              ),
              f,
            ],
          ],
        ),
      ),
    );
  }
}

/// The way to the Timeline (C2) as a card's footer, a little card of its
/// own: “Timeline” with a chevron – and the verdict's word when what
/// happened last is a warning or an alert that still matters
/// ([timelineRowSpeaks], N702) –, under it what happened last (in the
/// colour of its severity then) with its time on the right. A row to
/// press. With nothing read yet only the first line is there.
class MachineTimelineRow extends ConsumerWidget {
  const MachineTimelineRow({super.key, required this.name});

  /// The key of the row; its parts are `<name>.state`, `<name>.event` and
  /// `<name>.time`.
  final String name;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    final last = ref.watch(timelineLatestProvider);
    final muted = context.delve.textMuted;
    final pad = cardPaddingOf(context);
    // an ordinary row has no word and a plain text
    // the alerts firing now (C3): an alert's row speaks while it fires
    final alerts = ref.watch(alertsSupportedProvider)
        ? ref.watch(alertsProvider.select((v) => v.list))
        : null;
    final firing = alerts == null
        ? null
        : {
            for (final a in alerts.alerts)
              if (a.firing) a.id,
          };
    final speaks =
        last != null && timelineRowSpeaks(last, DateTime.now(), firing);
    final (state, tint) = switch (speaks ? last.severity : null) {
      TimelineSeverity.alert => (MachineState.alert, context.delve.alertFg),
      TimelineSeverity.warn => (MachineState.warn, context.delve.warnFg),
      _ => (null, context.colors.onSurfaceVariant),
    };
    return Semantics(
      button: true,
      label: l.machineOpenTimeline,
      child: InkWell(
        key: Key(name),
        onTap: () => context.open(Routes.timeline),
        child: Container(
          constraints: const BoxConstraints(minHeight: DelveTokens.touchTarget),
          padding: EdgeInsets.fromLTRB(
            pad.left,
            DelveTokens.space3,
            pad.right,
            DelveTokens.space3,
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      l.timelineTitle,
                      style: context.text.titleMedium!.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  if (state != null)
                    machineStatus(l, state, key: Key('$name.state')),
                  const SizedBox(width: DelveTokens.space1),
                  SymbolIcon(DelveIcons.chevronRight, size: 22, color: muted),
                ],
              ),
              if (last != null)
                Padding(
                  padding: const EdgeInsets.only(top: DelveTokens.space2),
                  // the time sits on the event's (first) line
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.baseline,
                    textBaseline: TextBaseline.alphabetic,
                    children: [
                      Expanded(
                        child: Text(
                          last.title,
                          key: Key('$name.event'),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: context.text.bodyMedium!.copyWith(color: tint),
                        ),
                      ),
                      const SizedBox(width: DelveTokens.space3),
                      Text(
                        clockTime(last.at, DateTime.now()),
                        key: Key('$name.time'),
                        style: DelveText.monoSmall.copyWith(color: muted),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Machine on the Dashboard (C1): one line each for the services, the disks
/// (and the unused ones that need attention, when there are any) and the
/// day's errors, with the machine's verdict in the header. A tap opens the
/// Machine screen; the footer is the Timeline's row (C2, only with a server
/// that has the timeline) and opens the Timeline. Nothing with a server
/// that has no such view, and nothing before its first answer.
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
          // a line like the others, only while there is something to say
          if (disks.unusedAttention > 0)
            InfoRow(
              key: const Key('dashboard.machine.unused'),
              label: l.machineUnusedDisks,
              trailing: pair(
                l.machineNeedAttention(disks.unusedAttention),
                MachineState.warn,
                'unused.state',
              ),
            ),
          InfoRow(
            key: const Key('dashboard.machine.errors'),
            label: l.machineErrors24h,
            value: errors.entries?.toString() ?? '—',
          ),
        ],
      );
    }
    return Padding(
      padding: EdgeInsets.only(
        top: DashSpacing.maybeOf(context) ?? DelveTokens.space3,
      ),
      child: FootedCard(
        key: const Key('dashboard.machine'),
        onTap: () => context.open(Routes.machine),
        // C2: what happened last, and the way to all of it
        footer: machine != null && ref.watch(timelineSupportedProvider)
            ? const MachineTimelineRow(name: 'dashboard.machine.timeline')
            : null,
        child: body,
      ),
    );
  }
}
