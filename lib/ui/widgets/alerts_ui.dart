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

/// How many alerts the Dashboard lists; the rest is a count.
const int kAlertsCardRows = 5;

StatusKind alertKind(AlertSeverity s) =>
    s == AlertSeverity.alert ? StatusKind.alert : StatusKind.warn;

String alertWord(AppLocalizations l, AlertSeverity s) =>
    s == AlertSeverity.alert ? l.alertSeverityAlert : l.alertSeverityWarn;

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

  Future<void> _ack(BuildContext context, WidgetRef ref, int id) async {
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
    final worst = open.any((a) => a.severity == AlertSeverity.alert)
        ? AlertSeverity.alert
        : AlertSeverity.warn;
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
              onAck: () => unawaited(_ack(context, ref, a.id)),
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
/// under it, and Acknowledge. A tap opens where it points. Keys:
/// `<name>.row.<id>`, `.title.<id>`, `.ack.<id>`.
class AlertRow extends StatelessWidget {
  const AlertRow({
    super.key,
    required this.alert,
    required this.now,
    required this.name,
    required this.onAck,
    this.busy = false,
  });

  final Alert alert;
  final DateTime now;
  final String name;
  final VoidCallback onAck;

  /// Its acknowledgement is on its way.
  final bool busy;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final cs = context.colors;
    final muted = context.delve.textMuted;
    final tint = alert.severity == AlertSeverity.alert
        ? context.delve.alertFg
        : context.delve.warnFg;
    final id = alert.id;
    return Container(
      decoration: BoxDecoration(
        border: Border(top: BorderSide(color: cs.outlineVariant)),
      ),
      child: Row(
        children: [
          Expanded(
            child: Semantics(
              button: true,
              label: '${alertWord(l, alert.severity)}: ${alert.title}',
              excludeSemantics: true,
              child: InkWell(
                key: Key('$name.row.$id'),
                onTap: () => context.open(alertRoute(alert.target)),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    vertical: DelveTokens.space2,
                  ),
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
                              style: context.text.bodyMedium!.copyWith(
                                color: tint,
                              ),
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
                              color: cs.onSurfaceVariant,
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(width: DelveTokens.space2),
          TextButton(
            key: Key('$name.ack.$id'),
            onPressed: busy ? null : onAck,
            child: Text(l.alertAck),
          ),
        ],
      ),
    );
  }
}
