import 'package:flutter/widgets.dart';

import '../../api/models/models.dart';
import '../../l10n/app_localizations.dart';
import '../format.dart';
import 'page_scaffolds.dart';

/// The quick actions' names, what each does, and their icons (C4).
String actionTitle(AppLocalizations l, ActionName a) => switch (a) {
  ActionName.hermesRestart => l.actionHermesRestart,
  ActionName.updatesCheck => l.actionUpdatesCheck,
  ActionName.waterLevel => l.actionWaterLevel,
  ActionName.smartRefresh => l.actionSmartRefresh,
  ActionName.pacmanCache => l.actionPacmanCache,
  ActionName.reboot => l.actionReboot,
};

String actionSubtitle(AppLocalizations l, ActionName a) => switch (a) {
  ActionName.hermesRestart => l.actionHermesRestartSub,
  ActionName.updatesCheck => l.actionUpdatesCheckSub,
  ActionName.waterLevel => l.actionWaterLevelSub,
  ActionName.smartRefresh => l.actionSmartRefreshSub,
  ActionName.pacmanCache => l.actionPacmanCacheSub,
  ActionName.reboot => l.actionRebootSub,
};

IconData actionIcon(ActionName a) => switch (a) {
  ActionName.hermesRestart => DelveIcons.agent,
  ActionName.updatesCheck => DelveIcons.updateServer,
  ActionName.waterLevel => DelveIcons.water,
  ActionName.smartRefresh => DelveIcons.disk,
  ActionName.pacmanCache => DelveIcons.cleanup,
  ActionName.reboot => DelveIcons.reboot,
};

/// The page's groups, top to bottom: the agent's, the computer's, power.
const List<List<ActionName>> kActionGroups = [
  [ActionName.hermesRestart, ActionName.updatesCheck, ActionName.waterLevel],
  [ActionName.smartRefresh, ActionName.pacmanCache],
  [ActionName.reboot],
];

/// What an action did last, as its row says it: `17:05 · done`,
/// `17:05 · 2.3 GB freed`, `17:05 · started`, `17:05 · failed`; null when
/// it was never done.
String? actionLastText(AppLocalizations l, ActionLast? last, DateTime now) {
  if (last == null) return null;
  final time = clockTime(last.at, now);
  return switch (last.result) {
    ActionResult.failed => l.actionLastFailed(time),
    ActionResult.started => l.actionLastStarted(time),
    ActionResult.ok => switch (last.bytes) {
      final b? when b > 0 => l.actionLastCache(time, diskSize(b)),
      _ => l.actionLastDone(time),
    },
  };
}

/// What the snackbar says when [name] was done: what came of it.
String actionDoneText(AppLocalizations l, ActionName name, ActionLast? last) =>
    switch (name) {
      ActionName.hermesRestart => l.actionDoneHermes,
      ActionName.updatesCheck => l.actionDoneUpdates,
      ActionName.waterLevel => l.actionDoneWater,
      ActionName.smartRefresh => l.actionDoneSmart,
      ActionName.pacmanCache => l.actionDoneCache(
        last?.removed ?? 0,
        diskSize(last?.bytes ?? 0),
      ),
      ActionName.reboot =>
        (last?.already ?? false)
            ? l.actionDoneRebootAlready
            : l.actionDoneReboot(last?.inS ?? 10),
    };
