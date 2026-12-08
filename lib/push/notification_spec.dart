import '../l10n/app_localizations.dart';
import '../ui/chat/approval_card.dart' show approvalClassLabel;
import '../ui/format.dart';
import 'push_message.dart';

/// The Android notification channels (design 18, 21e).
/// `news`: must-read stories (N2c), default importance. `terminal`: a
/// command that ended (T6), default importance. `alerts`: something wrong on
/// the machine (C3), high importance.
enum NotifyChannel {
  approvals,
  runs,
  cards,
  watches,
  system,
  news,
  terminal,
  alerts,
}

/// Action ids on a notification.
abstract final class NotifyActions {
  /// Opens the app (Android asks to unlock first), which answers `once`.
  static const allowOnce = 'allow_once';

  /// Answered in the background, also from the lock screen.
  static const deny = 'deny';
  static const open = 'open';

  /// A watch hit: opens the app, which opens the listing in the browser.
  static const openLink = 'open_link';

  /// A story: saved in the background (also from the lock screen).
  static const save = 'save';

  /// An alert: acknowledged in the background (also from the lock screen).
  static const ack = 'ack';
}

class NotifyAction {
  const NotifyAction(this.id, this.label, {required this.opensApp});
  final String id;
  final String label;

  /// Starts the app (and so needs an unlocked phone) instead of a background
  /// handler.
  final bool opensApp;
}

/// A notification, independent of the plugin that shows it (tests read
/// these; `LocalNotifications` turns them into Android notifications).
class NotificationSpec {
  const NotificationSpec({
    required this.id,
    required this.channel,
    required this.title,
    required this.body,
    required this.payload,
    this.actions = const [],
    this.countdownTo,
    this.timeoutAt,
  });

  final int id;
  final NotifyChannel channel;
  final String title;
  final String body;

  /// [PushTarget.encode].
  final String payload;
  final List<NotifyAction> actions;

  /// The header shows a live countdown to this time (the agent's deadline).
  final DateTime? countdownTo;

  /// Android removes the notification at this time (the approval window ends).
  final DateTime? timeoutAt;
}

/// "Approval needed · service restart", the command, "Agent waits · the chat title";
/// once the agent stopped waiting: "Agent stopped waiting · …" with the time
/// the approval stays answerable. Allow once / Deny / Open either way.
NotificationSpec approvalNotification(
  AppLocalizations l,
  ApprovalPush p,
  DateTime now,
) {
  final kind = approvalClassLabel(l, p.actionClass);
  final chat = p.title.trim();
  final String title;
  final String line;
  if (p.stoppedWaiting) {
    title = l.notifyLateTitle(kind);
    final until = p.expiresAt == null ? '' : clockTime(p.expiresAt!, now);
    line = chat.isEmpty
        ? l.notifyLateBodyNoChat(until)
        : l.notifyLateBody(until, chat);
  } else {
    title = l.notifyApprovalTitle(kind);
    line = chat.isEmpty
        ? l.notifyApprovalWaitsNoChat
        : l.notifyApprovalWaits(chat);
  }
  final deadline = p.hermesDeadline;
  return NotificationSpec(
    id: notificationId(p.requestId),
    channel: NotifyChannel.approvals,
    title: title,
    body: '${p.command}\n$line',
    payload: PushTarget(
      kind: 'approval',
      conversationId: p.conversationId,
      requestId: p.requestId,
    ).encode(),
    actions: [
      NotifyAction(
        NotifyActions.allowOnce,
        l.approvalAllowOnce,
        opensApp: true,
      ),
      NotifyAction(NotifyActions.deny, l.approvalDeny, opensApp: false),
      NotifyAction(NotifyActions.open, l.notifyOpen, opensApp: true),
    ],
    countdownTo: !p.stoppedWaiting && deadline != null && deadline.isAfter(now)
        ? deadline
        : null,
    timeoutAt: p.expiresAt,
  );
}

/// "Run finished · the chat title" (or "Run failed · …") with the start of the
/// answer; Open. (Reply comes later.)
NotificationSpec runDoneNotification(AppLocalizations l, RunDonePush p) {
  final chat = p.title.trim();
  final title = switch ((p.failed, chat.isEmpty)) {
    (false, false) => l.notifyRunDone(chat),
    (false, true) => l.notifyRunDoneNoChat,
    (true, false) => l.notifyRunFailed(chat),
    (true, true) => l.notifyRunFailedNoChat,
  };
  return NotificationSpec(
    id: notificationId(p.runId),
    channel: NotifyChannel.runs,
    title: title,
    body: p.preview,
    payload: PushTarget(
      kind: 'run_done',
      conversationId: p.conversationId,
    ).encode(),
    actions: [NotifyAction(NotifyActions.open, l.notifyOpen, opensApp: true)],
  );
}

/// "Water level · Siófok 98 cm", "Lake average 101 cm · −2 cm vs yesterday";
/// Open (the dashboard). One notification: the next reading replaces it.
/// "Morning brief · up 3 d 4 h" / "2 active alerts · 44 updates · no
/// incidents · llama-server running · water 98 cm"; replaces yesterday's.
NotificationSpec briefNotification(AppLocalizations l, BriefPush p) {
  final up = p.uptimeS;
  final parts = [
    if (p.lateByS case final s? when s > 0)
      l.notifyBriefLate(uptimeText(Duration(seconds: s))),
    if (p.alertsFiring case final n? when n > 0) l.briefActiveAlerts(n),
    if (p.updatesCount case final n?) l.notifyBriefUpdates(n),
    if (p.openIncidents case final n?) l.notifyBriefIncidents(n),
    if (p.llamaState case final s?) l.notifyBriefLlama(s),
    if (p.levelCm case final cm?) l.notifyBriefWater('${cm.round()}'),
  ];
  return NotificationSpec(
    id: notificationId('card:brief'),
    channel: NotifyChannel.cards,
    title: up == null
        ? l.notifyBriefTitlePlain
        : l.notifyBriefTitle(uptimeText(Duration(seconds: up))),
    body: parts.join(' · '),
    payload: const PushTarget(kind: 'card').encode(),
    actions: [NotifyAction(NotifyActions.open, l.notifyOpen, opensApp: true)],
  );
}

/// "Watch · RTX 4070 Super ≤180k" (or "Now available · …"), the listing's
/// title and price, the judge's reason under it; Open link / Open. One per
/// listing: its "now available" replaces the hit.
NotificationSpec watchNotification(AppLocalizations l, WatchPush p) {
  final line = [p.title, ?p.price].join(' · ');
  return NotificationSpec(
    id: notificationId('watch:${p.slug}:${p.item}'),
    channel: NotifyChannel.watches,
    title: p.available
        ? l.notifyWatchAvailable(p.name)
        : l.notifyWatchTitle(p.name),
    body: p.reason == null ? line : '$line\n${p.reason}',
    payload: PushTarget(kind: 'watch', slug: p.slug, url: p.url).encode(),
    actions: [
      NotifyAction(NotifyActions.openLink, l.notifyOpenLink, opensApp: true),
      NotifyAction(NotifyActions.open, l.notifyOpen, opensApp: true),
    ],
  );
}

/// D3-f: the story's title; “Sailing · Sail-World · 7 sources”, the why
/// when expanded; Save / Open. No topic colour (Android draws it). One per
/// story.
NotificationSpec newsNotification(AppLocalizations l, NewsPush p) {
  final line = [
    ?p.topic,
    ?p.publisher,
    if (p.sources > 1) l.newsSources(p.sources),
  ].join(' · ');
  final why = p.why;
  return NotificationSpec(
    id: notificationId('news:${p.item}'),
    channel: NotifyChannel.news,
    title: p.title,
    body: why == null
        ? line
        : line.isEmpty
        ? why
        : '$line\n$why',
    payload: PushTarget(kind: 'news', item: p.item, url: p.url).encode(),
    actions: [
      NotifyAction(NotifyActions.save, l.notifyNewsSave, opensApp: false),
      NotifyAction(NotifyActions.open, l.notifyOpen, opensApp: true),
    ],
  );
}

/// "Couldn't load ‹new›" with what runs now: the previous model, or nothing
/// (llama-server is stopped). One per switch; Open leads to System.
NotificationSpec modelSwitchNotification(
  AppLocalizations l,
  ModelSwitchPush p,
) => NotificationSpec(
  id: notificationId('system:switch'),
  channel: NotifyChannel.system,
  title: l.notifySwitchTitle(p.to),
  body: p.down
      ? l.notifySwitchDown
      : p.back == null
      ? l.notifySwitchBackPlain
      : l.notifySwitchBack(p.back!),
  payload: const PushTarget(kind: 'system').encode(),
  actions: [NotifyAction(NotifyActions.open, l.notifyOpen, opensApp: true)],
);

/// How the computer came up after a boot (C4): the backend's title and
/// body; one per computer (a new boot replaces it). Open leads to the
/// Timeline.
NotificationSpec bootNotification(AppLocalizations l, BootPush p) =>
    NotificationSpec(
      id: notificationId('system:boot'),
      channel: NotifyChannel.system,
      title: p.title,
      body: p.body ?? '',
      payload: const PushTarget(kind: 'boot').encode(),
      actions: [NotifyAction(NotifyActions.open, l.notifyOpen, opensApp: true)],
    );

/// “✓ Finished in 2:14” / “✗ Exit 1 after 2:14”; the command (when the push
/// carries it), then where it ran – “delve-1 · ~/delve-app” – and its last
/// progress note. One per command; Open leads to the Terminal.
NotificationSpec terminalNotification(AppLocalizations l, TerminalPush p) {
  final took = runClock(p.duration);
  final where = [if (p.place.isNotEmpty) p.place, ?p.cwd, ?p.note].join(' · ');
  return NotificationSpec(
    id: notificationId('terminal:${p.id}'),
    channel: NotifyChannel.terminal,
    title: p.ok
        ? l.notifyTerminalDone(took)
        : l.notifyTerminalFailed(p.exitCode, took),
    body: [?p.command, if (where.isNotEmpty) where].join('\n'),
    payload: PushTarget(kind: 'terminal', session: p.session).encode(),
    actions: [NotifyAction(NotifyActions.open, l.notifyOpen, opensApp: true)],
  );
}

NotificationSpec waterNotification(AppLocalizations l, WaterPush p) {
  final parts = [
    if (p.lakeAvgCm case final avg?) l.notifyWaterLake('${avg.round()}'),
    if (p.trendCm case final t?) l.notifyWaterTrend(signedCm(t)),
  ];
  return NotificationSpec(
    id: notificationId('card:water'),
    channel: NotifyChannel.cards,
    title: l.notifyWaterTitle(p.station, '${p.levelCm.round()}'),
    body: parts.join(' · '),
    payload: const PushTarget(kind: 'card').encode(),
    actions: [NotifyAction(NotifyActions.open, l.notifyOpen, opensApp: true)],
  );
}

/// The alert's own title (“/ is 93.9 % full”); “warning · 60.6 GB free ·
/// /dev/nvme2n1p2” (“Now an alert · …” once a warning got worse);
/// Acknowledge / Open. One per alert: its removal takes it away.
NotificationSpec alertNotification(AppLocalizations l, AlertPush p) {
  final word = p.escalated
      ? l.notifyAlertEscalated
      : p.alert
      ? l.alertSeverityAlert
      : l.alertSeverityWarn;
  return NotificationSpec(
    id: alertNotificationId(p.id),
    channel: NotifyChannel.alerts,
    title: p.title,
    body: [word, ?p.subtitle].join(' · '),
    payload: PushTarget(kind: 'alert', alert: p.id, place: p.target).encode(),
    actions: [
      NotifyAction(NotifyActions.ack, l.alertAck, opensApp: false),
      NotifyAction(NotifyActions.open, l.notifyOpen, opensApp: true),
    ],
  );
}
