import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../api/models/models.dart';
import '../../app/layout.dart';
import '../../app/system.dart';
import '../../l10n/app_localizations.dart';
import '../../theme/delve_theme.dart';
import '../desktop/desktop_page.dart';
import '../format.dart';
import '../widgets/delve_refresh.dart';
import '../widgets/model_ui.dart';
import '../widgets/page_scaffolds.dart';
import '../widgets/status_ui.dart';
import '../widgets/system_ui.dart';

/// 13a/13c System: Hermes, llama-server (stop/start), GPUs. Asks again every
/// [kSystemPoll] while open (N47); `system.updated` arrives meanwhile.
class SystemScreen extends ConsumerStatefulWidget {
  const SystemScreen({super.key});

  @override
  ConsumerState<SystemScreen> createState() => _SystemScreenState();
}

class _SystemScreenState extends ConsumerState<SystemScreen> {
  Timer? _poll;
  late final PageCommandSlot _keys;

  @override
  void initState() {
    super.initState();
    _keys = ref.read(pageCommandSlotProvider);
    unawaited(_refresh(quiet: true));
    _poll = Timer.periodic(
      kSystemPoll,
      (_) => unawaited(_refresh(quiet: true)),
    );
  }

  @override
  void dispose() {
    _poll?.cancel();
    _keys.unregister(this);
    super.dispose();
  }

  /// False when it failed (the pull says so too).
  Future<bool> _refresh({bool quiet = false}) async {
    try {
      await ref.read(systemProvider.notifier).refresh();
    } on Object catch (e) {
      if (quiet || !mounted) return false;
      final l = AppLocalizations.of(context);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(l.systemLoadFailed(apiErrorText(l, e)))),
      );
      return false;
    }
    return true;
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final view = ref.watch(systemProvider);
    final info = view.info;
    final error = view.error;
    final desktop = DesktopLayout.of(context);
    if (desktop) {
      _keys.register(this, PageCommands(refresh: () => unawaited(_refresh())));
    }
    final Widget body = switch (info) {
      null when error != null => Padding(
        padding: const EdgeInsets.all(DelveTokens.space4),
        child: Align(
          alignment: Alignment.topCenter,
          child: StatusBanner(
            kind: StatusKind.alert,
            icon: DelveIcons.error,
            text: l.systemLoadFailed(apiErrorText(l, error)),
            actionLabel: l.retry,
            onAction: _refresh,
          ),
        ),
      ),
      null => const Center(child: CircularProgressIndicator()),
      final SystemInfo data when desktop => _desktopBody(context, l, data),
      final SystemInfo data => DelveRefresh(
        onRefresh: _refresh,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(
            DelveTokens.space4,
            DelveTokens.space2,
            DelveTokens.space4,
            DelveTokens.space6,
          ),
          children: [
            for (final b in _banners(l, data)) ...[
              b,
              const SizedBox(height: DelveTokens.space3),
            ],
            HermesCard(info: data, now: DateTime.now()),
            const SizedBox(height: DelveTokens.space3),
            LlamaCard(info: data),
            if (data.gpus case final gpus? when gpus.isNotEmpty) ...[
              const SizedBox(height: DelveTokens.space3),
              GpuCard(
                gpus: gpus,
                checkedAt: data.checkedAt,
                cpuTemp: data.cpu?.tempC,
              ),
            ],
          ],
        ),
      ),
    };
    if (desktop) {
      return DesktopPage(
        title: l.moreSystem,
        actions: [
          DesktopRefreshButton(
            buttonKey: const Key('system.refresh'),
            onPressed: () => unawaited(_refresh()),
          ),
        ],
        child: body,
      );
    }
    return SubPage(
      title: l.moreSystem,
      actions: [
        IconButton(
          key: const Key('system.refresh'),
          tooltip: l.retry,
          onPressed: _refresh,
          icon: const SymbolIcon(DelveIcons.refresh),
        ),
      ],
      child: body,
    );
  }

  /// What stands above the cards: the helper's trouble, a failed reload, a
  /// failed switch or the queue during one.
  List<Widget> _banners(AppLocalizations l, SystemInfo data) {
    final error = ref.read(systemProvider).error;
    return [
      if (!data.helper.ok)
        StatusBanner(
          key: const Key('system.helper'),
          kind: StatusKind.warn,
          icon: DelveIcons.warning,
          text: data.helper.error == 'helper_unavailable'
              ? l.systemHelperMissing
              : l.systemHelperProblem(data.helper.error ?? ''),
        ),
      if (error != null)
        StatusBanner(
          kind: StatusKind.warn,
          icon: DelveIcons.syncProblem,
          text: l.systemLoadFailed(apiErrorText(l, error)),
          actionLabel: l.retry,
          onAction: _refresh,
        ),
      if (data.llama.switchState case final sw?)
        if (sw.state != 'switching')
          SwitchFailedBanner(info: data)
        else if (data.queue.queued > 0)
          SwitchQueueBanner(info: data),
    ];
  }

  /// The desktop's System (27W-6a): one page, the banners full width above
  /// the cards; from a 1100 window Hermes and llama-server on the left, the
  /// GPUs on the right, else one column of at most 680.
  Widget _desktopBody(BuildContext context, AppLocalizations l, SystemInfo d) {
    final two =
        MediaQuery.sizeOf(context).width >=
        DelveDesktop.dashboardTwoColumnsBelow;
    final gpus = d.gpus;
    final hermes = HermesCard(info: d, now: DateTime.now());
    final llama = LlamaCard(info: d);
    final gpu = gpus == null || gpus.isEmpty
        ? null
        : GpuCard(gpus: gpus, checkedAt: d.checkedAt, cpuTemp: d.cpu?.tempC);
    return DesktopPageBody(
      maxWidth: two
          ? DelveDesktop.dashboardMaxWidth
          : DelveDesktop.detailColumn,
      children: [
        for (final b in _banners(l, d)) ...[
          b,
          const SizedBox(height: DelveDesktop.dashboardGap),
        ],
        DesktopColumns(
          columns: two
              ? [
                  [hermes, llama],
                  [?gpu],
                ]
              : [
                  [hermes, llama, ?gpu],
                ],
        ),
      ],
    );
  }
}

/// Hermes Agent: status (with what makes it degraded), version, uptime, queue.
class HermesCard extends StatelessWidget {
  const HermesCard({super.key, required this.info, required this.now});
  final SystemInfo info;
  final DateTime now;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final h = info.hermes;
    final q = info.queue;
    final queue = [
      if (q.active > 0) l.systemQueueActive(q.active),
      if (q.queued > 0) l.systemQueueQueued(q.queued),
    ];
    final none = l.settingsUnknown;
    return SurfaceCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          CardHeader(
            title: l.systemHermes,
            note: l.systemChecked(clockTime(info.checkedAt, now)),
          ),
          InfoRow(label: l.systemStatus, trailing: hermesStatus(l, h.status)),
          for (final issue in h.issues)
            InfoRow(
              label: _capitalized(issue.check),
              value: issue.detail ?? issue.status,
              valueColor: context.delve.warnFg,
            ),
          InfoRow(
            label: l.systemVersion,
            value: h.version == null ? none : 'v${h.version}',
          ),
          InfoRow(
            label: l.systemUptime,
            value: h.since == null
                ? none
                : uptimeText(now.difference(h.since!)),
          ),
          InfoRow(
            key: const Key('system.queue'),
            label: l.systemQueue,
            value: queue.isEmpty ? '0' : queue.join(' · '),
          ),
        ],
      ),
    );
  }
}

/// llama-server: state since when, model (the row that changes it, 25b),
/// context, slots, speed; why queued messages wait; the stop/start button.
/// During a model switch (25e): "switching", what loads and for how long,
/// and dashes for what is not known until it is up.
class LlamaCard extends StatelessWidget {
  const LlamaCard({super.key, required this.info});
  final SystemInfo info;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final ll = info.llama;
    final none = l.settingsUnknown;
    final running = ll.status == 'running';
    final switching = ll.switching;
    final slots = switching ? null : ll.slots;
    final busy = ll.slotsBusy ?? 0;
    final waiting = ll.intent == 'stopped';
    // during a switch the banner above the cards says who waits
    final loading =
        !switching &&
        (ll.intent == 'starting' ||
            (ll.status == 'loading' && info.queue.queued > 0));
    return SurfaceCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          CardHeader(title: l.systemLlama),
          InfoRow(
            label: l.systemStatus,
            trailing: Wrap(
              alignment: WrapAlignment.end,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: DelveTokens.space3,
              children: [
                if (switching)
                  const SwitchingWord()
                else
                  llamaStatus(l, ll.status),
                if (ll.since case final since? when !switching)
                  Text(
                    l.systemSince(clockTime(since, DateTime.now())),
                    style: DelveText.mono.copyWith(
                      color: context.delve.textMuted,
                    ),
                  ),
              ],
            ),
          ),
          if (switching) SwitchingBlock(info: info, showStarter: true),
          if (ll.models == null)
            // an older helper on the desktop: nothing to choose from
            InfoRow(
              label: l.systemModel,
              value: ll.model == null ? none : modelText(ll.model!, ll.quant),
            )
          else
            ModelRow(
              // H4: its motion outlives the lines that come and go
              // around it (a switch's block above, its failure below)
              key: const ValueKey('system.modelRow'),
              info: info,
            ),
          InfoRow(
            label: l.systemContext,
            value: ll.ctx == null || switching
                ? none
                : l.systemTokens(tokenCount(ll.ctx!)),
          ),
          InfoRow(
            label: l.systemSlots,
            value: slots == null
                ? none
                : busy > 0
                ? l.systemSlotsBusy(busy, slots)
                : l.systemSlotsIdle(busy, slots),
          ),
          if (switching)
            InfoRow(label: l.systemGeneration, value: none)
          else if (running && ll.genTps != null)
            InfoRow(
              label: l.systemGeneration,
              value: l.systemTps(ll.genTps!.toStringAsFixed(1)),
              // H4: a new speed rolls in
              rolling: true,
            ),
          if (waiting || loading) ...[
            const SizedBox(height: DelveTokens.space2),
            StatusBanner(
              key: const Key('system.waiting'),
              kind: StatusKind.info,
              icon: DelveIcons.hourglass,
              text: waiting
                  ? l.systemHeldQueue(info.queue.queued)
                  : l.systemLoadingNote,
            ),
          ],
          const SizedBox(height: DelveTokens.space4),
          LlamaButton(info: info),
        ],
      ),
    );
  }
}

/// GPUs: name, temperature, power, memory with its bar; above them the
/// CPU's temperature when the server knows it (C4, API 32).
class GpuCard extends StatelessWidget {
  const GpuCard({
    super.key,
    required this.gpus,
    required this.checkedAt,
    this.cpuTemp,
  });
  final List<GpuInfo> gpus;
  final DateTime checkedAt;
  final double? cpuTemp;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    return SurfaceCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          CardHeader(
            title: l.systemGpus,
            note: l.systemGpuSource(
              ageText(DateTime.now().difference(checkedAt)),
            ),
          ),
          if (cpuTemp case final t?)
            InfoRow(
              key: const Key('system.cpu'),
              label: l.systemCpu,
              value: l.moreLineDegrees(t.round().toString()),
            ),
          for (final g in gpus) GpuRow(gpu: g),
        ],
      ),
    );
  }
}

String _capitalized(String s) =>
    s.isEmpty ? s : '${s[0].toUpperCase()}${s.substring(1)}';
