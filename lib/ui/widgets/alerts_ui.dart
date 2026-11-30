import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../api/models/models.dart';
import '../../app/alerts.dart';
import '../../app/layout.dart';
import '../../app/router.dart';
import '../../l10n/app_localizations.dart';
import '../../theme/delve_theme.dart';
import '../format.dart';
import 'page_scaffolds.dart';
import 'status_ui.dart';
import 'system_ui.dart';

/// How many alerts the Dashboard lists; the rest is a count.
const int kAlertsCardRows = 5;

StatusKind alertKind(AlertSeverity s) =>
    s == AlertSeverity.alert ? StatusKind.alert : StatusKind.warn;

String alertWord(AppLocalizations l, AlertSeverity s) =>
    s == AlertSeverity.alert ? l.alertSeverityAlert : l.alertSeverityWarn;

/// The worst severity of [alerts] (a warning when there is none).
AlertSeverity worstSeverity(Iterable<Alert> alerts) =>
    alerts.any((a) => a.severity == AlertSeverity.alert)
    ? AlertSeverity.alert
    : AlertSeverity.warn;

/// Acknowledges alert [id] through [alertsProvider]; a failure is a
/// snackbar (“Couldn't acknowledge: …”) and the row stays.
Future<void> ackAlert(BuildContext context, WidgetRef ref, int id) async {
  final l = AppLocalizations.of(context);
  final messenger = ScaffoldMessenger.maybeOf(context);
  try {
    await ref.read(alertsProvider.notifier).ack(id);
  } on Object catch (e) {
    messenger?.showSnackBar(
      SnackBar(content: Text(l.alertAckFailed(apiErrorText(l, e)))),
    );
  }
}

/// A severity as a coloured word (never colour alone).
StatusText alertStatus(AppLocalizations l, AlertSeverity s, {Key? key}) =>
    StatusText(key: key, kind: alertKind(s), label: alertWord(l, s));

/// Alerts on the Dashboard (C3): what is wrong on the machine now and
/// nobody acknowledged yet – the title in the colour of its severity, the
/// backend's subtitle, since when, and Acknowledge. A row opens where the
/// alert points (the Machine screen, System, the Timeline, Settings). The
/// card exists only while such an alert fires (and with a server that has
/// alerts): on the phone at the top, on the desktop across the page under
/// Needs approval.
class AlertsCard extends ConsumerWidget {
  const AlertsCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (!ref.watch(alertsSupportedProvider)) return const SizedBox.shrink();
    final view = ref.watch(alertsProvider);
    final open = view.open;
    if (open.isEmpty) return const SizedBox.shrink();
    final l = AppLocalizations.of(context);
    final desktop = DesktopLayout.of(context);
    final muted = context.delve.textMuted;
    final rows = open.take(kAlertsCardRows).toList();
    final more = open.length - rows.length;
    final worst = worstSeverity(open);
    final now = DateTime.now();
    final card = Container(
      key: const Key('dashboard.alerts'),
      padding: const EdgeInsets.fromLTRB(
        DelveTokens.space4,
        DelveTokens.space3,
        DelveTokens.space4,
        DelveTokens.space2,
      ),
      decoration: BoxDecoration(
        color: context.colors.surfaceContainerLow,
        borderRadius: BorderRadius.circular(cardRadiusOf(context)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 32),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    l.alertsTitle,
                    style: context.text.titleMedium!.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                Text(
                  l.alertsOpen(open.length),
                  key: const Key('dashboard.alerts.count'),
                  style: context.text.labelMedium!.copyWith(color: muted),
                ),
                const SizedBox(width: DelveTokens.space3),
                alertStatus(l, worst, key: const Key('dashboard.alerts.state')),
              ],
            ),
          ),
          for (final a in rows)
            AlertRow(
              alert: a,
              now: now,
              name: 'dashboard.alerts',
              busy: view.acking.contains(a.id),
              onAck: () => unawaited(ackAlert(context, ref, a.id)),
            ),
          if (more > 0)
            Padding(
              padding: const EdgeInsets.only(bottom: DelveTokens.space2),
              child: Text(
                l.alertsMore(more),
                key: const Key('dashboard.alerts.more'),
                style: context.text.bodySmall!.copyWith(color: muted),
              ),
            ),
        ],
      ),
    );
    // first on the phone (the water card under it has no gap of its own),
    // over the columns on the desktop
    return Padding(
      padding: EdgeInsets.only(
        bottom: desktop ? DelveDesktop.dashboardGap : DelveTokens.space3,
      ),
      child: card,
    );
  }
}

/// One firing alert: its title in the colour of its severity (two lines at
/// most) with the time it started on the right, the backend's subtitle
/// under it, and Acknowledge. A tap opens where it points – unless that is
/// the page it is on ([openable]). An acknowledged one is dimmed, says who
/// acknowledged it and when, and has no button. Keys: `<name>.row.<id>`,
/// `.title.<id>`, `.time.<id>`, `.acked.<id>`, `.ack.<id>`.
class AlertRow extends StatelessWidget {
  const AlertRow({
    super.key,
    required this.alert,
    required this.now,
    required this.name,
    this.onAck,
    this.busy = false,
    this.openable = true,
  });

  final Alert alert;
  final DateTime now;
  final String name;

  /// Acknowledge (null: no button – it is acknowledged already).
  final VoidCallback? onAck;

  /// A tap opens where the alert points.
  final bool openable;

  /// Its acknowledgement is on its way.
  final bool busy;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final cs = context.colors;
    final muted = context.delve.textMuted;
    final severityFg = alert.severity == AlertSeverity.alert
        ? context.delve.alertFg
        : context.delve.warnFg;
    // acknowledged: still there, no longer asking for anything
    final acked = alert.acked;
    final tint = acked ? severityFg.withValues(alpha: 0.6) : severityFg;
    final id = alert.id;
    final ackedText = switch ((alert.ackedAt, alert.ackedBy)) {
      (null, _) => null,
      (final at?, final by?) when by.isNotEmpty => l.alertAckedBy(
        by,
        clockTime(at, now),
      ),
      (final at?, _) => l.alertAcked(clockTime(at, now)),
    };
    final body = Padding(
      padding: const EdgeInsets.symmetric(vertical: DelveTokens.space2),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              Expanded(
                child: Text(
                  alert.title,
                  key: Key('$name.title.$id'),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: context.text.bodyMedium!.copyWith(color: tint),
                ),
              ),
              const SizedBox(width: DelveTokens.space3),
              Text(
                clockTime(alert.startedAt, now),
                key: Key('$name.time.$id'),
                style: DelveText.monoSmall.copyWith(color: muted),
              ),
            ],
          ),
          if (alert.subtitle case final s?)
            Padding(
              padding: const EdgeInsets.only(top: 2),
              child: Text(
                s,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: context.text.labelMedium!.copyWith(
                  color: acked ? muted : cs.onSurfaceVariant,
                ),
              ),
            ),
          if (ackedText != null)
            Padding(
              padding: const EdgeInsets.only(top: 2),
              child: Text(
                ackedText,
                key: Key('$name.acked.$id'),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: context.text.labelMedium!.copyWith(color: muted),
              ),
            ),
        ],
      ),
    );
    final label = '${alertWord(l, alert.severity)}: ${alert.title}';
    return Container(
      decoration: BoxDecoration(
        border: Border(top: BorderSide(color: cs.outlineVariant)),
      ),
      child: Row(
        children: [
          Expanded(
            child: Semantics(
              button: openable,
              label: ackedText == null ? label : '$label, $ackedText',
              excludeSemantics: true,
              child: openable
                  ? InkWell(
                      key: Key('$name.row.$id'),
                      onTap: () => context.open(alertRoute(alert.target)),
                      child: body,
                    )
                  : KeyedSubtree(key: Key('$name.row.$id'), child: body),
            ),
          ),
          if (onAck case final ack?) ...[
            const SizedBox(width: DelveTokens.space2),
            TextButton(
              key: Key('$name.ack.$id'),
              onPressed: busy ? null : ack,
              child: Text(l.alertAck),
            ),
          ],
        ],
      ),
    );
  }
}

/// Active alerts on the Machine screen (C3): every alert firing now – the
/// acknowledged ones too, dimmed, with who acknowledged them –, alerts
/// before warnings, the newest first (the server's order). A row nobody
/// acknowledged has Acknowledge; a row opens where it points unless that
/// is the Machine screen itself. Nothing while none fires (and with a
/// server that has no alerts). On the phone under the summary, on the
/// desktop across the page above the columns.
class ActiveAlertsCard extends ConsumerWidget {
  const ActiveAlertsCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (!ref.watch(alertsSupportedProvider)) return const SizedBox.shrink();
    final view = ref.watch(alertsProvider);
    final firing = [
      for (final a in view.list?.alerts ?? const <Alert>[])
        if (a.firing) a,
    ];
    if (firing.isEmpty) return const SizedBox.shrink();
    final l = AppLocalizations.of(context);
    final desktop = DesktopLayout.of(context);
    final open = firing.where((a) => !a.acked).length;
    final now = DateTime.now();
    final card = SurfaceCard(
      key: const Key('machine.alerts'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          CardHeader(
            title: l.machineAlertsTitle,
            note: open > 0 ? l.alertsOpen(open) : null,
          ),
          for (final a in firing)
            AlertRow(
              alert: a,
              now: now,
              name: 'machine.alerts',
              busy: view.acking.contains(a.id),
              openable: a.target != AlertTarget.machine,
              onAck: a.acked
                  ? null
                  : () => unawaited(ackAlert(context, ref, a.id)),
            ),
        ],
      ),
    );
    // the phone's list has its gaps above each card, the desktop's page
    // under the cards across it
    return Padding(
      padding: desktop
          ? const EdgeInsets.only(bottom: DelveDesktop.dashboardGap)
          : const EdgeInsets.only(top: DelveTokens.space3),
      child: card,
    );
  }
}
