import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../api/models/models.dart';
import '../../app/actions.dart';
import '../../app/layout.dart';
import '../../app/wake.dart';
import '../../haptics/haptics.dart';
import '../../l10n/app_localizations.dart';
import '../../theme/delve_theme.dart';
import '../desktop/layers.dart';
import '../format.dart';
import '../widgets/actions_ui.dart';
import '../widgets/delve_refresh.dart';
import '../widgets/delve_sheet.dart';
import '../widgets/page_scaffolds.dart';
import '../widgets/status_ui.dart';
import '../widgets/system_ui.dart';

/// How long the reboot's button is held before it reboots.
const Duration kRebootHold = Duration(milliseconds: 1500);

/// More → Actions (C4): what the app may ask the computer to do without the
/// model – in three cards (the agent, the computer, power), each row with
/// what it did last. A tap opens its sheet: what it does, what it would
/// end, and Run – the reboot and the power-off (W2) are held instead.
class ActionsScreen extends ConsumerStatefulWidget {
  const ActionsScreen({super.key});

  @override
  ConsumerState<ActionsScreen> createState() => _ActionsScreenState();
}

class _ActionsScreenState extends ConsumerState<ActionsScreen> {
  Future<void> _refresh() => ref.read(actionsProvider.notifier).refresh();

  Future<void> _quiet() async {
    try {
      await _refresh();
    } on Object {
      // the page shows the error
    }
  }

  Future<void> _open(ActionName name) async {
    final view = ref.read(actionsProvider);
    if (view.running(name)) return;
    final list = view.list;
    final ok = await showActionSheet(context, name, list);
    if (ok != true || !mounted) return;
    // the sheet said so: a run in progress ends
    final force = name.endsARun && (list?.activeRuns ?? 0) > 0;
    await runQuickAction(context, ref, name, force: force);
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final view = ref.watch(actionsProvider);
    final supported = ref.watch(actionsSupportedProvider);
    final desktop = DesktopLayout.of(context);
    final now = DateTime.now();
    final list = view.list;
    final error = view.error;
    final side = desktop ? DelveDesktop.contentGutter : DelveTokens.space4;

    Widget notice(Widget child) => ListView(
      padding: const EdgeInsets.all(DelveTokens.space4),
      children: [child],
    );

    final Widget content;
    if (!supported) {
      content = notice(
        StatusBanner(
          kind: StatusKind.info,
          icon: DelveIcons.updateServer,
          text: l.machineNotAvailable,
        ),
      );
    } else if (list == null && error != null) {
      content = notice(
        StatusBanner(
          kind: StatusKind.alert,
          icon: DelveIcons.error,
          text: l.actionsLoadFailed(apiErrorText(l, error)),
          actionLabel: l.retry,
          onAction: () => unawaited(_quiet()),
        ),
      );
    } else if (list == null) {
      content = const Center(child: CircularProgressIndicator());
    } else {
      final titles = [
        l.actionsSectionAgent,
        l.actionsSectionMachine,
        l.actionsSectionPower,
      ];
      content = ListView(
        key: const Key('actions.list'),
        padding: EdgeInsets.fromLTRB(
          side,
          DelveTokens.space2,
          side,
          DelveTokens.space6,
        ),
        children: [
          for (var i = 0; i < kActionGroups.length; i++)
            Padding(
              padding: EdgeInsets.only(top: i == 0 ? 0 : DelveTokens.space3),
              child: SurfaceCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    CardHeader(title: titles[i]),
                    for (final name in kActionGroups[i])
                      if (list.of(name) case final row?)
                        ActionTile(
                          key: Key('actions.row.${name.wire}'),
                          name: name,
                          row: row,
                          running: view.running(name),
                          now: now,
                          onTap: () => unawaited(_open(name)),
                        ),
                  ],
                ),
              ),
            ),
        ],
      );
    }

    final body = desktop
        ? Align(
            alignment: Alignment.topCenter,
            child: ConstrainedBox(
              key: const Key('actions.column'),
              constraints: const BoxConstraints(
                maxWidth:
                    DelveDesktop.detailColumn + 2 * DelveDesktop.contentGutter,
              ),
              child: content,
            ),
          )
        : DelveRefresh(
            onRefresh: _refresh,
            items: () => [
              for (final a
                  in ref.read(actionsProvider).list?.actions ??
                      const <ActionRow>[])
                '${a.name}:${a.last?.at.toIso8601String()}:${a.last?.result}',
            ],
            child: content,
          );
    return SubPage(
      title: l.actionsTitle,
      desktopPage: true,
      actions: [
        IconButton(
          key: const Key('actions.refresh'),
          tooltip: l.retry,
          onPressed: () => unawaited(_quiet()),
          icon: const SymbolIcon(DelveIcons.refresh),
        ),
      ],
      child: body,
    );
  }
}

/// One action: its icon, its name, and what it did last (or what it does,
/// before it was ever done); a spinner while it runs.
class ActionTile extends StatelessWidget {
  const ActionTile({
    super.key,
    required this.name,
    required this.row,
    required this.running,
    required this.now,
    required this.onTap,
  });

  final ActionName name;
  final ActionRow row;
  final bool running;
  final DateTime now;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final cs = context.colors;
    final last = row.last;
    final failed = last?.result == ActionResult.failed;
    final warn = context.status(StatusKind.warn).fg;
    final line = running
        ? l.actionRunning
        : actionLastText(l, last, now) ?? actionSubtitle(l, name);
    final content = Container(
      constraints: const BoxConstraints(minHeight: DelveTokens.touchTarget),
      padding: const EdgeInsets.symmetric(vertical: DelveTokens.space2),
      decoration: BoxDecoration(
        border: Border(top: BorderSide(color: cs.outlineVariant)),
      ),
      child: Row(
        children: [
          Padding(
            padding: const EdgeInsets.only(right: DelveTokens.space3),
            child: SymbolIcon(
              actionIcon(name),
              size: DelveTokens.iconMd,
              color: name.goesDown
                  ? context.delve.alertFg
                  : cs.onSurfaceVariant,
            ),
          ),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  actionTitle(l, name),
                  style: context.text.bodyLarge!.copyWith(color: cs.onSurface),
                ),
                Text(
                  line,
                  key: Key('actions.line.${name.wire}'),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: context.text.labelMedium!.copyWith(
                    color: failed && !running ? warn : cs.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: DelveTokens.space2),
          if (running)
            const SizedBox.square(
              dimension: DelveTokens.iconMd,
              child: CircularProgressIndicator(strokeWidth: 2),
            )
          else
            SymbolIcon(
              DelveIcons.chevronRight,
              size: DelveTokens.iconMd,
              color: context.delve.textMuted,
            ),
        ],
      ),
    );
    return InkWell(onTap: running ? null : onTap, child: content);
  }
}

/// The sheet of [name] (a dialog in the desktop layout): what it does, what
/// it would end; true when it is to be done.
Future<bool?> showActionSheet(
  BuildContext context,
  ActionName name,
  ActionList? list,
) {
  final sheet = ActionSheet(name: name, list: list);
  if (DesktopLayout.of(context)) {
    return showDesktopDialog<bool>(context, builder: (_) => sheet);
  }
  return showDelveSheet<bool>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (_) => sheet,
  );
}

class ActionSheet extends ConsumerStatefulWidget {
  const ActionSheet({super.key, required this.name, this.list});

  final ActionName name;

  /// The list when the sheet opened: the runs and the commands it would end.
  final ActionList? list;

  @override
  ConsumerState<ActionSheet> createState() => _ActionSheetState();
}

class _ActionSheetState extends ConsumerState<ActionSheet> {
  /// The cache cleanup's dry run (the others have no preview).
  Future<ActionDetail?>? _detail;

  @override
  void initState() {
    super.initState();
    if (widget.name == ActionName.pacmanCache) {
      _detail = ref.read(actionsProvider.notifier).detail(widget.name);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final name = widget.name;
    final list = widget.list;
    final active = list?.activeRuns ?? 0;
    final queued = list?.queuedRuns ?? 0;
    final jobs = list?.jobs ?? 0;
    final muted = context.text.bodyMedium!.copyWith(
      color: context.colors.onSurfaceVariant,
    );
    final warnStyle = context.text.bodyMedium!.copyWith(
      color: context.status(StatusKind.warn).fg,
    );
    void done(bool ok) => Navigator.of(context).pop(ok);

    Widget runButtons({bool enabled = true}) => Row(
      mainAxisAlignment: MainAxisAlignment.end,
      children: [
        TextButton(onPressed: () => done(false), child: Text(l.cancel)),
        const SizedBox(width: DelveTokens.space2),
        FilledButton(
          key: const Key('actions.sheet.run'),
          onPressed: enabled ? () => done(true) : null,
          child: Text(l.actionRun),
        ),
      ],
    );

    final children = <Widget>[
      Text(actionSubtitle(l, name), style: muted),
      const SizedBox(height: DelveTokens.space3),
    ];
    if (name.goesDown) {
      final stops = [
        if (active > 0) l.actionRebootRuns(active),
        if (queued > 0) l.actionRebootQueued(queued),
        if (jobs > 0) l.actionRebootJobs(jobs),
        l.actionRebootTerminal,
      ];
      // W2: with a waking device the computer can be started from here
      final wake = ref.watch(wakeProvider.select((v) => v.target != null));
      final reboot = name == ActionName.reboot;
      children.addAll([
        Text(l.actionRebootStops, style: context.text.labelLarge),
        const SizedBox(height: DelveTokens.space1),
        for (final s in stops)
          Padding(
            padding: const EdgeInsets.only(bottom: 2),
            child: Text('•  $s', style: muted),
          ),
        const SizedBox(height: DelveTokens.space2),
        Text(
          switch ((reboot, wake)) {
            (true, true) => l.actionRebootWake,
            (true, false) => l.actionRebootNoWake,
            (false, true) => l.actionPowerOffWake,
            (false, false) => l.actionPowerOffNoWake,
          },
          key: Key(wake ? 'actions.wake' : 'actions.nowake'),
          style: wake ? muted : warnStyle,
        ),
        const SizedBox(height: DelveTokens.space4),
        HoldToReboot(
          key: Key('actions.${name.wire}.hold'),
          label: reboot ? l.actionRebootHold : l.actionPowerOffHold,
          onConfirmed: () => done(true),
        ),
      ]);
    } else {
      if (name.endsARun && active > 0) {
        children.add(Text(l.actionEndsRun, style: warnStyle));
      }
      if (name.endsARun && queued > 0) {
        children.add(Text(l.actionQueuedWait(queued), style: muted));
      }
      if (name == ActionName.pacmanCache) {
        children.add(
          FutureBuilder<ActionDetail?>(
            future: _detail,
            builder: (context, snap) {
              final preview = snap.data?.preview;
              final waiting = snap.connectionState != ConnectionState.done;
              final String text;
              var enabled = false;
              if (waiting) {
                text = l.actionCacheChecking;
              } else if (preview == null) {
                text = l.actionCacheUnknown;
                enabled = true; // the computer decides
              } else if (preview.busy) {
                text = l.actionBusy;
              } else if (preview.packages == 0) {
                text = l.actionCacheNothing;
              } else {
                text = l.actionCachePreview(
                  preview.packages,
                  diskSize(preview.bytes),
                );
                enabled = true;
              }
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    text,
                    key: const Key('actions.preview'),
                    style: context.text.bodyLarge,
                  ),
                  const SizedBox(height: DelveTokens.space4),
                  runButtons(enabled: enabled),
                ],
              );
            },
          ),
        );
      } else {
        children.addAll([
          const SizedBox(height: DelveTokens.space2),
          runButtons(),
        ]);
      }
    }

    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(
          DelveTokens.space4,
          DelveTokens.space4,
          DelveTokens.space4,
          DelveTokens.space4,
        ),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  SymbolIcon(
                    actionIcon(name),
                    color: name.goesDown
                        ? context.delve.alertFg
                        : context.colors.onSurface,
                  ),
                  const SizedBox(width: DelveTokens.space3),
                  Expanded(
                    child: Text(switch (name) {
                      ActionName.reboot => l.actionRebootTitle,
                      ActionName.poweroff => l.actionPowerOffTitle,
                      _ => actionTitle(l, name),
                    }, style: context.text.titleLarge),
                  ),
                ],
              ),
              const SizedBox(height: DelveTokens.space3),
              ...children,
            ],
          ),
        ),
      ),
    );
  }
}

/// The reboot's button – and the power-off's (W2, with its own [label]):
/// held for [kRebootHold] it confirms – it fills while held (the `charge`
/// rising), fires with `fire`; let go before, it empties and nothing
/// happens.
class HoldToReboot extends StatefulWidget {
  const HoldToReboot({
    super.key = const Key('actions.reboot.hold'),
    required this.onConfirmed,
    this.label,
  });

  final VoidCallback onConfirmed;

  /// "Hold to reboot" when null.
  final String? label;

  @override
  State<HoldToReboot> createState() => _HoldToRebootState();
}

class _HoldToRebootState extends State<HoldToReboot>
    with SingleTickerProviderStateMixin {
  // made in initState: a lazy one would be made (a ticker!) in dispose
  late final AnimationController _fill;

  bool _holding = false;

  @override
  void initState() {
    super.initState();
    _fill = AnimationController(
      vsync: this,
      duration: kRebootHold,
      reverseDuration: const Duration(milliseconds: 250),
    )..addStatusListener(_status);
  }

  bool _fired = false;

  void _status(AnimationStatus s) {
    if (s != AnimationStatus.completed || _fired || !mounted) return;
    _fired = true;
    _holding = false;
    context.haptic(HapticRecipe.fire);
    widget.onConfirmed();
  }

  void _down(PointerDownEvent _) {
    if (_fired) return;
    setState(() => _holding = true);
    context.haptic(HapticRecipe.charge);
    unawaited(_fill.forward());
  }

  void _up(PointerEvent _) {
    if (_fired || !_holding) return;
    setState(() => _holding = false);
    context.hapticCancel();
    unawaited(_fill.reverse());
  }

  @override
  void dispose() {
    _fill.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final alert = context.delve.alertFg;
    final label = widget.label ?? l.actionRebootHold;
    return Listener(
      onPointerDown: _down,
      onPointerUp: _up,
      onPointerCancel: _up,
      child: Semantics(
        button: true,
        label: label,
        child: ClipRRect(
          borderRadius: BorderRadius.circular(DelveTokens.rmd),
          child: SizedBox(
            height: DelveTokens.touchTarget,
            child: AnimatedBuilder(
              animation: _fill,
              builder: (context, _) => Stack(
                fit: StackFit.expand,
                children: [
                  ColoredBox(color: alert.withValues(alpha: 0.16)),
                  FractionallySizedBox(
                    alignment: Alignment.centerLeft,
                    widthFactor: _fill.value,
                    child: ColoredBox(color: alert),
                  ),
                  Center(
                    child: Text(
                      _holding ? l.actionRebootHolding : label,
                      style: context.text.labelLarge!.copyWith(
                        color: _fill.value > 0.5
                            ? context.colors.onError
                            : alert,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Does [name] and says in a snackbar what came of it; a run that started
/// after the sheet opened (409 `run_active`) is said so, not forced.
Future<void> runQuickAction(
  BuildContext context,
  WidgetRef ref,
  ActionName name, {
  required bool force,
}) async {
  final l = AppLocalizations.of(context);
  final messenger = ScaffoldMessenger.of(context);
  final controller = ref.read(actionsProvider.notifier);
  String text;
  var ok = false;
  try {
    final row = await controller.run(name, force: force);
    if (row == null) return;
    text = actionDoneText(l, name, row.last);
    ok = true;
  } on Object catch (e) {
    text = actionErrorText(l, name, e);
  }
  if (context.mounted) {
    context.haptic(ok ? HapticRecipe.confirm : HapticRecipe.reject);
  }
  messenger.showSnackBar(SnackBar(content: Text(text)));
}
