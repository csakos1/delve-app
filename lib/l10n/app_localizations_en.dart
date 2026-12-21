// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class AppLocalizationsEn extends AppLocalizations {
  AppLocalizationsEn([String locale = 'en']) : super(locale);

  @override
  String get appTitle => 'Delve';

  @override
  String get navChats => 'Chats';

  @override
  String get navDashboard => 'Dashboard';

  @override
  String get navApprovals => 'Approvals';

  @override
  String get navMore => 'More';

  @override
  String approvalsBadge(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count approvals waiting',
      one: '1 approval waiting',
    );
    return '$_temp0';
  }

  @override
  String get moreSystem => 'System';

  @override
  String get moreSystemSub => 'llama-server, Hermes, backend';

  @override
  String get moreSchedules => 'Schedules';

  @override
  String get moreSchedulesSub => 'Recurring prompts';

  @override
  String get moreObservability => 'Observability';

  @override
  String get moreObservabilitySub => 'Throughput, tokens, runs';

  @override
  String get moreSettings => 'Settings';

  @override
  String get moreSettingsSub => 'Server, device, about';

  @override
  String get newChat => 'New chat';

  @override
  String get chatTitle => 'Chat';

  @override
  String get back => 'Back';

  @override
  String get pairTitle => 'Pair this phone';

  @override
  String get pairTitleComputer => 'Pair this computer';

  @override
  String get pairTitleTablet => 'Pair this iPad';

  @override
  String get pairIntro =>
      'Connect to your Delve server over Tailscale. Get an 8-digit code on the desktop with: sudo delve pair';

  @override
  String get pairServerUrl => 'Server URL';

  @override
  String get pairServerUrlHint => 'https://archlinux.<tailnet>.ts.net';

  @override
  String get pairServerUrlHelper => 'Your desktop\'s Tailscale address';

  @override
  String get pairUrlInvalid => 'Not a valid address';

  @override
  String get pairUrlNotHttps => 'Use the https:// address';

  @override
  String get pairUrlNotTailnet =>
      'Use the desktop\'s Tailscale name (….ts.net)';

  @override
  String get pairCode => 'Pairing code';

  @override
  String get pairCodeHelper => '8 digits, valid for 10 minutes';

  @override
  String get pairCodeInvalid => 'Invalid or expired code';

  @override
  String get pairButton => 'Pair';

  @override
  String pairButtonWait(int seconds) {
    return 'Pair · $seconds s';
  }

  @override
  String pairRateLimited(int seconds) {
    return 'Too many attempts — try again in $seconds s';
  }

  @override
  String get pairUnreachable => 'Can\'t reach the server — is Tailscale on?';

  @override
  String pairFailed(String reason) {
    return 'Pairing failed: $reason';
  }

  @override
  String pairFailedServer(int status) {
    return 'server error (HTTP $status)';
  }

  @override
  String get pairFailedNotDelve =>
      'unexpected answer — is this the Delve server?';

  @override
  String get pairFootnote => 'Traffic stays inside your tailnet.';

  @override
  String get pairNoteUnpaired =>
      'This phone was unpaired. Pair again with a new code.';

  @override
  String get pairNoteUnpairedLocally =>
      'Unpaired on this phone, but the server could not be reached. Revoke the old token there: sudo delve token list, then sudo delve token revoke <id>.';

  @override
  String get pairNoteRevoked =>
      'The server no longer accepts this phone\'s token. Pair again with a new code.';

  @override
  String get retry => 'Retry';

  @override
  String get cancel => 'Cancel';

  @override
  String get copied => 'Copied';

  @override
  String get copy => 'Copy';

  @override
  String get settingsServer => 'Server';

  @override
  String get settingsServerUrl => 'Server URL';

  @override
  String get settingsThisDevice => 'This device';

  @override
  String settingsPairedSeen(String date, String seen) {
    return 'Paired $date · last seen $seen';
  }

  @override
  String get settingsSeenNow => 'now';

  @override
  String settingsSeenMinutes(int minutes) {
    return '$minutes min ago';
  }

  @override
  String get settingsSeenNever => 'never';

  @override
  String get settingsThinkingRoute => 'Thinking route';

  @override
  String get settingsStatus => 'Status';

  @override
  String get settingsRouteOk => 'OK';

  @override
  String settingsRouteOkDetail(String time) {
    return 'Last thinking run at $time used the thinking model';
  }

  @override
  String get settingsRouteFailed => 'Check failed';

  @override
  String settingsRouteFailedDetail(String time) {
    return 'Last thinking run at $time did not use the thinking model';
  }

  @override
  String get settingsRouteNone => 'No data';

  @override
  String get settingsRouteNoneDetail =>
      'No thinking run since the server started';

  @override
  String get settingsCheckAgain => 'Check again';

  @override
  String get settingsVersions => 'Versions';

  @override
  String get settingsApp => 'App';

  @override
  String get settingsServerVersion => 'Server';

  @override
  String get settingsApiRevision => 'API revision';

  @override
  String get settingsHermes => 'Hermes Agent';

  @override
  String get settingsHermesDown => 'down';

  @override
  String get settingsUnknown => '—';

  @override
  String settingsLoadFailed(String reason) {
    return 'Couldn\'t load: $reason';
  }

  @override
  String get settingsUnpair => 'Unpair this device';

  @override
  String get settingsUnpairNote =>
      'You will need a new pairing code to connect again.';

  @override
  String get unpairDialogTitle => 'Unpair this device?';

  @override
  String get unpairDialogBody =>
      'The server stops accepting this phone and the local copy of your chats is deleted. You will need a new pairing code to connect again.';

  @override
  String get unpairDialogConfirm => 'Unpair';

  @override
  String get tooOldTitle => 'Server version too old for this app';

  @override
  String tooOldBody(String app, int min) {
    return 'Delve $app needs API revision $min or newer. Update the Delve server on your desktop, then try again.';
  }

  @override
  String get tooOldThisApp => 'This app';

  @override
  String tooOldNeeds(String app, int min) {
    return '$app · needs API ≥ $min';
  }

  @override
  String get tooOldServer => 'Server';

  @override
  String tooOldServerValue(String version, int revision) {
    return '$version · API $revision';
  }

  @override
  String get tooOldServerUrl => 'Server URL';

  @override
  String tooOldStillOld(int revision) {
    return 'The server still reports API revision $revision';
  }

  @override
  String get tooOldPairOther => 'Pair with another server';

  @override
  String get settingsConnection => 'Connection';

  @override
  String get settingsNotes => 'Notes';

  @override
  String settingsNotesCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count notes',
      one: '1 note',
    );
    return '$_temp0';
  }

  @override
  String settingsNotesWaiting(int count) {
    return '$count to upload';
  }

  @override
  String settingsNotesSynced(String time) {
    return 'synced $time';
  }

  @override
  String settingsNotesFailed(String time) {
    return 'didn\'t sync $time';
  }

  @override
  String get settingsNotesNever => 'not synced yet';

  @override
  String get settingsNotesPhoneOnly =>
      'on this phone only – the computer\'s Delve needs an update';

  @override
  String get connLive => 'Live';

  @override
  String connLiveSince(String time) {
    return 'Live since $time';
  }

  @override
  String get connReloading => 'Live · reloading after a server restart';

  @override
  String get connConnecting => 'Connecting…';

  @override
  String connRetrying(String problem, int attempt) {
    return '$problem Retrying (attempt $attempt).';
  }

  @override
  String get connOffline => 'Not connected';

  @override
  String get connPaused => 'Disconnected while the app is in the background';

  @override
  String get connAuthFailed => 'The server refused this device\'s token';

  @override
  String get connUnreachable => 'Can\'t reach the server — is Tailscale on?';

  @override
  String get connRejected =>
      'The server is reachable, but Delve isn\'t answering.';

  @override
  String get connHelloTimeout => 'The server didn\'t answer in time.';

  @override
  String get connSilent => 'The connection went silent.';

  @override
  String get connClosed => 'The server closed the connection.';

  @override
  String get connResyncFailed => 'Reloading after a server restart failed.';

  @override
  String get chipLive => 'Live';

  @override
  String get chipConnecting => 'Connecting';

  @override
  String get chipRetrying => 'Retrying';

  @override
  String get chipOffline => 'Offline';

  @override
  String get chipRefused => 'Refused';

  @override
  String get logTitle => 'Connection log';

  @override
  String get logEmpty => 'Nothing logged yet';

  @override
  String get logReconnectNow => 'Reconnect now';

  @override
  String get logKindConnecting => 'Connecting';

  @override
  String get logKindConnected => 'Connected';

  @override
  String get logKindResync => 'Reloaded';

  @override
  String get logKindClosed => 'Closed';

  @override
  String get logKindFailed => 'Failed';

  @override
  String get logKindBackoff => 'Waiting';

  @override
  String get logKindPaused => 'Paused';

  @override
  String get logKindResumed => 'Resumed';

  @override
  String get logKindAuthFailed => 'Token refused';

  @override
  String get logKindOutbox => 'Outbox';

  @override
  String get logKindHermes => 'Hermes';

  @override
  String get logKindServerError => 'Server error';

  @override
  String get logKindProtocol => 'Protocol';

  @override
  String get logKindNotes => 'Notes';

  @override
  String get logKindNotesFailed => 'Notes didn\'t sync';

  @override
  String get chatsSearch => 'Search chats';

  @override
  String get chatsSearchClose => 'Close search';

  @override
  String get chatsSearchHint => 'Search titles and messages';

  @override
  String get chatsSearchClear => 'Clear';

  @override
  String chatsNoMatch(String query) {
    return 'No chats match “$query”';
  }

  @override
  String get chatsEmptyTitle => 'No chats yet';

  @override
  String get chatsEmptyBody =>
      'Ask your agent anything. Runs happen on your desktop; this phone only talks to it over Tailscale.';

  @override
  String get chatsMarkerApproval => 'approval needed';

  @override
  String get chatsMarkerRunning => 'running';

  @override
  String chatsMarkerRunningQueued(int count) {
    return 'running · $count queued';
  }

  @override
  String get chatsMarkerWaiting => 'queued';

  @override
  String chatsSectionNow(int count) {
    return 'Now · $count';
  }

  @override
  String get chatsSectionRecent => 'Recent';

  @override
  String get chatsDetails => 'Details';

  @override
  String get chatsArchive => 'Archive';

  @override
  String get chatsArchived => 'Chat archived';

  @override
  String get chatsUndo => 'Undo';

  @override
  String chatsArchiveFailed(String reason) {
    return 'Couldn\'t archive: $reason';
  }

  @override
  String chatsRefreshFailed(String reason) {
    return 'Couldn\'t refresh: $reason';
  }

  @override
  String errorRateLimited(int seconds) {
    return 'too many requests, try again in $seconds s';
  }

  @override
  String errorHttp(String status) {
    return 'server error (HTTP $status)';
  }

  @override
  String get errorCancelled => 'cancelled';

  @override
  String get moreArchived => 'Archived chats';

  @override
  String get moreArchivedSub => 'Chats you swiped away';

  @override
  String get archivedEmpty =>
      'No archived chats. Swipe a chat to the left on the Chats screen to archive it.';

  @override
  String get archivedRestore => 'Restore';

  @override
  String get archivedRestored => 'Chat restored';

  @override
  String chatsArchivedStrip(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Archived · $count chats',
      one: 'Archived · 1 chat',
    );
    return '$_temp0';
  }

  @override
  String get chatsArchivedHint => 'Swipe right to restore';

  @override
  String get chatsArchivedEmpty => 'No archived chats';

  @override
  String get chatsArchivedEmptyAgent => 'No archived Agent chats';

  @override
  String get chatsArchivedEmptyGeneral => 'No archived General chats';

  @override
  String get chatsArchivedEmptyBody =>
      'Swipe a chat in the list to archive it. Archived chats keep everything and can be restored.';

  @override
  String archivedRestoreFailed(String reason) {
    return 'Couldn\'t restore: $reason';
  }

  @override
  String get chatCopied => 'Copied';

  @override
  String get chatCopyMarkdown => 'Copy as Markdown';

  @override
  String get chatQuote => 'Quote';

  @override
  String get chatSelectText => 'Select text';

  @override
  String get chatLinkCopied => 'Link copied';

  @override
  String get chatCodeCopy => 'Copy code';

  @override
  String get chatCodeLabel => 'code';

  @override
  String get chatNotConnected => 'not connected to the server';

  @override
  String get chatNoAnswer => 'the server did not answer';

  @override
  String chatStopFailed(String reason) {
    return 'Couldn\'t stop: $reason';
  }

  @override
  String get chatRunStopped => 'Run stopped';

  @override
  String chatStepsEarlier(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count earlier steps',
      one: '1 earlier step',
    );
    return '$_temp0';
  }

  @override
  String chatStepsFailed(int count) {
    return '$count failed';
  }

  @override
  String chatRunWaiting(String clock) {
    return 'waiting for approval · $clock';
  }

  @override
  String get chatRunQueued => 'queued';

  @override
  String get runPulseDelving => 'Delving';

  @override
  String get runPulseDiggingIn => 'Digging in';

  @override
  String get runPulsePondering => 'Pondering';

  @override
  String get runPulseMulling => 'Mulling it over';

  @override
  String get runPulseConnecting => 'Connecting the dots';

  @override
  String get runPulseTinkering => 'Tinkering';

  @override
  String get runPulseBrewing => 'Brewing';

  @override
  String chatContextWarn(int pct) {
    return 'Context $pct% full — consider a new chat';
  }

  @override
  String newChatIntro(String host) {
    return 'Your agent on $host · over Tailscale';
  }

  @override
  String get newChatIntroNoHost => 'Your agent, over Tailscale';

  @override
  String get composerHint => 'Message Delve…';

  @override
  String get composerSend => 'Send';

  @override
  String get composerStop => 'Stop run';

  @override
  String get composerAttach => 'Add a photo or file';

  @override
  String composerQueued(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count more messages queued',
      one: '1 more message queued',
    );
    return '$_temp0';
  }

  @override
  String get attachPhotos => 'Photos';

  @override
  String get attachCamera => 'Camera';

  @override
  String get attachFile => 'File';

  @override
  String attachLimit(int max) {
    return 'Up to $max attachments per message';
  }

  @override
  String attachLeftOut(int count, int max) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count were left out: up to $max per message',
      one: '1 was left out: up to $max per message',
    );
    return '$_temp0';
  }

  @override
  String get attachNeedsConnection => 'Attachments need a live connection';

  @override
  String attachUploading(String name) {
    return 'Uploading $name';
  }

  @override
  String attachFailedRetry(String name) {
    return '$name: not uploaded, tap to retry';
  }

  @override
  String get attachFailedShort => 'Not uploaded · tap to retry';

  @override
  String attachTooLarge(String size) {
    return 'Too large (max $size)';
  }

  @override
  String get attachUnreadable => 'Not a readable image';

  @override
  String attachRemove(String name) {
    return 'Remove $name';
  }

  @override
  String attachImage(String name) {
    return 'Image $name';
  }

  @override
  String get attachGone => 'No longer available';

  @override
  String get attachSendAgain => 'Send again';

  @override
  String get attachAdded => 'Added to your message';

  @override
  String attachPickFailed(String reason) {
    return 'Could not open the picker: $reason';
  }

  @override
  String attachCopyFailed(String reason) {
    return 'Could not add it again: $reason';
  }

  @override
  String get attachLoadFailed => 'Could not load the image';

  @override
  String get outboxWaiting => 'Waiting for the connection';

  @override
  String get outboxSending => 'Sending…';

  @override
  String get outboxFailed => 'Not sent';

  @override
  String outboxFailedWhy(String reason) {
    return 'Not sent: $reason';
  }

  @override
  String get outboxRetry => 'Retry';

  @override
  String get outboxDiscard => 'Discard';

  @override
  String get stepRunning => 'Running';

  @override
  String get stepWaiting => 'Approval needed';

  @override
  String get stepOk => 'OK';

  @override
  String get stepError => 'Error';

  @override
  String get stepCancelled => 'Cancelled';

  @override
  String get stepDenied => 'Denied';

  @override
  String get stepTimeout => 'Timed out';

  @override
  String get stepBlocked => 'Blocked';

  @override
  String get stepCancelledNote => 'Run stopped before this step finished.';

  @override
  String get stepDeniedNote => 'Not run. The agent was told it was denied.';

  @override
  String get stepBlockedNote =>
      'Matched a deny rule · never asks for approval.';

  @override
  String get stepWaitingNote => 'The agent waits for your approval.';

  @override
  String get showMore => 'Show more';

  @override
  String get runFailed => 'Run failed';

  @override
  String get runRetry => 'Retry';

  @override
  String get runFailedUnknown => 'The run ended with an error.';

  @override
  String get runFailedLost => 'The agent restarted and lost this run.';

  @override
  String get runFailedUnstable => 'The connection to the agent kept dropping.';

  @override
  String runFailedHermes(String code) {
    return 'The agent refused the run ($code).';
  }

  @override
  String get approvalNeeded => 'Approval needed';

  @override
  String get approvalStoppedWaiting => 'Agent stopped waiting';

  @override
  String approvalWaits(String time) {
    return 'Agent waits $time';
  }

  @override
  String approvalLateBody(String time) {
    return 'Agent stopped waiting. You can still approve until $time — Delve will run it in a follow-up.';
  }

  @override
  String approvalClosed(String time) {
    return 'The approval window closed at $time.';
  }

  @override
  String get approvalAllowOnce => 'Allow once';

  @override
  String get approvalDeny => 'Deny';

  @override
  String get approvalAllowSession => 'Allow for session';

  @override
  String get approvalOffline =>
      'Not connected — you can answer once the connection is back.';

  @override
  String approvalFailed(String reason) {
    return 'Couldn\'t answer: $reason';
  }

  @override
  String get approvalClassPkgUpgrade => 'package upgrade';

  @override
  String get approvalClassServiceRestart => 'service restart';

  @override
  String get approvalClassDeleteKill => 'delete / kill';

  @override
  String get approvalClassOther => 'command';

  @override
  String get approvalApproved => 'Approved';

  @override
  String get approvalApprovedLate => 'Approved late';

  @override
  String get approvalRanLater => 'Ran in a follow-up';

  @override
  String get approvalSuperseded => 'Follow-up ran something else';

  @override
  String get approvalDenied => 'Denied';

  @override
  String get approvalExpired => 'Expired';

  @override
  String get approvalCancelled => 'Cancelled';

  @override
  String get approvalByYou => 'by you';

  @override
  String approvalBy(String name) {
    return 'by $name';
  }

  @override
  String get approvalsPending => 'Pending';

  @override
  String get approvalsExpired => 'Expired in agent — still approvable';

  @override
  String get approvalsRecent => 'Recent';

  @override
  String get approvalsNothingWaiting => 'Nothing is waiting for you.';

  @override
  String get approvalsEmptyTitle => 'Nothing to approve';

  @override
  String get approvalsEmptyBody =>
      'Commands the agent wants your OK for show up here.';

  @override
  String approvalsRefreshFailed(String reason) {
    return 'Couldn\'t reload: $reason';
  }

  @override
  String get approvalsLateStarted => 'Approved — Delve runs it in a follow-up.';

  @override
  String approvalsExpiredUntil(String time) {
    return 'Expired in agent · approvable until $time';
  }

  @override
  String approvalsClosedAt(String time) {
    return 'Expired in agent · closed at $time';
  }

  @override
  String get approvalsMore => 'More options';

  @override
  String get approvalsOpenChat => 'Open chat';

  @override
  String get approvalsWhoYou => 'You';

  @override
  String get approvalsWhoAuto => 'Delve (follow-up)';

  @override
  String get chatFollowUp => 'Follow-up run: approved';

  @override
  String get composerThinking => 'Thinking';

  @override
  String get composerThinkingCaption => 'Applies to your next message';

  @override
  String thinkingFailed(String reason) {
    return 'Couldn\'t switch Thinking: $reason';
  }

  @override
  String get thinkingNow => 'Thinking…';

  @override
  String thinkingTokens(String count) {
    return '$count tok';
  }

  @override
  String get thinkingThought => 'Thought';

  @override
  String thinkingThoughtFor(String time) {
    return 'Thought for $time';
  }

  @override
  String get thinkingShowAll => 'Show all';

  @override
  String get close => 'Close';

  @override
  String get usageNoContext => '—';

  @override
  String get usageTitle => 'Usage';

  @override
  String usageRunCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count runs',
      one: '1 run',
    );
    return '$_temp0';
  }

  @override
  String usageLoadFailed(String reason) {
    return 'Couldn\'t load usage: $reason';
  }

  @override
  String get usageInput => 'Input';

  @override
  String get usageOutput => 'Output';

  @override
  String get usageCacheRead => 'Cache read';

  @override
  String get usageTotal => 'Total';

  @override
  String get usageContext => 'Context';

  @override
  String get usageWarnMark => '75% · warn';

  @override
  String get usageRuns => 'Runs';

  @override
  String get usageNewestFirst => 'newest first';

  @override
  String get usageNoRuns => 'No runs yet.';

  @override
  String get usagePrefillNote =>
      'Prefill speed is shown only for prompts of 500 tokens or more.';

  @override
  String usageRun(int number) {
    return 'Run $number';
  }

  @override
  String usageRunState(int number, String state) {
    return 'Run $number · $state';
  }

  @override
  String get usageRunFailed => 'failed';

  @override
  String get usageRunStopped => 'stopped';

  @override
  String get usageRunQueued => 'queued';

  @override
  String get usageRunRunning => 'running';

  @override
  String usageIn(String count) {
    return 'in $count';
  }

  @override
  String usageOut(String count) {
    return 'out $count';
  }

  @override
  String get usagePrefill => 'Prefill';

  @override
  String get usageGeneration => 'Generation';

  @override
  String get usageFirstToken => 'First token';

  @override
  String contextChipSemantics(int percent) {
    return 'Context $percent percent, opens usage';
  }

  @override
  String contextChipWarn(int percent) {
    return 'Context $percent percent, almost full, opens usage';
  }

  @override
  String get contextChipEmpty => 'Context not measured yet, opens usage';

  @override
  String notifyApprovalTitle(String kind) {
    return 'Approval needed · $kind';
  }

  @override
  String notifyApprovalWaits(String chat) {
    return 'Agent waits · $chat';
  }

  @override
  String get notifyApprovalWaitsNoChat => 'Agent waits';

  @override
  String notifyLateTitle(String kind) {
    return 'Agent stopped waiting · $kind';
  }

  @override
  String notifyLateBody(String time, String chat) {
    return 'Approvable until $time · $chat';
  }

  @override
  String notifyLateBodyNoChat(String time) {
    return 'Approvable until $time';
  }

  @override
  String notifyRunDone(String chat) {
    return 'Run finished · $chat';
  }

  @override
  String get notifyRunDoneNoChat => 'Run finished';

  @override
  String notifyRunFailed(String chat) {
    return 'Run failed · $chat';
  }

  @override
  String get notifyRunFailedNoChat => 'Run failed';

  @override
  String get notifyOpen => 'Open';

  @override
  String get notifyChannelApprovals => 'Approvals';

  @override
  String get notifyChannelApprovalsDesc => 'Commands waiting for your OK';

  @override
  String get notifyChannelRuns => 'Finished runs';

  @override
  String get notifyChannelRunsDesc =>
      'Answers that arrive while Delve is in the background';

  @override
  String get settingsNotifications => 'Notifications';

  @override
  String get settingsNotifyApprovals => 'Approvals';

  @override
  String get settingsNotifyApprovalsSub =>
      'Allow once / Deny from the notification';

  @override
  String get settingsNotifyRunDone => 'Run finished';

  @override
  String get settingsNotifyRunDoneSub =>
      'Only when the app is in the background';

  @override
  String get settingsNotifyWater => 'Water level';

  @override
  String get settingsNotifyBrief => 'Morning brief';

  @override
  String get settingsNotifyBriefSub => 'After each morning brief';

  @override
  String get settingsNotifyPermissionOff =>
      'Notifications are off for Delve on this phone.';

  @override
  String get settingsNotifyAllow => 'Allow';

  @override
  String get settingsNotifyNoServer =>
      'The server can\'t send notifications yet (no Firebase key).';

  @override
  String get settingsNotifyNoApp =>
      'This build can\'t receive notifications (no Firebase configuration).';

  @override
  String settingsNotifySaveFailed(String reason) {
    return 'Couldn\'t save: $reason';
  }

  @override
  String dashUpdated(String time) {
    return 'Updated $time';
  }

  @override
  String get dashConnected => 'Connected · tailnet';

  @override
  String get dashWaterTitle => 'Lake Balaton water level';

  @override
  String dashToday(String time) {
    return 'today $time';
  }

  @override
  String get dashCm => 'cm';

  @override
  String get dashLakeAverage => 'Lake average';

  @override
  String get dashVsYesterday => 'vs yesterday';

  @override
  String get dashWaterEmpty =>
      'No water reading yet. It arrives after the next scheduled reading.';

  @override
  String notifyWaterTitle(String station, String level) {
    return 'Water level · $station $level cm';
  }

  @override
  String notifyWaterLake(String level) {
    return 'Lake average $level cm';
  }

  @override
  String notifyWaterTrend(String change) {
    return '$change cm vs yesterday';
  }

  @override
  String get notifyChannelCards => 'Water level';

  @override
  String get notifyChannelCardsDesc => 'After each scheduled reading';

  @override
  String get settingsNotifyWaterSub => 'After each scheduled reading';

  @override
  String systemChecked(String time) {
    return 'checked $time';
  }

  @override
  String get systemHermes => 'Hermes Agent';

  @override
  String get systemStatus => 'Status';

  @override
  String get systemVersion => 'Version';

  @override
  String get systemUptime => 'Uptime';

  @override
  String get systemQueue => 'Queue';

  @override
  String systemQueueActive(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count runs active',
      one: '1 run active',
    );
    return '$_temp0';
  }

  @override
  String systemQueueQueued(int count) {
    return '$count queued';
  }

  @override
  String get systemLlama => 'llama-server';

  @override
  String get systemModel => 'Model';

  @override
  String get systemContext => 'Context';

  @override
  String get systemSlots => 'Slots';

  @override
  String get systemGeneration => 'Generation';

  @override
  String systemSince(String time) {
    return 'since $time';
  }

  @override
  String systemTokens(String tokens) {
    return '$tokens tok';
  }

  @override
  String systemSlotsBusy(int busy, int total) {
    return '$busy / $total busy';
  }

  @override
  String systemSlotsIdle(int busy, int total) {
    return '$busy / $total';
  }

  @override
  String systemTps(String tps) {
    return '$tps tok/s';
  }

  @override
  String get systemStop => 'Stop llama-server';

  @override
  String get systemStart => 'Start llama-server';

  @override
  String get systemStopping => 'Stopping…';

  @override
  String get systemStarting => 'Starting…';

  @override
  String get systemGpus => 'GPUs';

  @override
  String systemGpuSource(String age) {
    return 'nvidia-smi · $age';
  }

  @override
  String systemGpuCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count GPUs',
      one: '1 GPU',
    );
    return '$_temp0';
  }

  @override
  String get systemTitle => 'System';

  @override
  String get systemHermesShort => 'Hermes';

  @override
  String get systemStateRunning => 'running';

  @override
  String get systemStateLoading => 'loading';

  @override
  String get systemStateStarting => 'starting';

  @override
  String get systemStateStopping => 'stopping';

  @override
  String get systemStateStopped => 'stopped';

  @override
  String get systemStateFailed => 'failed';

  @override
  String get systemStateDown => 'unreachable';

  @override
  String get systemStateUnknown => 'unknown';

  @override
  String get systemStateOk => 'ok';

  @override
  String get systemStateDegraded => 'degraded';

  @override
  String get systemHelperMissing =>
      'The server can\'t reach its system helper: no GPU data, and llama-server can\'t be stopped or started from here.';

  @override
  String systemHelperProblem(String reason) {
    return 'Part of the system view is missing: $reason';
  }

  @override
  String systemHeldQueue(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count messages wait until llama-server is back.',
      one: '1 message waits until llama-server is back.',
      zero: 'Messages you send wait until llama-server is back.',
    );
    return '$_temp0';
  }

  @override
  String get systemLoadingNote =>
      'Waiting messages start once the model is loaded.';

  @override
  String get systemStopTitle => 'Stop llama-server?';

  @override
  String get systemStopActive => 'The active run will be stopped.';

  @override
  String systemStopQueued(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count queued messages wait until you start it again.',
      one: '1 queued message waits until you start it again.',
    );
    return '$_temp0';
  }

  @override
  String get systemStopBody =>
      'Hermes keeps running, and you can start llama-server again from here.';

  @override
  String get systemStopConfirm => 'Stop';

  @override
  String get systemRunStarted =>
      'A run just started. Check the queue and try again.';

  @override
  String systemStopFailed(String reason) {
    return 'Couldn\'t stop llama-server: $reason';
  }

  @override
  String systemStartFailed(String reason) {
    return 'Couldn\'t start llama-server: $reason';
  }

  @override
  String systemLoadFailed(String reason) {
    return 'Couldn\'t load the system view: $reason';
  }

  @override
  String get schedulesNew => 'New schedule';

  @override
  String get schedulesEmptyBody =>
      'A schedule sends a prompt to the agent at set times, in a new chat each time or always in the same one.';

  @override
  String get schedulesRunNow => 'Run now';

  @override
  String get schedulesPaused => 'Paused';

  @override
  String schedulesNextRun(String when) {
    return 'Next run $when';
  }

  @override
  String schedulesNextRunIn(String wait, String when) {
    return 'Next run in $wait · $when';
  }

  @override
  String schedulesLastRun(String when, String status) {
    return 'Last run $when · $status';
  }

  @override
  String get schedulesNotRunYet => 'Not run yet';

  @override
  String get schedulesStatusOk => 'OK';

  @override
  String get schedulesStatusFailed => 'Failed';

  @override
  String get schedulesStatusStopped => 'Stopped';

  @override
  String get schedulesStatusRunning => 'Running';

  @override
  String get schedulesStatusQueued => 'Queued';

  @override
  String schedulesToday(String time) {
    return 'today $time';
  }

  @override
  String schedulesTomorrow(String time) {
    return 'tomorrow $time';
  }

  @override
  String schedulesLoadFailed(String reason) {
    return 'Couldn\'t load schedules: $reason';
  }

  @override
  String schedulesSaveFailed(String reason) {
    return 'Couldn\'t save: $reason';
  }

  @override
  String schedulesRunFailed(String reason) {
    return 'Couldn\'t run it: $reason';
  }

  @override
  String get schedulesRunQueued => 'Queued — the answer arrives in its chat.';

  @override
  String get schedulesBriefWritten =>
      'Morning brief written — it\'s on the dashboard.';

  @override
  String schedulesEveryDay(String times) {
    return 'Every day at $times';
  }

  @override
  String schedulesWeekdays(String time) {
    return 'Weekdays at $time';
  }

  @override
  String schedulesWeekends(String time) {
    return 'Weekends at $time';
  }

  @override
  String schedulesEveryWeek(String day, String time) {
    return '${day}s at $time';
  }

  @override
  String schedulesOnDays(String days, String time) {
    return '$days at $time';
  }

  @override
  String schedulesListAnd(String head, String last) {
    return '$head and $last';
  }

  @override
  String get schedEditTitle => 'Edit schedule';

  @override
  String get schedNewTitle => 'New schedule';

  @override
  String get schedSave => 'Save';

  @override
  String get schedName => 'Name';

  @override
  String get schedRepeats => 'Repeats';

  @override
  String get schedDaily => 'Daily';

  @override
  String get schedWeekly => 'Weekly';

  @override
  String get schedCron => 'Cron';

  @override
  String get schedAddTime => 'Add time';

  @override
  String schedRemoveTime(String time) {
    return 'Remove $time';
  }

  @override
  String get schedSameMinute =>
      'Several times a day must share the minute past the hour (a cron limit). Use Cron for anything else.';

  @override
  String get schedNoTime => 'Add a time.';

  @override
  String get schedNoDay => 'Pick at least one day.';

  @override
  String get schedCronHelp =>
      'minute · hour · day · month · weekday, in Budapest time';

  @override
  String get schedCronInvalid => 'Five fields: minute hour day month weekday.';

  @override
  String get schedPrompt => 'Prompt';

  @override
  String get schedPostTo => 'Post results to';

  @override
  String get schedNewChat => 'New chat for each run';

  @override
  String get schedFixedChat => 'Fixed chat';

  @override
  String get schedPickChat => 'Pick a chat';

  @override
  String get schedNoChats => 'No chats yet. Start one first.';

  @override
  String get schedThinking => 'Thinking';

  @override
  String get schedThinkingSub => 'Off is faster for short, routine prompts';

  @override
  String get schedDelete => 'Delete schedule';

  @override
  String schedDeleteTitle(String name) {
    return 'Delete “$name”?';
  }

  @override
  String get schedDeleteBody => 'Its past runs stay in their chats.';

  @override
  String get schedDeleteConfirm => 'Delete';

  @override
  String get schedBriefNote =>
      'The morning brief is written by the server without the model: uptime, package updates, open incidents, llama-server and the water level.';

  @override
  String get schedMissing => 'This schedule no longer exists.';

  @override
  String get schedErrInvalidCron => 'Not a valid cron expression.';

  @override
  String get schedErrTooFrequent =>
      'A schedule may run at most every 10 minutes.';

  @override
  String get schedErrName => 'Give it a name (at most 64 characters).';

  @override
  String get schedErrPrompt => 'Write a prompt.';

  @override
  String get schedErrChat => 'Pick a chat that still exists.';

  @override
  String get dashBriefTitle => 'Morning brief';

  @override
  String get dashBriefUptime => 'Uptime';

  @override
  String get dashBriefUpdates => 'Package updates';

  @override
  String get dashBriefIncidents => 'Incidents';

  @override
  String get dashBriefLastBoot => 'Last boot';

  @override
  String dashBriefMissing(String sources) {
    return 'Not available this morning: $sources';
  }

  @override
  String notifyBriefTitle(String uptime) {
    return 'Morning brief · up $uptime';
  }

  @override
  String get notifyBriefTitlePlain => 'Morning brief';

  @override
  String notifyBriefUpdates(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count updates',
      one: '1 update',
      zero: 'no updates',
    );
    return '$_temp0';
  }

  @override
  String notifyBriefIncidents(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count incidents',
      one: '1 incident',
      zero: 'no incidents',
    );
    return '$_temp0';
  }

  @override
  String notifyBriefLlama(String state) {
    return 'llama-server $state';
  }

  @override
  String notifyBriefWater(String level) {
    return 'water $level cm';
  }

  @override
  String get obsRange24h => '24 h';

  @override
  String get obsRange7d => '7 d';

  @override
  String get obsRange30d => '30 d';

  @override
  String get obsGeneration => 'Generation';

  @override
  String get obsPrefill => 'Prefill';

  @override
  String obsPrefillNote(int tokens) {
    return 'prompts ≥ $tokens tok';
  }

  @override
  String get obsQueue => 'Queue length';

  @override
  String get obsApprovalLatency => 'Approval latency';

  @override
  String get obsMedianPerHour => 'median per hour';

  @override
  String get obsMedianPer6h => 'median per 6 h';

  @override
  String get obsMedianPerDay => 'median per day';

  @override
  String get obsCacheHit => 'Cache hit ratio';

  @override
  String get obsTokensPerDay => 'Tokens per day';

  @override
  String obsLastDays(int days) {
    return 'last $days d';
  }

  @override
  String get obsGpuTemp => 'GPU temperature';

  @override
  String get obsGpuPower => 'GPU power';

  @override
  String obsTokPerS(String value) {
    return '$value tok/s';
  }

  @override
  String get obsNoRuns => 'No runs in this range';

  @override
  String get obsNoApprovals => 'No answered approvals';

  @override
  String get obsNoSamples => 'No GPU samples yet';

  @override
  String obsSamplingFailed(String reason) {
    return 'GPU sampling fails: $reason';
  }

  @override
  String get obsSamplingOff => 'GPU sampling is off on the server';

  @override
  String obsLoadFailed(String reason) {
    return 'Couldn\'t load the statistics: $reason';
  }

  @override
  String get shareTitle => 'Share to Delve';

  @override
  String get shareSendTo => 'Send to';

  @override
  String get shareExisting => 'Existing chats';

  @override
  String get shareNewChatThinkingOn =>
      'Thinking on · starts a new conversation';

  @override
  String get shareNewChatThinkingOff =>
      'Thinking off · starts a new conversation';

  @override
  String shareUnreadable(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count shared items could not be read',
      one: '1 shared item could not be read',
    );
    return '$_temp0';
  }

  @override
  String dashBriefLate(String time, String late) {
    return '$time · $late late';
  }

  @override
  String dashWatchesActive(int count) {
    return '$count active';
  }

  @override
  String dashWatchesNext(String when) {
    return 'Next check $when';
  }

  @override
  String get dashWatchesTitle => 'Watches';

  @override
  String get linkOpenFailed => 'Couldn\'t open the link — it\'s copied';

  @override
  String get moreWatches => 'Watches';

  @override
  String get moreWatchesSub => 'Listings and tickets the agent checks for you';

  @override
  String notifyBriefLate(String late) {
    return '$late late';
  }

  @override
  String get notifyChannelWatches => 'Watches';

  @override
  String get notifyChannelWatchesDesc => 'When a watch finds something new';

  @override
  String get notifyOpenLink => 'Open link';

  @override
  String notifyWatchAvailable(String name) {
    return 'Now available · $name';
  }

  @override
  String notifyWatchTitle(String name) {
    return 'Watch · $name';
  }

  @override
  String get runFailedCutOff =>
      'The answer was cut off: the agent ran out of room. Try a new chat or a shorter request.';

  @override
  String get settingsNotifyWatches => 'Watch hits';

  @override
  String get settingsNotifyWatchesSub => 'When a watch finds something new';

  @override
  String watchActionFailed(String reason) {
    return 'Couldn\'t change the watch: $reason';
  }

  @override
  String watchChangeDraft(String name) {
    return 'Change the watch “$name”: ';
  }

  @override
  String get watchChangeInChat => 'Change in chat';

  @override
  String get watchCondition => 'Condition';

  @override
  String get watchCopyLink => 'Copy link';

  @override
  String get watchDetailsOn => 'On — opens each new listing';

  @override
  String get watchDetailsPages => 'Details pages';

  @override
  String watchErrorsInRow(int count) {
    return '$count errors in a row';
  }

  @override
  String watchEveryHours(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Every $count hours',
      one: 'Every hour',
    );
    return '$_temp0';
  }

  @override
  String watchEveryMinutes(int count) {
    return 'Every $count minutes';
  }

  @override
  String get watchExampleCinema =>
      'Tell me when tickets for <film> are on sale at Cinema City.';

  @override
  String get watchExampleHardverapro =>
      'Watch Hardverapró for RTX 4070 Supers under 180 000 Ft, not used for mining, three times a day.';

  @override
  String watchFixDraft(String name, String error) {
    return 'The watch “$name” keeps failing ($error). Check it and fix it.';
  }

  @override
  String get watchFixInChat => 'Fix in chat';

  @override
  String get watchGone =>
      'This watch is gone: it was deleted in a chat, or the desktop no longer has it.';

  @override
  String get watchHint =>
      'Describe what to watch, where, how often, and what counts.';

  @override
  String watchHits(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Hits · $count',
      zero: 'Hits',
    );
    return '$_temp0';
  }

  @override
  String watchHits24h(int count) {
    return '$count in the last 24 h';
  }

  @override
  String get watchItemAvailable => 'Now available';

  @override
  String get watchItemByFilters => 'Matched by filters · no judge';

  @override
  String get watchItemCouldntJudge => 'Couldn\'t judge';

  @override
  String get watchItemOnHold => 'On hold';

  @override
  String get watchItemWaiting => 'Waiting for judge';

  @override
  String get watchKeywords => 'Keywords';

  @override
  String watchKeywordsAny(String words) {
    return 'any of $words';
  }

  @override
  String watchKeywordsNot(String words) {
    return 'not $words';
  }

  @override
  String get watchLastCheck => 'Last check';

  @override
  String watchListings(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count listings',
      one: '1 listing',
    );
    return '$_temp0';
  }

  @override
  String get watchLoadMore => 'Load more';

  @override
  String watchMatches(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count matches',
      one: '1 match',
    );
    return '$_temp0';
  }

  @override
  String watchNew(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count new',
      one: '1 new',
    );
    return '$_temp0';
  }

  @override
  String get watchNextCheck => 'Next check';

  @override
  String watchNextIn(String when, String wait) {
    return '$when · in $wait';
  }

  @override
  String get watchNextPaused => '— paused';

  @override
  String get watchNoCondition => 'No condition — filters only';

  @override
  String get watchNoHits => 'No hits yet.';

  @override
  String get watchNoHitsYet => 'No hits yet';

  @override
  String get watchOff => 'Off';

  @override
  String get watchOn => 'On';

  @override
  String get watchOpenLink => 'Open link';

  @override
  String get watchPause => 'Pause';

  @override
  String watchPending(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count listings wait for the judge',
      one: '1 listing waits for the judge',
    );
    return '$_temp0';
  }

  @override
  String get watchPrice => 'Price';

  @override
  String watchRejected(int count) {
    return 'Rejected ($count)';
  }

  @override
  String get watchResume => 'Resume';

  @override
  String get watchRunNow => 'Run now';

  @override
  String get watchRunStarted =>
      'Checking now — new hits show up here in a minute';

  @override
  String get watchSchedule => 'Schedule';

  @override
  String get watchSearch => 'Search';

  @override
  String get watchSource => 'Source';

  @override
  String get watchSourcePage => 'Web page';

  @override
  String get watchStateActive => 'Active';

  @override
  String get watchStateError => 'Error';

  @override
  String get watchStatePaused => 'Paused';

  @override
  String get watchStateStopped => 'Stopped after hit';

  @override
  String get watchStateUnknown => 'Setting up';

  @override
  String get watchStopAfterHit => 'Stop after hit';

  @override
  String watchStoppedAfterHit(String when) {
    return 'Paused after its first hit · $when';
  }

  @override
  String watchYesterday(String time) {
    return 'yesterday $time';
  }

  @override
  String get watchesEmptyBody =>
      'Watches are made in a chat: describe what to watch, where, how often and what counts. They run on a schedule without the model.';

  @override
  String get watchesEmptyTitle => 'No watches yet';

  @override
  String watchesLoadFailed(String reason) {
    return 'Couldn\'t load watches: $reason';
  }

  @override
  String get watchesNew => 'New watch';

  @override
  String get watchesNote =>
      'Watches run on a schedule without the model. New ones and changes are made in a chat.';

  @override
  String get navTerminal => 'Terminal';

  @override
  String get settingsTerminal => 'Terminal';

  @override
  String get settingsDesktopTools => 'Desktop tools';

  @override
  String get settingsDesktopToolsRow => 'Terminal, Files and Clipboard';

  @override
  String get settingsDesktopToolsSub =>
      'Over SSH to the desktop. Not needed on the desktop itself.';

  @override
  String get termTitle => 'Terminal';

  @override
  String get termSetupSubtitle =>
      'Set up once · the key never leaves this phone';

  @override
  String get termStepKey => 'This phone\'s key';

  @override
  String get termStepKeyBody =>
      'Delve generated a key for this phone. Add this line to ~/.ssh/authorized_keys on the desktop.';

  @override
  String get termKeyLine => 'authorized_keys line';

  @override
  String get termKeyCommand => 'Or run this on the desktop';

  @override
  String get termStepHost => 'Host and port';

  @override
  String get termStepHostBody =>
      'From the paired server. Change them if sshd listens elsewhere.';

  @override
  String get termHost => 'Host';

  @override
  String get termUser => 'User';

  @override
  String get termPort => 'Port';

  @override
  String get termStepVerify => 'Verify the desktop';

  @override
  String get termStepVerifyBody =>
      'After Connect, compare the host key fingerprint.';

  @override
  String get termVerifyBody =>
      'Compare this with the desktop\'s key. If one group differs, cancel.';

  @override
  String get termVerifyCommand => 'On the desktop';

  @override
  String get termTrust => 'Trust and connect';

  @override
  String get termConnect => 'Connect';

  @override
  String get termConnecting => 'Connecting…';

  @override
  String get termReconnectingNow => 'Reconnecting…';

  @override
  String get termDenied =>
      'Permission denied – is the line in authorized_keys?';

  @override
  String get termCheckModes => '~/.ssh is 0700 and authorized_keys is 0600';

  @override
  String get termCheckTailnet =>
      'This phone is on the tailnet (Tailscale is on)';

  @override
  String get termCopyLine => 'Copy the line';

  @override
  String get termTryAgain => 'Try again';

  @override
  String get termNotTrusted =>
      'The desktop\'s key was not trusted. Connect again to check it.';

  @override
  String get termHostChangedLine => 'Host key changed – connection refused';

  @override
  String get termHostChangedTitle => 'Host key changed';

  @override
  String get termHostChangedBody =>
      'The desktop answered with a different key than the one you trusted. Someone may be in between, or the desktop\'s keys were replaced.';

  @override
  String get termShowDetails => 'Show details';

  @override
  String get termTrusted => 'Trusted';

  @override
  String get termReceived => 'Received';

  @override
  String get termForgetVerify => 'Forget and verify again';

  @override
  String get termNextNow => 'now';

  @override
  String get termOfflineUser => 'Disconnected – tap to reconnect';

  @override
  String get termOfflineEnded => 'Session ended – tap to start it again';

  @override
  String get termOfflineBackground =>
      'Paused in the background – tap to reconnect';

  @override
  String get termStateConnected => 'connected';

  @override
  String get termStateConnecting => 'connecting';

  @override
  String get termStateReconnecting => 'reconnecting';

  @override
  String get termStateDisconnected => 'disconnected';

  @override
  String get termStateRefused => 'refused';

  @override
  String get termMenu => 'Terminal menu';

  @override
  String get termMenuSettings => 'Terminal settings';

  @override
  String get termMenuDisconnect => 'Disconnect';

  @override
  String get termMenuReconnect => 'Reconnect';

  @override
  String get termMenuCopyTrace => 'Copy connection trace';

  @override
  String termTraceCopied(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Copied $count trace lines',
      one: 'Copied 1 trace line',
    );
    return '$_temp0';
  }

  @override
  String get termKeyCtrl => 'Control';

  @override
  String get termKeyAlt => 'Alt';

  @override
  String get termKeyHideKeyboard => 'Hide keyboard';

  @override
  String get termLockTitle => 'Unlock the terminal';

  @override
  String get termLockBody =>
      'Locked after 15 min of inactivity. Your session keeps running on the desktop.';

  @override
  String get termUnlock => 'Unlock';

  @override
  String get termUnlockReason => 'Unlock the Delve terminal';

  @override
  String get termSettingsConnection => 'Connection';

  @override
  String get termBackground => 'Keep connected in background';

  @override
  String get termBackgroundSub =>
      'The tab in front stays connected while Delve is in the background, so it is ready at once when you come back. Uses a little more battery; a quiet notification shows it.';

  @override
  String get termBackgroundNoStart =>
      'Android did not let the background connection start';

  @override
  String get termBackgroundBattery =>
      'Allow Delve to run without battery limits, or Android may still cut the connection';

  @override
  String get termHostPort => 'Host & port';

  @override
  String get termLockRow => 'Lock';

  @override
  String get termLockRowSub => 'After 15 min of inactivity';

  @override
  String get termDisplay => 'Display';

  @override
  String get termFontSize => 'Font size';

  @override
  String get termFontSmaller => 'Smaller';

  @override
  String get termFontBigger => 'Bigger';

  @override
  String get termPhoneKey => 'This phone\'s key';

  @override
  String get termShowLine => 'Show the authorized_keys line';

  @override
  String get termShowLineSub => 'To add on the desktop';

  @override
  String get termRegenerate => 'Regenerate key';

  @override
  String get termRegenerateSub => 'The old line stops working';

  @override
  String get termRegenerateTitle => 'Regenerate the key?';

  @override
  String get termRegenerateBody =>
      'The desktop refuses this phone until you add the new line to ~/.ssh/authorized_keys.';

  @override
  String get termRegenerateConfirm => 'Regenerate';

  @override
  String get termRegenerated => 'New key made – add its line on the desktop';

  @override
  String get termHostKey => 'Host key';

  @override
  String get termHostKeyNone => 'Not verified yet';

  @override
  String get termHostKeyTrustedUndated => 'Trusted';

  @override
  String get termForgetHostKey => 'Forget host key';

  @override
  String get termForgetHostKeyBody =>
      'The next connection shows the desktop\'s fingerprint again.';

  @override
  String get termForgetConfirm => 'Forget';

  @override
  String get termSave => 'Save';

  @override
  String settingsTerminalSub(int port) {
    return 'Background connection off · port $port';
  }

  @override
  String settingsTerminalSubOn(int port) {
    return 'Background connection on · port $port';
  }

  @override
  String termCheckLine(String user) {
    return 'The line is in ~/.ssh/authorized_keys of $user';
  }

  @override
  String termCheckPort(int port) {
    return 'sshd listens on $port (sudo sshd -T | grep -i port)';
  }

  @override
  String termFailed(String target, String detail) {
    return 'Can\'t reach $target: $detail';
  }

  @override
  String termFontSizeValue(int size) {
    return '$size sp';
  }

  @override
  String termHostKeyTrusted(String date) {
    return 'Trusted since $date';
  }

  @override
  String termKeyArmed(String key) {
    return '$key, armed';
  }

  @override
  String termKeyLocked(String key) {
    return '$key, locked';
  }

  @override
  String termNextIn(int seconds) {
    return 'next in $seconds s';
  }

  @override
  String termReconnecting(int attempt) {
    return 'Reconnecting · attempt $attempt';
  }

  @override
  String termUnlockFailed(String detail) {
    return 'Couldn\'t unlock: $detail';
  }

  @override
  String get termSelCopy => 'Copy';

  @override
  String get termSelSendToChat => 'Chat';

  @override
  String get termSelPaste => 'Paste';

  @override
  String termSelCopied(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Copied $count lines',
      one: 'Copied 1 line',
    );
    return '$_temp0';
  }

  @override
  String get termSelStart => 'Selection start';

  @override
  String get termSelEnd => 'Selection end';

  @override
  String termPinchChip(int size, int columns, int rows) {
    return '$size sp · $columns × $rows';
  }

  @override
  String termTabSemantics(String name, int index, int count, String state) {
    return '$name, tab $index of $count, $state';
  }

  @override
  String termTabTooltip(String name, String state, int columns, int rows) {
    return '$name · $state · $columns × $rows';
  }

  @override
  String get termTabRename => 'Rename';

  @override
  String get termTabClose => 'Close tab';

  @override
  String get termTabKill => 'Kill session…';

  @override
  String get termNewTab => 'New tab';

  @override
  String termMenuSessions(String host) {
    return 'Sessions on $host';
  }

  @override
  String termSessionsTitle(String host) {
    return 'Sessions on $host';
  }

  @override
  String termSessionsSummary(int count, int open) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'tmux · $count sessions · $open open here',
      one: 'tmux · 1 session · $open open here',
    );
    return '$_temp0';
  }

  @override
  String get termSessionsNew => 'New session';

  @override
  String get termSessionsNewSub =>
      'Starts tmux on the desktop and opens it here';

  @override
  String get termSessionTag => 'tab';

  @override
  String get termSessionAttachedHere => 'Attached here';

  @override
  String get termSessionAttachedBoth => 'Attached here and on the desktop';

  @override
  String get termSessionAttachedDesktop => 'Attached on the desktop';

  @override
  String get termSessionDetached => 'Detached';

  @override
  String termSessionWindows(int windows) {
    String _temp0 = intl.Intl.pluralLogic(
      windows,
      locale: localeName,
      other: '$windows windows',
      one: '1 window',
    );
    return '$_temp0';
  }

  @override
  String termSessionMeta(int windows, String age) {
    String _temp0 = intl.Intl.pluralLogic(
      windows,
      locale: localeName,
      other: '$windows windows · created $age ago',
      one: '1 window · created $age ago',
    );
    return '$_temp0';
  }

  @override
  String get termSessionOpen => 'Open as tab';

  @override
  String get termSessionsEmpty => 'No tmux sessions on the desktop.';

  @override
  String termSessionsFailed(String detail) {
    return 'Couldn\'t reach tmux on the desktop: $detail';
  }

  @override
  String termTmuxFailed(String detail) {
    return 'tmux said: $detail';
  }

  @override
  String get termSessionsButton => 'Sessions';

  @override
  String get termRenameTitle => 'Rename session';

  @override
  String get termRenameLabel => 'Session name';

  @override
  String get termRenameHint => 'Letters, digits, - and _ (up to 32)';

  @override
  String get termRenameInvalid => 'Only letters, digits, - and _ (up to 32)';

  @override
  String get termRenameSave => 'Rename';

  @override
  String termKillTitle(String name) {
    return 'Kill “$name”?';
  }

  @override
  String get termKillBody =>
      'Every window in it, and whatever runs there, stops on the desktop. This can\'t be undone.';

  @override
  String get termKill => 'Kill';

  @override
  String get termNoTabsTitle => 'No tabs open';

  @override
  String get termNoTabsBody =>
      'Your tmux sessions keep running on the desktop. Open one here, or start a new one.';

  @override
  String get navFiles => 'Files';

  @override
  String get filesQuickHome => 'Home';

  @override
  String get filesQuickDownloads => 'Downloads';

  @override
  String get filesQuickDocuments => 'Documents';

  @override
  String filesItems(int count, String n) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$n items',
      one: '1 item',
    );
    return '$_temp0';
  }

  @override
  String filesShownHidden(String shown, String hidden) {
    return '$shown shown · $hidden hidden';
  }

  @override
  String filesUsedPct(int pct) {
    return '$pct % used';
  }

  @override
  String filesLinkTo(String target) {
    return 'link → $target';
  }

  @override
  String filesBrokenLink(String target) {
    return 'broken link → $target';
  }

  @override
  String filesDeniedRow(String owner) {
    return 'Permission denied · $owner';
  }

  @override
  String get filesSortName => 'Name';

  @override
  String get filesSortSize => 'Size';

  @override
  String get filesSortDate => 'Date modified';

  @override
  String get filesMenuHidden => 'Show hidden files';

  @override
  String get filesMenuSortBy => 'Sort by';

  @override
  String get filesMenuRefresh => 'Refresh';

  @override
  String get filesActOpen => 'Open';

  @override
  String get filesActDownload => 'Download';

  @override
  String filesActDownloadHint(String folder) {
    return 'To $folder';
  }

  @override
  String get filesActPreview => 'Preview';

  @override
  String get filesActGoToTarget => 'Go to target';

  @override
  String get filesActCopyPath => 'Copy path';

  @override
  String get filesPathCopied => 'Path copied';

  @override
  String get filesEmptyTitle => 'This folder is empty';

  @override
  String filesEmptyHidden(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count hidden items',
      one: '1 hidden item',
    );
    return '$_temp0';
  }

  @override
  String get filesDeniedTitle => 'Permission denied';

  @override
  String filesDeniedOwned(String owner, String mode) {
    return ' belongs to $owner ($mode). Files never uses sudo.';
  }

  @override
  String get filesDeniedPlain =>
      ' can\'t be opened as your user. Files never uses sudo.';

  @override
  String get filesGoRoot => 'Go to /';

  @override
  String get filesGoHome => 'Go to home folder';

  @override
  String get filesNotFoundTitle => 'Folder not found';

  @override
  String get filesErrorTitle => 'Couldn\'t open this folder';

  @override
  String get filesRetry => 'Retry';

  @override
  String filesReconnecting(int n) {
    return 'Reconnecting · attempt $n';
  }

  @override
  String filesNextIn(int s) {
    return 'next in $s s';
  }

  @override
  String get filesNotSetUpTitle => 'Set up the terminal first';

  @override
  String get filesNotSetUpBody =>
      'Files uses the terminal\'s connection to your desktop: this phone\'s key, the host and the trusted host key.';

  @override
  String get filesOpenTerminal => 'Open Terminal';

  @override
  String get filesHostKeyTitle => 'The desktop\'s host key changed';

  @override
  String get filesHostKeyBody =>
      'Files won\'t connect until the terminal trusts the desktop again. The Terminal tab shows the details.';

  @override
  String get filesKeyDeniedTitle => 'The desktop refused this phone\'s key';

  @override
  String get filesKeyDeniedBody =>
      'Check that the key line is still in authorized_keys (Terminal settings show it).';

  @override
  String get filesLockTitle => 'Unlock Files';

  @override
  String get filesLockBody =>
      'Locked after 15 min of inactivity. One unlock opens Files and the Terminal.';

  @override
  String get filesUnlockReason => 'Unlock Delve Files';

  @override
  String get filesTransfers => 'Transfers';

  @override
  String filesTransferChip(int n, int total) {
    return '$n of $total';
  }

  @override
  String filesTransfersSummary(int active, int done) {
    return '$active running · $done done';
  }

  @override
  String get filesClearFinished => 'Clear finished';

  @override
  String get filesTransferQueued => 'Queued';

  @override
  String get filesTransferDone => 'Done';

  @override
  String get filesTransferFailed => 'Failed';

  @override
  String get filesTransferCancelled => 'Cancelled';

  @override
  String filesTransferOf(String done, String total) {
    return '$done of $total';
  }

  @override
  String filesTransferIn(String folder) {
    return 'in $folder';
  }

  @override
  String get filesTransferCancel => 'Cancel';

  @override
  String get filesTransferRetry => 'Retry';

  @override
  String get filesOpen => 'Open';

  @override
  String filesSaved(String folder) {
    return 'Saved to $folder';
  }

  @override
  String get filesNoApp => 'No app on this phone opens this file';

  @override
  String filesDownloadFailed(String name, String reason) {
    return 'Couldn\'t download $name: $reason';
  }

  @override
  String filesDownloadQueued(String folder) {
    return 'Downloading to $folder';
  }

  @override
  String get filesLineNumbers => 'Line numbers';

  @override
  String get filesPreviewFailed => 'Couldn\'t read the file';

  @override
  String get filesPreviewTooBig => 'Too big to preview here';

  @override
  String get filesPreviewBinary => 'Not a text file';

  @override
  String get filesPreviewBinaryBody => 'Download it to open it in another app.';

  @override
  String get filesPreviewCut => 'Read-only · the first 1 MB';

  @override
  String filesPreviewInfo(int lines) {
    String _temp0 = intl.Intl.pluralLogic(
      lines,
      locale: localeName,
      other: 'Read-only · $lines lines · UTF-8',
      one: 'Read-only · 1 line · UTF-8',
    );
    return '$_temp0';
  }

  @override
  String filesPreviewPosition(int index, int count) {
    return '$index / $count';
  }

  @override
  String filesPdfPage(int page, int count) {
    return 'Page $page / $count';
  }

  @override
  String get filesPdfLocked => 'Password-protected PDF';

  @override
  String get filesPdfLockedBody =>
      'The phone\'s viewer can\'t open PDFs with a password. Download it and open it in another app.';

  @override
  String get filesPdfBroken => 'Can\'t read this PDF';

  @override
  String get filesPdfBrokenBody =>
      'It may be damaged, or not really a PDF. Download it to try another app.';

  @override
  String get filesUpload => 'Upload';

  @override
  String filesUploadTo(String folder) {
    return 'Upload to $folder';
  }

  @override
  String get filesUploadPhotosHint => 'From the gallery';

  @override
  String get filesUploadCameraHint => 'Take a photo';

  @override
  String get filesUploadFiles => 'Files';

  @override
  String get filesUploadFilesHint => 'Phone storage, Drive…';

  @override
  String filesUploaded(String folder) {
    return 'Uploaded to $folder';
  }

  @override
  String filesUploadFailed(String reason) {
    return 'Couldn\'t upload: $reason';
  }

  @override
  String filesUploadFailedFile(String name, String reason) {
    return 'Couldn\'t upload $name: $reason';
  }

  @override
  String get filesShowFolder => 'Show folder';

  @override
  String get filesNewFolder => 'New folder';

  @override
  String get filesCreate => 'Create';

  @override
  String get filesRename => 'Rename';

  @override
  String get filesRenameAction => 'Rename';

  @override
  String get filesNameEmpty => 'Enter a name';

  @override
  String get filesNameDots => '“.” and “..” can\'t be names';

  @override
  String get filesNameSlash => 'A name can\'t contain /';

  @override
  String get filesNameTooLong => 'Too long: 255 bytes at most';

  @override
  String filesNameTaken(String name) {
    return '$name already exists here';
  }

  @override
  String get filesWriteDenied => 'Permission denied (Files never uses sudo)';

  @override
  String get filesWriteOffline => 'No connection to the desktop';

  @override
  String get filesFolder => 'Folder';

  @override
  String get filesConflictTitle => ' already exists here';

  @override
  String get filesConflictHere => 'Here';

  @override
  String get filesConflictIncoming => 'New';

  @override
  String get filesConflictSkip => 'Skip';

  @override
  String get filesConflictSkipHint => 'Keep the one here, leave this one out';

  @override
  String get filesConflictReplace => 'Replace';

  @override
  String get filesConflictReplaceHint =>
      'The one here goes to the desktop\'s trash';

  @override
  String get filesConflictReplaceFolder => 'A folder is never replaced';

  @override
  String get filesConflictKeepBoth => 'Keep both';

  @override
  String filesConflictKeepBothHint(String name) {
    return 'Saves as $name';
  }

  @override
  String filesConflictAll(int count) {
    return 'Apply to all $count conflicts';
  }

  @override
  String get filesConflictCancelUpload => 'Cancel upload';

  @override
  String get filesActTrash => 'Move to trash';

  @override
  String get filesActDeleteForever => 'Delete permanently…';

  @override
  String filesTrashed(String name) {
    return '$name moved to the trash';
  }

  @override
  String get filesUndo => 'Undo';

  @override
  String filesTrashFailed(String reason) {
    return 'Couldn\'t move to the trash: $reason';
  }

  @override
  String get filesDeleteForeverTitle => 'Delete permanently?';

  @override
  String get filesDeleteForever => 'Delete permanently';

  @override
  String get filesNoTrashBody =>
      'Only your home folder has a trash. Files outside it are deleted at once, and this can\'t be undone.';

  @override
  String get filesNoTrashOtherFs =>
      'This is on another filesystem than your home folder\'s trash, so it can\'t go there. It is deleted at once, and this can\'t be undone.';

  @override
  String filesDeleted(String name) {
    return '$name deleted';
  }

  @override
  String filesDeleteFailed(String reason) {
    return 'Couldn\'t delete: $reason';
  }

  @override
  String get filesTrash => 'Trash';

  @override
  String filesTrashCount(int count) {
    return 'Trash ($count)';
  }

  @override
  String get trashShared => 'shared with the desktop\'s file managers';

  @override
  String get trashNoneTitle => 'The trash is empty';

  @override
  String get trashNoneBody =>
      'The desktop\'s file managers use the same trash.';

  @override
  String get trashErrorTitle => 'Couldn\'t read the trash';

  @override
  String trashDeletedAt(String time) {
    return 'Deleted $time';
  }

  @override
  String get trashRestore => 'Restore';

  @override
  String trashRestoreTo(String folder) {
    return 'Restore to $folder';
  }

  @override
  String trashRestored(String name, String folder) {
    return '$name restored to $folder';
  }

  @override
  String trashRestoreFailed(String reason) {
    return 'Couldn\'t restore: $reason';
  }

  @override
  String get trashDeleteBody =>
      'It is deleted from the desktop\'s trash for good. This can\'t be undone.';

  @override
  String get trashEmpty => 'Empty trash';

  @override
  String get trashEmptyTitle => 'Empty the trash?';

  @override
  String get trashEmptyBody =>
      'Everything in the desktop\'s trash is deleted for good, also what was deleted on the desktop. This can\'t be undone.';

  @override
  String trashEmptySure(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'I understand these $count items will be gone for good',
      one: 'I understand this item will be gone for good',
    );
    return '$_temp0';
  }

  @override
  String get trashEmptied => 'Trash emptied';

  @override
  String get saveTitle => 'Save to desktop folder';

  @override
  String saveFiles(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count files',
      one: '1 file',
    );
    return '$_temp0';
  }

  @override
  String get saveHere => 'Save here';

  @override
  String get shareSaveSection => 'Save to the desktop';

  @override
  String get shareSaveToDesktop => 'Save to desktop folder';

  @override
  String get shareSaveNotSetUp => 'Set up the terminal first';

  @override
  String get shareSaveNoFiles => 'Only photos and files can be saved';

  @override
  String get shareSaveChoose => 'Choose a folder on the desktop';

  @override
  String shareSaveLast(String folder) {
    return 'Choose a folder · last used $folder';
  }

  @override
  String get editorEdit => 'Edit';

  @override
  String get editorEditTooBig => 'Over 1 MB – download it';

  @override
  String get editorSave => 'Save';

  @override
  String get editorSaving => 'Saving…';

  @override
  String get editorUndo => 'Undo';

  @override
  String get editorRedo => 'Redo';

  @override
  String get editorMore => 'More';

  @override
  String get editorWrap => 'Wrap lines';

  @override
  String get editorFindLater => 'Find · later';

  @override
  String get editorReload => 'Reload from desktop';

  @override
  String editorReloadFailed(String reason) {
    return 'Couldn\'t reload: $reason';
  }

  @override
  String get editorDiscardChanges => 'Discard changes';

  @override
  String get editorEdited => 'Edited';

  @override
  String editorUnsaved(String name) {
    return '$name, unsaved changes';
  }

  @override
  String get editorStatusEditing => 'Editing';

  @override
  String editorStatusSaved(String time) {
    return 'Saved $time';
  }

  @override
  String get editorStatusNotSaved => 'Not saved';

  @override
  String get editorStatusOffline => 'Offline · Save is back when connected';

  @override
  String editorPosition(int line, int col) {
    return 'Ln $line, Col $col';
  }

  @override
  String editorLines(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count lines',
      one: '1 line',
    );
    return '$_temp0';
  }

  @override
  String editorChanged(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count lines changed',
      one: '1 line changed',
    );
    return '$_temp0';
  }

  @override
  String get editorSaved => 'Saved to the desktop';

  @override
  String editorSaveFailed(String reason) {
    return 'Not saved: $reason';
  }

  @override
  String get editorBlockTooBig => 'Over 1 MB: shown in part, not editable';

  @override
  String get editorBlockNotText => 'Not UTF-8 text: not editable';

  @override
  String editorBlockReadOnly(String user) {
    return 'Read-only for $user';
  }

  @override
  String editorInfoNotText(int lines) {
    String _temp0 = intl.Intl.pluralLogic(
      lines,
      locale: localeName,
      other: 'Read-only · $lines lines · not UTF-8',
      one: 'Read-only · 1 line · not UTF-8',
    );
    return '$_temp0';
  }

  @override
  String get editorOpenInTerminal => 'Open in terminal';

  @override
  String editorDenied(String user, String folder) {
    return '$folder doesn\'t let $user save here';
  }

  @override
  String get editorSaveCopy => 'Save a copy to ~';

  @override
  String get editorCopyAll => 'Copy all';

  @override
  String get editorCopied => 'Copied the whole file';

  @override
  String editorCopySaved(String path) {
    return 'Copy saved as $path';
  }

  @override
  String get editorConflictTitle => ' changed on the desktop';

  @override
  String get editorConflictDesktop => 'On the desktop';

  @override
  String get editorConflictOpened => 'When you opened it';

  @override
  String get editorConflictYours => 'Your edit';

  @override
  String get editorConflictDeleted => 'deleted';

  @override
  String get editorOverwrite => 'Overwrite';

  @override
  String get editorOverwriteHint =>
      'Save your edit over the desktop\'s version';

  @override
  String editorReloadHint(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Load the desktop\'s version · $count changed lines lost',
      one: 'Load the desktop\'s version · 1 changed line lost',
      zero: 'Load the desktop\'s version',
    );
    return '$_temp0';
  }

  @override
  String get editorDiscardTitle => 'Discard changes?';

  @override
  String editorDiscardBody(int count, String name) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count changed lines in $name are not saved to the desktop.',
      one: '1 changed line in $name is not saved to the desktop.',
    );
    return '$_temp0';
  }

  @override
  String get editorDiscardAction => 'Discard';

  @override
  String get editorKeepEditing => 'Keep editing';

  @override
  String get editorDone => 'Done';

  @override
  String get editorLockedBody => 'Your edit is kept. Unlock to go on.';

  @override
  String get editorKeyTab => 'Tab, 4 spaces';

  @override
  String get editorKeyLeft => 'Left';

  @override
  String get editorKeyRight => 'Right';

  @override
  String get editorKeyUp => 'Up';

  @override
  String get editorKeyDown => 'Down';

  @override
  String get editorKeyHome => 'Line start';

  @override
  String get editorKeyEnd => 'Line end';

  @override
  String get filesActCopy => 'Copy';

  @override
  String get filesActMove => 'Move';

  @override
  String filesActDownloadFolderHint(String folder) {
    return 'To $folder, with its folders';
  }

  @override
  String filesSelected(int count) {
    return '$count selected';
  }

  @override
  String filesSelectedOf(int count, int total) {
    return '$count of $total selected';
  }

  @override
  String get filesSelectAll => 'Select all';

  @override
  String get filesCopyPaths => 'Copy paths';

  @override
  String filesPathsCopied(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count paths copied',
      one: 'Path copied',
    );
    return '$_temp0';
  }

  @override
  String get filesPaste => 'Paste';

  @override
  String filesPasteCopyTitle(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Copy $count items here',
      one: 'Copy 1 item here',
    );
    return '$_temp0';
  }

  @override
  String filesPasteMoveTitle(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Move $count items here',
      one: 'Move 1 item here',
    );
    return '$_temp0';
  }

  @override
  String filesPasteFrom(String folder) {
    return 'from $folder';
  }

  @override
  String get filesPasteSameFolder =>
      'Already in this folder – open another one';

  @override
  String get filesPasteIntoItself =>
      'Can\'t go into itself – open another folder';

  @override
  String filesPasteFailed(String reason) {
    return 'Couldn\'t paste: $reason';
  }

  @override
  String get filesConflictCancelPaste => 'Cancel paste';

  @override
  String filesMovedHere(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Moved $count items here',
      one: 'Moved 1 item here',
    );
    return '$_temp0';
  }

  @override
  String filesMoveFailed(String name, String reason) {
    return 'Couldn\'t move $name: $reason';
  }

  @override
  String filesCopiedTo(String folder) {
    return 'Copied to $folder';
  }

  @override
  String filesMovedTo(String folder) {
    return 'Moved to $folder';
  }

  @override
  String filesMovedSourceKept(String folder, String reason) {
    return 'Copied to $folder, but the original stayed: $reason';
  }

  @override
  String filesCopyFailed(String name, String reason) {
    return 'Couldn\'t copy $name: $reason';
  }

  @override
  String filesTrashedCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count items moved to the trash',
      one: '1 item moved to the trash',
    );
    return '$_temp0';
  }

  @override
  String filesTrashFailedName(String name, String reason) {
    return 'Couldn\'t move $name to the trash: $reason';
  }

  @override
  String filesDeletedCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count items deleted',
      one: '1 item deleted',
    );
    return '$_temp0';
  }

  @override
  String filesDeleteFailedName(String name, String reason) {
    return 'Couldn\'t delete $name: $reason';
  }

  @override
  String get filesTransferReading => 'Reading';

  @override
  String filesTransferFound(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count files found',
      one: '1 file found',
    );
    return '$_temp0';
  }

  @override
  String filesTransferFiles(int done, int total) {
    return '$done of $total files';
  }

  @override
  String filesTransferFilesDone(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count files',
      one: '1 file',
    );
    return '$_temp0';
  }

  @override
  String filesTransferUnreadable(int count) {
    return '$count unreadable';
  }

  @override
  String filesTransferLeftOut(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count links left out',
      one: '1 link left out',
    );
    return '$_temp0';
  }

  @override
  String filesNoticeDownloading(String name) {
    return 'Downloading $name';
  }

  @override
  String filesNoticeUploading(String name) {
    return 'Uploading $name';
  }

  @override
  String filesNoticeCopying(String name) {
    return 'Copying $name';
  }

  @override
  String filesNoticeMoving(String name) {
    return 'Moving $name';
  }

  @override
  String get filesNoticeWaiting => 'Waiting for the desktop';

  @override
  String filesNoticeQueued(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count transfers queued',
      one: '1 transfer queued',
    );
    return '$_temp0';
  }

  @override
  String get filesNoticeCancelAll => 'Cancel all';

  @override
  String get filesNoticeFinished => 'Transfers finished';

  @override
  String get filesNoticeAllFailed => 'Transfers failed';

  @override
  String filesNoticeDone(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count transfers done',
      one: '1 transfer done',
    );
    return '$_temp0';
  }

  @override
  String filesNoticeFailed(int count) {
    return '$count failed';
  }

  @override
  String filesNoticeItems(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count items',
      one: '1 item',
    );
    return '$_temp0';
  }

  @override
  String get chatsFilterAll => 'All';

  @override
  String get chatsFilterAgent => 'Agent';

  @override
  String get chatsFilterGeneral => 'General';

  @override
  String chatsFilterLabel(String kind) {
    return 'Show $kind chats';
  }

  @override
  String generalMarker(String model) {
    return 'General · $model';
  }

  @override
  String get chatsGeneralEmpty => 'No General chats yet';

  @override
  String get chatsGeneralWorks => 'General chats work as usual.';

  @override
  String get newChatAgent => 'Agent';

  @override
  String get newChatAgentSub =>
      'Local model on your desktop\nTools, files and memory';

  @override
  String get newChatGeneral => 'General';

  @override
  String get newChatGeneralSub =>
      'Cloud models via OpenRouter\nStraight from this phone';

  @override
  String get generalIntroVia => 'via OpenRouter · straight from this phone';

  @override
  String get generalIntroShield =>
      'Zero data retention · nothing from your desktop';

  @override
  String get generalNoKeyTitle => 'Chat with cloud models';

  @override
  String get generalNoKeyBody =>
      'Add an OpenRouter key to chat with cloud models straight from this phone.\nNothing from your desktop is sent.';

  @override
  String get generalAddKey => 'Add an OpenRouter key';

  @override
  String generalComposerHint(String model) {
    return 'Message $model…';
  }

  @override
  String get generalPickModel => 'Pick a model';

  @override
  String generalModelChipSemantics(String model, int percent) {
    return 'Model $model, context $percent percent, change model';
  }

  @override
  String generalModelChipEmpty(String model) {
    return 'Model $model, change model';
  }

  @override
  String get generalMenu => 'Chat options';

  @override
  String get generalMenuEffort => 'Thinking effort';

  @override
  String get generalMenuRename => 'Rename';

  @override
  String get generalMenuArchive => 'Archive';

  @override
  String get generalMenuDelete => 'Delete';

  @override
  String get generalRenameTitle => 'Rename chat';

  @override
  String get generalRenameSave => 'Save';

  @override
  String get generalDeleteTitle => 'Delete this chat?';

  @override
  String get generalDeleteBody =>
      'Its messages and images are removed from this phone. This can\'t be undone.';

  @override
  String get generalDeleted => 'Chat deleted';

  @override
  String generalSwitched(String model, String time) {
    return 'Switched to $model · $time';
  }

  @override
  String get generalWriting => 'writing';

  @override
  String get generalStopped => 'Stopped';

  @override
  String get generalFailed => 'Failed';

  @override
  String generalTokens(String count) {
    return '$count tok';
  }

  @override
  String generalAlwaysThinks(String model) {
    return '$model always thinks';
  }

  @override
  String generalThinkingEffort(String effort) {
    return 'Thinking · $effort';
  }

  @override
  String get generalEffortTitle => 'Thinking effort';

  @override
  String generalEffortSub(String model) {
    return 'for $model · applies to your next message';
  }

  @override
  String generalEffortDefault(String effort) {
    return 'Model default ($effort)';
  }

  @override
  String get generalEffortDefaultPlain => 'Model default';

  @override
  String get generalEffortHint => 'Long-press for the effort';

  @override
  String get effortMinimal => 'Minimal';

  @override
  String get effortLow => 'Low';

  @override
  String get effortMedium => 'Medium';

  @override
  String get effortHigh => 'High';

  @override
  String get effortXhigh => 'Extra high';

  @override
  String get effortMax => 'Max';

  @override
  String get generalErrKey => 'OpenRouter rejected the key';

  @override
  String get generalErrLimit => 'Key limit reached';

  @override
  String get generalErrNoProvider =>
      'No zero-retention provider for this model';

  @override
  String generalErrRate(int seconds) {
    return 'Rate limited — try again in $seconds s';
  }

  @override
  String get generalErrRateNow => 'Rate limited — try again';

  @override
  String get generalErrNetwork => 'Couldn’t reach OpenRouter';

  @override
  String get generalErrBadRequest => 'OpenRouter refused the request';

  @override
  String get generalErrUpstream => 'The model’s provider failed';

  @override
  String get generalErrUnknown => 'The answer failed';

  @override
  String get generalOpenSettings => 'Open settings';

  @override
  String get generalPickAnother => 'Pick another model';

  @override
  String generalNoImages(String model, int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count earlier images won’t',
      one: '1 earlier image won’t',
    );
    return '$model doesn’t read images — $_temp0 be sent';
  }

  @override
  String generalProviderWarning(String provider) {
    return 'Served by $provider, not on the zero-retention list. Nothing more is sent until you acknowledge it.';
  }

  @override
  String get generalAcknowledge => 'OK';

  @override
  String generalNotSent(String reason) {
    return 'Not sent: $reason';
  }

  @override
  String get generalNoKeyShort => 'No OpenRouter key';

  @override
  String generalModelsFailed(String reason) {
    return 'Couldn\'t load the models: $reason';
  }

  @override
  String get pickerTitle => 'Model';

  @override
  String pickerSub(String chat) {
    return 'for $chat · per 1M tokens in / out';
  }

  @override
  String get pickerSubDefault =>
      'default for new chats · per 1M tokens in / out';

  @override
  String pickerSearch(int count) {
    return 'Search $count models';
  }

  @override
  String get pickerFavourites => 'Favourites';

  @override
  String get pickerAll => 'All models · A–Z';

  @override
  String pickerUpdated(String ago) {
    return 'Updated $ago ago · pull to refresh';
  }

  @override
  String get pickerNever => 'Not loaded yet · pull to refresh';

  @override
  String get pickerNoZdr => 'No zero-retention provider';

  @override
  String pickerNoMatch(String query) {
    return 'No model matches “$query”';
  }

  @override
  String get pickerEmpty => 'The model list isn\'t loaded yet.';

  @override
  String get pickerLoad => 'Load models';

  @override
  String pickerAddFavourite(String model) {
    return 'Add $model to favourites';
  }

  @override
  String pickerRemoveFavourite(String model) {
    return 'Remove $model from favourites';
  }

  @override
  String get pickerReadsImages => 'Reads images';

  @override
  String get pickerThinks => 'Can think';

  @override
  String get pickerAlwaysThinks => 'Always thinks';

  @override
  String get generalAddTitle => 'Add to message';

  @override
  String get generalImagesOnly => 'Only images can be added to a General chat';

  @override
  String generalNoImageInput(String model) {
    return '$model doesn’t read images';
  }

  @override
  String get generalSwitchModel => 'Switch model';

  @override
  String get generalNoImageBody =>
      'Pick a model that reads images to attach one.';

  @override
  String generalImage(int index) {
    return 'Image $index';
  }

  @override
  String get settingsGeneralSection => 'General chat';

  @override
  String get settingsGeneral => 'General';

  @override
  String get settingsGeneralNoKey => 'OpenRouter · no key yet';

  @override
  String settingsGeneralSub(String model) {
    return 'OpenRouter · $model';
  }

  @override
  String get generalSettingsKey => 'OpenRouter key';

  @override
  String get generalKeyPaste => 'Paste an OpenRouter key';

  @override
  String get generalKeyPasteAction => 'Paste';

  @override
  String get generalKeyHelper =>
      'Create a separate key for this phone with a monthly limit at openrouter.ai/keys';

  @override
  String get generalKeySave => 'Save';

  @override
  String get generalKeyReplace => 'Replace';

  @override
  String get generalKeyRemove => 'Remove';

  @override
  String get generalKeyRemoveTitle => 'Remove the key?';

  @override
  String get generalKeyRemoveBody =>
      'General chats stay on this phone. Nothing can be sent until you add a key again.';

  @override
  String get generalKeyRejected => 'OpenRouter rejected this key';

  @override
  String get generalKeyNotKey => 'This doesn\'t look like an OpenRouter key';

  @override
  String get generalKeySaved => 'Key saved';

  @override
  String get generalKeySavedUnchecked =>
      'Key saved — OpenRouter couldn\'t be reached to check it';

  @override
  String generalKeySpend(String used, String limit) {
    return '$used of $limit';
  }

  @override
  String generalKeySpendNoLimit(String used) {
    return '$used spent · no limit';
  }

  @override
  String generalKeyResets(String date) {
    return 'Resets $date';
  }

  @override
  String get generalKeyPeriodMonthly => 'this month';

  @override
  String get generalKeyPeriodWeekly => 'this week';

  @override
  String get generalKeyPeriodDaily => 'today';

  @override
  String get generalKeyNoReset =>
      'This key\'s limit never resets. A monthly limit keeps a leaked key cheap: set one at openrouter.ai/keys.';

  @override
  String generalKeyInfoFailed(String reason) {
    return 'Couldn\'t read the key\'s limits: $reason';
  }

  @override
  String get generalSettingsModels => 'Models';

  @override
  String get generalDefaultModel => 'Default model';

  @override
  String get generalShowTokens => 'Show tokens under answers';

  @override
  String get generalShowTokensSub => 'Output tokens next to the model and cost';

  @override
  String get generalPrivacyNote =>
      'Requests go straight from this phone to OpenRouter. Zero data retention and no training are required on every request. Nothing from your desktop is sent.';

  @override
  String get generalMenuUsage => 'Usage';

  @override
  String get generalUsageCost => 'Cost';

  @override
  String get generalUsageAnswersTile => 'Answers';

  @override
  String get generalUsageContext => 'Context of the last answer';

  @override
  String get generalUsageByModel => 'By model';

  @override
  String get generalUsageNoAnswers => 'No answers yet.';

  @override
  String generalUsageAnswers(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count answers',
      one: '1 answer',
    );
    return '$_temp0';
  }

  @override
  String generalUsageResets(String date) {
    return 'resets $date';
  }

  @override
  String get generalFavAdd => 'Add';

  @override
  String get generalFavEmpty =>
      'No favourites. Add one here or star a model in the picker.';

  @override
  String generalFavRemoved(String model) {
    return '$model removed from favourites';
  }

  @override
  String get pickerSubFavourite => 'add to favourites · per 1M tokens in / out';

  @override
  String get generalSettingsPrompt => 'System prompt';

  @override
  String get generalPromptHint => 'Empty';

  @override
  String get generalPromptHelper =>
      'Sent with every General message. Empty by default.';

  @override
  String get generalSettingsChats => 'Chats on this phone';

  @override
  String get generalExport => 'Export chats';

  @override
  String get generalExportSub =>
      'One .zip with chats, images and settings · never the key';

  @override
  String generalExportDone(int count, String folder) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Exported $count chats to $folder',
      one: 'Exported 1 chat to $folder',
    );
    return '$_temp0';
  }

  @override
  String get generalExportShare => 'Share';

  @override
  String get generalExportShowFolder => 'Show folder';

  @override
  String generalExportFailed(String error) {
    return 'Couldn\'t export: $error';
  }

  @override
  String get generalImport => 'Import chats';

  @override
  String get generalImportSub =>
      'Adds the chats of a Delve export · the newer version of a chat wins';

  @override
  String generalImportChats(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Imported $count chats',
      one: 'Imported 1 chat',
    );
    return '$_temp0';
  }

  @override
  String generalImportImages(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count images',
      one: '1 image',
    );
    return '$_temp0';
  }

  @override
  String generalImportResult(
    String chats,
    int created,
    int updated,
    String images,
  ) {
    return '$chats — $created new, $updated updated, $images';
  }

  @override
  String get generalImportOk => 'OK';

  @override
  String get generalImportNotExport => 'This file isn\'t a Delve export';

  @override
  String get generalImportTooNew =>
      'This export is from a newer version of Delve. Update the app to import it.';

  @override
  String get generalImportDamaged =>
      'This export is damaged — nothing was imported.';

  @override
  String get generalImportPickAnother => 'Pick another file';

  @override
  String generalImportFailed(String error) {
    return 'Couldn\'t import: $error';
  }

  @override
  String get systemStateSwitching => 'switching';

  @override
  String get modelLoadsOnStart => 'loads on Start';

  @override
  String get modelPickerTitle => 'Local models';

  @override
  String get modelPickerSubtitle => 'One model is loaded at a time.';

  @override
  String get modelPickerStopped =>
      'llama-server is stopped. Start loads the model you pick.';

  @override
  String modelPickerFooter(String path) {
    return 'Presets live on the desktop in $path.';
  }

  @override
  String get modelReasonContext => 'Needs 65,536 tok of context for the agent';

  @override
  String get modelReasonMissing => 'Model file not found';

  @override
  String get modelReasonProjector => 'Image projector file not found';

  @override
  String get modelReasonNoModel => 'The preset names no model file';

  @override
  String get modelReasonOther => 'Can\'t be loaded';

  @override
  String get modelCapImages => 'Images';

  @override
  String get modelCapTextOnly => 'Text only';

  @override
  String get modelCapThinking => 'Thinking';

  @override
  String get modelCapAlways => 'Always thinks';

  @override
  String get modelCapNoThinking => 'No thinking';

  @override
  String modelLoading(String model) {
    return 'Loading $model…';
  }

  @override
  String modelStartedFrom(String device, String time) {
    return 'Started from $device · $time';
  }

  @override
  String modelSwitchTitle(String model) {
    return 'Switch to $model?';
  }

  @override
  String get modelSwitchBody =>
      'Loading takes about a minute. Messages you send meanwhile wait.';

  @override
  String modelSwitchRunChat(String chat) {
    return 'in “$chat”';
  }

  @override
  String modelSwitchQueued(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count queued messages run on the new model.',
      one: '1 queued message runs on the new model.',
    );
    return '$_temp0';
  }

  @override
  String get modelSwitch => 'Switch';

  @override
  String get modelStopAndSwitch => 'Stop run and switch';

  @override
  String modelQueueWaits(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count messages wait for the new model.',
      one: '1 message waits for the new model.',
    );
    return '$_temp0';
  }

  @override
  String modelFailed(String model, String previous) {
    return 'Couldn\'t load $model. Back on $previous.';
  }

  @override
  String modelFailedAlone(String model) {
    return 'Couldn\'t load $model.';
  }

  @override
  String modelFailedDown(String model, String previous) {
    return 'Couldn\'t load $model and couldn\'t go back to $previous. llama-server is down.';
  }

  @override
  String modelFailedDownAlone(String model) {
    return 'Couldn\'t load $model. llama-server is down.';
  }

  @override
  String modelFailedShort(String model, String previous) {
    return 'Couldn\'t load $model · back on $previous';
  }

  @override
  String get modelFailedDownShort => 'Switch failed — llama-server is down';

  @override
  String modelExitedAfter(String time) {
    return 'llama-server exited after $time';
  }

  @override
  String modelNotReadyAfter(String time) {
    return 'Not ready after $time';
  }

  @override
  String get modelDismiss => 'Dismiss';

  @override
  String modelDismissFailed(String reason) {
    return 'Couldn\'t dismiss: $reason';
  }

  @override
  String get modelNotUsable => 'That model can\'t be loaded.';

  @override
  String get modelSwitchInProgress => 'A model switch is already in progress.';

  @override
  String get modelUnknown => 'That preset is no longer on the desktop.';

  @override
  String modelSwitchFailed(String reason) {
    return 'Couldn\'t switch the model: $reason';
  }

  @override
  String get usageLastAnswer => 'Last answer';

  @override
  String modelCantReadImages(String model) {
    return '$model can\'t read images';
  }

  @override
  String get modelChangedIn => 'The local model is changed in More → System.';

  @override
  String modelAlwaysThinks(String model) {
    return '$model always thinks';
  }

  @override
  String get modelThisModel => 'The loaded model';

  @override
  String get outboxNoVision => 'the loaded model can\'t read images';

  @override
  String get notifyChannelSystem => 'System';

  @override
  String get notifyChannelSystemDesc => 'When a model switch fails';

  @override
  String notifySwitchTitle(String model) {
    return 'Couldn\'t load $model';
  }

  @override
  String notifySwitchBack(String model) {
    return 'Back on $model';
  }

  @override
  String get notifySwitchBackPlain => 'The previous model is loaded again';

  @override
  String get notifySwitchDown => 'llama-server is stopped';

  @override
  String get settingsNotifySystem => 'Model switch failed';

  @override
  String get settingsNotifySystemSub =>
      'When the desktop could not load the model you picked';

  @override
  String get moreClipboard => 'Clipboard';

  @override
  String get moreClipboardSub => 'Text between this phone and the desktop';

  @override
  String get clipToDesktop => 'To desktop';

  @override
  String get clipFromDesktop => 'From desktop';

  @override
  String get clipSending => 'Sending…';

  @override
  String get clipGetting => 'Getting…';

  @override
  String clipSent(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count characters sent to the desktop',
      one: '1 character sent to the desktop',
    );
    return '$_temp0';
  }

  @override
  String clipGot(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count characters copied from the desktop',
      one: '1 character copied from the desktop',
    );
    return '$_temp0';
  }

  @override
  String get clipPhoneEmpty => 'This phone\'s clipboard has no text';

  @override
  String get clipDesktopEmpty => 'The desktop\'s clipboard is empty';

  @override
  String get clipNotText => 'The desktop\'s clipboard holds no text';

  @override
  String clipTooLarge(String kb) {
    return 'Too long for the clipboard ($kb KB at most)';
  }

  @override
  String get clipNoSession => 'Nobody is logged in on the desktop\'s screen';

  @override
  String get clipNoTool => 'wl-clipboard is missing on the desktop';

  @override
  String get clipNoSetup =>
      'Set up the Terminal first: the clipboard uses its connection';

  @override
  String clipUnreachable(String detail) {
    return 'Couldn\'t reach the desktop: $detail';
  }

  @override
  String clipFailed(String detail) {
    return 'The desktop\'s clipboard failed: $detail';
  }

  @override
  String get clipHint =>
      'Sends this phone\'s clipboard to the desktop, or brings the desktop\'s here. Text only, and only when you tap.';

  @override
  String get clipLastTitle => 'Last transfer';

  @override
  String get clipNothingYet => 'Nothing yet';

  @override
  String clipLastSent(String time) {
    return 'to desktop · $time';
  }

  @override
  String clipLastGot(String time) {
    return 'from desktop · $time';
  }

  @override
  String get moreMirroring => 'Mirroring';

  @override
  String get moreMirroringSub => 'This phone\'s notifications on the desktop';

  @override
  String get mirrorTitle => 'Notification mirroring';

  @override
  String get mirrorHint =>
      'Shows the notifications of the apps you choose on the desktop, and takes them away there when they leave this phone. Nothing is stored on the way.';

  @override
  String get mirrorUnavailable =>
      'Notification mirroring is not available on this device';

  @override
  String get mirrorNoAccess => 'Delve is not allowed to read notifications';

  @override
  String get mirrorOpenSettings => 'Settings';

  @override
  String get mirrorRestrictedHelp =>
      'If the switch there is greyed out: tap it once and confirm the note, then open the system\'s Settings → Apps → Delve yourself, ⋮ → Allow restricted settings, and come back to the switch.';

  @override
  String get mirrorSettingsFailed => 'Couldn\'t open the system settings';

  @override
  String get mirrorEnabled => 'Mirror to the desktop';

  @override
  String get mirrorEnabledSub =>
      'Sends the chosen apps\' notifications while this is on';

  @override
  String get mirrorEnableFailed => 'Couldn\'t change mirroring';

  @override
  String get mirrorBattery =>
      'Allow Delve to run without battery limits, or Android may hold notifications back while the phone sleeps';

  @override
  String get mirrorStatusTitle => 'Status';

  @override
  String get mirrorAccess => 'Notification access';

  @override
  String get mirrorAllowed => 'allowed';

  @override
  String get mirrorNotAllowed => 'not allowed';

  @override
  String get mirrorListener => 'Listener';

  @override
  String get mirrorListenerOn => 'running';

  @override
  String get mirrorListenerOff => 'not running';

  @override
  String get mirrorDesk => 'Desktop agent';

  @override
  String get mirrorDeskConnected => 'connected';

  @override
  String get mirrorDeskAway => 'not connected';

  @override
  String get mirrorDeskUnknown => 'unknown';

  @override
  String get mirrorLastSent => 'Last sent';

  @override
  String get mirrorNothingYet => 'nothing yet';

  @override
  String mirrorLastFailed(String reason, String time) {
    return '$reason · $time';
  }

  @override
  String get mirrorApps => 'Apps';

  @override
  String get mirrorNoApps =>
      'No app has posted a notification since Delve was allowed to read them. An app shows up here after its first one.';

  @override
  String mirrorAppLast(String time) {
    return 'last notification $time';
  }

  @override
  String get mirrorCodesNote =>
      'One-time codes stay hidden: Android does not show their content to Delve, so the desktop only says that one arrived.';

  @override
  String get mirrorRefresh => 'Refresh';

  @override
  String get moreAbout => 'About me';

  @override
  String get moreAboutSub => 'What the agent knows about you';

  @override
  String get personaTitle => 'About me';

  @override
  String get personaHint =>
      'What the agent on your desktop knows about you. It always gets everything here: the core with every chat, a topic file when a question needs it.';

  @override
  String get personaNoStore =>
      'The desktop has no profile directory yet (delve-infra, the personal profile step)';

  @override
  String personaLoadFailed(String reason) {
    return 'Couldn\'t load the profile: $reason';
  }

  @override
  String personaSaveFailed(String reason) {
    return 'Couldn\'t save: $reason';
  }

  @override
  String get personaRefresh => 'Refresh';

  @override
  String get personaCloud => 'Cloud';

  @override
  String get personaCloudRule =>
      'Nothing here goes to a cloud model unless its Cloud switch is on. The switch is only about General chats; the agent gets every item either way.';

  @override
  String get personaCore => 'Core';

  @override
  String get personaCoreNote => 'Part of every agent chat.';

  @override
  String get personaNoSections => 'No section yet';

  @override
  String get personaAddSection => 'Add a section';

  @override
  String get personaTopics => 'Topic files';

  @override
  String get personaTopicsNote =>
      'More detail the agent opens on its own. The line under a title is what it sees in its list of files.';

  @override
  String get personaNoTopics => 'No topic file yet';

  @override
  String get personaAddTopic => 'Add a topic file';

  @override
  String get personaSent => 'What is sent';

  @override
  String get personaToAgent => 'Agent chats';

  @override
  String get personaToGeneral => 'General chats';

  @override
  String personaChars(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count characters',
      one: '1 character',
    );
    return '$_temp0';
  }

  @override
  String get personaNothing => 'nothing';

  @override
  String get personaPreviewAgent => 'A new agent chat starts with this';

  @override
  String get personaPreviewGeneral => 'Sent with every General message';

  @override
  String get personaPreviewEmpty => 'Nothing is sent.';

  @override
  String get personaNewChats =>
      'A change applies to the chats you start after it. A running chat keeps the profile it started with.';

  @override
  String get personaSectionNew => 'New section';

  @override
  String get personaSectionEdit => 'Section';

  @override
  String get personaTopicNew => 'New topic file';

  @override
  String get personaTopicEdit => 'Topic file';

  @override
  String get personaFieldTitle => 'Title';

  @override
  String get personaFieldText => 'Text';

  @override
  String get personaFieldSummary => 'Summary';

  @override
  String get personaFieldSummaryHelper => 'One line: what is in the file';

  @override
  String get personaGeneralSwitch => 'Also send to the cloud';

  @override
  String get personaGeneralSwitchSub =>
      'On: General chats send it to their cloud model. Off: only the agent on your desktop gets it.';

  @override
  String get personaSave => 'Save';

  @override
  String get personaDelete => 'Delete';

  @override
  String personaDeleteTitle(String name) {
    return 'Delete \"$name\"?';
  }

  @override
  String get personaDeleteBody => 'This cannot be undone.';

  @override
  String personaFile(String name) {
    return 'File: $name.md';
  }

  @override
  String get personaNameTaken => 'A topic file with this name exists already';

  @override
  String get personaNameEmpty => 'The title needs a letter or a digit';

  @override
  String get personaTitleEmpty => 'Give it a title';

  @override
  String get personaTextEmpty => 'Write something first';

  @override
  String get moreNewsSub => 'What the agent found for you';

  @override
  String get newsTitle => 'News';

  @override
  String newsNew(int n) {
    return '$n new';
  }

  @override
  String get newsMustRead => 'Must read';

  @override
  String get newsYourSetup => 'Your setup';

  @override
  String get newsReleases => 'Releases';

  @override
  String newsSources(int n) {
    return '$n sources';
  }

  @override
  String get newsFirstRound => 'The first stories arrive after the next round';

  @override
  String newsNothingNew(String time) {
    return 'Nothing new · last round $time';
  }

  @override
  String get newsNothingNewShort => 'Nothing new';

  @override
  String get newsLastWeek => 'Last week';

  @override
  String newsMissed(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n stories you missed',
      one: '1 story you missed',
    );
    return '$_temp0';
  }

  @override
  String newsFailingFeeds(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n feeds are failing',
      one: '1 feed is failing',
    );
    return '$_temp0';
  }

  @override
  String get newsAll => 'All';

  @override
  String get newsSaved => 'Saved';

  @override
  String newsLastRound(String time, int n) {
    return 'Last round $time · $n stories today';
  }

  @override
  String newsStoriesToday(int n) {
    return '$n stories today';
  }

  @override
  String newsTopicStatus(int count, int week) {
    return '$count today · $week this week';
  }

  @override
  String newsSavedCount(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n saved',
      one: '1 saved',
    );
    return '$_temp0';
  }

  @override
  String newsLastWeekStatus(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n stories you did not open, best first',
      one: '1 story you did not open, best first',
    );
    return '$_temp0';
  }

  @override
  String newsShowAll(int n) {
    return 'Show all $n';
  }

  @override
  String get newsNothingToday => 'Nothing in the last 24 h';

  @override
  String get newsLoadOlder => 'Load older';

  @override
  String newsToday(int n) {
    return '$n today';
  }

  @override
  String get newsYesterday => 'Yesterday';

  @override
  String get newsEmptyTitle => 'No stories yet';

  @override
  String get newsEmptyBody =>
      'The agent collects every hour. Stories scored 5 or more show here.';

  @override
  String get newsEmptySavedTitle => 'Nothing saved yet';

  @override
  String get newsEmptySavedBody =>
      'Save a story from its menu or from the reading view.';

  @override
  String get newsEmptyTopicsOff => 'Every topic is off';

  @override
  String get newsEmptyTopicsOffBody =>
      'Switch a topic on in the News settings.';

  @override
  String newsLoadFailed(String error) {
    return 'Couldn\'t load the news: $error';
  }

  @override
  String newsStoryFailed(String error) {
    return 'Couldn\'t load the story: $error';
  }

  @override
  String newsActionFailed(String error) {
    return 'That didn\'t work: $error';
  }

  @override
  String get newsMoreLikeThis => 'More like this';

  @override
  String get newsLessLikeThis => 'Less like this';

  @override
  String newsHideSource(String name) {
    return 'Hide $name';
  }

  @override
  String newsSourceHidden(String name) {
    return '$name hidden';
  }

  @override
  String get newsSave => 'Save';

  @override
  String get newsRemoveFromSaved => 'Remove from saved';

  @override
  String get newsSavedSnack => 'Saved';

  @override
  String get newsRemovedFromSaved => 'Removed from saved';

  @override
  String get newsCopyLink => 'Copy link';

  @override
  String get newsUndo => 'Undo';

  @override
  String get newsAiSummary => 'AI summary';

  @override
  String get newsWhy => 'Why';

  @override
  String get newsAiDisclaimer =>
      'Written by the local model. It can contain errors.';

  @override
  String get newsFromExcerpt => 'from the feed\'s excerpt';

  @override
  String get newsPeekNoSummary => 'No summary yet';

  @override
  String get newsPeekFetching => 'Fetching the text';

  @override
  String newsTextFrom(String publisher) {
    return 'text from $publisher';
  }

  @override
  String get newsSummaryPending =>
      'The summary is written when llama-server is idle.';

  @override
  String get newsFromTheFeed => 'From the feed';

  @override
  String get newsTeaserOnly => 'Only the feed\'s teaser is here.';

  @override
  String get newsTeaserOnlySub =>
      'Fetch text has the agent read the article now; the summary follows when llama-server is idle.';

  @override
  String get newsFetchText => 'Fetch text';

  @override
  String get newsQueuedWord => 'queued';

  @override
  String get newsQueued => 'Fetching text · within the hour';

  @override
  String get newsQueuedSub =>
      'The desktop couldn\'t start it now, so the hourly round brings it.';

  @override
  String get newsNoText => 'No article text';

  @override
  String get newsTryAgain => 'Try again';

  @override
  String get newsReasonRobots =>
      'The site doesn\'t allow automatic reading (robots.txt).';

  @override
  String get newsReasonNoText =>
      'The page builds itself with scripts or asked for a bot check, so no text came back.';

  @override
  String get newsReasonUnresolved =>
      'The Google News link didn\'t lead to an article.';

  @override
  String newsReasonHttp(String code) {
    return 'The site refused the request (HTTP $code).';
  }

  @override
  String get newsReasonTimeout => 'The agent didn\'t get to it within a day.';

  @override
  String newsReasonOther(String code) {
    return 'The agent couldn\'t read it ($code).';
  }

  @override
  String newsTextSize(String chars) {
    return '$chars characters';
  }

  @override
  String newsTextSizeAt(String chars, String time) {
    return '$chars characters · text fetched $time';
  }

  @override
  String get newsTextFromHere => 'text from here';

  @override
  String newsReleasesToday(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n releases',
      one: '1 release',
    );
    return '$_temp0';
  }

  @override
  String get newsReleasesNote =>
      'A day of releases is one row. It has no article text and no summary.';

  @override
  String get newsOpenOriginal => 'Open original';

  @override
  String get newsOpenReleases => 'Open releases on GitHub';

  @override
  String newsOpensInBrowser(String host) {
    return '$host · opens in your browser';
  }

  @override
  String get newsTeach => 'Teach the agent';

  @override
  String get newsMoreCaption => 'More like this · counts from the next round';

  @override
  String get newsLessCaption => 'Less like this · counts from the next round';

  @override
  String get newsDayToday => 'Today';

  @override
  String get newsRoundsHourly => 'Rounds run every hour';

  @override
  String get newsFetchingWord => 'fetching';

  @override
  String get newsFetchingNow => 'Fetching the text now';

  @override
  String get newsFetchingNowSub =>
      'Usually under a minute. It appears here by itself.';

  @override
  String get newsSettingsTitle => 'News settings';

  @override
  String get newsSettingsOpen => 'Open News settings';

  @override
  String newsSettingsLoadFailed(String error) {
    return 'Couldn\'t load the News settings: $error';
  }

  @override
  String newsSettingsSaveFailed(String error) {
    return 'Couldn\'t save: $error';
  }

  @override
  String get newsSetTopics => 'Topics';

  @override
  String get newsSetTopicsNote => 'drag to reorder · tap for the description';

  @override
  String newsTopicSources(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n sources',
      one: '1 source',
    );
    return '$_temp0';
  }

  @override
  String newsTopicStories(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n stories in 24 h',
      one: '1 story in 24 h',
    );
    return '$_temp0';
  }

  @override
  String newsTopicDrag(String name) {
    return 'Drag to reorder $name';
  }

  @override
  String get newsTopicEditorLabel => 'What you care about';

  @override
  String get newsTopicEditorNote =>
      'The model reads this when it scores a story. Used from the next round.';

  @override
  String get newsTopicSave => 'Save';

  @override
  String get newsSetFeeds => 'Feeds';

  @override
  String newsFeedsFailingNote(int n, int failing) {
    return '$n · $failing failing';
  }

  @override
  String get newsFeedsHint =>
      'Failing feeds first. Tap a feed for its last answer.';

  @override
  String get newsFeedStatusOk => 'ok';

  @override
  String get newsFeedStatusNotModified => 'not modified';

  @override
  String get newsFeedStatusSkipped => 'skipped';

  @override
  String get newsFeedStatusError => 'error';

  @override
  String get newsFeedStatusNever => 'not checked yet';

  @override
  String newsFeedInRow(int n) {
    return '$n in a row';
  }

  @override
  String newsFeedChecked(String time) {
    return 'checked $time';
  }

  @override
  String get newsFeedKindFeed => 'RSS';

  @override
  String get newsFeedKindGoogle => 'Google News';

  @override
  String get newsFeedKindReleases => 'Releases';

  @override
  String get newsFeedTitle => 'Feed';

  @override
  String newsFeedFailedRounds(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: 'This feed has failed $n rounds in a row',
      one: 'This feed failed the last round',
    );
    return '$_temp0';
  }

  @override
  String get newsFeedCopyAddress => 'Copy the address';

  @override
  String get newsFeedAddressCopied => 'Address copied';

  @override
  String get newsFeedRowStatus => 'Status';

  @override
  String get newsFeedRowAnswer => 'Last answer';

  @override
  String get newsFeedRowErrors => 'Errors in a row';

  @override
  String get newsFeedRowChecked => 'Last checked';

  @override
  String get newsFeedRowLastStory => 'Last story';

  @override
  String get newsFeedRowTopic => 'Topic';

  @override
  String get newsFeedRowKind => 'Kind';

  @override
  String get newsFeedNone => 'none yet';

  @override
  String newsFeedAnswerItems(int items, int fresh) {
    return '$items items · $fresh new';
  }

  @override
  String get newsFeedCollect => 'Collect from this feed';

  @override
  String get newsFeedDelete => 'Delete feed';

  @override
  String get newsFeedDeleteNote =>
      'Deleting removes the feed from the desktop. Its stories stay until they age out after 30 days.';

  @override
  String get newsFeedDeleteTitle => 'Delete this feed?';

  @override
  String newsFeedDeleteBody(String address) {
    return '$address is no longer read. Its stories stay until they age out.';
  }

  @override
  String get newsFeedDeleteConfirm => 'Delete';

  @override
  String get newsFeedDeleted => 'Feed deleted';

  @override
  String get newsFeedGone => 'This feed is not on the desktop any more.';

  @override
  String get newsSetDigestPush => 'Digest and push';

  @override
  String get newsDigestTime => 'Digest time';

  @override
  String get newsDigestTimeSub => 'The day\'s first stories are ready by then';

  @override
  String get newsMustReadPush => 'Must-read push';

  @override
  String newsMustReadPushSub(String time) {
    return 'Score 9 only · between $time and 22:00';
  }

  @override
  String get newsPushMax => 'At most per day';

  @override
  String get newsPushMaxSub => '0 turns the push off for the day';

  @override
  String get newsPushFewer => 'Fewer';

  @override
  String get newsPushMoreTooltip => 'More';

  @override
  String get newsPushPhoneOff =>
      'This phone shows them once Settings → Notifications → News is on.';

  @override
  String get settingsNotifyNews => 'News';

  @override
  String settingsNotifyNewsSub(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: 'At most $n must-reads a day',
      one: 'At most 1 must-read a day',
      zero: 'Must-reads are off for now (the daily limit is 0)',
    );
    return '$_temp0';
  }

  @override
  String get settingsNotifyNewsSubPlain => 'Must-read stories, a few a day';

  @override
  String get notifyChannelNews => 'News';

  @override
  String get notifyChannelNewsDesc => 'Must-read stories the agent found';

  @override
  String get notifyNewsSave => 'Save';

  @override
  String notifyNewsSaveFailed(String error) {
    return 'Couldn\'t save: $error';
  }

  @override
  String desktopKeyArea(String digit) {
    return 'Ctrl+$digit';
  }

  @override
  String get desktopKeySettings => 'Ctrl+,';

  @override
  String get desktopKeyNewChat => 'Ctrl+N';

  @override
  String get railSearch => 'Search';

  @override
  String get paletteHint => 'Search chats, news, pages and actions';

  @override
  String get paletteNow => 'Now';

  @override
  String get paletteGoTo => 'Go to';

  @override
  String get paletteRecent => 'Recent chats';

  @override
  String get paletteChats => 'Chats';

  @override
  String get palettePages => 'Pages';

  @override
  String get paletteActions => 'Actions';

  @override
  String get paletteArchived => 'Archived';

  @override
  String get paletteNewAgent => 'New Agent chat';

  @override
  String get paletteNewGeneral => 'New General chat';

  @override
  String get paletteRefresh => 'Refresh this page';

  @override
  String get paletteSwitchModel => 'Switch the local model';

  @override
  String get paletteMove => 'Move';

  @override
  String get paletteOpen => 'Open';

  @override
  String get shortcutsTitle => 'Keyboard shortcuts';

  @override
  String get shortcutsGo => 'Go to';

  @override
  String get shortcutsPalette => 'Command palette';

  @override
  String get shortcutsSheet => 'This list';

  @override
  String get shortcutsPanes => 'Panes and lists';

  @override
  String get shortcutsList => 'Show or hide the list column';

  @override
  String get shortcutsInspector => 'Show or hide the inspector';

  @override
  String get shortcutsNextTab => 'Next inspector tab';

  @override
  String get shortcutsUsage => 'Usage of the open chat';

  @override
  String get shortcutsFind => 'Search the list or the chat';

  @override
  String get shortcutsRefresh => 'Refresh';

  @override
  String get shortcutsRows => 'Next / previous row';

  @override
  String get shortcutsArchive => 'Archive the open chat';

  @override
  String get shortcutsUndo => 'Undo the archive';

  @override
  String get shortcutsOverlay => 'Close an overlay pane · back to the list';

  @override
  String get shortcutsEnterRow => 'Open the row, or into the content';

  @override
  String get shortcutsPane => 'Next / previous pane';

  @override
  String get shortcutsRowMenu => 'Menu of the selected row';

  @override
  String get shortcutsDock => 'Terminal dock';

  @override
  String get shortcutsDockToggle => 'Open the dock, focus it, close it';

  @override
  String get shortcutsDockBack => 'Give the focus back';

  @override
  String get shortcutsChat => 'Chat';

  @override
  String get shortcutsSend => 'Send';

  @override
  String get shortcutsNewLine => 'New line';

  @override
  String get shortcutsAttach => 'Attach a file';

  @override
  String get shortcutsPasteImage => 'Paste an image or files';

  @override
  String get shortcutsStop => 'Stop the run';

  @override
  String get shortcutsThinking => 'Thinking on / off';

  @override
  String get shortcutsApprovals => 'Approvals';

  @override
  String get shortcutsAllow => 'Allow once (a focused approval)';

  @override
  String get shortcutsDeny => 'Deny (a focused approval)';

  @override
  String get shortcutsEditors => 'Editors';

  @override
  String get shortcutsSave => 'Save';

  @override
  String get shortcutsCancel => 'Cancel';

  @override
  String get shortcutsOpen => 'Open';

  @override
  String get shortcutsFolderUp => 'Up a folder';

  @override
  String get shortcutsSelectAll => 'Select all';

  @override
  String get shortcutsClip => 'Copy · cut · paste';

  @override
  String get shortcutsRename => 'Rename';

  @override
  String get shortcutsTrash => 'Move to the trash';

  @override
  String get shortcutsNoteSelect => 'Pick a note';

  @override
  String get shortcutsNoteRange => 'Pick the notes up to it';

  @override
  String get shortcutsDelete => 'Delete permanently';

  @override
  String get shortcutsUpload => 'Upload';

  @override
  String paletteEmpty(String query) {
    return 'Nothing matches “$query”';
  }

  @override
  String paletteRun(String time) {
    return 'Running $time';
  }

  @override
  String paletteApprovalWaits(String time) {
    return 'Agent waits $time';
  }

  @override
  String paletteApprovalLate(String time) {
    return 'Approvable until $time';
  }

  @override
  String paletteSettingsPage(String section) {
    return 'Settings · $section';
  }

  @override
  String get desktopInspectorToggle => 'Inspector (Ctrl+I)';

  @override
  String get desktopInspectorClose => 'Close the inspector';

  @override
  String get desktopChatsEmpty => 'No chat open';

  @override
  String get desktopChatsEmptySub =>
      'Pick one from the list or start a new one';

  @override
  String get desktopStatusConnected => 'Connected';

  @override
  String get desktopStatusReconnecting => 'Reconnecting…';

  @override
  String desktopStatusOfflineSince(String time) {
    return 'Offline · last seen $time';
  }

  @override
  String desktopStatusApprovals(int count, String clock) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count approvals · $clock',
      one: '1 approval · $clock',
    );
    return '$_temp0';
  }

  @override
  String desktopStatusLate(int count, String time) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count late approvals · until $time',
      one: '1 late approval · until $time',
    );
    return '$_temp0';
  }

  @override
  String desktopStatusRun(String clock) {
    return 'run $clock';
  }

  @override
  String desktopStatusSwitching(String clock) {
    return 'switching $clock';
  }

  @override
  String get desktopStatusLlamaStopped => 'llama-server stopped';

  @override
  String get desktopStatusSlotBusy => 'slot busy';

  @override
  String get desktopStatusSlotIdle => 'slot idle';

  @override
  String get desktopRowMore => 'More actions';

  @override
  String get desktopRowOpen => 'Open';

  @override
  String get desktopInspectorRun => 'Run';

  @override
  String get desktopInspectorNoRun => 'No run in this chat yet';

  @override
  String get desktopInspectorNoSteps => 'No tool steps in this run';

  @override
  String get desktopInspectorNoOutput => 'No output';

  @override
  String get desktopInspectorContext => 'Context';

  @override
  String get desktopDropToAttach => 'Drop to attach';

  @override
  String desktopDropHint(int max) {
    return 'Photos and files · up to $max per message';
  }

  @override
  String get desktopComposerAttach => 'Attach a file (Ctrl+O)';

  @override
  String get desktopMenuCopy => 'Copy';

  @override
  String get desktopMenuCopyCommand => 'Copy command';

  @override
  String get desktopMenuCopyOutput => 'Copy output';

  @override
  String get desktopMenuShowInInspector => 'Show in inspector';

  @override
  String get desktopMenuShowRun => 'Show the run in the inspector';

  @override
  String get desktopInspectorThinking => 'Thinking';

  @override
  String get desktopInspectorReasoningLater =>
      'The reasoning arrives when the run ends';

  @override
  String get desktopInspectorModel => 'Model';

  @override
  String get desktopInspectorLatest => 'Latest run';

  @override
  String get desktopDraft => 'Draft';

  @override
  String get desktopFindHint => 'Find in this chat';

  @override
  String desktopFindCount(int at, int count) {
    return '$at / $count';
  }

  @override
  String get desktopFindNone => 'No matches';

  @override
  String get desktopFindTooltip => 'Find in the chat (Ctrl+F)';

  @override
  String get desktopFindNewer => 'Newer match (Shift+Enter)';

  @override
  String get desktopFindOlder => 'Older match (Enter)';

  @override
  String get desktopFindClose => 'Close (Esc)';

  @override
  String get desktopArchivedEmpty =>
      'No archived chats. Archive one with E or from its row.';

  @override
  String get desktopRefresh => 'Refresh (Ctrl+R)';

  @override
  String get desktopKeyAllow => 'Ctrl+Enter';

  @override
  String get desktopKeyDeny => 'Ctrl+⌫';

  @override
  String get desktopApprovalsTitle => 'Needs approval';

  @override
  String desktopApprovalsWaiting(int count) {
    return '$count waiting';
  }

  @override
  String desktopApprovalsShowAll(int count) {
    return 'Show all $count';
  }

  @override
  String desktopApprovalsDeadlines(String agent, String until) {
    return 'expires in the agent $agent · approvable until $until';
  }

  @override
  String desktopApprovalsLate(String at, String until) {
    return 'Agent stopped waiting at $at · approvable until $until';
  }

  @override
  String desktopApprovalsFailed(String reason) {
    return 'Couldn\'t send the answer: $reason';
  }

  @override
  String get desktopApprovalsYou => 'You · this device';

  @override
  String get newsStoryTab => 'Story';

  @override
  String get newsOpenTopic => 'Open topic';

  @override
  String get newsTopicTab => 'Topic';

  @override
  String get desktopNewsEmpty => 'No story open';

  @override
  String get desktopNewsEmptySub => 'Pick one from the list';

  @override
  String get desktopWatchesEmpty => 'No watch open';

  @override
  String get desktopWatchesEmptySub => 'Pick one from the list';

  @override
  String get desktopNotesEmpty => 'No note open';

  @override
  String get desktopNotesEmptySub =>
      'Pick one from the list, or press Ctrl+N for a new one';

  @override
  String desktopWatchNext(String when) {
    return 'next $when';
  }

  @override
  String watchTabHits(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Hits · $count',
      zero: 'Hits',
    );
    return '$_temp0';
  }

  @override
  String watchTabRejected(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Rejected · $count',
      zero: 'Rejected',
    );
    return '$_temp0';
  }

  @override
  String watchTabWaiting(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Waiting · $count',
      zero: 'Waiting',
    );
    return '$_temp0';
  }

  @override
  String get desktopWatchNoRejected => 'Nothing rejected yet.';

  @override
  String get desktopWatchNoWaiting => 'Nothing waits for the judge.';

  @override
  String get watchHitTab => 'Hit';

  @override
  String get desktopWatchHitGone => 'This listing is not loaded any more.';

  @override
  String desktopWatchSeen(String when) {
    return 'seen $when';
  }

  @override
  String get desktopWatchJudge => 'Judge';

  @override
  String get desktopWatchListing => 'Listing';

  @override
  String get desktopSchedulesEmpty => 'No schedule open';

  @override
  String get desktopSchedulesEmptySub => 'Pick one from the list';

  @override
  String get desktopScheduleDetails => 'Details';

  @override
  String get desktopScheduleCron => 'Cron';

  @override
  String get desktopScheduleLastRun => 'Last run';

  @override
  String get desktopScheduleRunsTab => 'Runs';

  @override
  String get desktopScheduleOlderRuns => 'Load older';

  @override
  String get desktopScheduleBriefRuns =>
      'The brief is written without a run: each one is a card on the Dashboard.';

  @override
  String get desktopScheduleRunsOld =>
      'This server lists only the last run; the rest needs a backend with API 22.';

  @override
  String get settingsRememberPanes => 'Remember pane widths';

  @override
  String get settingsRememberPanesSub =>
      'Each area\'s list and inspector widths, and whether they are open, across starts';

  @override
  String get settingsInspectorDefault => 'Open the inspector by default';

  @override
  String get settingsInspectorDefaultSub =>
      'Where a page has one: a chat\'s run, a story\'s sources, a watch\'s listing';

  @override
  String get settingsTextSize => 'Text size';

  @override
  String get settingsTextSizeSub =>
      'Only the text grows; panes and icons keep their size';

  @override
  String get settingsTextSizeSystem => 'System';

  @override
  String get desktopPersonaOverview => 'Overview';

  @override
  String get desktopPersonaSaved => 'Saved';

  @override
  String get desktopApprovalsEmpty => 'No approval open';

  @override
  String get desktopApprovalsEmptySub => 'Pick one from the list';

  @override
  String get desktopApprovalWaitingWord => 'Waiting';

  @override
  String get desktopApprovalLateWord => 'Late';

  @override
  String desktopApprovalUntil(String time) {
    return 'approvable until $time';
  }

  @override
  String get desktopApprovalWhy => 'Why the agent asks';

  @override
  String get desktopApprovalGone =>
      'This approval is not stored on this device any more.';

  @override
  String get desktopDockToBottom => 'Move to the dock (Ctrl+`)';

  @override
  String get desktopDockOpenInFull => 'Open in the Terminal area';

  @override
  String get desktopDockClose => 'Close the dock (Ctrl+`)';

  @override
  String get desktopDockNotReady =>
      'The terminal is set up in the Terminal area.';

  @override
  String get desktopDockOpenTerminal => 'Open Terminal';

  @override
  String get desktopFilesRoot => 'File system';

  @override
  String get desktopFileInfo => 'Info';

  @override
  String get desktopFileModified => 'Modified';

  @override
  String get desktopFileNoPreview => 'No preview for this kind of file.';

  @override
  String get desktopFileOpenWhole => 'Open the whole file';

  @override
  String desktopFilePreviewFailed(String reason) {
    return 'Couldn\'t load the preview: $reason';
  }

  @override
  String get desktopFileItems => 'Contents';

  @override
  String get desktopFilePermissions => 'Permissions';

  @override
  String get desktopFileOwner => 'Owner';

  @override
  String get desktopFileWhere => 'Where';

  @override
  String get desktopFilePath => 'Path';

  @override
  String get desktopFileLink => 'Link to';

  @override
  String get desktopFileFilesystem => 'File system';

  @override
  String desktopFileFolders(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count folders',
      one: '1 folder',
    );
    return '$_temp0';
  }

  @override
  String desktopFilesDropTo(String folder) {
    return 'Drop to upload to $folder';
  }

  @override
  String desktopFilesDropSkipped(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count folders were left out: only files are uploaded.',
      one: 'A folder was left out: only files are uploaded.',
    );
    return '$_temp0';
  }

  @override
  String desktopFileFiles(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count files',
      one: '1 file',
    );
    return '$_temp0';
  }

  @override
  String get navInbox => 'Inbox';

  @override
  String inboxOpen(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count open',
      one: '1 open',
    );
    return '$_temp0';
  }

  @override
  String get inboxKindApproval => 'Approval';

  @override
  String get inboxKindLateApproval => 'Late approval';

  @override
  String get inboxKindWatchHit => 'Watch hit';

  @override
  String get inboxKindFeedFailing => 'Feed failing';

  @override
  String get inboxKindSwitchFailed => 'Model switch failed';

  @override
  String get inboxKindScheduleFailed => 'Schedule failed';

  @override
  String get inboxDone => 'Done';

  @override
  String get inboxCleared => 'Cleared';

  @override
  String inboxDoneFailed(String reason) {
    return 'Couldn\'t clear it: $reason';
  }

  @override
  String inboxUndoFailed(String reason) {
    return 'Couldn\'t bring it back: $reason';
  }

  @override
  String inboxLoadFailed(String reason) {
    return 'Couldn\'t load the Inbox: $reason';
  }

  @override
  String get inboxDoneToday => 'Done today';

  @override
  String inboxDoneCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count done today',
      one: '1 done today',
    );
    return '$_temp0';
  }

  @override
  String inboxClearedAt(String time) {
    return 'Cleared $time';
  }

  @override
  String get inboxEmptyTitle => 'Nothing needs you';

  @override
  String get inboxEmptySub =>
      'Approvals, watch hits, must-reads and what failed show here';

  @override
  String inboxEmptyDone(String time, String done) {
    return 'The last item was cleared at $time · $done';
  }

  @override
  String inboxLastCleared(String time) {
    return 'Last item cleared at $time';
  }

  @override
  String get desktopInboxEmpty => 'No item open';

  @override
  String get desktopInboxEmptySub => 'Pick one from the list';

  @override
  String inboxHeader(int index, int count) {
    return 'Inbox · $index of $count';
  }

  @override
  String get inboxHeaderDone => 'Inbox · done today';

  @override
  String get inboxPrevious => 'Previous (K)';

  @override
  String get inboxNext => 'Next (J)';

  @override
  String get inboxGone => 'This item is not in the Inbox any more.';

  @override
  String get inboxHintMove => 'move';

  @override
  String get inboxHintOpen => 'open';

  @override
  String get inboxHintDone => 'done';

  @override
  String get inboxHintUndo => 'undo';

  @override
  String get inboxOpenWatch => 'Open watch';

  @override
  String get inboxOpenInNews => 'Open in News';

  @override
  String get inboxOpenFeed => 'Open the feed';

  @override
  String get inboxOpenSystem => 'Open System';

  @override
  String get inboxOpenSchedule => 'Open the schedule';

  @override
  String get inboxWatchTab => 'Watch';

  @override
  String inboxSwitchBack(String model) {
    return 'back on $model';
  }

  @override
  String get inboxSwitchDown => 'llama-server is down';

  @override
  String get inboxScheduleMissed => 'missed its time';

  @override
  String get inboxScheduleFailed => 'the last run failed';

  @override
  String get inboxScheduleMissedBody =>
      'Its time passed without a run: the desktop was off or the server was not running.';

  @override
  String get inboxScheduleFailedBody => 'Its last run failed.';

  @override
  String get inboxFactAddress => 'Address';

  @override
  String get inboxFactLastWorked => 'Last worked';

  @override
  String get inboxFactReason => 'Reason';

  @override
  String get inboxFactWhen => 'When';

  @override
  String get inboxFactAskedBy => 'Asked by';

  @override
  String get inboxFactNextRun => 'Next run';

  @override
  String get shortcutsDoneOrArchive => 'Done (Inbox) · archive the open chat';

  @override
  String get shortcutsUndoDone => 'Undo Done / the archive';

  @override
  String get inboxLeaves => 'leaves the list';

  @override
  String inboxBlockMore(int count) {
    return '+ $count more';
  }

  @override
  String inboxBlockAbove(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'The $count approvals are in the card above',
      one: 'The approval is in the card above',
    );
    return '$_temp0';
  }

  @override
  String inboxBlockMoreAbove(int more, int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '+ $more more · the $count approvals are in the card above',
      one: '+ $more more · the approval is in the card above',
    );
    return '$_temp0';
  }

  @override
  String inboxBlockEmptyCleared(String time) {
    return 'Nothing needs you · last cleared $time';
  }

  @override
  String get inboxBlockSwitch => 'Model switch';

  @override
  String get inboxBlockSchedule => 'Schedule';

  @override
  String get schedulesMissed => 'Missed its last time';

  @override
  String get schedulesMissedWhy =>
      'Missed its last time: the desktop was off or the server was not running.';

  @override
  String get notifyChannelTerminal => 'Terminal';

  @override
  String get notifyChannelTerminalDesc =>
      'Commands that finished in the desktop\'s terminals';

  @override
  String notifyTerminalDone(String time) {
    return '✓ Finished in $time';
  }

  @override
  String notifyTerminalFailed(int code, String time) {
    return '✗ Exit $code after $time';
  }

  @override
  String get settingsNotifyTerminal => 'Finished commands';

  @override
  String settingsNotifyTerminalSub(String after) {
    return 'When a command in a terminal of the desktop ends after $after or more';
  }

  @override
  String get settingsJobsNotifyAfter => 'Notify after';

  @override
  String settingsJobsNotifyAfterSub(String after) {
    return '$after: shorter commands end without a notification';
  }

  @override
  String get settingsJobsCommand => 'Command in the notification';

  @override
  String get settingsJobsCommandSub =>
      'Off: only that a command ended, where and how';

  @override
  String get settingsJobsShowAfter => 'On the Dashboard after';

  @override
  String settingsJobsShowAfterSub(String after) {
    return '$after: a running command is listed once it ran this long';
  }

  @override
  String get jobsTitle => 'Running';

  @override
  String jobsRunning(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n commands',
      one: '1 command',
    );
    return '$_temp0';
  }

  @override
  String jobsMore(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: 'and $n more',
      one: 'and 1 more',
    );
    return '$_temp0';
  }

  @override
  String get jobsNoCommand => 'A command (its text stayed on the desktop)';

  @override
  String jobsCount(String done, String total) {
    return '$done / $total';
  }

  @override
  String jobsLeft(String time) {
    return 'about $time left';
  }

  @override
  String get moreMachine => 'Machine';

  @override
  String get moreMachineSub => 'Services, disks, errors';

  @override
  String get machineServices => 'Services';

  @override
  String get machineDisks => 'Disks';

  @override
  String get machineErrors => 'Errors';

  @override
  String get machineErrors24h => 'Errors (24 h)';

  @override
  String get machineStateOk => 'ok';

  @override
  String get machineStateWarn => 'warning';

  @override
  String get machineStateAlert => 'alert';

  @override
  String get machineStateUnknown => 'unknown';

  @override
  String machineLoadFailed(String reason) {
    return 'Couldn\'t load the machine\'s state: $reason';
  }

  @override
  String machineUnitsRunning(int running, int total) {
    return '$running of $total running';
  }

  @override
  String machineUnitsFailed(int n) {
    return '$n failed';
  }

  @override
  String get machineNotAvailable => 'not available';

  @override
  String machineUsedPct(String pct) {
    return '$pct % used';
  }

  @override
  String machineUnusedAttention(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n unused disks need attention',
      one: '1 unused disk needs attention',
    );
    return '$_temp0';
  }

  @override
  String get machineUnusedDisks => 'Unused disks';

  @override
  String machineNeedAttention(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n need attention',
      one: '1 needs attention',
    );
    return '$_temp0';
  }

  @override
  String get machineOpenTimeline => 'Open the Timeline';

  @override
  String machineSmartRead(String time) {
    return 'SMART read $time';
  }

  @override
  String get machineScopeSystem => 'System';

  @override
  String get machineScopeOperator => 'Desktop user';

  @override
  String get machineScopeAgent => 'Agent';

  @override
  String machineScopeNoAnswer(String reason) {
    return 'No answer: $reason';
  }

  @override
  String get machineHelperUnavailable =>
      'The desktop\'s helper does not answer';

  @override
  String get machineHelperOld => 'The desktop\'s helper is too old for this';

  @override
  String get machineNoUnits => 'No watched units';

  @override
  String get machineFailedWord => 'failed';

  @override
  String machineRestarts(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n restarts',
      one: '1 restart',
    );
    return '$_temp0';
  }

  @override
  String get machineFilesystems => 'File systems';

  @override
  String get machineDrives => 'Drives';

  @override
  String machineFsUsed(String used, String size) {
    return '$used of $size';
  }

  @override
  String machineFsFree(String free) {
    return '$free free';
  }

  @override
  String machineFsAlso(String mounts) {
    return 'also $mounts';
  }

  @override
  String get machineBtrfsData => 'Data';

  @override
  String get machineBtrfsMetadata => 'Metadata';

  @override
  String get machineBtrfsUnallocated => 'Unallocated';

  @override
  String get machineBtrfsErrors => 'Error counters';

  @override
  String get machineDiskInUse => 'in use';

  @override
  String get machineDiskUnused => 'not mounted';

  @override
  String get machineDiskAsleep => 'asleep';

  @override
  String get machineReasonDead => 'The kernel gave up on it';

  @override
  String get machineReasonSmartFailed => 'SMART check failed';

  @override
  String get machineReasonCriticalWarning => 'Critical warning';

  @override
  String get machineReasonSpareLow => 'Spare blocks below the threshold';

  @override
  String get machineReasonWornOut => 'Worn out';

  @override
  String get machineReasonPending => 'Pending sectors';

  @override
  String get machineReasonUncorrectable => 'Uncorrectable sectors';

  @override
  String get machineReasonReallocated => 'Reallocated sectors';

  @override
  String get machineReasonReadErrors => 'Read errors';

  @override
  String get machineReasonWearHigh => 'Wear above 90 %';

  @override
  String get machineReasonHot => 'Hot';

  @override
  String get machineReasonUnreadable => 'SMART could not be read';

  @override
  String get machineReasonNoSmart => 'No SMART data';

  @override
  String get machineReasonSpaceLow => 'Nearly full';

  @override
  String get machineReasonSpaceCritical => 'Almost no space left';

  @override
  String get machineReasonBtrfsErrors => 'btrfs error counters above zero';

  @override
  String get machineReasonMetadataLow => 'Metadata nearly full';

  @override
  String get machineSmartModel => 'Model';

  @override
  String get machineSmartFirmware => 'Firmware';

  @override
  String get machineSmartSize => 'Size';

  @override
  String get machineSmartTemp => 'Temperature';

  @override
  String get machineSmartCheck => 'SMART check';

  @override
  String get machineSmartPassed => 'passed';

  @override
  String get machineSmartPowerOn => 'Power-on time';

  @override
  String get machineSmartCycles => 'Power cycles';

  @override
  String get machineSmartWear => 'Wear';

  @override
  String get machineSmartSpare => 'Spare';

  @override
  String get machineSmartMediaErrors => 'Media errors';

  @override
  String get machineSmartErrorLog => 'Error log entries';

  @override
  String get machineSmartUnsafe => 'Unsafe shutdowns';

  @override
  String get machineSmartReallocated => 'Reallocated sectors';

  @override
  String get machineSmartPending => 'Pending sectors';

  @override
  String get machineSmartOffline => 'Offline uncorrectable';

  @override
  String get machineSmartReported => 'Reported uncorrectable';

  @override
  String get machineSmartCrc => 'CRC errors';

  @override
  String machineSmartRpm(int rpm) {
    return '$rpm rpm';
  }

  @override
  String machineErrorsSummary(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n entries in the last 24 hours',
      one: '1 entry in the last 24 hours',
      zero: 'No errors in the last 24 hours',
    );
    return '$_temp0';
  }

  @override
  String get machineErrorsTruncated =>
      'The day had more than could be read; the newest are counted';

  @override
  String machineErrorsLoadFailed(String reason) {
    return 'Couldn\'t load the errors: $reason';
  }

  @override
  String machineErrorTimes(int n) {
    return '$n ×';
  }

  @override
  String get machineLastMessage => 'Last message';

  @override
  String get machineOpenLog => 'Open log';

  @override
  String get machineLogWatchedOnly =>
      'The log opens for watched and failed units only.';

  @override
  String get machineLogEmpty => 'No lines';

  @override
  String machineLogFailed(String reason) {
    return 'Couldn\'t load the log: $reason';
  }

  @override
  String get timelineTitle => 'Timeline';

  @override
  String get moreTimelineSub => 'What happened on the machine';

  @override
  String get timelineEmpty => 'Nothing has happened yet';

  @override
  String get timelineEmptyFiltered => 'Nothing of this kind yet';

  @override
  String timelineLoadFailed(String reason) {
    return 'Couldn\'t load the timeline: $reason';
  }

  @override
  String get timelineFilterAll => 'All';

  @override
  String get timelineFilterSystem => 'System';

  @override
  String get timelineFilterLlama => 'Llama';

  @override
  String get timelineFilterRuns => 'Runs';

  @override
  String get timelineFilterPackages => 'Packages';

  @override
  String get timelineFilterIncidents => 'Incidents';

  @override
  String get timelineFilterAlerts => 'Alerts';

  @override
  String timelineFilterLabel(String kind) {
    return 'Show: $kind';
  }

  @override
  String get timelineToday => 'Today';

  @override
  String get timelineYesterday => 'Yesterday';

  @override
  String get timelineLoadOlder => 'Show older';

  @override
  String timelinePackagesFailed(String reason) {
    return 'Couldn\'t load the packages: $reason';
  }

  @override
  String get timelinePackagesNone => 'No package is named';

  @override
  String get timelinePackagesTruncated => 'Not every package is named.';

  @override
  String timelineWarnings(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n warnings',
      one: '1 warning',
    );
    return '$_temp0';
  }

  @override
  String timelinePacnew(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n .pacnew files',
      one: '1 .pacnew file',
    );
    return '$_temp0';
  }

  @override
  String get alertsTitle => 'Alerts';

  @override
  String alertsOpen(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n open',
      one: '1 open',
    );
    return '$_temp0';
  }

  @override
  String alertsMore(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: 'and $n more',
      one: 'and 1 more',
    );
    return '$_temp0';
  }

  @override
  String get alertSeverityWarn => 'warning';

  @override
  String get alertSeverityAlert => 'alert';

  @override
  String get alertAck => 'Acknowledge';

  @override
  String alertAckFailed(String error) {
    return 'Couldn\'t acknowledge: $error';
  }

  @override
  String get notifyAlertEscalated => 'Now an alert';

  @override
  String get notifyChannelAlerts => 'Alerts';

  @override
  String get notifyChannelAlertsDesc =>
      'Something wrong on the desktop: a full disk, a service that is down, a hot GPU';

  @override
  String get settingsNotifyAlerts => 'Alerts';

  @override
  String get settingsNotifyAlertsSub =>
      'When something on the desktop goes wrong, and again when it gets worse';

  @override
  String get machineAlertsTitle => 'Active alerts';

  @override
  String alertAckedBy(String device, String time) {
    return 'acknowledged by $device · $time';
  }

  @override
  String alertAcked(String time) {
    return 'acknowledged · $time';
  }

  @override
  String briefActiveAlerts(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n active alerts',
      one: '1 active alert',
    );
    return '$_temp0';
  }

  @override
  String briefAlertsMore(int n) {
    return '+$n';
  }

  @override
  String desktopStatusAlerts(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n alerts',
      one: '1 alert',
    );
    return '$_temp0';
  }

  @override
  String get quickTitle => 'Ask Delve';

  @override
  String get quickHint => 'Ask the agent';

  @override
  String get quickContinue => 'Continue in Delve';

  @override
  String get quickKeys =>
      'Enter sends · Shift+Enter new line · Esc closes · Ctrl+O continues in Delve';

  @override
  String get quickStop => 'Stop';

  @override
  String get quickConnecting => 'connecting…';

  @override
  String get quickNotPaired =>
      'This computer is not paired yet - open Delve and pair it first.';

  @override
  String get quickServerTooOld =>
      'The server is too old for this app - update it, then open Delve.';

  @override
  String get quickRegion => 'Region of the screen';

  @override
  String get quickRegionFailed =>
      'Could not cut out a region - slurp and grim are needed';

  @override
  String get assistTitle => 'Delve assistant';

  @override
  String get assistHint => 'Ask the agent…';

  @override
  String get assistFollowUpHint => 'Ask a follow-up…';

  @override
  String get assistContinue => 'Continue in Delve';

  @override
  String get assistAdd => 'Attach';

  @override
  String get assistThinking => 'Thinking';

  @override
  String get assistVoice => 'Speak';

  @override
  String get assistSend => 'Send';

  @override
  String get assistStop => 'Stop the run';

  @override
  String get assistListening => 'Listening…';

  @override
  String get assistTranscribing => 'Transcribing…';

  @override
  String get assistVoiceStop => 'Stop listening';

  @override
  String get assistSending => 'Sending…';

  @override
  String get assistUndo => 'Undo';

  @override
  String get assistEditSpoken => 'Edit what you said';

  @override
  String get assistVoiceServerOld =>
      'Voice needs a newer server - update it, then try again.';

  @override
  String get assistVoiceNothing =>
      'Didn\'t catch that - tap the microphone and try again.';

  @override
  String get assistVoiceUnavailable =>
      'Speech recognition isn\'t running on the computer.';

  @override
  String get assistVoiceFailed => 'Couldn\'t recognise that.';

  @override
  String get assistVoiceBadAudio =>
      'The computer couldn\'t take that recording - try again.';

  @override
  String get assistVoiceUnreachable =>
      'Couldn\'t reach the server with the recording.';

  @override
  String get assistVoiceRetry => 'Retry';

  @override
  String get assistMicDenied =>
      'Delve needs the microphone to hear you - allow it when asked.';

  @override
  String get assistMicBlocked =>
      'The microphone is off for Delve in the phone\'s settings.';

  @override
  String get assistMicSettings => 'Open settings';

  @override
  String get assistMicBusy => 'The microphone is in use by another app.';

  @override
  String get assistReadAloud => 'Read aloud';

  @override
  String get assistStopReading => 'Stop reading';

  @override
  String get assistReadNoVoice =>
      'Can\'t read aloud - the computer\'s voice is off and the phone has no Hungarian voice.';

  @override
  String assistAttachments(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count attachments',
      one: '1 attachment',
    );
    return '$_temp0';
  }

  @override
  String get assistQueuedStopped =>
      'llama-server is stopped - the question waits until it runs.';

  @override
  String get assistQueuedLoading =>
      'The model is loading - the question waits.';

  @override
  String get assistStartLlama => 'Start llama-server';

  @override
  String assistStartFailed(String reason) {
    return 'Couldn\'t start llama-server: $reason';
  }

  @override
  String get assistCancelMessage => 'Cancel message';

  @override
  String get assistNoConnection =>
      'No connection to the server - check Tailscale.';

  @override
  String get assistNotPairedTitle => 'Delve is not paired yet';

  @override
  String get assistNotPairedText =>
      'Pair this phone with your server in the app first; then the assistant answers here.';

  @override
  String get assistOpenToPair => 'Open Delve to pair';

  @override
  String get assistServerTooOldTitle => 'The server is too old';

  @override
  String get assistServerTooOldText =>
      'Update the server, then open Delve once.';

  @override
  String get assistOpenDelve => 'Open Delve';

  @override
  String get assistOfflineHold =>
      'The computer is off – hold Send to save it as a note';

  @override
  String assistNoteSaved(String folder) {
    return 'Saved to $folder';
  }

  @override
  String get assistNoteOpen => 'Open';

  @override
  String get assistNoteFailed => 'The note could not be saved on this phone.';

  @override
  String assistScreenChip(String app) {
    return 'Screen · $app';
  }

  @override
  String get assistScreenThisApp => 'this app';

  @override
  String get assistScreenOff => 'Screen · turned off in Settings';

  @override
  String get assistScreenBlocked => 'Screen · not allowed by this app';

  @override
  String get assistScreenUnreadable => 'Screen · nothing the model can read';

  @override
  String assistScreenTextTag(String label) {
    return '$label · text';
  }

  @override
  String get assistScreenAttach => 'Attach the screen';

  @override
  String get assistScreenRemove => 'Remove the screen';

  @override
  String get assistScreenOptions => 'What goes with the screen';

  @override
  String get assistScreenMenuText => 'Text only';

  @override
  String assistScreenMenuTextSub(int count) {
    return 'Fast · $count characters';
  }

  @override
  String get assistScreenMenuNoText => 'No text on this screen';

  @override
  String get assistScreenMenuShot => 'Text and screenshot';

  @override
  String get assistScreenMenuShotSub => 'The model needs 4-10 s to read it';

  @override
  String get assistScreenMenuNoShot => 'No screenshot of this screen';

  @override
  String get assistScreenFailed =>
      'Couldn\'t attach the screen - tap it to try again.';

  @override
  String assistScreenNoRoom(int max) {
    return 'At most $max attachments go with a question - remove one to add the screen.';
  }

  @override
  String get settingsAssistant => 'Assistant';

  @override
  String get settingsAssistantSub => 'The phone\'s assistant: screen and voice';

  @override
  String get assistantIsDefault => 'Default assistant';

  @override
  String get assistantNotDefault => 'Not the default assistant';

  @override
  String get assistantIsDefaultText =>
      'Holding the power button opens Delve over the app on screen.';

  @override
  String get assistantNotDefaultText =>
      'Choose Delve as the digital assistant app; then holding the power button opens it over the app on screen.';

  @override
  String get assistantOpenSystem => 'Open the system setting';

  @override
  String get assistantUnavailable => 'The assistant is only on the phone.';

  @override
  String get assistantSaveFailed => 'Couldn\'t save the setting.';

  @override
  String get assistantSystemFailed => 'Couldn\'t open the system setting.';

  @override
  String get assistantVoice => 'Voice';

  @override
  String get assistantListen => 'Listen when opened';

  @override
  String get assistantListenSub =>
      'The assistant starts listening as it opens.';

  @override
  String get assistantSendSpoken => 'Send what I said';

  @override
  String get assistantSendSpokenSub => 'After 1 s, with Undo.';

  @override
  String get assistantReadAloud => 'Read answers aloud';

  @override
  String get assistantReadAloudSub =>
      'Only when the question was spoken - the computer\'s voice, or the phone\'s when it can\'t.';

  @override
  String get assistantScreen => 'Screen';

  @override
  String get assistantSeeScreen => 'Let Delve see the screen';

  @override
  String get assistantSeeScreenSub =>
      'Sent only when attached with the Screen chip.';

  @override
  String get assistantWhenAttached => 'When attached, send';

  @override
  String get assistantShotSub =>
      'The text and a picture - the model needs 4-10 s to read it.';

  @override
  String get assistantTextSub =>
      'Fast; pictures, maps and games say little as text.';

  @override
  String get assistantLastOpening => 'Last opening (times)';

  @override
  String get screenContextTitle => 'The phone screen';

  @override
  String get screenContextNoText => 'No text came from this app.';

  @override
  String get screenContextTruncated =>
      'There was more text on the screen than this.';

  @override
  String get screenContextCopy => 'Copy text';

  @override
  String get moreSectionDesktop => 'Desktop';

  @override
  String get moreSectionAgent => 'Agent';

  @override
  String get moreSectionBetween => 'Between devices';

  @override
  String get moreSectionApp => 'App';

  @override
  String moreLineServicesDown(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count services down',
      one: '1 service down',
    );
    return '$_temp0';
  }

  @override
  String get moreLineHermesDegraded => 'Hermes degraded';

  @override
  String moreLineDegrees(String value) {
    return '$value °C';
  }

  @override
  String get moreLineUnitsOk => 'All units ok';

  @override
  String moreLineFailedUnits(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count failed units',
      one: '1 failed unit',
    );
    return '$_temp0';
  }

  @override
  String moreLineDisk(String pct) {
    return 'disk $pct %';
  }

  @override
  String moreLineTimeline(String time, String what) {
    return 'last $time · $what';
  }

  @override
  String moreLineTokens(String tokens) {
    return '$tokens tok';
  }

  @override
  String moreLineActive(int count) {
    return '$count active';
  }

  @override
  String moreLineNext(String time) {
    return 'next $time';
  }

  @override
  String moreLineFailed(int count) {
    return '$count failed';
  }

  @override
  String moreLineNewHits(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count new hits',
      one: '1 new hit',
    );
    return '$_temp0';
  }

  @override
  String moreLineErrors(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count errors',
      one: '1 error',
    );
    return '$_temp0';
  }

  @override
  String moreLineToday(int count) {
    return '$count today';
  }

  @override
  String moreLineUnread(int count) {
    return '$count unread';
  }

  @override
  String moreLineSections(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count sections',
      one: '1 section',
    );
    return '$_temp0';
  }

  @override
  String moreLineTopics(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count topics',
      one: '1 topic',
    );
    return '$_temp0';
  }

  @override
  String moreLineSentAt(String time) {
    return 'to the desktop · $time';
  }

  @override
  String moreLineFetchedAt(String time) {
    return 'from the desktop · $time';
  }

  @override
  String moreLineMirrorOn(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'On · $count apps',
      one: 'On · 1 app',
    );
    return '$_temp0';
  }

  @override
  String get moreLineMirrorOff => 'Off';

  @override
  String moreLineServer(String version) {
    return 'server $version';
  }

  @override
  String get moreLineUnreachable => 'Server unreachable';

  @override
  String get settingsHaptics => 'Haptics';

  @override
  String settingsHapticsSub(String level) {
    return '$level · how the phone answers your touch';
  }

  @override
  String get hapticsLevelFull => 'Full';

  @override
  String get hapticsLevelSubtle => 'Subtle';

  @override
  String get hapticsLevelOff => 'Off';

  @override
  String get hapticsLevelHint =>
      'Subtle plays every buzz at 60 % and leaves out the teeth of a drag. The phone\'s Touch feedback setting applies too.';

  @override
  String get hapticsLevelHintIos =>
      'Subtle plays every buzz at 60 % and leaves out the teeth of a drag.';

  @override
  String get hapticsSectionLevel => 'Strength';

  @override
  String get hapticsSectionDevice => 'This phone';

  @override
  String get hapticsSectionRecipes => 'Recipes';

  @override
  String get hapticsSectionMeasure => 'Measurements';

  @override
  String get hapticsDeviceUnknown =>
      'The phone does not say what its vibrator can do.';

  @override
  String get hapticsPlay => 'Play';

  @override
  String get hapticsReset => 'Reset';

  @override
  String get hapticsStrength => 'strength';

  @override
  String get hapticsPause => 'pause before';

  @override
  String get hapticsGesture => 'gesture';

  @override
  String get hapticsLatency => 'Tap latency';

  @override
  String get hapticsLatencyHint =>
      'Tap the pad a few times: each tap plays segment. Does the buzz land with your finger?';

  @override
  String get hapticsFrames => 'Frame meter';

  @override
  String get hapticsFramesHint =>
      'Start it, use the app for up to a minute (swipe a chat, switch tabs, scroll a long chat), then come back and stop it.';

  @override
  String get hapticsFramesStart => 'Start';

  @override
  String get hapticsFramesStop => 'Stop';

  @override
  String hapticsFramesRecording(int frames) {
    return 'Recording · $frames frames';
  }

  @override
  String get hapticsKeyboard => 'Keyboard';

  @override
  String get hapticsKeyboardHint =>
      'Tap the field, wait, then close the keyboard: does the app\'s bottom move with it frame by frame?';

  @override
  String get hapticsKeyboardField => 'Tap here';

  @override
  String get hapticsCopyReport => 'Copy report';

  @override
  String refreshNew(int count) {
    return '$count new';
  }

  @override
  String get refreshUpToDate => 'up to date';

  @override
  String refreshStillChecking(int seconds) {
    return 'still checking · $seconds s';
  }

  @override
  String get refreshFailed => 'couldn\'t check';

  @override
  String chatNewBelow(int count) {
    return '$count new';
  }

  @override
  String get moreActions => 'Actions';

  @override
  String get moreActionsSub => 'Restart, check, clean, reboot';

  @override
  String get actionsTitle => 'Actions';

  @override
  String actionsLoadFailed(String reason) {
    return 'Couldn\'t load the actions: $reason';
  }

  @override
  String get actionsSectionAgent => 'Agent';

  @override
  String get actionsSectionMachine => 'Computer';

  @override
  String get actionsSectionPower => 'Power';

  @override
  String get actionHermesRestart => 'Restart Hermes';

  @override
  String get actionHermesRestartSub => 'The agent\'s gateway starts again';

  @override
  String get actionUpdatesCheck => 'Check for updates';

  @override
  String get actionUpdatesCheckSub =>
      'The update check runs now; its card comes as usual';

  @override
  String get actionWaterLevel => 'Read the water level';

  @override
  String get actionWaterLevelSub => 'The water level is read now';

  @override
  String get actionSmartRefresh => 'Check the disks';

  @override
  String get actionSmartRefreshSub =>
      'Every disk\'s SMART is read now, not at the next turn';

  @override
  String get actionPacmanCache => 'Clean the package cache';

  @override
  String get actionPacmanCacheSub =>
      'Old packages leave pacman\'s cache; the newest two of each stay';

  @override
  String get actionReboot => 'Reboot the computer';

  @override
  String get actionRebootSub =>
      'It restarts 10 s later; a report comes when it is back';

  @override
  String get actionRunning => 'Running…';

  @override
  String actionLastDone(String time) {
    return '$time · done';
  }

  @override
  String actionLastStarted(String time) {
    return '$time · started';
  }

  @override
  String actionLastFailed(String time) {
    return '$time · failed';
  }

  @override
  String actionLastCache(String time, String size) {
    return '$time · $size freed';
  }

  @override
  String get actionRun => 'Run';

  @override
  String get actionEndsRun => 'A run is in progress: it ends.';

  @override
  String actionQueuedWait(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count queued runs wait until it is back.',
      one: '1 queued run waits until it is back.',
    );
    return '$_temp0';
  }

  @override
  String get actionCacheChecking => 'Looking at the cache…';

  @override
  String actionCachePreview(int count, String size) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count packages · $size to free',
      one: '1 package · $size to free',
    );
    return '$_temp0';
  }

  @override
  String get actionCacheNothing =>
      'Nothing to remove: only the newest two of each package are there.';

  @override
  String get actionCacheUnknown => 'The computer could not say what would go.';

  @override
  String get actionBusy => 'pacman is running – try again when it is done.';

  @override
  String get actionRebootTitle => 'Reboot the computer?';

  @override
  String get actionRebootStops => 'This stops:';

  @override
  String actionRebootRuns(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count runs in progress',
      one: 'the run in progress',
    );
    return '$_temp0';
  }

  @override
  String actionRebootQueued(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count queued runs wait',
      one: '1 queued run waits',
    );
    return '$_temp0';
  }

  @override
  String actionRebootJobs(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count commands running in terminals',
      one: '1 command running in a terminal',
    );
    return '$_temp0';
  }

  @override
  String get actionRebootTerminal => 'the terminal\'s tmux sessions';

  @override
  String get actionRebootNoWake =>
      'If it does not come back, it cannot be woken from here.';

  @override
  String get actionRebootHold => 'Hold to reboot';

  @override
  String get actionRebootHolding => 'Keep holding…';

  @override
  String get actionDoneHermes => 'Hermes restarted';

  @override
  String get actionDoneUpdates => 'Update check started';

  @override
  String get actionDoneWater => 'Water level check started';

  @override
  String get actionDoneSmart => 'Disk check started';

  @override
  String actionDoneCache(int count, String size) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count packages removed · $size freed',
      one: '1 package removed · $size freed',
      zero: 'Nothing to remove',
    );
    return '$_temp0';
  }

  @override
  String actionDoneReboot(int seconds) {
    return 'Rebooting in $seconds s – a report comes when it is back';
  }

  @override
  String get actionDoneRebootAlready => 'A reboot is already on its way';

  @override
  String actionFailed(String name, String reason) {
    return '$name failed: $reason';
  }

  @override
  String get actionRunStarted =>
      'A run started meanwhile – open it again to decide.';

  @override
  String get actionInProgress => 'It is already running.';

  @override
  String get actionJobMissing => 'The agent has no such cron job.';

  @override
  String actionNotInstalled(String reason) {
    return 'Not set up on the computer: $reason';
  }

  @override
  String moreLineAction(String time, String what) {
    return '$time · $what';
  }

  @override
  String get moreLineActionHermes => 'Hermes restarted';

  @override
  String get moreLineActionUpdates => 'updates checked';

  @override
  String get moreLineActionWater => 'water level read';

  @override
  String get moreLineActionSmart => 'disks checked';

  @override
  String get moreLineActionCache => 'cache cleaned';

  @override
  String get moreLineActionReboot => 'rebooted';

  @override
  String moreLineActionFailed(String what) {
    return '$what failed';
  }

  @override
  String moreLineMust(int count) {
    return '$count must-read';
  }

  @override
  String get systemCpu => 'CPU';

  @override
  String get wakeDown => 'The computer doesn\'t answer.';

  @override
  String get wakeAction => 'Wake';

  @override
  String get wakeSending => 'Waking the computer…';

  @override
  String wakeSent(String time) {
    return 'Wake-up sent at $time – the computer is starting, give it a minute or two.';
  }

  @override
  String get wakeAgain => 'Again';

  @override
  String get wakeUnreachable =>
      'The waking device doesn\'t answer either – check Tailscale on the phone.';

  @override
  String get wakeRefused =>
      'The waking device refused the key – it was set up again; connect to the computer once to refresh it.';

  @override
  String get wakeFailed => 'The waking device could not send the wake-up.';

  @override
  String get wakeRetry => 'Retry';

  @override
  String get actionPowerOff => 'Power off the computer';

  @override
  String get actionPowerOffSub => 'It powers off 10 s later';

  @override
  String get actionPowerOffTitle => 'Power off the computer?';

  @override
  String get actionPowerOffWake => 'It can be turned on again from More.';

  @override
  String get actionPowerOffNoWake => 'It cannot be turned on again from here.';

  @override
  String get actionPowerOffHold => 'Hold to power off';

  @override
  String actionDonePowerOff(int seconds) {
    return 'Powering off in $seconds s';
  }

  @override
  String get actionDonePowerOffAlready => 'A power-off is already on its way';

  @override
  String actionDonePowerOffWarn(int seconds) {
    return 'Powering off in $seconds s – if Wake was pressed in the last 2 minutes, it may start again';
  }

  @override
  String get actionGoingDown =>
      'A reboot or a power-off is already on its way.';

  @override
  String get actionRebootWake => 'If it does not come back, Wake can start it.';

  @override
  String get moreLineActionPowerOff => 'powered off';

  @override
  String get powerTitle => 'Computer';

  @override
  String get powerOn => 'On';

  @override
  String get powerOnJustNow => 'On · just now';

  @override
  String powerOnFor(String uptime) {
    return 'On · $uptime';
  }

  @override
  String powerUptimeMinutes(int minutes) {
    return '$minutes min';
  }

  @override
  String powerUptimeHours(int hours, int minutes) {
    return '$hours h $minutes min';
  }

  @override
  String powerUptimeWholeHours(int hours) {
    return '$hours h';
  }

  @override
  String powerUptimeDays(int days, int hours) {
    return '$days d $hours h';
  }

  @override
  String powerUptimeWholeDays(int days) {
    return '$days d';
  }

  @override
  String powerStarting(String time) {
    return 'Starting… $time';
  }

  @override
  String get powerNotAnswering => 'On · Delve isn\'t answering ›';

  @override
  String get powerShuttingDown => 'Shutting down…';

  @override
  String powerShuttingDownIn(int seconds) {
    return 'Shutting down… $seconds s';
  }

  @override
  String powerOffSince(String time) {
    return 'Off since $time';
  }

  @override
  String get powerOff => 'Off';

  @override
  String get powerNoAnswer => 'Doesn\'t answer';

  @override
  String get powerCantReach => 'Can\'t reach home ↻';

  @override
  String get powerChecking => 'Checking…';

  @override
  String get powerHolding => 'Keep holding…';

  @override
  String get powerOnButton => 'On';

  @override
  String get powerOffButton => 'Off';

  @override
  String get powerOnHint => 'Turn the computer on';

  @override
  String get powerOffHint => 'Hold to turn the computer off';

  @override
  String powerEnds(String what) {
    return 'Ends $what';
  }

  @override
  String powerEndsRuns(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count runs',
      one: '1 run',
    );
    return '$_temp0';
  }

  @override
  String powerEndsJobs(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count terminal commands',
      one: '1 terminal command',
    );
    return '$_temp0';
  }

  @override
  String get powerPiWarning =>
      'If Wake was pressed in the last 2 minutes, the computer may start again.';

  @override
  String get powerTileOn => 'On';

  @override
  String get powerTileOff => 'Off';

  @override
  String powerTileAgain(int seconds) {
    return 'Again · $seconds';
  }

  @override
  String get powerTileStopsRun => 'Stops a run';

  @override
  String get powerTileShuttingDown => 'Shutting down';

  @override
  String get powerTileNoAnswer => 'No answer';

  @override
  String get powerTileCheck => 'Check';

  @override
  String get powerTileChecking => 'Checking…';

  @override
  String get powerTileWakeFailed => 'Wake failed';

  @override
  String get powerTileDescOff => 'Computer is off. Turn on.';

  @override
  String get powerTileDescStarting => 'Computer is starting. Tap to check.';

  @override
  String get powerTileDescOn => 'Computer is on. Turn off.';

  @override
  String get powerTileDescArmed => 'Turn-off armed. Tap again to power off.';

  @override
  String get powerTileDescArmedRun =>
      'Turn-off armed, a run is active. Tap again to power off and stop it.';

  @override
  String get powerTileDescShuttingDown =>
      'Computer is shutting down. Tap to check.';

  @override
  String get powerTileDescNoAnswer =>
      'Delve isn\'t answering. Open the connection log.';

  @override
  String get powerTileDescUnknown => 'Can\'t reach home. Tap to check again.';

  @override
  String get powerTileDescChecking => 'Checking the computer.';

  @override
  String get powerTileDescWakeFailed => 'Wake failed. Open Delve.';

  @override
  String get notesTitle => 'Notes';

  @override
  String get moreNotesSub => 'Text and checklists, on the phone first';

  @override
  String moreLineOpenTasks(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count open tasks',
      one: '1 open task',
    );
    return '$_temp0';
  }

  @override
  String get notesSearchHint => 'Search notes';

  @override
  String get notesSearchClose => 'Close search';

  @override
  String get notesAll => 'All';

  @override
  String get notesAllLabel => 'All notes';

  @override
  String notesChipLabel(String folder) {
    return 'Folder $folder';
  }

  @override
  String get notesPinned => 'Pinned';

  @override
  String get notesOthers => 'Others';

  @override
  String get notesDropToPin => 'Drop here to pin';

  @override
  String get notesDropToUnpin => 'Drop here to unpin';

  @override
  String notesDragToFolder(String folder) {
    return '→ $folder';
  }

  @override
  String get notesNew => 'New note';

  @override
  String get notesCardEmpty => 'Empty note';

  @override
  String notesCardMore(int count) {
    return '$count more';
  }

  @override
  String notesCardChecked(int count) {
    return '$count checked';
  }

  @override
  String notesAgentMark(String time) {
    return 'Delve · $time';
  }

  @override
  String notesFoundIn(int count, String folder) {
    return '$count in $folder';
  }

  @override
  String get notesAllFolders => 'All folders';

  @override
  String get notesNoResults => 'Nothing matches';

  @override
  String notesNoResultsIn(String folder) {
    return 'Nothing in $folder matches';
  }

  @override
  String notesNoResultsBody(String query) {
    return '‘$query’ is not in any note.';
  }

  @override
  String notesNoResultsBodyIn(String query) {
    return '‘$query’ is not in any note of this folder.';
  }

  @override
  String get notesSearchAll => 'Search all folders';

  @override
  String get notesEmptyTitle => 'No notes yet';

  @override
  String get notesEmptyBody =>
      'Notes live on this phone and sync with the computer. Tap + to write one, or hold Send in the assistant.';

  @override
  String notesEmptyFolder(String folder) {
    return 'Nothing in $folder';
  }

  @override
  String get notesEmptyFolderNotes => 'Tap + to add the first note.';

  @override
  String get notesEmptyFolderTasks => 'Tap + to add the first task.';

  @override
  String get notesEmptyBodyDesktop =>
      'Notes live on this computer and sync with the phone. Press Ctrl+N to write one, or hold Send in the phone\'s assistant.';

  @override
  String get notesEmptyFolderNotesDesktop =>
      'Press Ctrl+N to add the first note.';

  @override
  String get notesEmptyFolderTasksDesktop =>
      'Press Ctrl+N to add the first task.';

  @override
  String get notesNewFolder => 'New folder';

  @override
  String get notesFolderName => 'Name';

  @override
  String get notesFolderType => 'Type';

  @override
  String get notesKindNotes => 'Notes';

  @override
  String get notesKindNotesBody => 'Ordinary notes';

  @override
  String get notesKindChecklist => 'Checklist';

  @override
  String get notesKindChecklistBody => 'Every note is a task';

  @override
  String get notesCreate => 'Create';

  @override
  String get notesPin => 'Pin';

  @override
  String get notesUnpin => 'Unpin';

  @override
  String get notesTitleHint => 'Title';

  @override
  String get notesBodyHint => 'Note';

  @override
  String notesEdited(String time) {
    return 'Edited $time';
  }

  @override
  String notesEditedSynced(String time) {
    return 'Edited $time · synced';
  }

  @override
  String notesEditedLocal(String time) {
    return 'Edited $time · not synced yet';
  }

  @override
  String get notesMissing => 'This note isn\'t here any more.';

  @override
  String get notesTooLarge => 'This note is too long – 100 KB at most.';

  @override
  String get notesFolders => 'Folders';

  @override
  String get notesTrash => 'Trash';

  @override
  String get notesSelect => 'Select';

  @override
  String notesSelected(int count) {
    return '$count selected';
  }

  @override
  String get notesMove => 'Move';

  @override
  String get notesDelete => 'Delete';

  @override
  String get notesSelectAll => 'Select all';

  @override
  String get notesDuplicate => 'Duplicate';

  @override
  String get notesUndo => 'Undo';

  @override
  String notesMovedTo(String folder) {
    return 'Moved to $folder';
  }

  @override
  String notesTrashed(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count notes moved to Trash',
      one: '1 note moved to Trash',
    );
    return '$_temp0';
  }

  @override
  String notesDuplicated(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count notes duplicated',
      one: '1 note duplicated',
    );
    return '$_temp0';
  }

  @override
  String notesDone(int count) {
    return 'Done · $count';
  }

  @override
  String get notesQuickAddHint => 'Add a task';

  @override
  String get notesTick => 'Done';

  @override
  String get notesUntick => 'Not done';

  @override
  String get notesMoveTo => 'Move to';

  @override
  String get notesCurrent => 'current';

  @override
  String get notesRenameTitle => 'Rename folder';

  @override
  String get notesSave => 'Save';

  @override
  String notesDeleteFolderTitle(String folder) {
    return 'Delete ‘$folder’?';
  }

  @override
  String notesDeleteFolderBody(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Its $count notes are not deleted.',
      one: 'Its note is not deleted.',
      zero: 'It has no notes.',
    );
    return '$_temp0';
  }

  @override
  String notesDeleteFolderMove(int count, String folder) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Move $count notes to $folder',
      one: 'Move 1 note to $folder',
    );
    return '$_temp0';
  }

  @override
  String get notesDeleteFolder => 'Delete folder';

  @override
  String get notesFolderDefault => 'default';

  @override
  String notesFoldersNote(String folder) {
    return 'Drag to reorder: the chips follow this order. ‘$folder’ can be renamed, not deleted.';
  }

  @override
  String get notesRename => 'Rename';

  @override
  String get notesToChecklist => 'Change to Checklist';

  @override
  String get notesToNotes => 'Change to Notes';

  @override
  String get notesTrashEmpty => 'Empty';

  @override
  String get notesTrashLine =>
      'Deleted notes stay here for 30 days. Tap one to restore it or delete it for good.';

  @override
  String get notesTrashNothing => 'The Trash is empty';

  @override
  String notesDaysLeft(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count days left',
      one: '1 day left',
    );
    return '$_temp0';
  }

  @override
  String get notesLastDay => 'Goes today';

  @override
  String get notesRestore => 'Restore';

  @override
  String get notesRestored => 'Note restored';

  @override
  String get notesDeleteForGood => 'Delete for good';

  @override
  String notesDeletedForGood(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count notes deleted for good',
      one: '1 note deleted for good',
    );
    return '$_temp0';
  }

  @override
  String get notesEmptyTrashTitle => 'Empty the Trash?';

  @override
  String notesEmptyTrashBody(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count notes are deleted for good.',
      one: '1 note is deleted for good.',
    );
    return '$_temp0';
  }

  @override
  String get notesItemHint => 'List item';

  @override
  String get notesMoveToMenu => 'Move to…';

  @override
  String notesFolderPill(String folder) {
    return 'Folder $folder, move the note';
  }

  @override
  String notesConflict(String by, String note) {
    return 'This note changed in two places at once. This copy is $by\'s; the other is ‘$note’.';
  }

  @override
  String notesConflictOriginal(String by) {
    return 'This note changed in two places at once. This copy is $by\'s; the other one is the original note.';
  }

  @override
  String get notesBarItem => 'Checklist item';

  @override
  String get notesBarHide => 'Hide the keyboard';

  @override
  String get chatsFilterProjects => 'Projects';

  @override
  String get chatsFilterProjectsLabel => 'Show projects';

  @override
  String get projectsSearch => 'Search projects';

  @override
  String get projectsSearchHint => 'Search names and descriptions';

  @override
  String projectsNoMatch(String query) {
    return 'No projects match “$query”';
  }

  @override
  String projectsLoadFailed(String reason) {
    return 'Couldn\'t load the projects: $reason';
  }

  @override
  String get projectsEmpty => 'No projects yet';

  @override
  String get projectsEmptyBody =>
      'A project keeps chats that belong together, with a shared memory, files and an instruction. Tap + to make the first one.';

  @override
  String get projectsArchivedEmpty => 'No archived projects';

  @override
  String get projectsArchivedEmptyBody =>
      'Archive a project from its page\'s menu. It keeps its chats, memory and files, and can be restored.';

  @override
  String projectsArchivedStrip(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Archived · $count projects',
      one: 'Archived · 1 project',
    );
    return '$_temp0';
  }

  @override
  String projectChats(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count chats',
      one: '1 chat',
      zero: 'No chats',
    );
    return '$_temp0';
  }

  @override
  String projectLive(int count) {
    return '$count live';
  }

  @override
  String projectSuggestions(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count suggestions',
      one: '1 suggestion',
    );
    return '$_temp0';
  }

  @override
  String get projectLocalOnly => 'Local only';

  @override
  String get projectLocalOnlySub => 'No General chat can start here';

  @override
  String get projectNew => 'New project';

  @override
  String get projectName => 'Name';

  @override
  String get projectDescription => 'Description';

  @override
  String get projectDescriptionHint => 'Optional, one line';

  @override
  String get projectTemplate => 'Template';

  @override
  String projectTemplateLabel(String template) {
    return '$template template';
  }

  @override
  String get projectTemplateNone => 'None';

  @override
  String get projectTemplateCoding => 'Coding';

  @override
  String get projectTemplateResearch => 'Research';

  @override
  String get projectTemplateMachine => 'Machine';

  @override
  String get projectTemplateNoneBody =>
      'Chats start as Agent, without an instruction.';

  @override
  String get projectTemplateAgentBody =>
      'Chats start as Agent, with this instruction:';

  @override
  String get projectTemplateGeneralBody =>
      'Chats start as General, with this instruction. It goes to the cloud model too:';

  @override
  String get projectCreate => 'Create';

  @override
  String projectCreateFailed(String reason) {
    return 'Couldn\'t make the project: $reason';
  }

  @override
  String projectNewChat(String project) {
    return 'New chat in $project';
  }

  @override
  String get projectSearch => 'Search in the project';

  @override
  String get projectMenu => 'Project menu';

  @override
  String get projectMenuEdit => 'Edit';

  @override
  String get projectEdit => 'Edit project';

  @override
  String get projectSave => 'Save';

  @override
  String projectSaveFailed(String reason) {
    return 'Couldn\'t save the project: $reason';
  }

  @override
  String get projectArchived => 'Project archived';

  @override
  String projectArchiveFailed(String reason) {
    return 'Couldn\'t archive the project: $reason';
  }

  @override
  String get projectRestored => 'Project restored';

  @override
  String projectRestoreFailed(String reason) {
    return 'Couldn\'t restore the project: $reason';
  }

  @override
  String get projectDelete => 'Delete';

  @override
  String projectDeleteTitle(String project) {
    return 'Delete $project?';
  }

  @override
  String projectDeleteBody(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          'Its memory and files are deleted. Its $count chats stay, without a project. This can\'t be undone.',
      one:
          'Its memory and files are deleted. Its chat stays, without a project. This can\'t be undone.',
      zero: 'Its memory and files are deleted. This can\'t be undone.',
    );
    return '$_temp0';
  }

  @override
  String get projectDeleted => 'Project deleted';

  @override
  String projectDeleteFailed(String reason) {
    return 'Couldn\'t delete the project: $reason';
  }

  @override
  String get projectGone => 'This project is gone';

  @override
  String get projectGoneBody =>
      'It was deleted. Its chats are in Chats, without a project.';

  @override
  String get projectNoChats => 'No chats in this project';

  @override
  String get projectNoChatsBody =>
      'Start the first one with the New chat button.';

  @override
  String get projectContext => 'Project context';

  @override
  String get projectContextUnit => 'tokens';

  @override
  String get projectMemory => 'Memory';

  @override
  String projectEntries(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count entries',
      one: '1 entry',
      zero: 'No entries',
    );
    return '$_temp0';
  }

  @override
  String get projectNoFiles => 'No files';

  @override
  String get projectTimeline => 'Timeline';

  @override
  String get projectTimelineLine => 'What happened in it';

  @override
  String get projectSettings => 'Settings';

  @override
  String get projectInstruction => 'Instruction';

  @override
  String get projectNoInstruction => 'No instruction';

  @override
  String projectFolders(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count folders',
      one: '1 folder',
    );
    return '$_temp0';
  }

  @override
  String get memoryAdd => 'Add';

  @override
  String get memoryAddHint => 'Accepted at once';

  @override
  String get memoryAddTo => 'Add to project memory';

  @override
  String memoryAdded(int no) {
    return 'Added to the memory as #$no';
  }

  @override
  String get memoryAccept => 'Accept';

  @override
  String get memoryAcceptAll => 'Accept all';

  @override
  String get memoryReject => 'Reject';

  @override
  String get memoryEdit => 'Edit';

  @override
  String get memoryFold => 'Fold the suggestions';

  @override
  String get memoryNew => 'New entry';

  @override
  String get memoryEntry => 'Entry';

  @override
  String get memorySuggestion => 'Suggestion';

  @override
  String get memoryText => 'Text';

  @override
  String get memoryKind => 'Kind';

  @override
  String get memoryFact => 'fact';

  @override
  String get memoryDecision => 'decision';

  @override
  String get memoryOpen => 'open';

  @override
  String get memoryPreference => 'preference';

  @override
  String get memoryTodo => 'to do';

  @override
  String get memoryClose => 'close';

  @override
  String get memoryClosed => 'closed';

  @override
  String get memoryFacts => 'Facts';

  @override
  String get memoryDecisions => 'Decisions';

  @override
  String get memoryOpens => 'Open';

  @override
  String get memoryPreferences => 'Preferences';

  @override
  String get memoryTodos => 'To do';

  @override
  String get memoryClosedHead => 'Closed';

  @override
  String get memoryCloud => 'Cloud';

  @override
  String get memoryCloudSub => 'Goes to General chats of this project';

  @override
  String get memoryCloudLocalOnly => 'The project is Local only';

  @override
  String get memorySourceYou => 'you';

  @override
  String get memorySourceAgent => 'agent';

  @override
  String get memorySourceHandoff => 'handoff';

  @override
  String get memorySourceDigest => 'digest';

  @override
  String get memoryFromAgent => 'from the agent';

  @override
  String memoryFromHandoff(String date) {
    return 'from the handoff of $date';
  }

  @override
  String get memoryFromDigest => 'from the digest';

  @override
  String memoryClosesNo(int no) {
    return 'Closes #$no';
  }

  @override
  String get memoryCloseMore => 'Close…';

  @override
  String get memoryClosingNote => 'Closing note';

  @override
  String get memoryCloseEntry => 'Close entry';

  @override
  String get memoryReopen => 'Reopen';

  @override
  String memoryDeleteTitle(int no) {
    return 'Delete #$no?';
  }

  @override
  String get memoryDeleteBody =>
      'The entry leaves the memory for good. To keep it as done, close it.';

  @override
  String memorySaveFailed(String reason) {
    return 'Couldn\'t save the entry: $reason';
  }

  @override
  String get memoryEmpty => 'No memory yet';

  @override
  String get memoryEmptyBody =>
      'What the project should remember: facts, decisions, open items. Tap +, or long-press a message in a chat.';
}
