import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../api/models/models.dart';
import '../../app/jobs.dart';
import '../../l10n/app_localizations.dart';
import '../../theme/delve_theme.dart';
import '../format.dart';
import 'page_scaffolds.dart';

/// How many running commands the Dashboard lists; the rest is a count.
const int kJobsCardRows = 5;

/// A count as the command gave it: `37`, `2.5`.
String jobCount(double v) =>
    v == v.roundToDouble() ? v.round().toString() : v.toStringAsFixed(1);

/// “37 / 120 · about 4 min left”, “12 · writing the report”, or the note
/// alone; null when the command reported nothing.
String? jobProgressText(AppLocalizations l, Job job, DateTime now) {
  final done = job.done;
  final total = job.total;
  final parts = <String>[
    if (done != null)
      total == null
          ? jobCount(done)
          : l.jobsCount(jobCount(done), jobCount(total)),
    if (job.etaAt case final eta? when eta.isAfter(now))
      l.jobsLeft(uptimeText(eta.difference(now))),
    ?job.note,
  ];
  return parts.isEmpty ? null : parts.join(' · ');
}

/// Running commands on the Dashboard (T6): the commands of the desktop's
/// terminals that have been running for a while – the command, where it
/// runs and for how long, and its progress when it reports one. The card
/// exists only while something runs (and with a server that has the list).
class JobsCard extends ConsumerStatefulWidget {
  const JobsCard({super.key});

  @override
  ConsumerState<JobsCard> createState() => _JobsCardState();
}

class _JobsCardState extends ConsumerState<JobsCard> {
  Timer? _tick;

  @override
  void dispose() {
    _tick?.cancel();
    super.dispose();
  }

  /// A second's tick only while commands are shown (their run time counts).
  void _ticking(bool on) {
    if (on && _tick == null) {
      _tick = Timer.periodic(const Duration(seconds: 1), (_) {
        if (mounted) setState(() {});
      });
    } else if (!on && _tick != null) {
      _tick!.cancel();
      _tick = null;
    }
  }

  @override
  Widget build(BuildContext context) {
    final supported = ref.watch(jobsSupportedProvider);
    final jobs = supported ? ref.watch(jobsProvider).jobs : const <Job>[];
    _ticking(jobs.isNotEmpty);
    if (jobs.isEmpty) return const SizedBox.shrink();
    final l = AppLocalizations.of(context);
    final now = DateTime.now();
    final muted = context.delve.textMuted;
    final rows = jobs.take(kJobsCardRows).toList();
    final more = jobs.length - rows.length;
    return Padding(
      padding: EdgeInsets.only(
        top: DashSpacing.maybeOf(context) ?? DelveTokens.space3,
      ),
      child: Container(
        key: const Key('dashboard.jobs'),
        padding: const EdgeInsets.fromLTRB(
          DelveTokens.space4,
          DelveTokens.space3,
          DelveTokens.space4,
          DelveTokens.space3,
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
                    child: Text(l.jobsTitle, style: context.text.titleMedium),
                  ),
                  Text(
                    l.jobsRunning(jobs.length),
                    key: const Key('dashboard.jobs.count'),
                    style: context.text.labelMedium!.copyWith(color: muted),
                  ),
                ],
              ),
            ),
            for (final j in rows) _JobRow(job: j, now: now),
            if (more > 0)
              Padding(
                padding: const EdgeInsets.only(top: DelveTokens.space2),
                child: Text(
                  l.jobsMore(more),
                  key: const Key('dashboard.jobs.more'),
                  style: context.text.bodySmall!.copyWith(color: muted),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// One running command: its text (mono, one line), “delve-1 · ~/delve-app”
/// with the run time at the end, and under them the progress bar and line
/// when the command reports its progress.
class _JobRow extends StatelessWidget {
  const _JobRow({required this.job, required this.now});

  final Job job;
  final DateTime now;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final cs = context.colors;
    final muted = context.delve.textMuted;
    final meta = context.text.labelMedium!.copyWith(color: cs.onSurfaceVariant);
    final where = [if (job.place.isNotEmpty) job.place, ?job.cwd].join(' · ');
    final progress = jobProgressText(l, job, now);
    final fraction = job.fraction;
    final command = job.command;
    return Container(
      key: Key('dashboard.jobs.row.${job.id}'),
      padding: const EdgeInsets.symmetric(vertical: DelveTokens.space2),
      decoration: BoxDecoration(
        border: Border(top: BorderSide(color: cs.outlineVariant)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            command ?? l.jobsNoCommand,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: command == null
                ? context.text.bodyMedium!.copyWith(color: muted)
                : DelveText.mono.copyWith(color: cs.onSurface),
          ),
          const SizedBox(height: 2),
          Row(
            children: [
              Expanded(
                child: Text(
                  where,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: meta,
                ),
              ),
              const SizedBox(width: DelveTokens.space2),
              Text(
                runClock(now.difference(job.startedAt)),
                key: Key('dashboard.jobs.time.${job.id}'),
                style: DelveText.monoSmall.copyWith(color: muted),
              ),
            ],
          ),
          if (fraction != null) ...[
            const SizedBox(height: DelveTokens.space2),
            ClipRRect(
              borderRadius: BorderRadius.circular(2),
              child: LinearProgressIndicator(
                key: Key('dashboard.jobs.bar.${job.id}'),
                value: fraction,
                minHeight: 4,
                color: context.delve.signal,
                backgroundColor: cs.surfaceContainerHighest,
              ),
            ),
          ],
          if (progress != null) ...[
            const SizedBox(height: DelveTokens.space1),
            Text(
              progress,
              key: Key('dashboard.jobs.progress.${job.id}'),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: meta,
            ),
          ],
        ],
      ),
    );
  }
}
