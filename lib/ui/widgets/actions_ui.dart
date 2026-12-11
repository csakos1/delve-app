import 'package:flutter/widgets.dart';

import '../../api/api_error.dart';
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
  ActionName.poweroff => l.actionPowerOff,
};

String actionSubtitle(AppLocalizations l, ActionName a) => switch (a) {
  ActionName.hermesRestart => l.actionHermesRestartSub,
  ActionName.updatesCheck => l.actionUpdatesCheckSub,
  ActionName.waterLevel => l.actionWaterLevelSub,
  ActionName.smartRefresh => l.actionSmartRefreshSub,
  ActionName.pacmanCache => l.actionPacmanCacheSub,
  ActionName.reboot => l.actionRebootSub,
  ActionName.poweroff => l.actionPowerOffSub,
};

IconData actionIcon(ActionName a) => switch (a) {
  ActionName.hermesRestart => DelveIcons.agent,
  ActionName.updatesCheck => DelveIcons.updateServer,
  ActionName.waterLevel => DelveIcons.water,
  ActionName.smartRefresh => DelveIcons.disk,
  ActionName.pacmanCache => DelveIcons.cleanup,
  ActionName.reboot => DelveIcons.reboot,
  ActionName.poweroff => DelveIcons.power,
};

/// The page's groups, top to bottom: the agent's, the computer's, power
/// (the power-off W2, API 34: shown when the server lists it).
const List<List<ActionName>> kActionGroups = [
  [ActionName.hermesRestart, ActionName.updatesCheck, ActionName.waterLevel],
  [ActionName.smartRefresh, ActionName.pacmanCache],
  [ActionName.reboot, ActionName.poweroff],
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
      ActionName.poweroff =>
        (last?.already ?? false)
            ? l.actionDonePowerOffAlready
            : last?.wakeCancel == 'failed'
            ? l.actionDonePowerOffWarn(last?.inS ?? 10)
            : l.actionDonePowerOff(last?.inS ?? 10),
    };

/// What the snackbar says when [name] was refused or failed: a run that
/// started after the sheet opened (409 `run_active`) is said so, not forced;
/// W2: a reboot and a power-off refuse each other (409 `going_down`).
String actionErrorText(AppLocalizations l, ActionName name, Object error) =>
    switch (error) {
      ApiRequestError(status: 409, code: 'run_active') => l.actionRunStarted,
      ApiRequestError(status: 409, code: 'busy') => l.actionBusy,
      ApiRequestError(status: 409, code: 'going_down') => l.actionGoingDown,
      ApiRequestError(status: 409, code: 'in_progress') => l.actionInProgress,
      ApiRequestError(status: 409, code: 'job_missing') => l.actionJobMissing,
      ApiRequestError(status: 409, code: 'not_installed', :final message) =>
        l.actionNotInstalled(message ?? 'not_installed'),
      _ => l.actionFailed(actionTitle(l, name), apiErrorText(l, error)),
    };
