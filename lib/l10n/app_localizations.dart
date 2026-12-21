import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/intl.dart' as intl;

import 'app_localizations_en.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of AppLocalizations
/// returned by `AppLocalizations.of(context)`.
///
/// Applications need to include `AppLocalizations.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'l10n/app_localizations.dart';
///
/// return MaterialApp(
///   localizationsDelegates: AppLocalizations.localizationsDelegates,
///   supportedLocales: AppLocalizations.supportedLocales,
///   home: MyApplicationHome(),
/// );
/// ```
///
/// ## Update pubspec.yaml
///
/// Please make sure to update your pubspec.yaml to include the following
/// packages:
///
/// ```yaml
/// dependencies:
///   # Internationalization support.
///   flutter_localizations:
///     sdk: flutter
///   intl: any # Use the pinned version from flutter_localizations
///
///   # Rest of dependencies
/// ```
///
/// ## iOS Applications
///
/// iOS applications define key application metadata, including supported
/// locales, in an Info.plist file that is built into the application bundle.
/// To configure the locales supported by your app, you’ll need to edit this
/// file.
///
/// First, open your project’s ios/Runner.xcworkspace Xcode workspace file.
/// Then, in the Project Navigator, open the Info.plist file under the Runner
/// project’s Runner folder.
///
/// Next, select the Information Property List item, select Add Item from the
/// Editor menu, then select Localizations from the pop-up menu.
///
/// Select and expand the newly-created Localizations item then, for each
/// locale your application supports, add a new item and select the locale
/// you wish to add from the pop-up menu in the Value field. This list should
/// be consistent with the languages listed in the AppLocalizations.supportedLocales
/// property.
abstract class AppLocalizations {
  AppLocalizations(String locale)
    : localeName = intl.Intl.canonicalizedLocale(locale.toString());

  final String localeName;

  static AppLocalizations of(BuildContext context) {
    return Localizations.of<AppLocalizations>(context, AppLocalizations)!;
  }

  static const LocalizationsDelegate<AppLocalizations> delegate =
      _AppLocalizationsDelegate();

  /// A list of this localizations delegate along with the default localizations
  /// delegates.
  ///
  /// Returns a list of localizations delegates containing this delegate along with
  /// GlobalMaterialLocalizations.delegate, GlobalCupertinoLocalizations.delegate,
  /// and GlobalWidgetsLocalizations.delegate.
  ///
  /// Additional delegates can be added by appending to this list in
  /// MaterialApp. This list does not have to be used at all if a custom list
  /// of delegates is preferred or required.
  static const List<LocalizationsDelegate<dynamic>> localizationsDelegates =
      <LocalizationsDelegate<dynamic>>[
        delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
      ];

  /// A list of this localizations delegate's supported locales.
  static const List<Locale> supportedLocales = <Locale>[Locale('en')];

  /// No description provided for @appTitle.
  ///
  /// In en, this message translates to:
  /// **'Delve'**
  String get appTitle;

  /// No description provided for @navChats.
  ///
  /// In en, this message translates to:
  /// **'Chats'**
  String get navChats;

  /// No description provided for @navDashboard.
  ///
  /// In en, this message translates to:
  /// **'Dashboard'**
  String get navDashboard;

  /// No description provided for @navApprovals.
  ///
  /// In en, this message translates to:
  /// **'Approvals'**
  String get navApprovals;

  /// No description provided for @navMore.
  ///
  /// In en, this message translates to:
  /// **'More'**
  String get navMore;

  /// No description provided for @approvalsBadge.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 approval waiting} other{{count} approvals waiting}}'**
  String approvalsBadge(int count);

  /// No description provided for @moreSystem.
  ///
  /// In en, this message translates to:
  /// **'System'**
  String get moreSystem;

  /// No description provided for @moreSystemSub.
  ///
  /// In en, this message translates to:
  /// **'llama-server, Hermes, backend'**
  String get moreSystemSub;

  /// No description provided for @moreSchedules.
  ///
  /// In en, this message translates to:
  /// **'Schedules'**
  String get moreSchedules;

  /// No description provided for @moreSchedulesSub.
  ///
  /// In en, this message translates to:
  /// **'Recurring prompts'**
  String get moreSchedulesSub;

  /// No description provided for @moreObservability.
  ///
  /// In en, this message translates to:
  /// **'Observability'**
  String get moreObservability;

  /// No description provided for @moreObservabilitySub.
  ///
  /// In en, this message translates to:
  /// **'Throughput, tokens, runs'**
  String get moreObservabilitySub;

  /// No description provided for @moreSettings.
  ///
  /// In en, this message translates to:
  /// **'Settings'**
  String get moreSettings;

  /// No description provided for @moreSettingsSub.
  ///
  /// In en, this message translates to:
  /// **'Server, device, about'**
  String get moreSettingsSub;

  /// No description provided for @newChat.
  ///
  /// In en, this message translates to:
  /// **'New chat'**
  String get newChat;

  /// No description provided for @chatTitle.
  ///
  /// In en, this message translates to:
  /// **'Chat'**
  String get chatTitle;

  /// No description provided for @back.
  ///
  /// In en, this message translates to:
  /// **'Back'**
  String get back;

  /// No description provided for @pairTitle.
  ///
  /// In en, this message translates to:
  /// **'Pair this phone'**
  String get pairTitle;

  /// No description provided for @pairTitleComputer.
  ///
  /// In en, this message translates to:
  /// **'Pair this computer'**
  String get pairTitleComputer;

  /// No description provided for @pairTitleTablet.
  ///
  /// In en, this message translates to:
  /// **'Pair this iPad'**
  String get pairTitleTablet;

  /// No description provided for @pairIntro.
  ///
  /// In en, this message translates to:
  /// **'Connect to your Delve server over Tailscale. Get an 8-digit code on the desktop with: sudo delve pair'**
  String get pairIntro;

  /// No description provided for @pairServerUrl.
  ///
  /// In en, this message translates to:
  /// **'Server URL'**
  String get pairServerUrl;

  /// No description provided for @pairServerUrlHint.
  ///
  /// In en, this message translates to:
  /// **'https://archlinux.<tailnet>.ts.net'**
  String get pairServerUrlHint;

  /// No description provided for @pairServerUrlHelper.
  ///
  /// In en, this message translates to:
  /// **'Your desktop\'s Tailscale address'**
  String get pairServerUrlHelper;

  /// No description provided for @pairUrlInvalid.
  ///
  /// In en, this message translates to:
  /// **'Not a valid address'**
  String get pairUrlInvalid;

  /// No description provided for @pairUrlNotHttps.
  ///
  /// In en, this message translates to:
  /// **'Use the https:// address'**
  String get pairUrlNotHttps;

  /// No description provided for @pairUrlNotTailnet.
  ///
  /// In en, this message translates to:
  /// **'Use the desktop\'s Tailscale name (….ts.net)'**
  String get pairUrlNotTailnet;

  /// No description provided for @pairCode.
  ///
  /// In en, this message translates to:
  /// **'Pairing code'**
  String get pairCode;

  /// No description provided for @pairCodeHelper.
  ///
  /// In en, this message translates to:
  /// **'8 digits, valid for 10 minutes'**
  String get pairCodeHelper;

  /// No description provided for @pairCodeInvalid.
  ///
  /// In en, this message translates to:
  /// **'Invalid or expired code'**
  String get pairCodeInvalid;

  /// No description provided for @pairButton.
  ///
  /// In en, this message translates to:
  /// **'Pair'**
  String get pairButton;

  /// No description provided for @pairButtonWait.
  ///
  /// In en, this message translates to:
  /// **'Pair · {seconds} s'**
  String pairButtonWait(int seconds);

  /// No description provided for @pairRateLimited.
  ///
  /// In en, this message translates to:
  /// **'Too many attempts — try again in {seconds} s'**
  String pairRateLimited(int seconds);

  /// No description provided for @pairUnreachable.
  ///
  /// In en, this message translates to:
  /// **'Can\'t reach the server — is Tailscale on?'**
  String get pairUnreachable;

  /// No description provided for @pairFailed.
  ///
  /// In en, this message translates to:
  /// **'Pairing failed: {reason}'**
  String pairFailed(String reason);

  /// No description provided for @pairFailedServer.
  ///
  /// In en, this message translates to:
  /// **'server error (HTTP {status})'**
  String pairFailedServer(int status);

  /// No description provided for @pairFailedNotDelve.
  ///
  /// In en, this message translates to:
  /// **'unexpected answer — is this the Delve server?'**
  String get pairFailedNotDelve;

  /// No description provided for @pairFootnote.
  ///
  /// In en, this message translates to:
  /// **'Traffic stays inside your tailnet.'**
  String get pairFootnote;

  /// No description provided for @pairNoteUnpaired.
  ///
  /// In en, this message translates to:
  /// **'This phone was unpaired. Pair again with a new code.'**
  String get pairNoteUnpaired;

  /// No description provided for @pairNoteUnpairedLocally.
  ///
  /// In en, this message translates to:
  /// **'Unpaired on this phone, but the server could not be reached. Revoke the old token there: sudo delve token list, then sudo delve token revoke <id>.'**
  String get pairNoteUnpairedLocally;

  /// No description provided for @pairNoteRevoked.
  ///
  /// In en, this message translates to:
  /// **'The server no longer accepts this phone\'s token. Pair again with a new code.'**
  String get pairNoteRevoked;

  /// No description provided for @retry.
  ///
  /// In en, this message translates to:
  /// **'Retry'**
  String get retry;

  /// No description provided for @cancel.
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get cancel;

  /// No description provided for @copied.
  ///
  /// In en, this message translates to:
  /// **'Copied'**
  String get copied;

  /// No description provided for @copy.
  ///
  /// In en, this message translates to:
  /// **'Copy'**
  String get copy;

  /// No description provided for @settingsServer.
  ///
  /// In en, this message translates to:
  /// **'Server'**
  String get settingsServer;

  /// No description provided for @settingsServerUrl.
  ///
  /// In en, this message translates to:
  /// **'Server URL'**
  String get settingsServerUrl;

  /// No description provided for @settingsThisDevice.
  ///
  /// In en, this message translates to:
  /// **'This device'**
  String get settingsThisDevice;

  /// No description provided for @settingsPairedSeen.
  ///
  /// In en, this message translates to:
  /// **'Paired {date} · last seen {seen}'**
  String settingsPairedSeen(String date, String seen);

  /// No description provided for @settingsSeenNow.
  ///
  /// In en, this message translates to:
  /// **'now'**
  String get settingsSeenNow;

  /// No description provided for @settingsSeenMinutes.
  ///
  /// In en, this message translates to:
  /// **'{minutes} min ago'**
  String settingsSeenMinutes(int minutes);

  /// No description provided for @settingsSeenNever.
  ///
  /// In en, this message translates to:
  /// **'never'**
  String get settingsSeenNever;

  /// No description provided for @settingsThinkingRoute.
  ///
  /// In en, this message translates to:
  /// **'Thinking route'**
  String get settingsThinkingRoute;

  /// No description provided for @settingsStatus.
  ///
  /// In en, this message translates to:
  /// **'Status'**
  String get settingsStatus;

  /// No description provided for @settingsRouteOk.
  ///
  /// In en, this message translates to:
  /// **'OK'**
  String get settingsRouteOk;

  /// No description provided for @settingsRouteOkDetail.
  ///
  /// In en, this message translates to:
  /// **'Last thinking run at {time} used the thinking model'**
  String settingsRouteOkDetail(String time);

  /// No description provided for @settingsRouteFailed.
  ///
  /// In en, this message translates to:
  /// **'Check failed'**
  String get settingsRouteFailed;

  /// No description provided for @settingsRouteFailedDetail.
  ///
  /// In en, this message translates to:
  /// **'Last thinking run at {time} did not use the thinking model'**
  String settingsRouteFailedDetail(String time);

  /// No description provided for @settingsRouteNone.
  ///
  /// In en, this message translates to:
  /// **'No data'**
  String get settingsRouteNone;

  /// No description provided for @settingsRouteNoneDetail.
  ///
  /// In en, this message translates to:
  /// **'No thinking run since the server started'**
  String get settingsRouteNoneDetail;

  /// No description provided for @settingsCheckAgain.
  ///
  /// In en, this message translates to:
  /// **'Check again'**
  String get settingsCheckAgain;

  /// No description provided for @settingsVersions.
  ///
  /// In en, this message translates to:
  /// **'Versions'**
  String get settingsVersions;

  /// No description provided for @settingsApp.
  ///
  /// In en, this message translates to:
  /// **'App'**
  String get settingsApp;

  /// No description provided for @settingsServerVersion.
  ///
  /// In en, this message translates to:
  /// **'Server'**
  String get settingsServerVersion;

  /// No description provided for @settingsApiRevision.
  ///
  /// In en, this message translates to:
  /// **'API revision'**
  String get settingsApiRevision;

  /// No description provided for @settingsHermes.
  ///
  /// In en, this message translates to:
  /// **'Hermes Agent'**
  String get settingsHermes;

  /// No description provided for @settingsHermesDown.
  ///
  /// In en, this message translates to:
  /// **'down'**
  String get settingsHermesDown;

  /// No description provided for @settingsUnknown.
  ///
  /// In en, this message translates to:
  /// **'—'**
  String get settingsUnknown;

  /// No description provided for @settingsLoadFailed.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t load: {reason}'**
  String settingsLoadFailed(String reason);

  /// No description provided for @settingsUnpair.
  ///
  /// In en, this message translates to:
  /// **'Unpair this device'**
  String get settingsUnpair;

  /// No description provided for @settingsUnpairNote.
  ///
  /// In en, this message translates to:
  /// **'You will need a new pairing code to connect again.'**
  String get settingsUnpairNote;

  /// No description provided for @unpairDialogTitle.
  ///
  /// In en, this message translates to:
  /// **'Unpair this device?'**
  String get unpairDialogTitle;

  /// No description provided for @unpairDialogBody.
  ///
  /// In en, this message translates to:
  /// **'The server stops accepting this phone and the local copy of your chats is deleted. You will need a new pairing code to connect again.'**
  String get unpairDialogBody;

  /// No description provided for @unpairDialogConfirm.
  ///
  /// In en, this message translates to:
  /// **'Unpair'**
  String get unpairDialogConfirm;

  /// No description provided for @tooOldTitle.
  ///
  /// In en, this message translates to:
  /// **'Server version too old for this app'**
  String get tooOldTitle;

  /// No description provided for @tooOldBody.
  ///
  /// In en, this message translates to:
  /// **'Delve {app} needs API revision {min} or newer. Update the Delve server on your desktop, then try again.'**
  String tooOldBody(String app, int min);

  /// No description provided for @tooOldThisApp.
  ///
  /// In en, this message translates to:
  /// **'This app'**
  String get tooOldThisApp;

  /// No description provided for @tooOldNeeds.
  ///
  /// In en, this message translates to:
  /// **'{app} · needs API ≥ {min}'**
  String tooOldNeeds(String app, int min);

  /// No description provided for @tooOldServer.
  ///
  /// In en, this message translates to:
  /// **'Server'**
  String get tooOldServer;

  /// No description provided for @tooOldServerValue.
  ///
  /// In en, this message translates to:
  /// **'{version} · API {revision}'**
  String tooOldServerValue(String version, int revision);

  /// No description provided for @tooOldServerUrl.
  ///
  /// In en, this message translates to:
  /// **'Server URL'**
  String get tooOldServerUrl;

  /// No description provided for @tooOldStillOld.
  ///
  /// In en, this message translates to:
  /// **'The server still reports API revision {revision}'**
  String tooOldStillOld(int revision);

  /// No description provided for @tooOldPairOther.
  ///
  /// In en, this message translates to:
  /// **'Pair with another server'**
  String get tooOldPairOther;

  /// No description provided for @settingsConnection.
  ///
  /// In en, this message translates to:
  /// **'Connection'**
  String get settingsConnection;

  /// No description provided for @settingsNotes.
  ///
  /// In en, this message translates to:
  /// **'Notes'**
  String get settingsNotes;

  /// No description provided for @settingsNotesCount.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 note} other{{count} notes}}'**
  String settingsNotesCount(int count);

  /// No description provided for @settingsNotesWaiting.
  ///
  /// In en, this message translates to:
  /// **'{count} to upload'**
  String settingsNotesWaiting(int count);

  /// No description provided for @settingsNotesSynced.
  ///
  /// In en, this message translates to:
  /// **'synced {time}'**
  String settingsNotesSynced(String time);

  /// No description provided for @settingsNotesFailed.
  ///
  /// In en, this message translates to:
  /// **'didn\'t sync {time}'**
  String settingsNotesFailed(String time);

  /// No description provided for @settingsNotesNever.
  ///
  /// In en, this message translates to:
  /// **'not synced yet'**
  String get settingsNotesNever;

  /// No description provided for @settingsNotesPhoneOnly.
  ///
  /// In en, this message translates to:
  /// **'on this phone only – the computer\'s Delve needs an update'**
  String get settingsNotesPhoneOnly;

  /// No description provided for @connLive.
  ///
  /// In en, this message translates to:
  /// **'Live'**
  String get connLive;

  /// No description provided for @connLiveSince.
  ///
  /// In en, this message translates to:
  /// **'Live since {time}'**
  String connLiveSince(String time);

  /// No description provided for @connReloading.
  ///
  /// In en, this message translates to:
  /// **'Live · reloading after a server restart'**
  String get connReloading;

  /// No description provided for @connConnecting.
  ///
  /// In en, this message translates to:
  /// **'Connecting…'**
  String get connConnecting;

  /// No description provided for @connRetrying.
  ///
  /// In en, this message translates to:
  /// **'{problem} Retrying (attempt {attempt}).'**
  String connRetrying(String problem, int attempt);

  /// No description provided for @connOffline.
  ///
  /// In en, this message translates to:
  /// **'Not connected'**
  String get connOffline;

  /// No description provided for @connPaused.
  ///
  /// In en, this message translates to:
  /// **'Disconnected while the app is in the background'**
  String get connPaused;

  /// No description provided for @connAuthFailed.
  ///
  /// In en, this message translates to:
  /// **'The server refused this device\'s token'**
  String get connAuthFailed;

  /// No description provided for @connUnreachable.
  ///
  /// In en, this message translates to:
  /// **'Can\'t reach the server — is Tailscale on?'**
  String get connUnreachable;

  /// No description provided for @connRejected.
  ///
  /// In en, this message translates to:
  /// **'The server is reachable, but Delve isn\'t answering.'**
  String get connRejected;

  /// No description provided for @connHelloTimeout.
  ///
  /// In en, this message translates to:
  /// **'The server didn\'t answer in time.'**
  String get connHelloTimeout;

  /// No description provided for @connSilent.
  ///
  /// In en, this message translates to:
  /// **'The connection went silent.'**
  String get connSilent;

  /// No description provided for @connClosed.
  ///
  /// In en, this message translates to:
  /// **'The server closed the connection.'**
  String get connClosed;

  /// No description provided for @connResyncFailed.
  ///
  /// In en, this message translates to:
  /// **'Reloading after a server restart failed.'**
  String get connResyncFailed;

  /// No description provided for @chipLive.
  ///
  /// In en, this message translates to:
  /// **'Live'**
  String get chipLive;

  /// No description provided for @chipConnecting.
  ///
  /// In en, this message translates to:
  /// **'Connecting'**
  String get chipConnecting;

  /// No description provided for @chipRetrying.
  ///
  /// In en, this message translates to:
  /// **'Retrying'**
  String get chipRetrying;

  /// No description provided for @chipOffline.
  ///
  /// In en, this message translates to:
  /// **'Offline'**
  String get chipOffline;

  /// No description provided for @chipRefused.
  ///
  /// In en, this message translates to:
  /// **'Refused'**
  String get chipRefused;

  /// No description provided for @logTitle.
  ///
  /// In en, this message translates to:
  /// **'Connection log'**
  String get logTitle;

  /// No description provided for @logEmpty.
  ///
  /// In en, this message translates to:
  /// **'Nothing logged yet'**
  String get logEmpty;

  /// No description provided for @logReconnectNow.
  ///
  /// In en, this message translates to:
  /// **'Reconnect now'**
  String get logReconnectNow;

  /// No description provided for @logKindConnecting.
  ///
  /// In en, this message translates to:
  /// **'Connecting'**
  String get logKindConnecting;

  /// No description provided for @logKindConnected.
  ///
  /// In en, this message translates to:
  /// **'Connected'**
  String get logKindConnected;

  /// No description provided for @logKindResync.
  ///
  /// In en, this message translates to:
  /// **'Reloaded'**
  String get logKindResync;

  /// No description provided for @logKindClosed.
  ///
  /// In en, this message translates to:
  /// **'Closed'**
  String get logKindClosed;

  /// No description provided for @logKindFailed.
  ///
  /// In en, this message translates to:
  /// **'Failed'**
  String get logKindFailed;

  /// No description provided for @logKindBackoff.
  ///
  /// In en, this message translates to:
  /// **'Waiting'**
  String get logKindBackoff;

  /// No description provided for @logKindPaused.
  ///
  /// In en, this message translates to:
  /// **'Paused'**
  String get logKindPaused;

  /// No description provided for @logKindResumed.
  ///
  /// In en, this message translates to:
  /// **'Resumed'**
  String get logKindResumed;

  /// No description provided for @logKindAuthFailed.
  ///
  /// In en, this message translates to:
  /// **'Token refused'**
  String get logKindAuthFailed;

  /// No description provided for @logKindOutbox.
  ///
  /// In en, this message translates to:
  /// **'Outbox'**
  String get logKindOutbox;

  /// No description provided for @logKindHermes.
  ///
  /// In en, this message translates to:
  /// **'Hermes'**
  String get logKindHermes;

  /// No description provided for @logKindServerError.
  ///
  /// In en, this message translates to:
  /// **'Server error'**
  String get logKindServerError;

  /// No description provided for @logKindProtocol.
  ///
  /// In en, this message translates to:
  /// **'Protocol'**
  String get logKindProtocol;

  /// No description provided for @logKindNotes.
  ///
  /// In en, this message translates to:
  /// **'Notes'**
  String get logKindNotes;

  /// No description provided for @logKindNotesFailed.
  ///
  /// In en, this message translates to:
  /// **'Notes didn\'t sync'**
  String get logKindNotesFailed;

  /// No description provided for @chatsSearch.
  ///
  /// In en, this message translates to:
  /// **'Search chats'**
  String get chatsSearch;

  /// No description provided for @chatsSearchClose.
  ///
  /// In en, this message translates to:
  /// **'Close search'**
  String get chatsSearchClose;

  /// No description provided for @chatsSearchHint.
  ///
  /// In en, this message translates to:
  /// **'Search titles and messages'**
  String get chatsSearchHint;

  /// No description provided for @chatsSearchClear.
  ///
  /// In en, this message translates to:
  /// **'Clear'**
  String get chatsSearchClear;

  /// No description provided for @chatsNoMatch.
  ///
  /// In en, this message translates to:
  /// **'No chats match “{query}”'**
  String chatsNoMatch(String query);

  /// No description provided for @chatsEmptyTitle.
  ///
  /// In en, this message translates to:
  /// **'No chats yet'**
  String get chatsEmptyTitle;

  /// No description provided for @chatsEmptyBody.
  ///
  /// In en, this message translates to:
  /// **'Ask your agent anything. Runs happen on your desktop; this phone only talks to it over Tailscale.'**
  String get chatsEmptyBody;

  /// No description provided for @chatsMarkerApproval.
  ///
  /// In en, this message translates to:
  /// **'approval needed'**
  String get chatsMarkerApproval;

  /// No description provided for @chatsMarkerRunning.
  ///
  /// In en, this message translates to:
  /// **'running'**
  String get chatsMarkerRunning;

  /// No description provided for @chatsMarkerRunningQueued.
  ///
  /// In en, this message translates to:
  /// **'running · {count} queued'**
  String chatsMarkerRunningQueued(int count);

  /// No description provided for @chatsMarkerWaiting.
  ///
  /// In en, this message translates to:
  /// **'queued'**
  String get chatsMarkerWaiting;

  /// Chats (R6): the head over the chats that need an approval, run or wait
  ///
  /// In en, this message translates to:
  /// **'Now · {count}'**
  String chatsSectionNow(int count);

  /// Chats (R6): the head over the other chats, under Now
  ///
  /// In en, this message translates to:
  /// **'Recent'**
  String get chatsSectionRecent;

  /// No description provided for @chatsDetails.
  ///
  /// In en, this message translates to:
  /// **'Details'**
  String get chatsDetails;

  /// No description provided for @chatsArchive.
  ///
  /// In en, this message translates to:
  /// **'Archive'**
  String get chatsArchive;

  /// No description provided for @chatsArchived.
  ///
  /// In en, this message translates to:
  /// **'Chat archived'**
  String get chatsArchived;

  /// No description provided for @chatsUndo.
  ///
  /// In en, this message translates to:
  /// **'Undo'**
  String get chatsUndo;

  /// No description provided for @chatsArchiveFailed.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t archive: {reason}'**
  String chatsArchiveFailed(String reason);

  /// No description provided for @chatsRefreshFailed.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t refresh: {reason}'**
  String chatsRefreshFailed(String reason);

  /// No description provided for @errorRateLimited.
  ///
  /// In en, this message translates to:
  /// **'too many requests, try again in {seconds} s'**
  String errorRateLimited(int seconds);

  /// No description provided for @errorHttp.
  ///
  /// In en, this message translates to:
  /// **'server error (HTTP {status})'**
  String errorHttp(String status);

  /// No description provided for @errorCancelled.
  ///
  /// In en, this message translates to:
  /// **'cancelled'**
  String get errorCancelled;

  /// No description provided for @moreArchived.
  ///
  /// In en, this message translates to:
  /// **'Archived chats'**
  String get moreArchived;

  /// No description provided for @moreArchivedSub.
  ///
  /// In en, this message translates to:
  /// **'Chats you swiped away'**
  String get moreArchivedSub;

  /// No description provided for @archivedEmpty.
  ///
  /// In en, this message translates to:
  /// **'No archived chats. Swipe a chat to the left on the Chats screen to archive it.'**
  String get archivedEmpty;

  /// No description provided for @archivedRestore.
  ///
  /// In en, this message translates to:
  /// **'Restore'**
  String get archivedRestore;

  /// No description provided for @archivedRestored.
  ///
  /// In en, this message translates to:
  /// **'Chat restored'**
  String get archivedRestored;

  /// No description provided for @chatsArchivedStrip.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{Archived · 1 chat} other{Archived · {count} chats}}'**
  String chatsArchivedStrip(int count);

  /// No description provided for @chatsArchivedHint.
  ///
  /// In en, this message translates to:
  /// **'Swipe right to restore'**
  String get chatsArchivedHint;

  /// No description provided for @chatsArchivedEmpty.
  ///
  /// In en, this message translates to:
  /// **'No archived chats'**
  String get chatsArchivedEmpty;

  /// No description provided for @chatsArchivedEmptyAgent.
  ///
  /// In en, this message translates to:
  /// **'No archived Agent chats'**
  String get chatsArchivedEmptyAgent;

  /// No description provided for @chatsArchivedEmptyGeneral.
  ///
  /// In en, this message translates to:
  /// **'No archived General chats'**
  String get chatsArchivedEmptyGeneral;

  /// No description provided for @chatsArchivedEmptyBody.
  ///
  /// In en, this message translates to:
  /// **'Swipe a chat in the list to archive it. Archived chats keep everything and can be restored.'**
  String get chatsArchivedEmptyBody;

  /// No description provided for @archivedRestoreFailed.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t restore: {reason}'**
  String archivedRestoreFailed(String reason);

  /// No description provided for @chatCopied.
  ///
  /// In en, this message translates to:
  /// **'Copied'**
  String get chatCopied;

  /// No description provided for @chatCopyMarkdown.
  ///
  /// In en, this message translates to:
  /// **'Copy as Markdown'**
  String get chatCopyMarkdown;

  /// No description provided for @chatQuote.
  ///
  /// In en, this message translates to:
  /// **'Quote'**
  String get chatQuote;

  /// No description provided for @chatSelectText.
  ///
  /// In en, this message translates to:
  /// **'Select text'**
  String get chatSelectText;

  /// No description provided for @chatLinkCopied.
  ///
  /// In en, this message translates to:
  /// **'Link copied'**
  String get chatLinkCopied;

  /// No description provided for @chatCodeCopy.
  ///
  /// In en, this message translates to:
  /// **'Copy code'**
  String get chatCodeCopy;

  /// No description provided for @chatCodeLabel.
  ///
  /// In en, this message translates to:
  /// **'code'**
  String get chatCodeLabel;

  /// No description provided for @chatNotConnected.
  ///
  /// In en, this message translates to:
  /// **'not connected to the server'**
  String get chatNotConnected;

  /// No description provided for @chatNoAnswer.
  ///
  /// In en, this message translates to:
  /// **'the server did not answer'**
  String get chatNoAnswer;

  /// No description provided for @chatStopFailed.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t stop: {reason}'**
  String chatStopFailed(String reason);

  /// No description provided for @chatRunStopped.
  ///
  /// In en, this message translates to:
  /// **'Run stopped'**
  String get chatRunStopped;

  /// No description provided for @chatStepsEarlier.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 earlier step} other{{count} earlier steps}}'**
  String chatStepsEarlier(int count);

  /// No description provided for @chatStepsFailed.
  ///
  /// In en, this message translates to:
  /// **'{count} failed'**
  String chatStepsFailed(int count);

  /// No description provided for @chatRunWaiting.
  ///
  /// In en, this message translates to:
  /// **'waiting for approval · {clock}'**
  String chatRunWaiting(String clock);

  /// No description provided for @chatRunQueued.
  ///
  /// In en, this message translates to:
  /// **'queued'**
  String get chatRunQueued;

  /// No description provided for @runPulseDelving.
  ///
  /// In en, this message translates to:
  /// **'Delving'**
  String get runPulseDelving;

  /// No description provided for @runPulseDiggingIn.
  ///
  /// In en, this message translates to:
  /// **'Digging in'**
  String get runPulseDiggingIn;

  /// No description provided for @runPulsePondering.
  ///
  /// In en, this message translates to:
  /// **'Pondering'**
  String get runPulsePondering;

  /// No description provided for @runPulseMulling.
  ///
  /// In en, this message translates to:
  /// **'Mulling it over'**
  String get runPulseMulling;

  /// No description provided for @runPulseConnecting.
  ///
  /// In en, this message translates to:
  /// **'Connecting the dots'**
  String get runPulseConnecting;

  /// No description provided for @runPulseTinkering.
  ///
  /// In en, this message translates to:
  /// **'Tinkering'**
  String get runPulseTinkering;

  /// No description provided for @runPulseBrewing.
  ///
  /// In en, this message translates to:
  /// **'Brewing'**
  String get runPulseBrewing;

  /// No description provided for @chatContextWarn.
  ///
  /// In en, this message translates to:
  /// **'Context {pct}% full — consider a new chat'**
  String chatContextWarn(int pct);

  /// No description provided for @newChatIntro.
  ///
  /// In en, this message translates to:
  /// **'Your agent on {host} · over Tailscale'**
  String newChatIntro(String host);

  /// No description provided for @newChatIntroNoHost.
  ///
  /// In en, this message translates to:
  /// **'Your agent, over Tailscale'**
  String get newChatIntroNoHost;

  /// No description provided for @composerHint.
  ///
  /// In en, this message translates to:
  /// **'Message Delve…'**
  String get composerHint;

  /// No description provided for @composerSend.
  ///
  /// In en, this message translates to:
  /// **'Send'**
  String get composerSend;

  /// No description provided for @composerStop.
  ///
  /// In en, this message translates to:
  /// **'Stop run'**
  String get composerStop;

  /// No description provided for @composerAttach.
  ///
  /// In en, this message translates to:
  /// **'Add a photo or file'**
  String get composerAttach;

  /// No description provided for @composerQueued.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 more message queued} other{{count} more messages queued}}'**
  String composerQueued(int count);

  /// No description provided for @attachPhotos.
  ///
  /// In en, this message translates to:
  /// **'Photos'**
  String get attachPhotos;

  /// No description provided for @attachCamera.
  ///
  /// In en, this message translates to:
  /// **'Camera'**
  String get attachCamera;

  /// No description provided for @attachFile.
  ///
  /// In en, this message translates to:
  /// **'File'**
  String get attachFile;

  /// No description provided for @attachLimit.
  ///
  /// In en, this message translates to:
  /// **'Up to {max} attachments per message'**
  String attachLimit(int max);

  /// No description provided for @attachLeftOut.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 was left out: up to {max} per message} other{{count} were left out: up to {max} per message}}'**
  String attachLeftOut(int count, int max);

  /// No description provided for @attachNeedsConnection.
  ///
  /// In en, this message translates to:
  /// **'Attachments need a live connection'**
  String get attachNeedsConnection;

  /// No description provided for @attachUploading.
  ///
  /// In en, this message translates to:
  /// **'Uploading {name}'**
  String attachUploading(String name);

  /// No description provided for @attachFailedRetry.
  ///
  /// In en, this message translates to:
  /// **'{name}: not uploaded, tap to retry'**
  String attachFailedRetry(String name);

  /// No description provided for @attachFailedShort.
  ///
  /// In en, this message translates to:
  /// **'Not uploaded · tap to retry'**
  String get attachFailedShort;

  /// No description provided for @attachTooLarge.
  ///
  /// In en, this message translates to:
  /// **'Too large (max {size})'**
  String attachTooLarge(String size);

  /// No description provided for @attachUnreadable.
  ///
  /// In en, this message translates to:
  /// **'Not a readable image'**
  String get attachUnreadable;

  /// No description provided for @attachRemove.
  ///
  /// In en, this message translates to:
  /// **'Remove {name}'**
  String attachRemove(String name);

  /// No description provided for @attachImage.
  ///
  /// In en, this message translates to:
  /// **'Image {name}'**
  String attachImage(String name);

  /// No description provided for @attachGone.
  ///
  /// In en, this message translates to:
  /// **'No longer available'**
  String get attachGone;

  /// No description provided for @attachSendAgain.
  ///
  /// In en, this message translates to:
  /// **'Send again'**
  String get attachSendAgain;

  /// No description provided for @attachAdded.
  ///
  /// In en, this message translates to:
  /// **'Added to your message'**
  String get attachAdded;

  /// No description provided for @attachPickFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not open the picker: {reason}'**
  String attachPickFailed(String reason);

  /// No description provided for @attachCopyFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not add it again: {reason}'**
  String attachCopyFailed(String reason);

  /// No description provided for @attachLoadFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not load the image'**
  String get attachLoadFailed;

  /// No description provided for @outboxWaiting.
  ///
  /// In en, this message translates to:
  /// **'Waiting for the connection'**
  String get outboxWaiting;

  /// No description provided for @outboxSending.
  ///
  /// In en, this message translates to:
  /// **'Sending…'**
  String get outboxSending;

  /// No description provided for @outboxFailed.
  ///
  /// In en, this message translates to:
  /// **'Not sent'**
  String get outboxFailed;

  /// No description provided for @outboxFailedWhy.
  ///
  /// In en, this message translates to:
  /// **'Not sent: {reason}'**
  String outboxFailedWhy(String reason);

  /// No description provided for @outboxRetry.
  ///
  /// In en, this message translates to:
  /// **'Retry'**
  String get outboxRetry;

  /// No description provided for @outboxDiscard.
  ///
  /// In en, this message translates to:
  /// **'Discard'**
  String get outboxDiscard;

  /// No description provided for @stepRunning.
  ///
  /// In en, this message translates to:
  /// **'Running'**
  String get stepRunning;

  /// No description provided for @stepWaiting.
  ///
  /// In en, this message translates to:
  /// **'Approval needed'**
  String get stepWaiting;

  /// No description provided for @stepOk.
  ///
  /// In en, this message translates to:
  /// **'OK'**
  String get stepOk;

  /// No description provided for @stepError.
  ///
  /// In en, this message translates to:
  /// **'Error'**
  String get stepError;

  /// No description provided for @stepCancelled.
  ///
  /// In en, this message translates to:
  /// **'Cancelled'**
  String get stepCancelled;

  /// No description provided for @stepDenied.
  ///
  /// In en, this message translates to:
  /// **'Denied'**
  String get stepDenied;

  /// No description provided for @stepTimeout.
  ///
  /// In en, this message translates to:
  /// **'Timed out'**
  String get stepTimeout;

  /// No description provided for @stepBlocked.
  ///
  /// In en, this message translates to:
  /// **'Blocked'**
  String get stepBlocked;

  /// No description provided for @stepCancelledNote.
  ///
  /// In en, this message translates to:
  /// **'Run stopped before this step finished.'**
  String get stepCancelledNote;

  /// No description provided for @stepDeniedNote.
  ///
  /// In en, this message translates to:
  /// **'Not run. The agent was told it was denied.'**
  String get stepDeniedNote;

  /// No description provided for @stepBlockedNote.
  ///
  /// In en, this message translates to:
  /// **'Matched a deny rule · never asks for approval.'**
  String get stepBlockedNote;

  /// No description provided for @stepWaitingNote.
  ///
  /// In en, this message translates to:
  /// **'The agent waits for your approval.'**
  String get stepWaitingNote;

  /// No description provided for @showMore.
  ///
  /// In en, this message translates to:
  /// **'Show more'**
  String get showMore;

  /// No description provided for @runFailed.
  ///
  /// In en, this message translates to:
  /// **'Run failed'**
  String get runFailed;

  /// No description provided for @runRetry.
  ///
  /// In en, this message translates to:
  /// **'Retry'**
  String get runRetry;

  /// No description provided for @runFailedUnknown.
  ///
  /// In en, this message translates to:
  /// **'The run ended with an error.'**
  String get runFailedUnknown;

  /// No description provided for @runFailedLost.
  ///
  /// In en, this message translates to:
  /// **'The agent restarted and lost this run.'**
  String get runFailedLost;

  /// No description provided for @runFailedUnstable.
  ///
  /// In en, this message translates to:
  /// **'The connection to the agent kept dropping.'**
  String get runFailedUnstable;

  /// No description provided for @runFailedHermes.
  ///
  /// In en, this message translates to:
  /// **'The agent refused the run ({code}).'**
  String runFailedHermes(String code);

  /// No description provided for @approvalNeeded.
  ///
  /// In en, this message translates to:
  /// **'Approval needed'**
  String get approvalNeeded;

  /// No description provided for @approvalStoppedWaiting.
  ///
  /// In en, this message translates to:
  /// **'Agent stopped waiting'**
  String get approvalStoppedWaiting;

  /// No description provided for @approvalWaits.
  ///
  /// In en, this message translates to:
  /// **'Agent waits {time}'**
  String approvalWaits(String time);

  /// No description provided for @approvalLateBody.
  ///
  /// In en, this message translates to:
  /// **'Agent stopped waiting. You can still approve until {time} — Delve will run it in a follow-up.'**
  String approvalLateBody(String time);

  /// No description provided for @approvalClosed.
  ///
  /// In en, this message translates to:
  /// **'The approval window closed at {time}.'**
  String approvalClosed(String time);

  /// No description provided for @approvalAllowOnce.
  ///
  /// In en, this message translates to:
  /// **'Allow once'**
  String get approvalAllowOnce;

  /// No description provided for @approvalDeny.
  ///
  /// In en, this message translates to:
  /// **'Deny'**
  String get approvalDeny;

  /// No description provided for @approvalAllowSession.
  ///
  /// In en, this message translates to:
  /// **'Allow for session'**
  String get approvalAllowSession;

  /// No description provided for @approvalOffline.
  ///
  /// In en, this message translates to:
  /// **'Not connected — you can answer once the connection is back.'**
  String get approvalOffline;

  /// No description provided for @approvalFailed.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t answer: {reason}'**
  String approvalFailed(String reason);

  /// No description provided for @approvalClassPkgUpgrade.
  ///
  /// In en, this message translates to:
  /// **'package upgrade'**
  String get approvalClassPkgUpgrade;

  /// No description provided for @approvalClassServiceRestart.
  ///
  /// In en, this message translates to:
  /// **'service restart'**
  String get approvalClassServiceRestart;

  /// No description provided for @approvalClassDeleteKill.
  ///
  /// In en, this message translates to:
  /// **'delete / kill'**
  String get approvalClassDeleteKill;

  /// No description provided for @approvalClassOther.
  ///
  /// In en, this message translates to:
  /// **'command'**
  String get approvalClassOther;

  /// No description provided for @approvalApproved.
  ///
  /// In en, this message translates to:
  /// **'Approved'**
  String get approvalApproved;

  /// No description provided for @approvalApprovedLate.
  ///
  /// In en, this message translates to:
  /// **'Approved late'**
  String get approvalApprovedLate;

  /// No description provided for @approvalRanLater.
  ///
  /// In en, this message translates to:
  /// **'Ran in a follow-up'**
  String get approvalRanLater;

  /// No description provided for @approvalSuperseded.
  ///
  /// In en, this message translates to:
  /// **'Follow-up ran something else'**
  String get approvalSuperseded;

  /// No description provided for @approvalDenied.
  ///
  /// In en, this message translates to:
  /// **'Denied'**
  String get approvalDenied;

  /// No description provided for @approvalExpired.
  ///
  /// In en, this message translates to:
  /// **'Expired'**
  String get approvalExpired;

  /// No description provided for @approvalCancelled.
  ///
  /// In en, this message translates to:
  /// **'Cancelled'**
  String get approvalCancelled;

  /// No description provided for @approvalByYou.
  ///
  /// In en, this message translates to:
  /// **'by you'**
  String get approvalByYou;

  /// No description provided for @approvalBy.
  ///
  /// In en, this message translates to:
  /// **'by {name}'**
  String approvalBy(String name);

  /// No description provided for @approvalsPending.
  ///
  /// In en, this message translates to:
  /// **'Pending'**
  String get approvalsPending;

  /// No description provided for @approvalsExpired.
  ///
  /// In en, this message translates to:
  /// **'Expired in agent — still approvable'**
  String get approvalsExpired;

  /// No description provided for @approvalsRecent.
  ///
  /// In en, this message translates to:
  /// **'Recent'**
  String get approvalsRecent;

  /// No description provided for @approvalsNothingWaiting.
  ///
  /// In en, this message translates to:
  /// **'Nothing is waiting for you.'**
  String get approvalsNothingWaiting;

  /// No description provided for @approvalsEmptyTitle.
  ///
  /// In en, this message translates to:
  /// **'Nothing to approve'**
  String get approvalsEmptyTitle;

  /// No description provided for @approvalsEmptyBody.
  ///
  /// In en, this message translates to:
  /// **'Commands the agent wants your OK for show up here.'**
  String get approvalsEmptyBody;

  /// No description provided for @approvalsRefreshFailed.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t reload: {reason}'**
  String approvalsRefreshFailed(String reason);

  /// No description provided for @approvalsLateStarted.
  ///
  /// In en, this message translates to:
  /// **'Approved — Delve runs it in a follow-up.'**
  String get approvalsLateStarted;

  /// No description provided for @approvalsExpiredUntil.
  ///
  /// In en, this message translates to:
  /// **'Expired in agent · approvable until {time}'**
  String approvalsExpiredUntil(String time);

  /// No description provided for @approvalsClosedAt.
  ///
  /// In en, this message translates to:
  /// **'Expired in agent · closed at {time}'**
  String approvalsClosedAt(String time);

  /// No description provided for @approvalsMore.
  ///
  /// In en, this message translates to:
  /// **'More options'**
  String get approvalsMore;

  /// No description provided for @approvalsOpenChat.
  ///
  /// In en, this message translates to:
  /// **'Open chat'**
  String get approvalsOpenChat;

  /// No description provided for @approvalsWhoYou.
  ///
  /// In en, this message translates to:
  /// **'You'**
  String get approvalsWhoYou;

  /// No description provided for @approvalsWhoAuto.
  ///
  /// In en, this message translates to:
  /// **'Delve (follow-up)'**
  String get approvalsWhoAuto;

  /// No description provided for @chatFollowUp.
  ///
  /// In en, this message translates to:
  /// **'Follow-up run: approved'**
  String get chatFollowUp;

  /// No description provided for @composerThinking.
  ///
  /// In en, this message translates to:
  /// **'Thinking'**
  String get composerThinking;

  /// No description provided for @composerThinkingCaption.
  ///
  /// In en, this message translates to:
  /// **'Applies to your next message'**
  String get composerThinkingCaption;

  /// No description provided for @thinkingFailed.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t switch Thinking: {reason}'**
  String thinkingFailed(String reason);

  /// No description provided for @thinkingNow.
  ///
  /// In en, this message translates to:
  /// **'Thinking…'**
  String get thinkingNow;

  /// No description provided for @thinkingTokens.
  ///
  /// In en, this message translates to:
  /// **'{count} tok'**
  String thinkingTokens(String count);

  /// No description provided for @thinkingThought.
  ///
  /// In en, this message translates to:
  /// **'Thought'**
  String get thinkingThought;

  /// No description provided for @thinkingThoughtFor.
  ///
  /// In en, this message translates to:
  /// **'Thought for {time}'**
  String thinkingThoughtFor(String time);

  /// No description provided for @thinkingShowAll.
  ///
  /// In en, this message translates to:
  /// **'Show all'**
  String get thinkingShowAll;

  /// No description provided for @close.
  ///
  /// In en, this message translates to:
  /// **'Close'**
  String get close;

  /// No description provided for @usageNoContext.
  ///
  /// In en, this message translates to:
  /// **'—'**
  String get usageNoContext;

  /// No description provided for @usageTitle.
  ///
  /// In en, this message translates to:
  /// **'Usage'**
  String get usageTitle;

  /// No description provided for @usageRunCount.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 run} other{{count} runs}}'**
  String usageRunCount(int count);

  /// No description provided for @usageLoadFailed.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t load usage: {reason}'**
  String usageLoadFailed(String reason);

  /// No description provided for @usageInput.
  ///
  /// In en, this message translates to:
  /// **'Input'**
  String get usageInput;

  /// No description provided for @usageOutput.
  ///
  /// In en, this message translates to:
  /// **'Output'**
  String get usageOutput;

  /// No description provided for @usageCacheRead.
  ///
  /// In en, this message translates to:
  /// **'Cache read'**
  String get usageCacheRead;

  /// No description provided for @usageTotal.
  ///
  /// In en, this message translates to:
  /// **'Total'**
  String get usageTotal;

  /// No description provided for @usageContext.
  ///
  /// In en, this message translates to:
  /// **'Context'**
  String get usageContext;

  /// No description provided for @usageWarnMark.
  ///
  /// In en, this message translates to:
  /// **'75% · warn'**
  String get usageWarnMark;

  /// No description provided for @usageRuns.
  ///
  /// In en, this message translates to:
  /// **'Runs'**
  String get usageRuns;

  /// No description provided for @usageNewestFirst.
  ///
  /// In en, this message translates to:
  /// **'newest first'**
  String get usageNewestFirst;

  /// No description provided for @usageNoRuns.
  ///
  /// In en, this message translates to:
  /// **'No runs yet.'**
  String get usageNoRuns;

  /// No description provided for @usagePrefillNote.
  ///
  /// In en, this message translates to:
  /// **'Prefill speed is shown only for prompts of 500 tokens or more.'**
  String get usagePrefillNote;

  /// No description provided for @usageRun.
  ///
  /// In en, this message translates to:
  /// **'Run {number}'**
  String usageRun(int number);

  /// No description provided for @usageRunState.
  ///
  /// In en, this message translates to:
  /// **'Run {number} · {state}'**
  String usageRunState(int number, String state);

  /// No description provided for @usageRunFailed.
  ///
  /// In en, this message translates to:
  /// **'failed'**
  String get usageRunFailed;

  /// No description provided for @usageRunStopped.
  ///
  /// In en, this message translates to:
  /// **'stopped'**
  String get usageRunStopped;

  /// No description provided for @usageRunQueued.
  ///
  /// In en, this message translates to:
  /// **'queued'**
  String get usageRunQueued;

  /// No description provided for @usageRunRunning.
  ///
  /// In en, this message translates to:
  /// **'running'**
  String get usageRunRunning;

  /// No description provided for @usageIn.
  ///
  /// In en, this message translates to:
  /// **'in {count}'**
  String usageIn(String count);

  /// No description provided for @usageOut.
  ///
  /// In en, this message translates to:
  /// **'out {count}'**
  String usageOut(String count);

  /// No description provided for @usagePrefill.
  ///
  /// In en, this message translates to:
  /// **'Prefill'**
  String get usagePrefill;

  /// No description provided for @usageGeneration.
  ///
  /// In en, this message translates to:
  /// **'Generation'**
  String get usageGeneration;

  /// No description provided for @usageFirstToken.
  ///
  /// In en, this message translates to:
  /// **'First token'**
  String get usageFirstToken;

  /// No description provided for @contextChipSemantics.
  ///
  /// In en, this message translates to:
  /// **'Context {percent} percent, opens usage'**
  String contextChipSemantics(int percent);

  /// No description provided for @contextChipWarn.
  ///
  /// In en, this message translates to:
  /// **'Context {percent} percent, almost full, opens usage'**
  String contextChipWarn(int percent);

  /// No description provided for @contextChipEmpty.
  ///
  /// In en, this message translates to:
  /// **'Context not measured yet, opens usage'**
  String get contextChipEmpty;

  /// No description provided for @notifyApprovalTitle.
  ///
  /// In en, this message translates to:
  /// **'Approval needed · {kind}'**
  String notifyApprovalTitle(String kind);

  /// No description provided for @notifyApprovalWaits.
  ///
  /// In en, this message translates to:
  /// **'Agent waits · {chat}'**
  String notifyApprovalWaits(String chat);

  /// No description provided for @notifyApprovalWaitsNoChat.
  ///
  /// In en, this message translates to:
  /// **'Agent waits'**
  String get notifyApprovalWaitsNoChat;

  /// No description provided for @notifyLateTitle.
  ///
  /// In en, this message translates to:
  /// **'Agent stopped waiting · {kind}'**
  String notifyLateTitle(String kind);

  /// No description provided for @notifyLateBody.
  ///
  /// In en, this message translates to:
  /// **'Approvable until {time} · {chat}'**
  String notifyLateBody(String time, String chat);

  /// No description provided for @notifyLateBodyNoChat.
  ///
  /// In en, this message translates to:
  /// **'Approvable until {time}'**
  String notifyLateBodyNoChat(String time);

  /// No description provided for @notifyRunDone.
  ///
  /// In en, this message translates to:
  /// **'Run finished · {chat}'**
  String notifyRunDone(String chat);

  /// No description provided for @notifyRunDoneNoChat.
  ///
  /// In en, this message translates to:
  /// **'Run finished'**
  String get notifyRunDoneNoChat;

  /// No description provided for @notifyRunFailed.
  ///
  /// In en, this message translates to:
  /// **'Run failed · {chat}'**
  String notifyRunFailed(String chat);

  /// No description provided for @notifyRunFailedNoChat.
  ///
  /// In en, this message translates to:
  /// **'Run failed'**
  String get notifyRunFailedNoChat;

  /// No description provided for @notifyOpen.
  ///
  /// In en, this message translates to:
  /// **'Open'**
  String get notifyOpen;

  /// No description provided for @notifyChannelApprovals.
  ///
  /// In en, this message translates to:
  /// **'Approvals'**
  String get notifyChannelApprovals;

  /// No description provided for @notifyChannelApprovalsDesc.
  ///
  /// In en, this message translates to:
  /// **'Commands waiting for your OK'**
  String get notifyChannelApprovalsDesc;

  /// No description provided for @notifyChannelRuns.
  ///
  /// In en, this message translates to:
  /// **'Finished runs'**
  String get notifyChannelRuns;

  /// No description provided for @notifyChannelRunsDesc.
  ///
  /// In en, this message translates to:
  /// **'Answers that arrive while Delve is in the background'**
  String get notifyChannelRunsDesc;

  /// No description provided for @settingsNotifications.
  ///
  /// In en, this message translates to:
  /// **'Notifications'**
  String get settingsNotifications;

  /// No description provided for @settingsNotifyApprovals.
  ///
  /// In en, this message translates to:
  /// **'Approvals'**
  String get settingsNotifyApprovals;

  /// No description provided for @settingsNotifyApprovalsSub.
  ///
  /// In en, this message translates to:
  /// **'Allow once / Deny from the notification'**
  String get settingsNotifyApprovalsSub;

  /// No description provided for @settingsNotifyRunDone.
  ///
  /// In en, this message translates to:
  /// **'Run finished'**
  String get settingsNotifyRunDone;

  /// No description provided for @settingsNotifyRunDoneSub.
  ///
  /// In en, this message translates to:
  /// **'Only when the app is in the background'**
  String get settingsNotifyRunDoneSub;

  /// No description provided for @settingsNotifyWater.
  ///
  /// In en, this message translates to:
  /// **'Water level'**
  String get settingsNotifyWater;

  /// No description provided for @settingsNotifyBrief.
  ///
  /// In en, this message translates to:
  /// **'Morning brief'**
  String get settingsNotifyBrief;

  /// No description provided for @settingsNotifyBriefSub.
  ///
  /// In en, this message translates to:
  /// **'After each morning brief'**
  String get settingsNotifyBriefSub;

  /// No description provided for @settingsNotifyPermissionOff.
  ///
  /// In en, this message translates to:
  /// **'Notifications are off for Delve on this phone.'**
  String get settingsNotifyPermissionOff;

  /// No description provided for @settingsNotifyAllow.
  ///
  /// In en, this message translates to:
  /// **'Allow'**
  String get settingsNotifyAllow;

  /// No description provided for @settingsNotifyNoServer.
  ///
  /// In en, this message translates to:
  /// **'The server can\'t send notifications yet (no Firebase key).'**
  String get settingsNotifyNoServer;

  /// No description provided for @settingsNotifyNoApp.
  ///
  /// In en, this message translates to:
  /// **'This build can\'t receive notifications (no Firebase configuration).'**
  String get settingsNotifyNoApp;

  /// No description provided for @settingsNotifySaveFailed.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t save: {reason}'**
  String settingsNotifySaveFailed(String reason);

  /// No description provided for @dashUpdated.
  ///
  /// In en, this message translates to:
  /// **'Updated {time}'**
  String dashUpdated(String time);

  /// No description provided for @dashConnected.
  ///
  /// In en, this message translates to:
  /// **'Connected · tailnet'**
  String get dashConnected;

  /// No description provided for @dashWaterTitle.
  ///
  /// In en, this message translates to:
  /// **'Lake Balaton water level'**
  String get dashWaterTitle;

  /// No description provided for @dashToday.
  ///
  /// In en, this message translates to:
  /// **'today {time}'**
  String dashToday(String time);

  /// No description provided for @dashCm.
  ///
  /// In en, this message translates to:
  /// **'cm'**
  String get dashCm;

  /// No description provided for @dashLakeAverage.
  ///
  /// In en, this message translates to:
  /// **'Lake average'**
  String get dashLakeAverage;

  /// No description provided for @dashVsYesterday.
  ///
  /// In en, this message translates to:
  /// **'vs yesterday'**
  String get dashVsYesterday;

  /// No description provided for @dashWaterEmpty.
  ///
  /// In en, this message translates to:
  /// **'No water reading yet. It arrives after the next scheduled reading.'**
  String get dashWaterEmpty;

  /// No description provided for @notifyWaterTitle.
  ///
  /// In en, this message translates to:
  /// **'Water level · {station} {level} cm'**
  String notifyWaterTitle(String station, String level);

  /// No description provided for @notifyWaterLake.
  ///
  /// In en, this message translates to:
  /// **'Lake average {level} cm'**
  String notifyWaterLake(String level);

  /// No description provided for @notifyWaterTrend.
  ///
  /// In en, this message translates to:
  /// **'{change} cm vs yesterday'**
  String notifyWaterTrend(String change);

  /// No description provided for @notifyChannelCards.
  ///
  /// In en, this message translates to:
  /// **'Water level'**
  String get notifyChannelCards;

  /// No description provided for @notifyChannelCardsDesc.
  ///
  /// In en, this message translates to:
  /// **'After each scheduled reading'**
  String get notifyChannelCardsDesc;

  /// No description provided for @settingsNotifyWaterSub.
  ///
  /// In en, this message translates to:
  /// **'After each scheduled reading'**
  String get settingsNotifyWaterSub;

  /// No description provided for @systemChecked.
  ///
  /// In en, this message translates to:
  /// **'checked {time}'**
  String systemChecked(String time);

  /// No description provided for @systemHermes.
  ///
  /// In en, this message translates to:
  /// **'Hermes Agent'**
  String get systemHermes;

  /// No description provided for @systemStatus.
  ///
  /// In en, this message translates to:
  /// **'Status'**
  String get systemStatus;

  /// No description provided for @systemVersion.
  ///
  /// In en, this message translates to:
  /// **'Version'**
  String get systemVersion;

  /// No description provided for @systemUptime.
  ///
  /// In en, this message translates to:
  /// **'Uptime'**
  String get systemUptime;

  /// No description provided for @systemQueue.
  ///
  /// In en, this message translates to:
  /// **'Queue'**
  String get systemQueue;

  /// No description provided for @systemQueueActive.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 run active} other{{count} runs active}}'**
  String systemQueueActive(int count);

  /// No description provided for @systemQueueQueued.
  ///
  /// In en, this message translates to:
  /// **'{count} queued'**
  String systemQueueQueued(int count);

  /// No description provided for @systemLlama.
  ///
  /// In en, this message translates to:
  /// **'llama-server'**
  String get systemLlama;

  /// No description provided for @systemModel.
  ///
  /// In en, this message translates to:
  /// **'Model'**
  String get systemModel;

  /// No description provided for @systemContext.
  ///
  /// In en, this message translates to:
  /// **'Context'**
  String get systemContext;

  /// No description provided for @systemSlots.
  ///
  /// In en, this message translates to:
  /// **'Slots'**
  String get systemSlots;

  /// No description provided for @systemGeneration.
  ///
  /// In en, this message translates to:
  /// **'Generation'**
  String get systemGeneration;

  /// No description provided for @systemSince.
  ///
  /// In en, this message translates to:
  /// **'since {time}'**
  String systemSince(String time);

  /// No description provided for @systemTokens.
  ///
  /// In en, this message translates to:
  /// **'{tokens} tok'**
  String systemTokens(String tokens);

  /// No description provided for @systemSlotsBusy.
  ///
  /// In en, this message translates to:
  /// **'{busy} / {total} busy'**
  String systemSlotsBusy(int busy, int total);

  /// No description provided for @systemSlotsIdle.
  ///
  /// In en, this message translates to:
  /// **'{busy} / {total}'**
  String systemSlotsIdle(int busy, int total);

  /// No description provided for @systemTps.
  ///
  /// In en, this message translates to:
  /// **'{tps} tok/s'**
  String systemTps(String tps);

  /// No description provided for @systemStop.
  ///
  /// In en, this message translates to:
  /// **'Stop llama-server'**
  String get systemStop;

  /// No description provided for @systemStart.
  ///
  /// In en, this message translates to:
  /// **'Start llama-server'**
  String get systemStart;

  /// No description provided for @systemStopping.
  ///
  /// In en, this message translates to:
  /// **'Stopping…'**
  String get systemStopping;

  /// No description provided for @systemStarting.
  ///
  /// In en, this message translates to:
  /// **'Starting…'**
  String get systemStarting;

  /// No description provided for @systemGpus.
  ///
  /// In en, this message translates to:
  /// **'GPUs'**
  String get systemGpus;

  /// No description provided for @systemGpuSource.
  ///
  /// In en, this message translates to:
  /// **'nvidia-smi · {age}'**
  String systemGpuSource(String age);

  /// No description provided for @systemGpuCount.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 GPU} other{{count} GPUs}}'**
  String systemGpuCount(int count);

  /// No description provided for @systemTitle.
  ///
  /// In en, this message translates to:
  /// **'System'**
  String get systemTitle;

  /// No description provided for @systemHermesShort.
  ///
  /// In en, this message translates to:
  /// **'Hermes'**
  String get systemHermesShort;

  /// No description provided for @systemStateRunning.
  ///
  /// In en, this message translates to:
  /// **'running'**
  String get systemStateRunning;

  /// No description provided for @systemStateLoading.
  ///
  /// In en, this message translates to:
  /// **'loading'**
  String get systemStateLoading;

  /// No description provided for @systemStateStarting.
  ///
  /// In en, this message translates to:
  /// **'starting'**
  String get systemStateStarting;

  /// No description provided for @systemStateStopping.
  ///
  /// In en, this message translates to:
  /// **'stopping'**
  String get systemStateStopping;

  /// No description provided for @systemStateStopped.
  ///
  /// In en, this message translates to:
  /// **'stopped'**
  String get systemStateStopped;

  /// No description provided for @systemStateFailed.
  ///
  /// In en, this message translates to:
  /// **'failed'**
  String get systemStateFailed;

  /// No description provided for @systemStateDown.
  ///
  /// In en, this message translates to:
  /// **'unreachable'**
  String get systemStateDown;

  /// No description provided for @systemStateUnknown.
  ///
  /// In en, this message translates to:
  /// **'unknown'**
  String get systemStateUnknown;

  /// No description provided for @systemStateOk.
  ///
  /// In en, this message translates to:
  /// **'ok'**
  String get systemStateOk;

  /// No description provided for @systemStateDegraded.
  ///
  /// In en, this message translates to:
  /// **'degraded'**
  String get systemStateDegraded;

  /// No description provided for @systemHelperMissing.
  ///
  /// In en, this message translates to:
  /// **'The server can\'t reach its system helper: no GPU data, and llama-server can\'t be stopped or started from here.'**
  String get systemHelperMissing;

  /// No description provided for @systemHelperProblem.
  ///
  /// In en, this message translates to:
  /// **'Part of the system view is missing: {reason}'**
  String systemHelperProblem(String reason);

  /// No description provided for @systemHeldQueue.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =0{Messages you send wait until llama-server is back.} =1{1 message waits until llama-server is back.} other{{count} messages wait until llama-server is back.}}'**
  String systemHeldQueue(int count);

  /// No description provided for @systemLoadingNote.
  ///
  /// In en, this message translates to:
  /// **'Waiting messages start once the model is loaded.'**
  String get systemLoadingNote;

  /// No description provided for @systemStopTitle.
  ///
  /// In en, this message translates to:
  /// **'Stop llama-server?'**
  String get systemStopTitle;

  /// No description provided for @systemStopActive.
  ///
  /// In en, this message translates to:
  /// **'The active run will be stopped.'**
  String get systemStopActive;

  /// No description provided for @systemStopQueued.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 queued message waits until you start it again.} other{{count} queued messages wait until you start it again.}}'**
  String systemStopQueued(int count);

  /// No description provided for @systemStopBody.
  ///
  /// In en, this message translates to:
  /// **'Hermes keeps running, and you can start llama-server again from here.'**
  String get systemStopBody;

  /// No description provided for @systemStopConfirm.
  ///
  /// In en, this message translates to:
  /// **'Stop'**
  String get systemStopConfirm;

  /// No description provided for @systemRunStarted.
  ///
  /// In en, this message translates to:
  /// **'A run just started. Check the queue and try again.'**
  String get systemRunStarted;

  /// No description provided for @systemStopFailed.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t stop llama-server: {reason}'**
  String systemStopFailed(String reason);

  /// No description provided for @systemStartFailed.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t start llama-server: {reason}'**
  String systemStartFailed(String reason);

  /// No description provided for @systemLoadFailed.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t load the system view: {reason}'**
  String systemLoadFailed(String reason);

  /// No description provided for @schedulesNew.
  ///
  /// In en, this message translates to:
  /// **'New schedule'**
  String get schedulesNew;

  /// No description provided for @schedulesEmptyBody.
  ///
  /// In en, this message translates to:
  /// **'A schedule sends a prompt to the agent at set times, in a new chat each time or always in the same one.'**
  String get schedulesEmptyBody;

  /// No description provided for @schedulesRunNow.
  ///
  /// In en, this message translates to:
  /// **'Run now'**
  String get schedulesRunNow;

  /// No description provided for @schedulesPaused.
  ///
  /// In en, this message translates to:
  /// **'Paused'**
  String get schedulesPaused;

  /// No description provided for @schedulesNextRun.
  ///
  /// In en, this message translates to:
  /// **'Next run {when}'**
  String schedulesNextRun(String when);

  /// No description provided for @schedulesNextRunIn.
  ///
  /// In en, this message translates to:
  /// **'Next run in {wait} · {when}'**
  String schedulesNextRunIn(String wait, String when);

  /// No description provided for @schedulesLastRun.
  ///
  /// In en, this message translates to:
  /// **'Last run {when} · {status}'**
  String schedulesLastRun(String when, String status);

  /// No description provided for @schedulesNotRunYet.
  ///
  /// In en, this message translates to:
  /// **'Not run yet'**
  String get schedulesNotRunYet;

  /// No description provided for @schedulesStatusOk.
  ///
  /// In en, this message translates to:
  /// **'OK'**
  String get schedulesStatusOk;

  /// No description provided for @schedulesStatusFailed.
  ///
  /// In en, this message translates to:
  /// **'Failed'**
  String get schedulesStatusFailed;

  /// No description provided for @schedulesStatusStopped.
  ///
  /// In en, this message translates to:
  /// **'Stopped'**
  String get schedulesStatusStopped;

  /// No description provided for @schedulesStatusRunning.
  ///
  /// In en, this message translates to:
  /// **'Running'**
  String get schedulesStatusRunning;

  /// No description provided for @schedulesStatusQueued.
  ///
  /// In en, this message translates to:
  /// **'Queued'**
  String get schedulesStatusQueued;

  /// No description provided for @schedulesToday.
  ///
  /// In en, this message translates to:
  /// **'today {time}'**
  String schedulesToday(String time);

  /// No description provided for @schedulesTomorrow.
  ///
  /// In en, this message translates to:
  /// **'tomorrow {time}'**
  String schedulesTomorrow(String time);

  /// No description provided for @schedulesLoadFailed.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t load schedules: {reason}'**
  String schedulesLoadFailed(String reason);

  /// No description provided for @schedulesSaveFailed.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t save: {reason}'**
  String schedulesSaveFailed(String reason);

  /// No description provided for @schedulesRunFailed.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t run it: {reason}'**
  String schedulesRunFailed(String reason);

  /// No description provided for @schedulesRunQueued.
  ///
  /// In en, this message translates to:
  /// **'Queued — the answer arrives in its chat.'**
  String get schedulesRunQueued;

  /// No description provided for @schedulesBriefWritten.
  ///
  /// In en, this message translates to:
  /// **'Morning brief written — it\'s on the dashboard.'**
  String get schedulesBriefWritten;

  /// No description provided for @schedulesEveryDay.
  ///
  /// In en, this message translates to:
  /// **'Every day at {times}'**
  String schedulesEveryDay(String times);

  /// No description provided for @schedulesWeekdays.
  ///
  /// In en, this message translates to:
  /// **'Weekdays at {time}'**
  String schedulesWeekdays(String time);

  /// No description provided for @schedulesWeekends.
  ///
  /// In en, this message translates to:
  /// **'Weekends at {time}'**
  String schedulesWeekends(String time);

  /// No description provided for @schedulesEveryWeek.
  ///
  /// In en, this message translates to:
  /// **'{day}s at {time}'**
  String schedulesEveryWeek(String day, String time);

  /// No description provided for @schedulesOnDays.
  ///
  /// In en, this message translates to:
  /// **'{days} at {time}'**
  String schedulesOnDays(String days, String time);

  /// No description provided for @schedulesListAnd.
  ///
  /// In en, this message translates to:
  /// **'{head} and {last}'**
  String schedulesListAnd(String head, String last);

  /// No description provided for @schedEditTitle.
  ///
  /// In en, this message translates to:
  /// **'Edit schedule'**
  String get schedEditTitle;

  /// No description provided for @schedNewTitle.
  ///
  /// In en, this message translates to:
  /// **'New schedule'**
  String get schedNewTitle;

  /// No description provided for @schedSave.
  ///
  /// In en, this message translates to:
  /// **'Save'**
  String get schedSave;

  /// No description provided for @schedName.
  ///
  /// In en, this message translates to:
  /// **'Name'**
  String get schedName;

  /// No description provided for @schedRepeats.
  ///
  /// In en, this message translates to:
  /// **'Repeats'**
  String get schedRepeats;

  /// No description provided for @schedDaily.
  ///
  /// In en, this message translates to:
  /// **'Daily'**
  String get schedDaily;

  /// No description provided for @schedWeekly.
  ///
  /// In en, this message translates to:
  /// **'Weekly'**
  String get schedWeekly;

  /// No description provided for @schedCron.
  ///
  /// In en, this message translates to:
  /// **'Cron'**
  String get schedCron;

  /// No description provided for @schedAddTime.
  ///
  /// In en, this message translates to:
  /// **'Add time'**
  String get schedAddTime;

  /// No description provided for @schedRemoveTime.
  ///
  /// In en, this message translates to:
  /// **'Remove {time}'**
  String schedRemoveTime(String time);

  /// No description provided for @schedSameMinute.
  ///
  /// In en, this message translates to:
  /// **'Several times a day must share the minute past the hour (a cron limit). Use Cron for anything else.'**
  String get schedSameMinute;

  /// No description provided for @schedNoTime.
  ///
  /// In en, this message translates to:
  /// **'Add a time.'**
  String get schedNoTime;

  /// No description provided for @schedNoDay.
  ///
  /// In en, this message translates to:
  /// **'Pick at least one day.'**
  String get schedNoDay;

  /// No description provided for @schedCronHelp.
  ///
  /// In en, this message translates to:
  /// **'minute · hour · day · month · weekday, in Budapest time'**
  String get schedCronHelp;

  /// No description provided for @schedCronInvalid.
  ///
  /// In en, this message translates to:
  /// **'Five fields: minute hour day month weekday.'**
  String get schedCronInvalid;

  /// No description provided for @schedPrompt.
  ///
  /// In en, this message translates to:
  /// **'Prompt'**
  String get schedPrompt;

  /// No description provided for @schedPostTo.
  ///
  /// In en, this message translates to:
  /// **'Post results to'**
  String get schedPostTo;

  /// No description provided for @schedNewChat.
  ///
  /// In en, this message translates to:
  /// **'New chat for each run'**
  String get schedNewChat;

  /// No description provided for @schedFixedChat.
  ///
  /// In en, this message translates to:
  /// **'Fixed chat'**
  String get schedFixedChat;

  /// No description provided for @schedPickChat.
  ///
  /// In en, this message translates to:
  /// **'Pick a chat'**
  String get schedPickChat;

  /// No description provided for @schedNoChats.
  ///
  /// In en, this message translates to:
  /// **'No chats yet. Start one first.'**
  String get schedNoChats;

  /// No description provided for @schedThinking.
  ///
  /// In en, this message translates to:
  /// **'Thinking'**
  String get schedThinking;

  /// No description provided for @schedThinkingSub.
  ///
  /// In en, this message translates to:
  /// **'Off is faster for short, routine prompts'**
  String get schedThinkingSub;

  /// No description provided for @schedDelete.
  ///
  /// In en, this message translates to:
  /// **'Delete schedule'**
  String get schedDelete;

  /// No description provided for @schedDeleteTitle.
  ///
  /// In en, this message translates to:
  /// **'Delete “{name}”?'**
  String schedDeleteTitle(String name);

  /// No description provided for @schedDeleteBody.
  ///
  /// In en, this message translates to:
  /// **'Its past runs stay in their chats.'**
  String get schedDeleteBody;

  /// No description provided for @schedDeleteConfirm.
  ///
  /// In en, this message translates to:
  /// **'Delete'**
  String get schedDeleteConfirm;

  /// No description provided for @schedBriefNote.
  ///
  /// In en, this message translates to:
  /// **'The morning brief is written by the server without the model: uptime, package updates, open incidents, llama-server and the water level.'**
  String get schedBriefNote;

  /// No description provided for @schedMissing.
  ///
  /// In en, this message translates to:
  /// **'This schedule no longer exists.'**
  String get schedMissing;

  /// No description provided for @schedErrInvalidCron.
  ///
  /// In en, this message translates to:
  /// **'Not a valid cron expression.'**
  String get schedErrInvalidCron;

  /// No description provided for @schedErrTooFrequent.
  ///
  /// In en, this message translates to:
  /// **'A schedule may run at most every 10 minutes.'**
  String get schedErrTooFrequent;

  /// No description provided for @schedErrName.
  ///
  /// In en, this message translates to:
  /// **'Give it a name (at most 64 characters).'**
  String get schedErrName;

  /// No description provided for @schedErrPrompt.
  ///
  /// In en, this message translates to:
  /// **'Write a prompt.'**
  String get schedErrPrompt;

  /// No description provided for @schedErrChat.
  ///
  /// In en, this message translates to:
  /// **'Pick a chat that still exists.'**
  String get schedErrChat;

  /// No description provided for @dashBriefTitle.
  ///
  /// In en, this message translates to:
  /// **'Morning brief'**
  String get dashBriefTitle;

  /// No description provided for @dashBriefUptime.
  ///
  /// In en, this message translates to:
  /// **'Uptime'**
  String get dashBriefUptime;

  /// No description provided for @dashBriefUpdates.
  ///
  /// In en, this message translates to:
  /// **'Package updates'**
  String get dashBriefUpdates;

  /// No description provided for @dashBriefIncidents.
  ///
  /// In en, this message translates to:
  /// **'Incidents'**
  String get dashBriefIncidents;

  /// No description provided for @dashBriefLastBoot.
  ///
  /// In en, this message translates to:
  /// **'Last boot'**
  String get dashBriefLastBoot;

  /// No description provided for @dashBriefMissing.
  ///
  /// In en, this message translates to:
  /// **'Not available this morning: {sources}'**
  String dashBriefMissing(String sources);

  /// No description provided for @notifyBriefTitle.
  ///
  /// In en, this message translates to:
  /// **'Morning brief · up {uptime}'**
  String notifyBriefTitle(String uptime);

  /// No description provided for @notifyBriefTitlePlain.
  ///
  /// In en, this message translates to:
  /// **'Morning brief'**
  String get notifyBriefTitlePlain;

  /// No description provided for @notifyBriefUpdates.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =0{no updates} =1{1 update} other{{count} updates}}'**
  String notifyBriefUpdates(int count);

  /// No description provided for @notifyBriefIncidents.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =0{no incidents} =1{1 incident} other{{count} incidents}}'**
  String notifyBriefIncidents(int count);

  /// No description provided for @notifyBriefLlama.
  ///
  /// In en, this message translates to:
  /// **'llama-server {state}'**
  String notifyBriefLlama(String state);

  /// No description provided for @notifyBriefWater.
  ///
  /// In en, this message translates to:
  /// **'water {level} cm'**
  String notifyBriefWater(String level);

  /// No description provided for @obsRange24h.
  ///
  /// In en, this message translates to:
  /// **'24 h'**
  String get obsRange24h;

  /// No description provided for @obsRange7d.
  ///
  /// In en, this message translates to:
  /// **'7 d'**
  String get obsRange7d;

  /// No description provided for @obsRange30d.
  ///
  /// In en, this message translates to:
  /// **'30 d'**
  String get obsRange30d;

  /// No description provided for @obsGeneration.
  ///
  /// In en, this message translates to:
  /// **'Generation'**
  String get obsGeneration;

  /// No description provided for @obsPrefill.
  ///
  /// In en, this message translates to:
  /// **'Prefill'**
  String get obsPrefill;

  /// No description provided for @obsPrefillNote.
  ///
  /// In en, this message translates to:
  /// **'prompts ≥ {tokens} tok'**
  String obsPrefillNote(int tokens);

  /// No description provided for @obsQueue.
  ///
  /// In en, this message translates to:
  /// **'Queue length'**
  String get obsQueue;

  /// No description provided for @obsApprovalLatency.
  ///
  /// In en, this message translates to:
  /// **'Approval latency'**
  String get obsApprovalLatency;

  /// No description provided for @obsMedianPerHour.
  ///
  /// In en, this message translates to:
  /// **'median per hour'**
  String get obsMedianPerHour;

  /// No description provided for @obsMedianPer6h.
  ///
  /// In en, this message translates to:
  /// **'median per 6 h'**
  String get obsMedianPer6h;

  /// No description provided for @obsMedianPerDay.
  ///
  /// In en, this message translates to:
  /// **'median per day'**
  String get obsMedianPerDay;

  /// No description provided for @obsCacheHit.
  ///
  /// In en, this message translates to:
  /// **'Cache hit ratio'**
  String get obsCacheHit;

  /// No description provided for @obsTokensPerDay.
  ///
  /// In en, this message translates to:
  /// **'Tokens per day'**
  String get obsTokensPerDay;

  /// No description provided for @obsLastDays.
  ///
  /// In en, this message translates to:
  /// **'last {days} d'**
  String obsLastDays(int days);

  /// No description provided for @obsGpuTemp.
  ///
  /// In en, this message translates to:
  /// **'GPU temperature'**
  String get obsGpuTemp;

  /// No description provided for @obsGpuPower.
  ///
  /// In en, this message translates to:
  /// **'GPU power'**
  String get obsGpuPower;

  /// No description provided for @obsTokPerS.
  ///
  /// In en, this message translates to:
  /// **'{value} tok/s'**
  String obsTokPerS(String value);

  /// No description provided for @obsNoRuns.
  ///
  /// In en, this message translates to:
  /// **'No runs in this range'**
  String get obsNoRuns;

  /// No description provided for @obsNoApprovals.
  ///
  /// In en, this message translates to:
  /// **'No answered approvals'**
  String get obsNoApprovals;

  /// No description provided for @obsNoSamples.
  ///
  /// In en, this message translates to:
  /// **'No GPU samples yet'**
  String get obsNoSamples;

  /// No description provided for @obsSamplingFailed.
  ///
  /// In en, this message translates to:
  /// **'GPU sampling fails: {reason}'**
  String obsSamplingFailed(String reason);

  /// No description provided for @obsSamplingOff.
  ///
  /// In en, this message translates to:
  /// **'GPU sampling is off on the server'**
  String get obsSamplingOff;

  /// No description provided for @obsLoadFailed.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t load the statistics: {reason}'**
  String obsLoadFailed(String reason);

  /// No description provided for @shareTitle.
  ///
  /// In en, this message translates to:
  /// **'Share to Delve'**
  String get shareTitle;

  /// No description provided for @shareSendTo.
  ///
  /// In en, this message translates to:
  /// **'Send to'**
  String get shareSendTo;

  /// No description provided for @shareExisting.
  ///
  /// In en, this message translates to:
  /// **'Existing chats'**
  String get shareExisting;

  /// No description provided for @shareNewChatThinkingOn.
  ///
  /// In en, this message translates to:
  /// **'Thinking on · starts a new conversation'**
  String get shareNewChatThinkingOn;

  /// No description provided for @shareNewChatThinkingOff.
  ///
  /// In en, this message translates to:
  /// **'Thinking off · starts a new conversation'**
  String get shareNewChatThinkingOff;

  /// No description provided for @shareUnreadable.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 shared item could not be read} other{{count} shared items could not be read}}'**
  String shareUnreadable(int count);

  /// No description provided for @dashBriefLate.
  ///
  /// In en, this message translates to:
  /// **'{time} · {late} late'**
  String dashBriefLate(String time, String late);

  /// No description provided for @dashWatchesActive.
  ///
  /// In en, this message translates to:
  /// **'{count} active'**
  String dashWatchesActive(int count);

  /// No description provided for @dashWatchesNext.
  ///
  /// In en, this message translates to:
  /// **'Next check {when}'**
  String dashWatchesNext(String when);

  /// No description provided for @dashWatchesTitle.
  ///
  /// In en, this message translates to:
  /// **'Watches'**
  String get dashWatchesTitle;

  /// No description provided for @linkOpenFailed.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t open the link — it\'s copied'**
  String get linkOpenFailed;

  /// No description provided for @moreWatches.
  ///
  /// In en, this message translates to:
  /// **'Watches'**
  String get moreWatches;

  /// No description provided for @moreWatchesSub.
  ///
  /// In en, this message translates to:
  /// **'Listings and tickets the agent checks for you'**
  String get moreWatchesSub;

  /// No description provided for @notifyBriefLate.
  ///
  /// In en, this message translates to:
  /// **'{late} late'**
  String notifyBriefLate(String late);

  /// No description provided for @notifyChannelWatches.
  ///
  /// In en, this message translates to:
  /// **'Watches'**
  String get notifyChannelWatches;

  /// No description provided for @notifyChannelWatchesDesc.
  ///
  /// In en, this message translates to:
  /// **'When a watch finds something new'**
  String get notifyChannelWatchesDesc;

  /// No description provided for @notifyOpenLink.
  ///
  /// In en, this message translates to:
  /// **'Open link'**
  String get notifyOpenLink;

  /// No description provided for @notifyWatchAvailable.
  ///
  /// In en, this message translates to:
  /// **'Now available · {name}'**
  String notifyWatchAvailable(String name);

  /// No description provided for @notifyWatchTitle.
  ///
  /// In en, this message translates to:
  /// **'Watch · {name}'**
  String notifyWatchTitle(String name);

  /// No description provided for @runFailedCutOff.
  ///
  /// In en, this message translates to:
  /// **'The answer was cut off: the agent ran out of room. Try a new chat or a shorter request.'**
  String get runFailedCutOff;

  /// No description provided for @settingsNotifyWatches.
  ///
  /// In en, this message translates to:
  /// **'Watch hits'**
  String get settingsNotifyWatches;

  /// No description provided for @settingsNotifyWatchesSub.
  ///
  /// In en, this message translates to:
  /// **'When a watch finds something new'**
  String get settingsNotifyWatchesSub;

  /// No description provided for @watchActionFailed.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t change the watch: {reason}'**
  String watchActionFailed(String reason);

  /// No description provided for @watchChangeDraft.
  ///
  /// In en, this message translates to:
  /// **'Change the watch “{name}”: '**
  String watchChangeDraft(String name);

  /// No description provided for @watchChangeInChat.
  ///
  /// In en, this message translates to:
  /// **'Change in chat'**
  String get watchChangeInChat;

  /// No description provided for @watchCondition.
  ///
  /// In en, this message translates to:
  /// **'Condition'**
  String get watchCondition;

  /// No description provided for @watchCopyLink.
  ///
  /// In en, this message translates to:
  /// **'Copy link'**
  String get watchCopyLink;

  /// No description provided for @watchDetailsOn.
  ///
  /// In en, this message translates to:
  /// **'On — opens each new listing'**
  String get watchDetailsOn;

  /// No description provided for @watchDetailsPages.
  ///
  /// In en, this message translates to:
  /// **'Details pages'**
  String get watchDetailsPages;

  /// No description provided for @watchErrorsInRow.
  ///
  /// In en, this message translates to:
  /// **'{count} errors in a row'**
  String watchErrorsInRow(int count);

  /// No description provided for @watchEveryHours.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{Every hour} other{Every {count} hours}}'**
  String watchEveryHours(int count);

  /// No description provided for @watchEveryMinutes.
  ///
  /// In en, this message translates to:
  /// **'Every {count} minutes'**
  String watchEveryMinutes(int count);

  /// No description provided for @watchExampleCinema.
  ///
  /// In en, this message translates to:
  /// **'Tell me when tickets for <film> are on sale at Cinema City.'**
  String get watchExampleCinema;

  /// No description provided for @watchExampleHardverapro.
  ///
  /// In en, this message translates to:
  /// **'Watch Hardverapró for RTX 4070 Supers under 180 000 Ft, not used for mining, three times a day.'**
  String get watchExampleHardverapro;

  /// No description provided for @watchFixDraft.
  ///
  /// In en, this message translates to:
  /// **'The watch “{name}” keeps failing ({error}). Check it and fix it.'**
  String watchFixDraft(String name, String error);

  /// No description provided for @watchFixInChat.
  ///
  /// In en, this message translates to:
  /// **'Fix in chat'**
  String get watchFixInChat;

  /// No description provided for @watchGone.
  ///
  /// In en, this message translates to:
  /// **'This watch is gone: it was deleted in a chat, or the desktop no longer has it.'**
  String get watchGone;

  /// No description provided for @watchHint.
  ///
  /// In en, this message translates to:
  /// **'Describe what to watch, where, how often, and what counts.'**
  String get watchHint;

  /// No description provided for @watchHits.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =0{Hits} other{Hits · {count}}}'**
  String watchHits(int count);

  /// No description provided for @watchHits24h.
  ///
  /// In en, this message translates to:
  /// **'{count} in the last 24 h'**
  String watchHits24h(int count);

  /// No description provided for @watchItemAvailable.
  ///
  /// In en, this message translates to:
  /// **'Now available'**
  String get watchItemAvailable;

  /// No description provided for @watchItemByFilters.
  ///
  /// In en, this message translates to:
  /// **'Matched by filters · no judge'**
  String get watchItemByFilters;

  /// No description provided for @watchItemCouldntJudge.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t judge'**
  String get watchItemCouldntJudge;

  /// No description provided for @watchItemOnHold.
  ///
  /// In en, this message translates to:
  /// **'On hold'**
  String get watchItemOnHold;

  /// No description provided for @watchItemWaiting.
  ///
  /// In en, this message translates to:
  /// **'Waiting for judge'**
  String get watchItemWaiting;

  /// No description provided for @watchKeywords.
  ///
  /// In en, this message translates to:
  /// **'Keywords'**
  String get watchKeywords;

  /// No description provided for @watchKeywordsAny.
  ///
  /// In en, this message translates to:
  /// **'any of {words}'**
  String watchKeywordsAny(String words);

  /// No description provided for @watchKeywordsNot.
  ///
  /// In en, this message translates to:
  /// **'not {words}'**
  String watchKeywordsNot(String words);

  /// No description provided for @watchLastCheck.
  ///
  /// In en, this message translates to:
  /// **'Last check'**
  String get watchLastCheck;

  /// No description provided for @watchListings.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 listing} other{{count} listings}}'**
  String watchListings(int count);

  /// No description provided for @watchLoadMore.
  ///
  /// In en, this message translates to:
  /// **'Load more'**
  String get watchLoadMore;

  /// No description provided for @watchMatches.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 match} other{{count} matches}}'**
  String watchMatches(int count);

  /// No description provided for @watchNew.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 new} other{{count} new}}'**
  String watchNew(int count);

  /// No description provided for @watchNextCheck.
  ///
  /// In en, this message translates to:
  /// **'Next check'**
  String get watchNextCheck;

  /// No description provided for @watchNextIn.
  ///
  /// In en, this message translates to:
  /// **'{when} · in {wait}'**
  String watchNextIn(String when, String wait);

  /// No description provided for @watchNextPaused.
  ///
  /// In en, this message translates to:
  /// **'— paused'**
  String get watchNextPaused;

  /// No description provided for @watchNoCondition.
  ///
  /// In en, this message translates to:
  /// **'No condition — filters only'**
  String get watchNoCondition;

  /// No description provided for @watchNoHits.
  ///
  /// In en, this message translates to:
  /// **'No hits yet.'**
  String get watchNoHits;

  /// No description provided for @watchNoHitsYet.
  ///
  /// In en, this message translates to:
  /// **'No hits yet'**
  String get watchNoHitsYet;

  /// No description provided for @watchOff.
  ///
  /// In en, this message translates to:
  /// **'Off'**
  String get watchOff;

  /// No description provided for @watchOn.
  ///
  /// In en, this message translates to:
  /// **'On'**
  String get watchOn;

  /// No description provided for @watchOpenLink.
  ///
  /// In en, this message translates to:
  /// **'Open link'**
  String get watchOpenLink;

  /// No description provided for @watchPause.
  ///
  /// In en, this message translates to:
  /// **'Pause'**
  String get watchPause;

  /// No description provided for @watchPending.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 listing waits for the judge} other{{count} listings wait for the judge}}'**
  String watchPending(int count);

  /// No description provided for @watchPrice.
  ///
  /// In en, this message translates to:
  /// **'Price'**
  String get watchPrice;

  /// No description provided for @watchRejected.
  ///
  /// In en, this message translates to:
  /// **'Rejected ({count})'**
  String watchRejected(int count);

  /// No description provided for @watchResume.
  ///
  /// In en, this message translates to:
  /// **'Resume'**
  String get watchResume;

  /// No description provided for @watchRunNow.
  ///
  /// In en, this message translates to:
  /// **'Run now'**
  String get watchRunNow;

  /// No description provided for @watchRunStarted.
  ///
  /// In en, this message translates to:
  /// **'Checking now — new hits show up here in a minute'**
  String get watchRunStarted;

  /// No description provided for @watchSchedule.
  ///
  /// In en, this message translates to:
  /// **'Schedule'**
  String get watchSchedule;

  /// No description provided for @watchSearch.
  ///
  /// In en, this message translates to:
  /// **'Search'**
  String get watchSearch;

  /// No description provided for @watchSource.
  ///
  /// In en, this message translates to:
  /// **'Source'**
  String get watchSource;

  /// No description provided for @watchSourcePage.
  ///
  /// In en, this message translates to:
  /// **'Web page'**
  String get watchSourcePage;

  /// No description provided for @watchStateActive.
  ///
  /// In en, this message translates to:
  /// **'Active'**
  String get watchStateActive;

  /// No description provided for @watchStateError.
  ///
  /// In en, this message translates to:
  /// **'Error'**
  String get watchStateError;

  /// No description provided for @watchStatePaused.
  ///
  /// In en, this message translates to:
  /// **'Paused'**
  String get watchStatePaused;

  /// No description provided for @watchStateStopped.
  ///
  /// In en, this message translates to:
  /// **'Stopped after hit'**
  String get watchStateStopped;

  /// No description provided for @watchStateUnknown.
  ///
  /// In en, this message translates to:
  /// **'Setting up'**
  String get watchStateUnknown;

  /// No description provided for @watchStopAfterHit.
  ///
  /// In en, this message translates to:
  /// **'Stop after hit'**
  String get watchStopAfterHit;

  /// No description provided for @watchStoppedAfterHit.
  ///
  /// In en, this message translates to:
  /// **'Paused after its first hit · {when}'**
  String watchStoppedAfterHit(String when);

  /// No description provided for @watchYesterday.
  ///
  /// In en, this message translates to:
  /// **'yesterday {time}'**
  String watchYesterday(String time);

  /// No description provided for @watchesEmptyBody.
  ///
  /// In en, this message translates to:
  /// **'Watches are made in a chat: describe what to watch, where, how often and what counts. They run on a schedule without the model.'**
  String get watchesEmptyBody;

  /// No description provided for @watchesEmptyTitle.
  ///
  /// In en, this message translates to:
  /// **'No watches yet'**
  String get watchesEmptyTitle;

  /// No description provided for @watchesLoadFailed.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t load watches: {reason}'**
  String watchesLoadFailed(String reason);

  /// No description provided for @watchesNew.
  ///
  /// In en, this message translates to:
  /// **'New watch'**
  String get watchesNew;

  /// No description provided for @watchesNote.
  ///
  /// In en, this message translates to:
  /// **'Watches run on a schedule without the model. New ones and changes are made in a chat.'**
  String get watchesNote;

  /// No description provided for @navTerminal.
  ///
  /// In en, this message translates to:
  /// **'Terminal'**
  String get navTerminal;

  /// No description provided for @settingsTerminal.
  ///
  /// In en, this message translates to:
  /// **'Terminal'**
  String get settingsTerminal;

  /// No description provided for @settingsDesktopTools.
  ///
  /// In en, this message translates to:
  /// **'Desktop tools'**
  String get settingsDesktopTools;

  /// No description provided for @settingsDesktopToolsRow.
  ///
  /// In en, this message translates to:
  /// **'Terminal, Files and Clipboard'**
  String get settingsDesktopToolsRow;

  /// No description provided for @settingsDesktopToolsSub.
  ///
  /// In en, this message translates to:
  /// **'Over SSH to the desktop. Not needed on the desktop itself.'**
  String get settingsDesktopToolsSub;

  /// No description provided for @termTitle.
  ///
  /// In en, this message translates to:
  /// **'Terminal'**
  String get termTitle;

  /// No description provided for @termSetupSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Set up once · the key never leaves this phone'**
  String get termSetupSubtitle;

  /// No description provided for @termStepKey.
  ///
  /// In en, this message translates to:
  /// **'This phone\'s key'**
  String get termStepKey;

  /// No description provided for @termStepKeyBody.
  ///
  /// In en, this message translates to:
  /// **'Delve generated a key for this phone. Add this line to ~/.ssh/authorized_keys on the desktop.'**
  String get termStepKeyBody;

  /// No description provided for @termKeyLine.
  ///
  /// In en, this message translates to:
  /// **'authorized_keys line'**
  String get termKeyLine;

  /// No description provided for @termKeyCommand.
  ///
  /// In en, this message translates to:
  /// **'Or run this on the desktop'**
  String get termKeyCommand;

  /// No description provided for @termStepHost.
  ///
  /// In en, this message translates to:
  /// **'Host and port'**
  String get termStepHost;

  /// No description provided for @termStepHostBody.
  ///
  /// In en, this message translates to:
  /// **'From the paired server. Change them if sshd listens elsewhere.'**
  String get termStepHostBody;

  /// No description provided for @termHost.
  ///
  /// In en, this message translates to:
  /// **'Host'**
  String get termHost;

  /// No description provided for @termUser.
  ///
  /// In en, this message translates to:
  /// **'User'**
  String get termUser;

  /// No description provided for @termPort.
  ///
  /// In en, this message translates to:
  /// **'Port'**
  String get termPort;

  /// No description provided for @termStepVerify.
  ///
  /// In en, this message translates to:
  /// **'Verify the desktop'**
  String get termStepVerify;

  /// No description provided for @termStepVerifyBody.
  ///
  /// In en, this message translates to:
  /// **'After Connect, compare the host key fingerprint.'**
  String get termStepVerifyBody;

  /// No description provided for @termVerifyBody.
  ///
  /// In en, this message translates to:
  /// **'Compare this with the desktop\'s key. If one group differs, cancel.'**
  String get termVerifyBody;

  /// No description provided for @termVerifyCommand.
  ///
  /// In en, this message translates to:
  /// **'On the desktop'**
  String get termVerifyCommand;

  /// No description provided for @termTrust.
  ///
  /// In en, this message translates to:
  /// **'Trust and connect'**
  String get termTrust;

  /// No description provided for @termConnect.
  ///
  /// In en, this message translates to:
  /// **'Connect'**
  String get termConnect;

  /// No description provided for @termConnecting.
  ///
  /// In en, this message translates to:
  /// **'Connecting…'**
  String get termConnecting;

  /// No description provided for @termReconnectingNow.
  ///
  /// In en, this message translates to:
  /// **'Reconnecting…'**
  String get termReconnectingNow;

  /// No description provided for @termDenied.
  ///
  /// In en, this message translates to:
  /// **'Permission denied – is the line in authorized_keys?'**
  String get termDenied;

  /// No description provided for @termCheckModes.
  ///
  /// In en, this message translates to:
  /// **'~/.ssh is 0700 and authorized_keys is 0600'**
  String get termCheckModes;

  /// No description provided for @termCheckTailnet.
  ///
  /// In en, this message translates to:
  /// **'This phone is on the tailnet (Tailscale is on)'**
  String get termCheckTailnet;

  /// No description provided for @termCopyLine.
  ///
  /// In en, this message translates to:
  /// **'Copy the line'**
  String get termCopyLine;

  /// No description provided for @termTryAgain.
  ///
  /// In en, this message translates to:
  /// **'Try again'**
  String get termTryAgain;

  /// No description provided for @termNotTrusted.
  ///
  /// In en, this message translates to:
  /// **'The desktop\'s key was not trusted. Connect again to check it.'**
  String get termNotTrusted;

  /// No description provided for @termHostChangedLine.
  ///
  /// In en, this message translates to:
  /// **'Host key changed – connection refused'**
  String get termHostChangedLine;

  /// No description provided for @termHostChangedTitle.
  ///
  /// In en, this message translates to:
  /// **'Host key changed'**
  String get termHostChangedTitle;

  /// No description provided for @termHostChangedBody.
  ///
  /// In en, this message translates to:
  /// **'The desktop answered with a different key than the one you trusted. Someone may be in between, or the desktop\'s keys were replaced.'**
  String get termHostChangedBody;

  /// No description provided for @termShowDetails.
  ///
  /// In en, this message translates to:
  /// **'Show details'**
  String get termShowDetails;

  /// No description provided for @termTrusted.
  ///
  /// In en, this message translates to:
  /// **'Trusted'**
  String get termTrusted;

  /// No description provided for @termReceived.
  ///
  /// In en, this message translates to:
  /// **'Received'**
  String get termReceived;

  /// No description provided for @termForgetVerify.
  ///
  /// In en, this message translates to:
  /// **'Forget and verify again'**
  String get termForgetVerify;

  /// No description provided for @termNextNow.
  ///
  /// In en, this message translates to:
  /// **'now'**
  String get termNextNow;

  /// No description provided for @termOfflineUser.
  ///
  /// In en, this message translates to:
  /// **'Disconnected – tap to reconnect'**
  String get termOfflineUser;

  /// No description provided for @termOfflineEnded.
  ///
  /// In en, this message translates to:
  /// **'Session ended – tap to start it again'**
  String get termOfflineEnded;

  /// No description provided for @termOfflineBackground.
  ///
  /// In en, this message translates to:
  /// **'Paused in the background – tap to reconnect'**
  String get termOfflineBackground;

  /// No description provided for @termStateConnected.
  ///
  /// In en, this message translates to:
  /// **'connected'**
  String get termStateConnected;

  /// No description provided for @termStateConnecting.
  ///
  /// In en, this message translates to:
  /// **'connecting'**
  String get termStateConnecting;

  /// No description provided for @termStateReconnecting.
  ///
  /// In en, this message translates to:
  /// **'reconnecting'**
  String get termStateReconnecting;

  /// No description provided for @termStateDisconnected.
  ///
  /// In en, this message translates to:
  /// **'disconnected'**
  String get termStateDisconnected;

  /// No description provided for @termStateRefused.
  ///
  /// In en, this message translates to:
  /// **'refused'**
  String get termStateRefused;

  /// No description provided for @termMenu.
  ///
  /// In en, this message translates to:
  /// **'Terminal menu'**
  String get termMenu;

  /// No description provided for @termMenuSettings.
  ///
  /// In en, this message translates to:
  /// **'Terminal settings'**
  String get termMenuSettings;

  /// No description provided for @termMenuDisconnect.
  ///
  /// In en, this message translates to:
  /// **'Disconnect'**
  String get termMenuDisconnect;

  /// No description provided for @termMenuReconnect.
  ///
  /// In en, this message translates to:
  /// **'Reconnect'**
  String get termMenuReconnect;

  /// No description provided for @termMenuCopyTrace.
  ///
  /// In en, this message translates to:
  /// **'Copy connection trace'**
  String get termMenuCopyTrace;

  /// No description provided for @termTraceCopied.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{Copied 1 trace line} other{Copied {count} trace lines}}'**
  String termTraceCopied(int count);

  /// No description provided for @termKeyCtrl.
  ///
  /// In en, this message translates to:
  /// **'Control'**
  String get termKeyCtrl;

  /// No description provided for @termKeyAlt.
  ///
  /// In en, this message translates to:
  /// **'Alt'**
  String get termKeyAlt;

  /// No description provided for @termKeyHideKeyboard.
  ///
  /// In en, this message translates to:
  /// **'Hide keyboard'**
  String get termKeyHideKeyboard;

  /// No description provided for @termLockTitle.
  ///
  /// In en, this message translates to:
  /// **'Unlock the terminal'**
  String get termLockTitle;

  /// No description provided for @termLockBody.
  ///
  /// In en, this message translates to:
  /// **'Locked after 15 min of inactivity. Your session keeps running on the desktop.'**
  String get termLockBody;

  /// No description provided for @termUnlock.
  ///
  /// In en, this message translates to:
  /// **'Unlock'**
  String get termUnlock;

  /// No description provided for @termUnlockReason.
  ///
  /// In en, this message translates to:
  /// **'Unlock the Delve terminal'**
  String get termUnlockReason;

  /// No description provided for @termSettingsConnection.
  ///
  /// In en, this message translates to:
  /// **'Connection'**
  String get termSettingsConnection;

  /// No description provided for @termBackground.
  ///
  /// In en, this message translates to:
  /// **'Keep connected in background'**
  String get termBackground;

  /// No description provided for @termBackgroundSub.
  ///
  /// In en, this message translates to:
  /// **'The tab in front stays connected while Delve is in the background, so it is ready at once when you come back. Uses a little more battery; a quiet notification shows it.'**
  String get termBackgroundSub;

  /// No description provided for @termBackgroundNoStart.
  ///
  /// In en, this message translates to:
  /// **'Android did not let the background connection start'**
  String get termBackgroundNoStart;

  /// No description provided for @termBackgroundBattery.
  ///
  /// In en, this message translates to:
  /// **'Allow Delve to run without battery limits, or Android may still cut the connection'**
  String get termBackgroundBattery;

  /// No description provided for @termHostPort.
  ///
  /// In en, this message translates to:
  /// **'Host & port'**
  String get termHostPort;

  /// No description provided for @termLockRow.
  ///
  /// In en, this message translates to:
  /// **'Lock'**
  String get termLockRow;

  /// No description provided for @termLockRowSub.
  ///
  /// In en, this message translates to:
  /// **'After 15 min of inactivity'**
  String get termLockRowSub;

  /// No description provided for @termDisplay.
  ///
  /// In en, this message translates to:
  /// **'Display'**
  String get termDisplay;

  /// No description provided for @termFontSize.
  ///
  /// In en, this message translates to:
  /// **'Font size'**
  String get termFontSize;

  /// No description provided for @termFontSmaller.
  ///
  /// In en, this message translates to:
  /// **'Smaller'**
  String get termFontSmaller;

  /// No description provided for @termFontBigger.
  ///
  /// In en, this message translates to:
  /// **'Bigger'**
  String get termFontBigger;

  /// No description provided for @termPhoneKey.
  ///
  /// In en, this message translates to:
  /// **'This phone\'s key'**
  String get termPhoneKey;

  /// No description provided for @termShowLine.
  ///
  /// In en, this message translates to:
  /// **'Show the authorized_keys line'**
  String get termShowLine;

  /// No description provided for @termShowLineSub.
  ///
  /// In en, this message translates to:
  /// **'To add on the desktop'**
  String get termShowLineSub;

  /// No description provided for @termRegenerate.
  ///
  /// In en, this message translates to:
  /// **'Regenerate key'**
  String get termRegenerate;

  /// No description provided for @termRegenerateSub.
  ///
  /// In en, this message translates to:
  /// **'The old line stops working'**
  String get termRegenerateSub;

  /// No description provided for @termRegenerateTitle.
  ///
  /// In en, this message translates to:
  /// **'Regenerate the key?'**
  String get termRegenerateTitle;

  /// No description provided for @termRegenerateBody.
  ///
  /// In en, this message translates to:
  /// **'The desktop refuses this phone until you add the new line to ~/.ssh/authorized_keys.'**
  String get termRegenerateBody;

  /// No description provided for @termRegenerateConfirm.
  ///
  /// In en, this message translates to:
  /// **'Regenerate'**
  String get termRegenerateConfirm;

  /// No description provided for @termRegenerated.
  ///
  /// In en, this message translates to:
  /// **'New key made – add its line on the desktop'**
  String get termRegenerated;

  /// No description provided for @termHostKey.
  ///
  /// In en, this message translates to:
  /// **'Host key'**
  String get termHostKey;

  /// No description provided for @termHostKeyNone.
  ///
  /// In en, this message translates to:
  /// **'Not verified yet'**
  String get termHostKeyNone;

  /// No description provided for @termHostKeyTrustedUndated.
  ///
  /// In en, this message translates to:
  /// **'Trusted'**
  String get termHostKeyTrustedUndated;

  /// No description provided for @termForgetHostKey.
  ///
  /// In en, this message translates to:
  /// **'Forget host key'**
  String get termForgetHostKey;

  /// No description provided for @termForgetHostKeyBody.
  ///
  /// In en, this message translates to:
  /// **'The next connection shows the desktop\'s fingerprint again.'**
  String get termForgetHostKeyBody;

  /// No description provided for @termForgetConfirm.
  ///
  /// In en, this message translates to:
  /// **'Forget'**
  String get termForgetConfirm;

  /// No description provided for @termSave.
  ///
  /// In en, this message translates to:
  /// **'Save'**
  String get termSave;

  /// No description provided for @settingsTerminalSub.
  ///
  /// In en, this message translates to:
  /// **'Background connection off · port {port}'**
  String settingsTerminalSub(int port);

  /// No description provided for @settingsTerminalSubOn.
  ///
  /// In en, this message translates to:
  /// **'Background connection on · port {port}'**
  String settingsTerminalSubOn(int port);

  /// No description provided for @termCheckLine.
  ///
  /// In en, this message translates to:
  /// **'The line is in ~/.ssh/authorized_keys of {user}'**
  String termCheckLine(String user);

  /// No description provided for @termCheckPort.
  ///
  /// In en, this message translates to:
  /// **'sshd listens on {port} (sudo sshd -T | grep -i port)'**
  String termCheckPort(int port);

  /// No description provided for @termFailed.
  ///
  /// In en, this message translates to:
  /// **'Can\'t reach {target}: {detail}'**
  String termFailed(String target, String detail);

  /// No description provided for @termFontSizeValue.
  ///
  /// In en, this message translates to:
  /// **'{size} sp'**
  String termFontSizeValue(int size);

  /// No description provided for @termHostKeyTrusted.
  ///
  /// In en, this message translates to:
  /// **'Trusted since {date}'**
  String termHostKeyTrusted(String date);

  /// No description provided for @termKeyArmed.
  ///
  /// In en, this message translates to:
  /// **'{key}, armed'**
  String termKeyArmed(String key);

  /// No description provided for @termKeyLocked.
  ///
  /// In en, this message translates to:
  /// **'{key}, locked'**
  String termKeyLocked(String key);

  /// No description provided for @termNextIn.
  ///
  /// In en, this message translates to:
  /// **'next in {seconds} s'**
  String termNextIn(int seconds);

  /// No description provided for @termReconnecting.
  ///
  /// In en, this message translates to:
  /// **'Reconnecting · attempt {attempt}'**
  String termReconnecting(int attempt);

  /// No description provided for @termUnlockFailed.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t unlock: {detail}'**
  String termUnlockFailed(String detail);

  /// No description provided for @termSelCopy.
  ///
  /// In en, this message translates to:
  /// **'Copy'**
  String get termSelCopy;

  /// No description provided for @termSelSendToChat.
  ///
  /// In en, this message translates to:
  /// **'Chat'**
  String get termSelSendToChat;

  /// No description provided for @termSelPaste.
  ///
  /// In en, this message translates to:
  /// **'Paste'**
  String get termSelPaste;

  /// No description provided for @termSelCopied.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{Copied 1 line} other{Copied {count} lines}}'**
  String termSelCopied(int count);

  /// No description provided for @termSelStart.
  ///
  /// In en, this message translates to:
  /// **'Selection start'**
  String get termSelStart;

  /// No description provided for @termSelEnd.
  ///
  /// In en, this message translates to:
  /// **'Selection end'**
  String get termSelEnd;

  /// No description provided for @termPinchChip.
  ///
  /// In en, this message translates to:
  /// **'{size} sp · {columns} × {rows}'**
  String termPinchChip(int size, int columns, int rows);

  /// No description provided for @termTabSemantics.
  ///
  /// In en, this message translates to:
  /// **'{name}, tab {index} of {count}, {state}'**
  String termTabSemantics(String name, int index, int count, String state);

  /// No description provided for @termTabTooltip.
  ///
  /// In en, this message translates to:
  /// **'{name} · {state} · {columns} × {rows}'**
  String termTabTooltip(String name, String state, int columns, int rows);

  /// No description provided for @termTabRename.
  ///
  /// In en, this message translates to:
  /// **'Rename'**
  String get termTabRename;

  /// No description provided for @termTabClose.
  ///
  /// In en, this message translates to:
  /// **'Close tab'**
  String get termTabClose;

  /// No description provided for @termTabKill.
  ///
  /// In en, this message translates to:
  /// **'Kill session…'**
  String get termTabKill;

  /// No description provided for @termNewTab.
  ///
  /// In en, this message translates to:
  /// **'New tab'**
  String get termNewTab;

  /// No description provided for @termMenuSessions.
  ///
  /// In en, this message translates to:
  /// **'Sessions on {host}'**
  String termMenuSessions(String host);

  /// No description provided for @termSessionsTitle.
  ///
  /// In en, this message translates to:
  /// **'Sessions on {host}'**
  String termSessionsTitle(String host);

  /// No description provided for @termSessionsSummary.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{tmux · 1 session · {open} open here} other{tmux · {count} sessions · {open} open here}}'**
  String termSessionsSummary(int count, int open);

  /// No description provided for @termSessionsNew.
  ///
  /// In en, this message translates to:
  /// **'New session'**
  String get termSessionsNew;

  /// No description provided for @termSessionsNewSub.
  ///
  /// In en, this message translates to:
  /// **'Starts tmux on the desktop and opens it here'**
  String get termSessionsNewSub;

  /// No description provided for @termSessionTag.
  ///
  /// In en, this message translates to:
  /// **'tab'**
  String get termSessionTag;

  /// No description provided for @termSessionAttachedHere.
  ///
  /// In en, this message translates to:
  /// **'Attached here'**
  String get termSessionAttachedHere;

  /// No description provided for @termSessionAttachedBoth.
  ///
  /// In en, this message translates to:
  /// **'Attached here and on the desktop'**
  String get termSessionAttachedBoth;

  /// No description provided for @termSessionAttachedDesktop.
  ///
  /// In en, this message translates to:
  /// **'Attached on the desktop'**
  String get termSessionAttachedDesktop;

  /// No description provided for @termSessionDetached.
  ///
  /// In en, this message translates to:
  /// **'Detached'**
  String get termSessionDetached;

  /// No description provided for @termSessionWindows.
  ///
  /// In en, this message translates to:
  /// **'{windows, plural, =1{1 window} other{{windows} windows}}'**
  String termSessionWindows(int windows);

  /// No description provided for @termSessionMeta.
  ///
  /// In en, this message translates to:
  /// **'{windows, plural, =1{1 window · created {age} ago} other{{windows} windows · created {age} ago}}'**
  String termSessionMeta(int windows, String age);

  /// No description provided for @termSessionOpen.
  ///
  /// In en, this message translates to:
  /// **'Open as tab'**
  String get termSessionOpen;

  /// No description provided for @termSessionsEmpty.
  ///
  /// In en, this message translates to:
  /// **'No tmux sessions on the desktop.'**
  String get termSessionsEmpty;

  /// No description provided for @termSessionsFailed.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t reach tmux on the desktop: {detail}'**
  String termSessionsFailed(String detail);

  /// No description provided for @termTmuxFailed.
  ///
  /// In en, this message translates to:
  /// **'tmux said: {detail}'**
  String termTmuxFailed(String detail);

  /// No description provided for @termSessionsButton.
  ///
  /// In en, this message translates to:
  /// **'Sessions'**
  String get termSessionsButton;

  /// No description provided for @termRenameTitle.
  ///
  /// In en, this message translates to:
  /// **'Rename session'**
  String get termRenameTitle;

  /// No description provided for @termRenameLabel.
  ///
  /// In en, this message translates to:
  /// **'Session name'**
  String get termRenameLabel;

  /// No description provided for @termRenameHint.
  ///
  /// In en, this message translates to:
  /// **'Letters, digits, - and _ (up to 32)'**
  String get termRenameHint;

  /// No description provided for @termRenameInvalid.
  ///
  /// In en, this message translates to:
  /// **'Only letters, digits, - and _ (up to 32)'**
  String get termRenameInvalid;

  /// No description provided for @termRenameSave.
  ///
  /// In en, this message translates to:
  /// **'Rename'**
  String get termRenameSave;

  /// No description provided for @termKillTitle.
  ///
  /// In en, this message translates to:
  /// **'Kill “{name}”?'**
  String termKillTitle(String name);

  /// No description provided for @termKillBody.
  ///
  /// In en, this message translates to:
  /// **'Every window in it, and whatever runs there, stops on the desktop. This can\'t be undone.'**
  String get termKillBody;

  /// No description provided for @termKill.
  ///
  /// In en, this message translates to:
  /// **'Kill'**
  String get termKill;

  /// No description provided for @termNoTabsTitle.
  ///
  /// In en, this message translates to:
  /// **'No tabs open'**
  String get termNoTabsTitle;

  /// No description provided for @termNoTabsBody.
  ///
  /// In en, this message translates to:
  /// **'Your tmux sessions keep running on the desktop. Open one here, or start a new one.'**
  String get termNoTabsBody;

  /// No description provided for @navFiles.
  ///
  /// In en, this message translates to:
  /// **'Files'**
  String get navFiles;

  /// No description provided for @filesQuickHome.
  ///
  /// In en, this message translates to:
  /// **'Home'**
  String get filesQuickHome;

  /// No description provided for @filesQuickDownloads.
  ///
  /// In en, this message translates to:
  /// **'Downloads'**
  String get filesQuickDownloads;

  /// No description provided for @filesQuickDocuments.
  ///
  /// In en, this message translates to:
  /// **'Documents'**
  String get filesQuickDocuments;

  /// No description provided for @filesItems.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 item} other{{n} items}}'**
  String filesItems(int count, String n);

  /// No description provided for @filesShownHidden.
  ///
  /// In en, this message translates to:
  /// **'{shown} shown · {hidden} hidden'**
  String filesShownHidden(String shown, String hidden);

  /// No description provided for @filesUsedPct.
  ///
  /// In en, this message translates to:
  /// **'{pct} % used'**
  String filesUsedPct(int pct);

  /// No description provided for @filesLinkTo.
  ///
  /// In en, this message translates to:
  /// **'link → {target}'**
  String filesLinkTo(String target);

  /// No description provided for @filesBrokenLink.
  ///
  /// In en, this message translates to:
  /// **'broken link → {target}'**
  String filesBrokenLink(String target);

  /// No description provided for @filesDeniedRow.
  ///
  /// In en, this message translates to:
  /// **'Permission denied · {owner}'**
  String filesDeniedRow(String owner);

  /// No description provided for @filesSortName.
  ///
  /// In en, this message translates to:
  /// **'Name'**
  String get filesSortName;

  /// No description provided for @filesSortSize.
  ///
  /// In en, this message translates to:
  /// **'Size'**
  String get filesSortSize;

  /// No description provided for @filesSortDate.
  ///
  /// In en, this message translates to:
  /// **'Date modified'**
  String get filesSortDate;

  /// No description provided for @filesMenuHidden.
  ///
  /// In en, this message translates to:
  /// **'Show hidden files'**
  String get filesMenuHidden;

  /// No description provided for @filesMenuSortBy.
  ///
  /// In en, this message translates to:
  /// **'Sort by'**
  String get filesMenuSortBy;

  /// No description provided for @filesMenuRefresh.
  ///
  /// In en, this message translates to:
  /// **'Refresh'**
  String get filesMenuRefresh;

  /// No description provided for @filesActOpen.
  ///
  /// In en, this message translates to:
  /// **'Open'**
  String get filesActOpen;

  /// No description provided for @filesActDownload.
  ///
  /// In en, this message translates to:
  /// **'Download'**
  String get filesActDownload;

  /// No description provided for @filesActDownloadHint.
  ///
  /// In en, this message translates to:
  /// **'To {folder}'**
  String filesActDownloadHint(String folder);

  /// No description provided for @filesActPreview.
  ///
  /// In en, this message translates to:
  /// **'Preview'**
  String get filesActPreview;

  /// No description provided for @filesActGoToTarget.
  ///
  /// In en, this message translates to:
  /// **'Go to target'**
  String get filesActGoToTarget;

  /// No description provided for @filesActCopyPath.
  ///
  /// In en, this message translates to:
  /// **'Copy path'**
  String get filesActCopyPath;

  /// No description provided for @filesPathCopied.
  ///
  /// In en, this message translates to:
  /// **'Path copied'**
  String get filesPathCopied;

  /// No description provided for @filesEmptyTitle.
  ///
  /// In en, this message translates to:
  /// **'This folder is empty'**
  String get filesEmptyTitle;

  /// No description provided for @filesEmptyHidden.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 hidden item} other{{count} hidden items}}'**
  String filesEmptyHidden(int count);

  /// No description provided for @filesDeniedTitle.
  ///
  /// In en, this message translates to:
  /// **'Permission denied'**
  String get filesDeniedTitle;

  /// No description provided for @filesDeniedOwned.
  ///
  /// In en, this message translates to:
  /// **' belongs to {owner} ({mode}). Files never uses sudo.'**
  String filesDeniedOwned(String owner, String mode);

  /// No description provided for @filesDeniedPlain.
  ///
  /// In en, this message translates to:
  /// **' can\'t be opened as your user. Files never uses sudo.'**
  String get filesDeniedPlain;

  /// No description provided for @filesGoRoot.
  ///
  /// In en, this message translates to:
  /// **'Go to /'**
  String get filesGoRoot;

  /// No description provided for @filesGoHome.
  ///
  /// In en, this message translates to:
  /// **'Go to home folder'**
  String get filesGoHome;

  /// No description provided for @filesNotFoundTitle.
  ///
  /// In en, this message translates to:
  /// **'Folder not found'**
  String get filesNotFoundTitle;

  /// No description provided for @filesErrorTitle.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t open this folder'**
  String get filesErrorTitle;

  /// No description provided for @filesRetry.
  ///
  /// In en, this message translates to:
  /// **'Retry'**
  String get filesRetry;

  /// No description provided for @filesReconnecting.
  ///
  /// In en, this message translates to:
  /// **'Reconnecting · attempt {n}'**
  String filesReconnecting(int n);

  /// No description provided for @filesNextIn.
  ///
  /// In en, this message translates to:
  /// **'next in {s} s'**
  String filesNextIn(int s);

  /// No description provided for @filesNotSetUpTitle.
  ///
  /// In en, this message translates to:
  /// **'Set up the terminal first'**
  String get filesNotSetUpTitle;

  /// No description provided for @filesNotSetUpBody.
  ///
  /// In en, this message translates to:
  /// **'Files uses the terminal\'s connection to your desktop: this phone\'s key, the host and the trusted host key.'**
  String get filesNotSetUpBody;

  /// No description provided for @filesOpenTerminal.
  ///
  /// In en, this message translates to:
  /// **'Open Terminal'**
  String get filesOpenTerminal;

  /// No description provided for @filesHostKeyTitle.
  ///
  /// In en, this message translates to:
  /// **'The desktop\'s host key changed'**
  String get filesHostKeyTitle;

  /// No description provided for @filesHostKeyBody.
  ///
  /// In en, this message translates to:
  /// **'Files won\'t connect until the terminal trusts the desktop again. The Terminal tab shows the details.'**
  String get filesHostKeyBody;

  /// No description provided for @filesKeyDeniedTitle.
  ///
  /// In en, this message translates to:
  /// **'The desktop refused this phone\'s key'**
  String get filesKeyDeniedTitle;

  /// No description provided for @filesKeyDeniedBody.
  ///
  /// In en, this message translates to:
  /// **'Check that the key line is still in authorized_keys (Terminal settings show it).'**
  String get filesKeyDeniedBody;

  /// No description provided for @filesLockTitle.
  ///
  /// In en, this message translates to:
  /// **'Unlock Files'**
  String get filesLockTitle;

  /// No description provided for @filesLockBody.
  ///
  /// In en, this message translates to:
  /// **'Locked after 15 min of inactivity. One unlock opens Files and the Terminal.'**
  String get filesLockBody;

  /// No description provided for @filesUnlockReason.
  ///
  /// In en, this message translates to:
  /// **'Unlock Delve Files'**
  String get filesUnlockReason;

  /// No description provided for @filesTransfers.
  ///
  /// In en, this message translates to:
  /// **'Transfers'**
  String get filesTransfers;

  /// No description provided for @filesTransferChip.
  ///
  /// In en, this message translates to:
  /// **'{n} of {total}'**
  String filesTransferChip(int n, int total);

  /// No description provided for @filesTransfersSummary.
  ///
  /// In en, this message translates to:
  /// **'{active} running · {done} done'**
  String filesTransfersSummary(int active, int done);

  /// No description provided for @filesClearFinished.
  ///
  /// In en, this message translates to:
  /// **'Clear finished'**
  String get filesClearFinished;

  /// No description provided for @filesTransferQueued.
  ///
  /// In en, this message translates to:
  /// **'Queued'**
  String get filesTransferQueued;

  /// No description provided for @filesTransferDone.
  ///
  /// In en, this message translates to:
  /// **'Done'**
  String get filesTransferDone;

  /// No description provided for @filesTransferFailed.
  ///
  /// In en, this message translates to:
  /// **'Failed'**
  String get filesTransferFailed;

  /// No description provided for @filesTransferCancelled.
  ///
  /// In en, this message translates to:
  /// **'Cancelled'**
  String get filesTransferCancelled;

  /// No description provided for @filesTransferOf.
  ///
  /// In en, this message translates to:
  /// **'{done} of {total}'**
  String filesTransferOf(String done, String total);

  /// No description provided for @filesTransferIn.
  ///
  /// In en, this message translates to:
  /// **'in {folder}'**
  String filesTransferIn(String folder);

  /// No description provided for @filesTransferCancel.
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get filesTransferCancel;

  /// No description provided for @filesTransferRetry.
  ///
  /// In en, this message translates to:
  /// **'Retry'**
  String get filesTransferRetry;

  /// No description provided for @filesOpen.
  ///
  /// In en, this message translates to:
  /// **'Open'**
  String get filesOpen;

  /// No description provided for @filesSaved.
  ///
  /// In en, this message translates to:
  /// **'Saved to {folder}'**
  String filesSaved(String folder);

  /// No description provided for @filesNoApp.
  ///
  /// In en, this message translates to:
  /// **'No app on this phone opens this file'**
  String get filesNoApp;

  /// No description provided for @filesDownloadFailed.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t download {name}: {reason}'**
  String filesDownloadFailed(String name, String reason);

  /// No description provided for @filesDownloadQueued.
  ///
  /// In en, this message translates to:
  /// **'Downloading to {folder}'**
  String filesDownloadQueued(String folder);

  /// No description provided for @filesLineNumbers.
  ///
  /// In en, this message translates to:
  /// **'Line numbers'**
  String get filesLineNumbers;

  /// No description provided for @filesPreviewFailed.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t read the file'**
  String get filesPreviewFailed;

  /// No description provided for @filesPreviewTooBig.
  ///
  /// In en, this message translates to:
  /// **'Too big to preview here'**
  String get filesPreviewTooBig;

  /// No description provided for @filesPreviewBinary.
  ///
  /// In en, this message translates to:
  /// **'Not a text file'**
  String get filesPreviewBinary;

  /// No description provided for @filesPreviewBinaryBody.
  ///
  /// In en, this message translates to:
  /// **'Download it to open it in another app.'**
  String get filesPreviewBinaryBody;

  /// No description provided for @filesPreviewCut.
  ///
  /// In en, this message translates to:
  /// **'Read-only · the first 1 MB'**
  String get filesPreviewCut;

  /// No description provided for @filesPreviewInfo.
  ///
  /// In en, this message translates to:
  /// **'{lines, plural, =1{Read-only · 1 line · UTF-8} other{Read-only · {lines} lines · UTF-8}}'**
  String filesPreviewInfo(int lines);

  /// No description provided for @filesPreviewPosition.
  ///
  /// In en, this message translates to:
  /// **'{index} / {count}'**
  String filesPreviewPosition(int index, int count);

  /// No description provided for @filesPdfPage.
  ///
  /// In en, this message translates to:
  /// **'Page {page} / {count}'**
  String filesPdfPage(int page, int count);

  /// No description provided for @filesPdfLocked.
  ///
  /// In en, this message translates to:
  /// **'Password-protected PDF'**
  String get filesPdfLocked;

  /// No description provided for @filesPdfLockedBody.
  ///
  /// In en, this message translates to:
  /// **'The phone\'s viewer can\'t open PDFs with a password. Download it and open it in another app.'**
  String get filesPdfLockedBody;

  /// No description provided for @filesPdfBroken.
  ///
  /// In en, this message translates to:
  /// **'Can\'t read this PDF'**
  String get filesPdfBroken;

  /// No description provided for @filesPdfBrokenBody.
  ///
  /// In en, this message translates to:
  /// **'It may be damaged, or not really a PDF. Download it to try another app.'**
  String get filesPdfBrokenBody;

  /// No description provided for @filesUpload.
  ///
  /// In en, this message translates to:
  /// **'Upload'**
  String get filesUpload;

  /// No description provided for @filesUploadTo.
  ///
  /// In en, this message translates to:
  /// **'Upload to {folder}'**
  String filesUploadTo(String folder);

  /// No description provided for @filesUploadPhotosHint.
  ///
  /// In en, this message translates to:
  /// **'From the gallery'**
  String get filesUploadPhotosHint;

  /// No description provided for @filesUploadCameraHint.
  ///
  /// In en, this message translates to:
  /// **'Take a photo'**
  String get filesUploadCameraHint;

  /// No description provided for @filesUploadFiles.
  ///
  /// In en, this message translates to:
  /// **'Files'**
  String get filesUploadFiles;

  /// No description provided for @filesUploadFilesHint.
  ///
  /// In en, this message translates to:
  /// **'Phone storage, Drive…'**
  String get filesUploadFilesHint;

  /// No description provided for @filesUploaded.
  ///
  /// In en, this message translates to:
  /// **'Uploaded to {folder}'**
  String filesUploaded(String folder);

  /// No description provided for @filesUploadFailed.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t upload: {reason}'**
  String filesUploadFailed(String reason);

  /// No description provided for @filesUploadFailedFile.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t upload {name}: {reason}'**
  String filesUploadFailedFile(String name, String reason);

  /// No description provided for @filesShowFolder.
  ///
  /// In en, this message translates to:
  /// **'Show folder'**
  String get filesShowFolder;

  /// No description provided for @filesNewFolder.
  ///
  /// In en, this message translates to:
  /// **'New folder'**
  String get filesNewFolder;

  /// No description provided for @filesCreate.
  ///
  /// In en, this message translates to:
  /// **'Create'**
  String get filesCreate;

  /// No description provided for @filesRename.
  ///
  /// In en, this message translates to:
  /// **'Rename'**
  String get filesRename;

  /// No description provided for @filesRenameAction.
  ///
  /// In en, this message translates to:
  /// **'Rename'**
  String get filesRenameAction;

  /// No description provided for @filesNameEmpty.
  ///
  /// In en, this message translates to:
  /// **'Enter a name'**
  String get filesNameEmpty;

  /// No description provided for @filesNameDots.
  ///
  /// In en, this message translates to:
  /// **'“.” and “..” can\'t be names'**
  String get filesNameDots;

  /// No description provided for @filesNameSlash.
  ///
  /// In en, this message translates to:
  /// **'A name can\'t contain /'**
  String get filesNameSlash;

  /// No description provided for @filesNameTooLong.
  ///
  /// In en, this message translates to:
  /// **'Too long: 255 bytes at most'**
  String get filesNameTooLong;

  /// No description provided for @filesNameTaken.
  ///
  /// In en, this message translates to:
  /// **'{name} already exists here'**
  String filesNameTaken(String name);

  /// No description provided for @filesWriteDenied.
  ///
  /// In en, this message translates to:
  /// **'Permission denied (Files never uses sudo)'**
  String get filesWriteDenied;

  /// No description provided for @filesWriteOffline.
  ///
  /// In en, this message translates to:
  /// **'No connection to the desktop'**
  String get filesWriteOffline;

  /// No description provided for @filesFolder.
  ///
  /// In en, this message translates to:
  /// **'Folder'**
  String get filesFolder;

  /// No description provided for @filesConflictTitle.
  ///
  /// In en, this message translates to:
  /// **' already exists here'**
  String get filesConflictTitle;

  /// No description provided for @filesConflictHere.
  ///
  /// In en, this message translates to:
  /// **'Here'**
  String get filesConflictHere;

  /// No description provided for @filesConflictIncoming.
  ///
  /// In en, this message translates to:
  /// **'New'**
  String get filesConflictIncoming;

  /// No description provided for @filesConflictSkip.
  ///
  /// In en, this message translates to:
  /// **'Skip'**
  String get filesConflictSkip;

  /// No description provided for @filesConflictSkipHint.
  ///
  /// In en, this message translates to:
  /// **'Keep the one here, leave this one out'**
  String get filesConflictSkipHint;

  /// No description provided for @filesConflictReplace.
  ///
  /// In en, this message translates to:
  /// **'Replace'**
  String get filesConflictReplace;

  /// No description provided for @filesConflictReplaceHint.
  ///
  /// In en, this message translates to:
  /// **'The one here goes to the desktop\'s trash'**
  String get filesConflictReplaceHint;

  /// No description provided for @filesConflictReplaceFolder.
  ///
  /// In en, this message translates to:
  /// **'A folder is never replaced'**
  String get filesConflictReplaceFolder;

  /// No description provided for @filesConflictKeepBoth.
  ///
  /// In en, this message translates to:
  /// **'Keep both'**
  String get filesConflictKeepBoth;

  /// No description provided for @filesConflictKeepBothHint.
  ///
  /// In en, this message translates to:
  /// **'Saves as {name}'**
  String filesConflictKeepBothHint(String name);

  /// No description provided for @filesConflictAll.
  ///
  /// In en, this message translates to:
  /// **'Apply to all {count} conflicts'**
  String filesConflictAll(int count);

  /// No description provided for @filesConflictCancelUpload.
  ///
  /// In en, this message translates to:
  /// **'Cancel upload'**
  String get filesConflictCancelUpload;

  /// No description provided for @filesActTrash.
  ///
  /// In en, this message translates to:
  /// **'Move to trash'**
  String get filesActTrash;

  /// No description provided for @filesActDeleteForever.
  ///
  /// In en, this message translates to:
  /// **'Delete permanently…'**
  String get filesActDeleteForever;

  /// No description provided for @filesTrashed.
  ///
  /// In en, this message translates to:
  /// **'{name} moved to the trash'**
  String filesTrashed(String name);

  /// No description provided for @filesUndo.
  ///
  /// In en, this message translates to:
  /// **'Undo'**
  String get filesUndo;

  /// No description provided for @filesTrashFailed.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t move to the trash: {reason}'**
  String filesTrashFailed(String reason);

  /// No description provided for @filesDeleteForeverTitle.
  ///
  /// In en, this message translates to:
  /// **'Delete permanently?'**
  String get filesDeleteForeverTitle;

  /// No description provided for @filesDeleteForever.
  ///
  /// In en, this message translates to:
  /// **'Delete permanently'**
  String get filesDeleteForever;

  /// No description provided for @filesNoTrashBody.
  ///
  /// In en, this message translates to:
  /// **'Only your home folder has a trash. Files outside it are deleted at once, and this can\'t be undone.'**
  String get filesNoTrashBody;

  /// No description provided for @filesNoTrashOtherFs.
  ///
  /// In en, this message translates to:
  /// **'This is on another filesystem than your home folder\'s trash, so it can\'t go there. It is deleted at once, and this can\'t be undone.'**
  String get filesNoTrashOtherFs;

  /// No description provided for @filesDeleted.
  ///
  /// In en, this message translates to:
  /// **'{name} deleted'**
  String filesDeleted(String name);

  /// No description provided for @filesDeleteFailed.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t delete: {reason}'**
  String filesDeleteFailed(String reason);

  /// No description provided for @filesTrash.
  ///
  /// In en, this message translates to:
  /// **'Trash'**
  String get filesTrash;

  /// No description provided for @filesTrashCount.
  ///
  /// In en, this message translates to:
  /// **'Trash ({count})'**
  String filesTrashCount(int count);

  /// No description provided for @trashShared.
  ///
  /// In en, this message translates to:
  /// **'shared with the desktop\'s file managers'**
  String get trashShared;

  /// No description provided for @trashNoneTitle.
  ///
  /// In en, this message translates to:
  /// **'The trash is empty'**
  String get trashNoneTitle;

  /// No description provided for @trashNoneBody.
  ///
  /// In en, this message translates to:
  /// **'The desktop\'s file managers use the same trash.'**
  String get trashNoneBody;

  /// No description provided for @trashErrorTitle.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t read the trash'**
  String get trashErrorTitle;

  /// No description provided for @trashDeletedAt.
  ///
  /// In en, this message translates to:
  /// **'Deleted {time}'**
  String trashDeletedAt(String time);

  /// No description provided for @trashRestore.
  ///
  /// In en, this message translates to:
  /// **'Restore'**
  String get trashRestore;

  /// No description provided for @trashRestoreTo.
  ///
  /// In en, this message translates to:
  /// **'Restore to {folder}'**
  String trashRestoreTo(String folder);

  /// No description provided for @trashRestored.
  ///
  /// In en, this message translates to:
  /// **'{name} restored to {folder}'**
  String trashRestored(String name, String folder);

  /// No description provided for @trashRestoreFailed.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t restore: {reason}'**
  String trashRestoreFailed(String reason);

  /// No description provided for @trashDeleteBody.
  ///
  /// In en, this message translates to:
  /// **'It is deleted from the desktop\'s trash for good. This can\'t be undone.'**
  String get trashDeleteBody;

  /// No description provided for @trashEmpty.
  ///
  /// In en, this message translates to:
  /// **'Empty trash'**
  String get trashEmpty;

  /// No description provided for @trashEmptyTitle.
  ///
  /// In en, this message translates to:
  /// **'Empty the trash?'**
  String get trashEmptyTitle;

  /// No description provided for @trashEmptyBody.
  ///
  /// In en, this message translates to:
  /// **'Everything in the desktop\'s trash is deleted for good, also what was deleted on the desktop. This can\'t be undone.'**
  String get trashEmptyBody;

  /// No description provided for @trashEmptySure.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{I understand this item will be gone for good} other{I understand these {count} items will be gone for good}}'**
  String trashEmptySure(int count);

  /// No description provided for @trashEmptied.
  ///
  /// In en, this message translates to:
  /// **'Trash emptied'**
  String get trashEmptied;

  /// No description provided for @saveTitle.
  ///
  /// In en, this message translates to:
  /// **'Save to desktop folder'**
  String get saveTitle;

  /// No description provided for @saveFiles.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 file} other{{count} files}}'**
  String saveFiles(int count);

  /// No description provided for @saveHere.
  ///
  /// In en, this message translates to:
  /// **'Save here'**
  String get saveHere;

  /// No description provided for @shareSaveSection.
  ///
  /// In en, this message translates to:
  /// **'Save to the desktop'**
  String get shareSaveSection;

  /// No description provided for @shareSaveToDesktop.
  ///
  /// In en, this message translates to:
  /// **'Save to desktop folder'**
  String get shareSaveToDesktop;

  /// No description provided for @shareSaveNotSetUp.
  ///
  /// In en, this message translates to:
  /// **'Set up the terminal first'**
  String get shareSaveNotSetUp;

  /// No description provided for @shareSaveNoFiles.
  ///
  /// In en, this message translates to:
  /// **'Only photos and files can be saved'**
  String get shareSaveNoFiles;

  /// No description provided for @shareSaveChoose.
  ///
  /// In en, this message translates to:
  /// **'Choose a folder on the desktop'**
  String get shareSaveChoose;

  /// No description provided for @shareSaveLast.
  ///
  /// In en, this message translates to:
  /// **'Choose a folder · last used {folder}'**
  String shareSaveLast(String folder);

  /// No description provided for @editorEdit.
  ///
  /// In en, this message translates to:
  /// **'Edit'**
  String get editorEdit;

  /// No description provided for @editorEditTooBig.
  ///
  /// In en, this message translates to:
  /// **'Over 1 MB – download it'**
  String get editorEditTooBig;

  /// No description provided for @editorSave.
  ///
  /// In en, this message translates to:
  /// **'Save'**
  String get editorSave;

  /// No description provided for @editorSaving.
  ///
  /// In en, this message translates to:
  /// **'Saving…'**
  String get editorSaving;

  /// No description provided for @editorUndo.
  ///
  /// In en, this message translates to:
  /// **'Undo'**
  String get editorUndo;

  /// No description provided for @editorRedo.
  ///
  /// In en, this message translates to:
  /// **'Redo'**
  String get editorRedo;

  /// No description provided for @editorMore.
  ///
  /// In en, this message translates to:
  /// **'More'**
  String get editorMore;

  /// No description provided for @editorWrap.
  ///
  /// In en, this message translates to:
  /// **'Wrap lines'**
  String get editorWrap;

  /// No description provided for @editorFindLater.
  ///
  /// In en, this message translates to:
  /// **'Find · later'**
  String get editorFindLater;

  /// No description provided for @editorReload.
  ///
  /// In en, this message translates to:
  /// **'Reload from desktop'**
  String get editorReload;

  /// No description provided for @editorReloadFailed.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t reload: {reason}'**
  String editorReloadFailed(String reason);

  /// No description provided for @editorDiscardChanges.
  ///
  /// In en, this message translates to:
  /// **'Discard changes'**
  String get editorDiscardChanges;

  /// No description provided for @editorEdited.
  ///
  /// In en, this message translates to:
  /// **'Edited'**
  String get editorEdited;

  /// No description provided for @editorUnsaved.
  ///
  /// In en, this message translates to:
  /// **'{name}, unsaved changes'**
  String editorUnsaved(String name);

  /// No description provided for @editorStatusEditing.
  ///
  /// In en, this message translates to:
  /// **'Editing'**
  String get editorStatusEditing;

  /// No description provided for @editorStatusSaved.
  ///
  /// In en, this message translates to:
  /// **'Saved {time}'**
  String editorStatusSaved(String time);

  /// No description provided for @editorStatusNotSaved.
  ///
  /// In en, this message translates to:
  /// **'Not saved'**
  String get editorStatusNotSaved;

  /// No description provided for @editorStatusOffline.
  ///
  /// In en, this message translates to:
  /// **'Offline · Save is back when connected'**
  String get editorStatusOffline;

  /// No description provided for @editorPosition.
  ///
  /// In en, this message translates to:
  /// **'Ln {line}, Col {col}'**
  String editorPosition(int line, int col);

  /// No description provided for @editorLines.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 line} other{{count} lines}}'**
  String editorLines(int count);

  /// No description provided for @editorChanged.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 line changed} other{{count} lines changed}}'**
  String editorChanged(int count);

  /// No description provided for @editorSaved.
  ///
  /// In en, this message translates to:
  /// **'Saved to the desktop'**
  String get editorSaved;

  /// No description provided for @editorSaveFailed.
  ///
  /// In en, this message translates to:
  /// **'Not saved: {reason}'**
  String editorSaveFailed(String reason);

  /// No description provided for @editorBlockTooBig.
  ///
  /// In en, this message translates to:
  /// **'Over 1 MB: shown in part, not editable'**
  String get editorBlockTooBig;

  /// No description provided for @editorBlockNotText.
  ///
  /// In en, this message translates to:
  /// **'Not UTF-8 text: not editable'**
  String get editorBlockNotText;

  /// No description provided for @editorBlockReadOnly.
  ///
  /// In en, this message translates to:
  /// **'Read-only for {user}'**
  String editorBlockReadOnly(String user);

  /// No description provided for @editorInfoNotText.
  ///
  /// In en, this message translates to:
  /// **'{lines, plural, =1{Read-only · 1 line · not UTF-8} other{Read-only · {lines} lines · not UTF-8}}'**
  String editorInfoNotText(int lines);

  /// No description provided for @editorOpenInTerminal.
  ///
  /// In en, this message translates to:
  /// **'Open in terminal'**
  String get editorOpenInTerminal;

  /// No description provided for @editorDenied.
  ///
  /// In en, this message translates to:
  /// **'{folder} doesn\'t let {user} save here'**
  String editorDenied(String user, String folder);

  /// No description provided for @editorSaveCopy.
  ///
  /// In en, this message translates to:
  /// **'Save a copy to ~'**
  String get editorSaveCopy;

  /// No description provided for @editorCopyAll.
  ///
  /// In en, this message translates to:
  /// **'Copy all'**
  String get editorCopyAll;

  /// No description provided for @editorCopied.
  ///
  /// In en, this message translates to:
  /// **'Copied the whole file'**
  String get editorCopied;

  /// No description provided for @editorCopySaved.
  ///
  /// In en, this message translates to:
  /// **'Copy saved as {path}'**
  String editorCopySaved(String path);

  /// No description provided for @editorConflictTitle.
  ///
  /// In en, this message translates to:
  /// **' changed on the desktop'**
  String get editorConflictTitle;

  /// No description provided for @editorConflictDesktop.
  ///
  /// In en, this message translates to:
  /// **'On the desktop'**
  String get editorConflictDesktop;

  /// No description provided for @editorConflictOpened.
  ///
  /// In en, this message translates to:
  /// **'When you opened it'**
  String get editorConflictOpened;

  /// No description provided for @editorConflictYours.
  ///
  /// In en, this message translates to:
  /// **'Your edit'**
  String get editorConflictYours;

  /// No description provided for @editorConflictDeleted.
  ///
  /// In en, this message translates to:
  /// **'deleted'**
  String get editorConflictDeleted;

  /// No description provided for @editorOverwrite.
  ///
  /// In en, this message translates to:
  /// **'Overwrite'**
  String get editorOverwrite;

  /// No description provided for @editorOverwriteHint.
  ///
  /// In en, this message translates to:
  /// **'Save your edit over the desktop\'s version'**
  String get editorOverwriteHint;

  /// No description provided for @editorReloadHint.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =0{Load the desktop\'s version} =1{Load the desktop\'s version · 1 changed line lost} other{Load the desktop\'s version · {count} changed lines lost}}'**
  String editorReloadHint(int count);

  /// No description provided for @editorDiscardTitle.
  ///
  /// In en, this message translates to:
  /// **'Discard changes?'**
  String get editorDiscardTitle;

  /// No description provided for @editorDiscardBody.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 changed line in {name} is not saved to the desktop.} other{{count} changed lines in {name} are not saved to the desktop.}}'**
  String editorDiscardBody(int count, String name);

  /// No description provided for @editorDiscardAction.
  ///
  /// In en, this message translates to:
  /// **'Discard'**
  String get editorDiscardAction;

  /// No description provided for @editorKeepEditing.
  ///
  /// In en, this message translates to:
  /// **'Keep editing'**
  String get editorKeepEditing;

  /// No description provided for @editorDone.
  ///
  /// In en, this message translates to:
  /// **'Done'**
  String get editorDone;

  /// No description provided for @editorLockedBody.
  ///
  /// In en, this message translates to:
  /// **'Your edit is kept. Unlock to go on.'**
  String get editorLockedBody;

  /// No description provided for @editorKeyTab.
  ///
  /// In en, this message translates to:
  /// **'Tab, 4 spaces'**
  String get editorKeyTab;

  /// No description provided for @editorKeyLeft.
  ///
  /// In en, this message translates to:
  /// **'Left'**
  String get editorKeyLeft;

  /// No description provided for @editorKeyRight.
  ///
  /// In en, this message translates to:
  /// **'Right'**
  String get editorKeyRight;

  /// No description provided for @editorKeyUp.
  ///
  /// In en, this message translates to:
  /// **'Up'**
  String get editorKeyUp;

  /// No description provided for @editorKeyDown.
  ///
  /// In en, this message translates to:
  /// **'Down'**
  String get editorKeyDown;

  /// No description provided for @editorKeyHome.
  ///
  /// In en, this message translates to:
  /// **'Line start'**
  String get editorKeyHome;

  /// No description provided for @editorKeyEnd.
  ///
  /// In en, this message translates to:
  /// **'Line end'**
  String get editorKeyEnd;

  /// No description provided for @filesActCopy.
  ///
  /// In en, this message translates to:
  /// **'Copy'**
  String get filesActCopy;

  /// No description provided for @filesActMove.
  ///
  /// In en, this message translates to:
  /// **'Move'**
  String get filesActMove;

  /// No description provided for @filesActDownloadFolderHint.
  ///
  /// In en, this message translates to:
  /// **'To {folder}, with its folders'**
  String filesActDownloadFolderHint(String folder);

  /// No description provided for @filesSelected.
  ///
  /// In en, this message translates to:
  /// **'{count} selected'**
  String filesSelected(int count);

  /// No description provided for @filesSelectedOf.
  ///
  /// In en, this message translates to:
  /// **'{count} of {total} selected'**
  String filesSelectedOf(int count, int total);

  /// No description provided for @filesSelectAll.
  ///
  /// In en, this message translates to:
  /// **'Select all'**
  String get filesSelectAll;

  /// No description provided for @filesCopyPaths.
  ///
  /// In en, this message translates to:
  /// **'Copy paths'**
  String get filesCopyPaths;

  /// No description provided for @filesPathsCopied.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{Path copied} other{{count} paths copied}}'**
  String filesPathsCopied(int count);

  /// No description provided for @filesPaste.
  ///
  /// In en, this message translates to:
  /// **'Paste'**
  String get filesPaste;

  /// No description provided for @filesPasteCopyTitle.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{Copy 1 item here} other{Copy {count} items here}}'**
  String filesPasteCopyTitle(int count);

  /// No description provided for @filesPasteMoveTitle.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{Move 1 item here} other{Move {count} items here}}'**
  String filesPasteMoveTitle(int count);

  /// No description provided for @filesPasteFrom.
  ///
  /// In en, this message translates to:
  /// **'from {folder}'**
  String filesPasteFrom(String folder);

  /// No description provided for @filesPasteSameFolder.
  ///
  /// In en, this message translates to:
  /// **'Already in this folder – open another one'**
  String get filesPasteSameFolder;

  /// No description provided for @filesPasteIntoItself.
  ///
  /// In en, this message translates to:
  /// **'Can\'t go into itself – open another folder'**
  String get filesPasteIntoItself;

  /// No description provided for @filesPasteFailed.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t paste: {reason}'**
  String filesPasteFailed(String reason);

  /// No description provided for @filesConflictCancelPaste.
  ///
  /// In en, this message translates to:
  /// **'Cancel paste'**
  String get filesConflictCancelPaste;

  /// No description provided for @filesMovedHere.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{Moved 1 item here} other{Moved {count} items here}}'**
  String filesMovedHere(int count);

  /// No description provided for @filesMoveFailed.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t move {name}: {reason}'**
  String filesMoveFailed(String name, String reason);

  /// No description provided for @filesCopiedTo.
  ///
  /// In en, this message translates to:
  /// **'Copied to {folder}'**
  String filesCopiedTo(String folder);

  /// No description provided for @filesMovedTo.
  ///
  /// In en, this message translates to:
  /// **'Moved to {folder}'**
  String filesMovedTo(String folder);

  /// No description provided for @filesMovedSourceKept.
  ///
  /// In en, this message translates to:
  /// **'Copied to {folder}, but the original stayed: {reason}'**
  String filesMovedSourceKept(String folder, String reason);

  /// No description provided for @filesCopyFailed.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t copy {name}: {reason}'**
  String filesCopyFailed(String name, String reason);

  /// No description provided for @filesTrashedCount.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 item moved to the trash} other{{count} items moved to the trash}}'**
  String filesTrashedCount(int count);

  /// No description provided for @filesTrashFailedName.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t move {name} to the trash: {reason}'**
  String filesTrashFailedName(String name, String reason);

  /// No description provided for @filesDeletedCount.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 item deleted} other{{count} items deleted}}'**
  String filesDeletedCount(int count);

  /// No description provided for @filesDeleteFailedName.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t delete {name}: {reason}'**
  String filesDeleteFailedName(String name, String reason);

  /// No description provided for @filesTransferReading.
  ///
  /// In en, this message translates to:
  /// **'Reading'**
  String get filesTransferReading;

  /// No description provided for @filesTransferFound.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 file found} other{{count} files found}}'**
  String filesTransferFound(int count);

  /// No description provided for @filesTransferFiles.
  ///
  /// In en, this message translates to:
  /// **'{done} of {total} files'**
  String filesTransferFiles(int done, int total);

  /// No description provided for @filesTransferFilesDone.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 file} other{{count} files}}'**
  String filesTransferFilesDone(int count);

  /// No description provided for @filesTransferUnreadable.
  ///
  /// In en, this message translates to:
  /// **'{count} unreadable'**
  String filesTransferUnreadable(int count);

  /// No description provided for @filesTransferLeftOut.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 link left out} other{{count} links left out}}'**
  String filesTransferLeftOut(int count);

  /// No description provided for @filesNoticeDownloading.
  ///
  /// In en, this message translates to:
  /// **'Downloading {name}'**
  String filesNoticeDownloading(String name);

  /// No description provided for @filesNoticeUploading.
  ///
  /// In en, this message translates to:
  /// **'Uploading {name}'**
  String filesNoticeUploading(String name);

  /// No description provided for @filesNoticeCopying.
  ///
  /// In en, this message translates to:
  /// **'Copying {name}'**
  String filesNoticeCopying(String name);

  /// No description provided for @filesNoticeMoving.
  ///
  /// In en, this message translates to:
  /// **'Moving {name}'**
  String filesNoticeMoving(String name);

  /// No description provided for @filesNoticeWaiting.
  ///
  /// In en, this message translates to:
  /// **'Waiting for the desktop'**
  String get filesNoticeWaiting;

  /// No description provided for @filesNoticeQueued.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 transfer queued} other{{count} transfers queued}}'**
  String filesNoticeQueued(int count);

  /// No description provided for @filesNoticeCancelAll.
  ///
  /// In en, this message translates to:
  /// **'Cancel all'**
  String get filesNoticeCancelAll;

  /// No description provided for @filesNoticeFinished.
  ///
  /// In en, this message translates to:
  /// **'Transfers finished'**
  String get filesNoticeFinished;

  /// No description provided for @filesNoticeAllFailed.
  ///
  /// In en, this message translates to:
  /// **'Transfers failed'**
  String get filesNoticeAllFailed;

  /// No description provided for @filesNoticeDone.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 transfer done} other{{count} transfers done}}'**
  String filesNoticeDone(int count);

  /// No description provided for @filesNoticeFailed.
  ///
  /// In en, this message translates to:
  /// **'{count} failed'**
  String filesNoticeFailed(int count);

  /// No description provided for @filesNoticeItems.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 item} other{{count} items}}'**
  String filesNoticeItems(int count);

  /// No description provided for @chatsFilterAll.
  ///
  /// In en, this message translates to:
  /// **'All'**
  String get chatsFilterAll;

  /// No description provided for @chatsFilterAgent.
  ///
  /// In en, this message translates to:
  /// **'Agent'**
  String get chatsFilterAgent;

  /// No description provided for @chatsFilterGeneral.
  ///
  /// In en, this message translates to:
  /// **'General'**
  String get chatsFilterGeneral;

  /// No description provided for @chatsFilterLabel.
  ///
  /// In en, this message translates to:
  /// **'Show {kind} chats'**
  String chatsFilterLabel(String kind);

  /// No description provided for @generalMarker.
  ///
  /// In en, this message translates to:
  /// **'General · {model}'**
  String generalMarker(String model);

  /// No description provided for @chatsGeneralEmpty.
  ///
  /// In en, this message translates to:
  /// **'No General chats yet'**
  String get chatsGeneralEmpty;

  /// No description provided for @chatsGeneralWorks.
  ///
  /// In en, this message translates to:
  /// **'General chats work as usual.'**
  String get chatsGeneralWorks;

  /// No description provided for @newChatAgent.
  ///
  /// In en, this message translates to:
  /// **'Agent'**
  String get newChatAgent;

  /// No description provided for @newChatAgentSub.
  ///
  /// In en, this message translates to:
  /// **'Local model on your desktop\nTools, files and memory'**
  String get newChatAgentSub;

  /// No description provided for @newChatGeneral.
  ///
  /// In en, this message translates to:
  /// **'General'**
  String get newChatGeneral;

  /// No description provided for @newChatGeneralSub.
  ///
  /// In en, this message translates to:
  /// **'Cloud models via OpenRouter\nStraight from this phone'**
  String get newChatGeneralSub;

  /// No description provided for @generalIntroVia.
  ///
  /// In en, this message translates to:
  /// **'via OpenRouter · straight from this phone'**
  String get generalIntroVia;

  /// No description provided for @generalIntroShield.
  ///
  /// In en, this message translates to:
  /// **'Zero data retention · nothing from your desktop'**
  String get generalIntroShield;

  /// No description provided for @generalNoKeyTitle.
  ///
  /// In en, this message translates to:
  /// **'Chat with cloud models'**
  String get generalNoKeyTitle;

  /// No description provided for @generalNoKeyBody.
  ///
  /// In en, this message translates to:
  /// **'Add an OpenRouter key to chat with cloud models straight from this phone.\nNothing from your desktop is sent.'**
  String get generalNoKeyBody;

  /// No description provided for @generalAddKey.
  ///
  /// In en, this message translates to:
  /// **'Add an OpenRouter key'**
  String get generalAddKey;

  /// No description provided for @generalComposerHint.
  ///
  /// In en, this message translates to:
  /// **'Message {model}…'**
  String generalComposerHint(String model);

  /// No description provided for @generalPickModel.
  ///
  /// In en, this message translates to:
  /// **'Pick a model'**
  String get generalPickModel;

  /// No description provided for @generalModelChipSemantics.
  ///
  /// In en, this message translates to:
  /// **'Model {model}, context {percent} percent, change model'**
  String generalModelChipSemantics(String model, int percent);

  /// No description provided for @generalModelChipEmpty.
  ///
  /// In en, this message translates to:
  /// **'Model {model}, change model'**
  String generalModelChipEmpty(String model);

  /// No description provided for @generalMenu.
  ///
  /// In en, this message translates to:
  /// **'Chat options'**
  String get generalMenu;

  /// No description provided for @generalMenuEffort.
  ///
  /// In en, this message translates to:
  /// **'Thinking effort'**
  String get generalMenuEffort;

  /// No description provided for @generalMenuRename.
  ///
  /// In en, this message translates to:
  /// **'Rename'**
  String get generalMenuRename;

  /// No description provided for @generalMenuArchive.
  ///
  /// In en, this message translates to:
  /// **'Archive'**
  String get generalMenuArchive;

  /// No description provided for @generalMenuDelete.
  ///
  /// In en, this message translates to:
  /// **'Delete'**
  String get generalMenuDelete;

  /// No description provided for @generalRenameTitle.
  ///
  /// In en, this message translates to:
  /// **'Rename chat'**
  String get generalRenameTitle;

  /// No description provided for @generalRenameSave.
  ///
  /// In en, this message translates to:
  /// **'Save'**
  String get generalRenameSave;

  /// No description provided for @generalDeleteTitle.
  ///
  /// In en, this message translates to:
  /// **'Delete this chat?'**
  String get generalDeleteTitle;

  /// No description provided for @generalDeleteBody.
  ///
  /// In en, this message translates to:
  /// **'Its messages and images are removed from this phone. This can\'t be undone.'**
  String get generalDeleteBody;

  /// No description provided for @generalDeleted.
  ///
  /// In en, this message translates to:
  /// **'Chat deleted'**
  String get generalDeleted;

  /// No description provided for @generalSwitched.
  ///
  /// In en, this message translates to:
  /// **'Switched to {model} · {time}'**
  String generalSwitched(String model, String time);

  /// No description provided for @generalWriting.
  ///
  /// In en, this message translates to:
  /// **'writing'**
  String get generalWriting;

  /// No description provided for @generalStopped.
  ///
  /// In en, this message translates to:
  /// **'Stopped'**
  String get generalStopped;

  /// No description provided for @generalFailed.
  ///
  /// In en, this message translates to:
  /// **'Failed'**
  String get generalFailed;

  /// No description provided for @generalTokens.
  ///
  /// In en, this message translates to:
  /// **'{count} tok'**
  String generalTokens(String count);

  /// No description provided for @generalAlwaysThinks.
  ///
  /// In en, this message translates to:
  /// **'{model} always thinks'**
  String generalAlwaysThinks(String model);

  /// No description provided for @generalThinkingEffort.
  ///
  /// In en, this message translates to:
  /// **'Thinking · {effort}'**
  String generalThinkingEffort(String effort);

  /// No description provided for @generalEffortTitle.
  ///
  /// In en, this message translates to:
  /// **'Thinking effort'**
  String get generalEffortTitle;

  /// No description provided for @generalEffortSub.
  ///
  /// In en, this message translates to:
  /// **'for {model} · applies to your next message'**
  String generalEffortSub(String model);

  /// No description provided for @generalEffortDefault.
  ///
  /// In en, this message translates to:
  /// **'Model default ({effort})'**
  String generalEffortDefault(String effort);

  /// No description provided for @generalEffortDefaultPlain.
  ///
  /// In en, this message translates to:
  /// **'Model default'**
  String get generalEffortDefaultPlain;

  /// No description provided for @generalEffortHint.
  ///
  /// In en, this message translates to:
  /// **'Long-press for the effort'**
  String get generalEffortHint;

  /// No description provided for @effortMinimal.
  ///
  /// In en, this message translates to:
  /// **'Minimal'**
  String get effortMinimal;

  /// No description provided for @effortLow.
  ///
  /// In en, this message translates to:
  /// **'Low'**
  String get effortLow;

  /// No description provided for @effortMedium.
  ///
  /// In en, this message translates to:
  /// **'Medium'**
  String get effortMedium;

  /// No description provided for @effortHigh.
  ///
  /// In en, this message translates to:
  /// **'High'**
  String get effortHigh;

  /// No description provided for @effortXhigh.
  ///
  /// In en, this message translates to:
  /// **'Extra high'**
  String get effortXhigh;

  /// No description provided for @effortMax.
  ///
  /// In en, this message translates to:
  /// **'Max'**
  String get effortMax;

  /// No description provided for @generalErrKey.
  ///
  /// In en, this message translates to:
  /// **'OpenRouter rejected the key'**
  String get generalErrKey;

  /// No description provided for @generalErrLimit.
  ///
  /// In en, this message translates to:
  /// **'Key limit reached'**
  String get generalErrLimit;

  /// No description provided for @generalErrNoProvider.
  ///
  /// In en, this message translates to:
  /// **'No zero-retention provider for this model'**
  String get generalErrNoProvider;

  /// No description provided for @generalErrRate.
  ///
  /// In en, this message translates to:
  /// **'Rate limited — try again in {seconds} s'**
  String generalErrRate(int seconds);

  /// No description provided for @generalErrRateNow.
  ///
  /// In en, this message translates to:
  /// **'Rate limited — try again'**
  String get generalErrRateNow;

  /// No description provided for @generalErrNetwork.
  ///
  /// In en, this message translates to:
  /// **'Couldn’t reach OpenRouter'**
  String get generalErrNetwork;

  /// No description provided for @generalErrBadRequest.
  ///
  /// In en, this message translates to:
  /// **'OpenRouter refused the request'**
  String get generalErrBadRequest;

  /// No description provided for @generalErrUpstream.
  ///
  /// In en, this message translates to:
  /// **'The model’s provider failed'**
  String get generalErrUpstream;

  /// No description provided for @generalErrUnknown.
  ///
  /// In en, this message translates to:
  /// **'The answer failed'**
  String get generalErrUnknown;

  /// No description provided for @generalOpenSettings.
  ///
  /// In en, this message translates to:
  /// **'Open settings'**
  String get generalOpenSettings;

  /// No description provided for @generalPickAnother.
  ///
  /// In en, this message translates to:
  /// **'Pick another model'**
  String get generalPickAnother;

  /// No description provided for @generalNoImages.
  ///
  /// In en, this message translates to:
  /// **'{model} doesn’t read images — {count, plural, =1{1 earlier image won’t} other{{count} earlier images won’t}} be sent'**
  String generalNoImages(String model, int count);

  /// No description provided for @generalProviderWarning.
  ///
  /// In en, this message translates to:
  /// **'Served by {provider}, not on the zero-retention list. Nothing more is sent until you acknowledge it.'**
  String generalProviderWarning(String provider);

  /// No description provided for @generalAcknowledge.
  ///
  /// In en, this message translates to:
  /// **'OK'**
  String get generalAcknowledge;

  /// No description provided for @generalNotSent.
  ///
  /// In en, this message translates to:
  /// **'Not sent: {reason}'**
  String generalNotSent(String reason);

  /// No description provided for @generalNoKeyShort.
  ///
  /// In en, this message translates to:
  /// **'No OpenRouter key'**
  String get generalNoKeyShort;

  /// No description provided for @generalModelsFailed.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t load the models: {reason}'**
  String generalModelsFailed(String reason);

  /// No description provided for @pickerTitle.
  ///
  /// In en, this message translates to:
  /// **'Model'**
  String get pickerTitle;

  /// No description provided for @pickerSub.
  ///
  /// In en, this message translates to:
  /// **'for {chat} · per 1M tokens in / out'**
  String pickerSub(String chat);

  /// No description provided for @pickerSubDefault.
  ///
  /// In en, this message translates to:
  /// **'default for new chats · per 1M tokens in / out'**
  String get pickerSubDefault;

  /// No description provided for @pickerSearch.
  ///
  /// In en, this message translates to:
  /// **'Search {count} models'**
  String pickerSearch(int count);

  /// No description provided for @pickerFavourites.
  ///
  /// In en, this message translates to:
  /// **'Favourites'**
  String get pickerFavourites;

  /// No description provided for @pickerAll.
  ///
  /// In en, this message translates to:
  /// **'All models · A–Z'**
  String get pickerAll;

  /// No description provided for @pickerUpdated.
  ///
  /// In en, this message translates to:
  /// **'Updated {ago} ago · pull to refresh'**
  String pickerUpdated(String ago);

  /// No description provided for @pickerNever.
  ///
  /// In en, this message translates to:
  /// **'Not loaded yet · pull to refresh'**
  String get pickerNever;

  /// No description provided for @pickerNoZdr.
  ///
  /// In en, this message translates to:
  /// **'No zero-retention provider'**
  String get pickerNoZdr;

  /// No description provided for @pickerNoMatch.
  ///
  /// In en, this message translates to:
  /// **'No model matches “{query}”'**
  String pickerNoMatch(String query);

  /// No description provided for @pickerEmpty.
  ///
  /// In en, this message translates to:
  /// **'The model list isn\'t loaded yet.'**
  String get pickerEmpty;

  /// No description provided for @pickerLoad.
  ///
  /// In en, this message translates to:
  /// **'Load models'**
  String get pickerLoad;

  /// No description provided for @pickerAddFavourite.
  ///
  /// In en, this message translates to:
  /// **'Add {model} to favourites'**
  String pickerAddFavourite(String model);

  /// No description provided for @pickerRemoveFavourite.
  ///
  /// In en, this message translates to:
  /// **'Remove {model} from favourites'**
  String pickerRemoveFavourite(String model);

  /// No description provided for @pickerReadsImages.
  ///
  /// In en, this message translates to:
  /// **'Reads images'**
  String get pickerReadsImages;

  /// No description provided for @pickerThinks.
  ///
  /// In en, this message translates to:
  /// **'Can think'**
  String get pickerThinks;

  /// No description provided for @pickerAlwaysThinks.
  ///
  /// In en, this message translates to:
  /// **'Always thinks'**
  String get pickerAlwaysThinks;

  /// No description provided for @generalAddTitle.
  ///
  /// In en, this message translates to:
  /// **'Add to message'**
  String get generalAddTitle;

  /// No description provided for @generalImagesOnly.
  ///
  /// In en, this message translates to:
  /// **'Only images can be added to a General chat'**
  String get generalImagesOnly;

  /// No description provided for @generalNoImageInput.
  ///
  /// In en, this message translates to:
  /// **'{model} doesn’t read images'**
  String generalNoImageInput(String model);

  /// No description provided for @generalSwitchModel.
  ///
  /// In en, this message translates to:
  /// **'Switch model'**
  String get generalSwitchModel;

  /// No description provided for @generalNoImageBody.
  ///
  /// In en, this message translates to:
  /// **'Pick a model that reads images to attach one.'**
  String get generalNoImageBody;

  /// No description provided for @generalImage.
  ///
  /// In en, this message translates to:
  /// **'Image {index}'**
  String generalImage(int index);

  /// No description provided for @settingsGeneralSection.
  ///
  /// In en, this message translates to:
  /// **'General chat'**
  String get settingsGeneralSection;

  /// No description provided for @settingsGeneral.
  ///
  /// In en, this message translates to:
  /// **'General'**
  String get settingsGeneral;

  /// No description provided for @settingsGeneralNoKey.
  ///
  /// In en, this message translates to:
  /// **'OpenRouter · no key yet'**
  String get settingsGeneralNoKey;

  /// No description provided for @settingsGeneralSub.
  ///
  /// In en, this message translates to:
  /// **'OpenRouter · {model}'**
  String settingsGeneralSub(String model);

  /// No description provided for @generalSettingsKey.
  ///
  /// In en, this message translates to:
  /// **'OpenRouter key'**
  String get generalSettingsKey;

  /// No description provided for @generalKeyPaste.
  ///
  /// In en, this message translates to:
  /// **'Paste an OpenRouter key'**
  String get generalKeyPaste;

  /// No description provided for @generalKeyPasteAction.
  ///
  /// In en, this message translates to:
  /// **'Paste'**
  String get generalKeyPasteAction;

  /// No description provided for @generalKeyHelper.
  ///
  /// In en, this message translates to:
  /// **'Create a separate key for this phone with a monthly limit at openrouter.ai/keys'**
  String get generalKeyHelper;

  /// No description provided for @generalKeySave.
  ///
  /// In en, this message translates to:
  /// **'Save'**
  String get generalKeySave;

  /// No description provided for @generalKeyReplace.
  ///
  /// In en, this message translates to:
  /// **'Replace'**
  String get generalKeyReplace;

  /// No description provided for @generalKeyRemove.
  ///
  /// In en, this message translates to:
  /// **'Remove'**
  String get generalKeyRemove;

  /// No description provided for @generalKeyRemoveTitle.
  ///
  /// In en, this message translates to:
  /// **'Remove the key?'**
  String get generalKeyRemoveTitle;

  /// No description provided for @generalKeyRemoveBody.
  ///
  /// In en, this message translates to:
  /// **'General chats stay on this phone. Nothing can be sent until you add a key again.'**
  String get generalKeyRemoveBody;

  /// No description provided for @generalKeyRejected.
  ///
  /// In en, this message translates to:
  /// **'OpenRouter rejected this key'**
  String get generalKeyRejected;

  /// No description provided for @generalKeyNotKey.
  ///
  /// In en, this message translates to:
  /// **'This doesn\'t look like an OpenRouter key'**
  String get generalKeyNotKey;

  /// No description provided for @generalKeySaved.
  ///
  /// In en, this message translates to:
  /// **'Key saved'**
  String get generalKeySaved;

  /// No description provided for @generalKeySavedUnchecked.
  ///
  /// In en, this message translates to:
  /// **'Key saved — OpenRouter couldn\'t be reached to check it'**
  String get generalKeySavedUnchecked;

  /// No description provided for @generalKeySpend.
  ///
  /// In en, this message translates to:
  /// **'{used} of {limit}'**
  String generalKeySpend(String used, String limit);

  /// No description provided for @generalKeySpendNoLimit.
  ///
  /// In en, this message translates to:
  /// **'{used} spent · no limit'**
  String generalKeySpendNoLimit(String used);

  /// No description provided for @generalKeyResets.
  ///
  /// In en, this message translates to:
  /// **'Resets {date}'**
  String generalKeyResets(String date);

  /// No description provided for @generalKeyPeriodMonthly.
  ///
  /// In en, this message translates to:
  /// **'this month'**
  String get generalKeyPeriodMonthly;

  /// No description provided for @generalKeyPeriodWeekly.
  ///
  /// In en, this message translates to:
  /// **'this week'**
  String get generalKeyPeriodWeekly;

  /// No description provided for @generalKeyPeriodDaily.
  ///
  /// In en, this message translates to:
  /// **'today'**
  String get generalKeyPeriodDaily;

  /// No description provided for @generalKeyNoReset.
  ///
  /// In en, this message translates to:
  /// **'This key\'s limit never resets. A monthly limit keeps a leaked key cheap: set one at openrouter.ai/keys.'**
  String get generalKeyNoReset;

  /// No description provided for @generalKeyInfoFailed.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t read the key\'s limits: {reason}'**
  String generalKeyInfoFailed(String reason);

  /// No description provided for @generalSettingsModels.
  ///
  /// In en, this message translates to:
  /// **'Models'**
  String get generalSettingsModels;

  /// No description provided for @generalDefaultModel.
  ///
  /// In en, this message translates to:
  /// **'Default model'**
  String get generalDefaultModel;

  /// No description provided for @generalShowTokens.
  ///
  /// In en, this message translates to:
  /// **'Show tokens under answers'**
  String get generalShowTokens;

  /// No description provided for @generalShowTokensSub.
  ///
  /// In en, this message translates to:
  /// **'Output tokens next to the model and cost'**
  String get generalShowTokensSub;

  /// No description provided for @generalPrivacyNote.
  ///
  /// In en, this message translates to:
  /// **'Requests go straight from this phone to OpenRouter. Zero data retention and no training are required on every request. Nothing from your desktop is sent.'**
  String get generalPrivacyNote;

  /// No description provided for @generalMenuUsage.
  ///
  /// In en, this message translates to:
  /// **'Usage'**
  String get generalMenuUsage;

  /// No description provided for @generalUsageCost.
  ///
  /// In en, this message translates to:
  /// **'Cost'**
  String get generalUsageCost;

  /// No description provided for @generalUsageAnswersTile.
  ///
  /// In en, this message translates to:
  /// **'Answers'**
  String get generalUsageAnswersTile;

  /// No description provided for @generalUsageContext.
  ///
  /// In en, this message translates to:
  /// **'Context of the last answer'**
  String get generalUsageContext;

  /// No description provided for @generalUsageByModel.
  ///
  /// In en, this message translates to:
  /// **'By model'**
  String get generalUsageByModel;

  /// No description provided for @generalUsageNoAnswers.
  ///
  /// In en, this message translates to:
  /// **'No answers yet.'**
  String get generalUsageNoAnswers;

  /// No description provided for @generalUsageAnswers.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 answer} other{{count} answers}}'**
  String generalUsageAnswers(int count);

  /// No description provided for @generalUsageResets.
  ///
  /// In en, this message translates to:
  /// **'resets {date}'**
  String generalUsageResets(String date);

  /// No description provided for @generalFavAdd.
  ///
  /// In en, this message translates to:
  /// **'Add'**
  String get generalFavAdd;

  /// No description provided for @generalFavEmpty.
  ///
  /// In en, this message translates to:
  /// **'No favourites. Add one here or star a model in the picker.'**
  String get generalFavEmpty;

  /// No description provided for @generalFavRemoved.
  ///
  /// In en, this message translates to:
  /// **'{model} removed from favourites'**
  String generalFavRemoved(String model);

  /// No description provided for @pickerSubFavourite.
  ///
  /// In en, this message translates to:
  /// **'add to favourites · per 1M tokens in / out'**
  String get pickerSubFavourite;

  /// No description provided for @generalSettingsPrompt.
  ///
  /// In en, this message translates to:
  /// **'System prompt'**
  String get generalSettingsPrompt;

  /// No description provided for @generalPromptHint.
  ///
  /// In en, this message translates to:
  /// **'Empty'**
  String get generalPromptHint;

  /// No description provided for @generalPromptHelper.
  ///
  /// In en, this message translates to:
  /// **'Sent with every General message. Empty by default.'**
  String get generalPromptHelper;

  /// No description provided for @generalSettingsChats.
  ///
  /// In en, this message translates to:
  /// **'Chats on this phone'**
  String get generalSettingsChats;

  /// No description provided for @generalExport.
  ///
  /// In en, this message translates to:
  /// **'Export chats'**
  String get generalExport;

  /// No description provided for @generalExportSub.
  ///
  /// In en, this message translates to:
  /// **'One .zip with chats, images and settings · never the key'**
  String get generalExportSub;

  /// No description provided for @generalExportDone.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{Exported 1 chat to {folder}} other{Exported {count} chats to {folder}}}'**
  String generalExportDone(int count, String folder);

  /// No description provided for @generalExportShare.
  ///
  /// In en, this message translates to:
  /// **'Share'**
  String get generalExportShare;

  /// No description provided for @generalExportShowFolder.
  ///
  /// In en, this message translates to:
  /// **'Show folder'**
  String get generalExportShowFolder;

  /// No description provided for @generalExportFailed.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t export: {error}'**
  String generalExportFailed(String error);

  /// No description provided for @generalImport.
  ///
  /// In en, this message translates to:
  /// **'Import chats'**
  String get generalImport;

  /// No description provided for @generalImportSub.
  ///
  /// In en, this message translates to:
  /// **'Adds the chats of a Delve export · the newer version of a chat wins'**
  String get generalImportSub;

  /// No description provided for @generalImportChats.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{Imported 1 chat} other{Imported {count} chats}}'**
  String generalImportChats(int count);

  /// No description provided for @generalImportImages.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 image} other{{count} images}}'**
  String generalImportImages(int count);

  /// No description provided for @generalImportResult.
  ///
  /// In en, this message translates to:
  /// **'{chats} — {created} new, {updated} updated, {images}'**
  String generalImportResult(
    String chats,
    int created,
    int updated,
    String images,
  );

  /// No description provided for @generalImportOk.
  ///
  /// In en, this message translates to:
  /// **'OK'**
  String get generalImportOk;

  /// No description provided for @generalImportNotExport.
  ///
  /// In en, this message translates to:
  /// **'This file isn\'t a Delve export'**
  String get generalImportNotExport;

  /// No description provided for @generalImportTooNew.
  ///
  /// In en, this message translates to:
  /// **'This export is from a newer version of Delve. Update the app to import it.'**
  String get generalImportTooNew;

  /// No description provided for @generalImportDamaged.
  ///
  /// In en, this message translates to:
  /// **'This export is damaged — nothing was imported.'**
  String get generalImportDamaged;

  /// No description provided for @generalImportPickAnother.
  ///
  /// In en, this message translates to:
  /// **'Pick another file'**
  String get generalImportPickAnother;

  /// No description provided for @generalImportFailed.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t import: {error}'**
  String generalImportFailed(String error);

  /// No description provided for @systemStateSwitching.
  ///
  /// In en, this message translates to:
  /// **'switching'**
  String get systemStateSwitching;

  /// No description provided for @modelLoadsOnStart.
  ///
  /// In en, this message translates to:
  /// **'loads on Start'**
  String get modelLoadsOnStart;

  /// No description provided for @modelPickerTitle.
  ///
  /// In en, this message translates to:
  /// **'Local models'**
  String get modelPickerTitle;

  /// No description provided for @modelPickerSubtitle.
  ///
  /// In en, this message translates to:
  /// **'One model is loaded at a time.'**
  String get modelPickerSubtitle;

  /// No description provided for @modelPickerStopped.
  ///
  /// In en, this message translates to:
  /// **'llama-server is stopped. Start loads the model you pick.'**
  String get modelPickerStopped;

  /// No description provided for @modelPickerFooter.
  ///
  /// In en, this message translates to:
  /// **'Presets live on the desktop in {path}.'**
  String modelPickerFooter(String path);

  /// No description provided for @modelReasonContext.
  ///
  /// In en, this message translates to:
  /// **'Needs 65,536 tok of context for the agent'**
  String get modelReasonContext;

  /// No description provided for @modelReasonMissing.
  ///
  /// In en, this message translates to:
  /// **'Model file not found'**
  String get modelReasonMissing;

  /// No description provided for @modelReasonProjector.
  ///
  /// In en, this message translates to:
  /// **'Image projector file not found'**
  String get modelReasonProjector;

  /// No description provided for @modelReasonNoModel.
  ///
  /// In en, this message translates to:
  /// **'The preset names no model file'**
  String get modelReasonNoModel;

  /// No description provided for @modelReasonOther.
  ///
  /// In en, this message translates to:
  /// **'Can\'t be loaded'**
  String get modelReasonOther;

  /// No description provided for @modelCapImages.
  ///
  /// In en, this message translates to:
  /// **'Images'**
  String get modelCapImages;

  /// No description provided for @modelCapTextOnly.
  ///
  /// In en, this message translates to:
  /// **'Text only'**
  String get modelCapTextOnly;

  /// No description provided for @modelCapThinking.
  ///
  /// In en, this message translates to:
  /// **'Thinking'**
  String get modelCapThinking;

  /// No description provided for @modelCapAlways.
  ///
  /// In en, this message translates to:
  /// **'Always thinks'**
  String get modelCapAlways;

  /// No description provided for @modelCapNoThinking.
  ///
  /// In en, this message translates to:
  /// **'No thinking'**
  String get modelCapNoThinking;

  /// No description provided for @modelLoading.
  ///
  /// In en, this message translates to:
  /// **'Loading {model}…'**
  String modelLoading(String model);

  /// No description provided for @modelStartedFrom.
  ///
  /// In en, this message translates to:
  /// **'Started from {device} · {time}'**
  String modelStartedFrom(String device, String time);

  /// No description provided for @modelSwitchTitle.
  ///
  /// In en, this message translates to:
  /// **'Switch to {model}?'**
  String modelSwitchTitle(String model);

  /// No description provided for @modelSwitchBody.
  ///
  /// In en, this message translates to:
  /// **'Loading takes about a minute. Messages you send meanwhile wait.'**
  String get modelSwitchBody;

  /// No description provided for @modelSwitchRunChat.
  ///
  /// In en, this message translates to:
  /// **'in “{chat}”'**
  String modelSwitchRunChat(String chat);

  /// No description provided for @modelSwitchQueued.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 queued message runs on the new model.} other{{count} queued messages run on the new model.}}'**
  String modelSwitchQueued(int count);

  /// No description provided for @modelSwitch.
  ///
  /// In en, this message translates to:
  /// **'Switch'**
  String get modelSwitch;

  /// No description provided for @modelStopAndSwitch.
  ///
  /// In en, this message translates to:
  /// **'Stop run and switch'**
  String get modelStopAndSwitch;

  /// No description provided for @modelQueueWaits.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 message waits for the new model.} other{{count} messages wait for the new model.}}'**
  String modelQueueWaits(int count);

  /// No description provided for @modelFailed.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t load {model}. Back on {previous}.'**
  String modelFailed(String model, String previous);

  /// No description provided for @modelFailedAlone.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t load {model}.'**
  String modelFailedAlone(String model);

  /// No description provided for @modelFailedDown.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t load {model} and couldn\'t go back to {previous}. llama-server is down.'**
  String modelFailedDown(String model, String previous);

  /// No description provided for @modelFailedDownAlone.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t load {model}. llama-server is down.'**
  String modelFailedDownAlone(String model);

  /// No description provided for @modelFailedShort.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t load {model} · back on {previous}'**
  String modelFailedShort(String model, String previous);

  /// No description provided for @modelFailedDownShort.
  ///
  /// In en, this message translates to:
  /// **'Switch failed — llama-server is down'**
  String get modelFailedDownShort;

  /// No description provided for @modelExitedAfter.
  ///
  /// In en, this message translates to:
  /// **'llama-server exited after {time}'**
  String modelExitedAfter(String time);

  /// No description provided for @modelNotReadyAfter.
  ///
  /// In en, this message translates to:
  /// **'Not ready after {time}'**
  String modelNotReadyAfter(String time);

  /// No description provided for @modelDismiss.
  ///
  /// In en, this message translates to:
  /// **'Dismiss'**
  String get modelDismiss;

  /// No description provided for @modelDismissFailed.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t dismiss: {reason}'**
  String modelDismissFailed(String reason);

  /// No description provided for @modelNotUsable.
  ///
  /// In en, this message translates to:
  /// **'That model can\'t be loaded.'**
  String get modelNotUsable;

  /// No description provided for @modelSwitchInProgress.
  ///
  /// In en, this message translates to:
  /// **'A model switch is already in progress.'**
  String get modelSwitchInProgress;

  /// No description provided for @modelUnknown.
  ///
  /// In en, this message translates to:
  /// **'That preset is no longer on the desktop.'**
  String get modelUnknown;

  /// No description provided for @modelSwitchFailed.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t switch the model: {reason}'**
  String modelSwitchFailed(String reason);

  /// No description provided for @usageLastAnswer.
  ///
  /// In en, this message translates to:
  /// **'Last answer'**
  String get usageLastAnswer;

  /// No description provided for @modelCantReadImages.
  ///
  /// In en, this message translates to:
  /// **'{model} can\'t read images'**
  String modelCantReadImages(String model);

  /// No description provided for @modelChangedIn.
  ///
  /// In en, this message translates to:
  /// **'The local model is changed in More → System.'**
  String get modelChangedIn;

  /// No description provided for @modelAlwaysThinks.
  ///
  /// In en, this message translates to:
  /// **'{model} always thinks'**
  String modelAlwaysThinks(String model);

  /// No description provided for @modelThisModel.
  ///
  /// In en, this message translates to:
  /// **'The loaded model'**
  String get modelThisModel;

  /// No description provided for @outboxNoVision.
  ///
  /// In en, this message translates to:
  /// **'the loaded model can\'t read images'**
  String get outboxNoVision;

  /// No description provided for @notifyChannelSystem.
  ///
  /// In en, this message translates to:
  /// **'System'**
  String get notifyChannelSystem;

  /// No description provided for @notifyChannelSystemDesc.
  ///
  /// In en, this message translates to:
  /// **'When a model switch fails'**
  String get notifyChannelSystemDesc;

  /// No description provided for @notifySwitchTitle.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t load {model}'**
  String notifySwitchTitle(String model);

  /// No description provided for @notifySwitchBack.
  ///
  /// In en, this message translates to:
  /// **'Back on {model}'**
  String notifySwitchBack(String model);

  /// No description provided for @notifySwitchBackPlain.
  ///
  /// In en, this message translates to:
  /// **'The previous model is loaded again'**
  String get notifySwitchBackPlain;

  /// No description provided for @notifySwitchDown.
  ///
  /// In en, this message translates to:
  /// **'llama-server is stopped'**
  String get notifySwitchDown;

  /// No description provided for @settingsNotifySystem.
  ///
  /// In en, this message translates to:
  /// **'Model switch failed'**
  String get settingsNotifySystem;

  /// No description provided for @settingsNotifySystemSub.
  ///
  /// In en, this message translates to:
  /// **'When the desktop could not load the model you picked'**
  String get settingsNotifySystemSub;

  /// No description provided for @moreClipboard.
  ///
  /// In en, this message translates to:
  /// **'Clipboard'**
  String get moreClipboard;

  /// No description provided for @moreClipboardSub.
  ///
  /// In en, this message translates to:
  /// **'Text between this phone and the desktop'**
  String get moreClipboardSub;

  /// No description provided for @clipToDesktop.
  ///
  /// In en, this message translates to:
  /// **'To desktop'**
  String get clipToDesktop;

  /// No description provided for @clipFromDesktop.
  ///
  /// In en, this message translates to:
  /// **'From desktop'**
  String get clipFromDesktop;

  /// No description provided for @clipSending.
  ///
  /// In en, this message translates to:
  /// **'Sending…'**
  String get clipSending;

  /// No description provided for @clipGetting.
  ///
  /// In en, this message translates to:
  /// **'Getting…'**
  String get clipGetting;

  /// No description provided for @clipSent.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 character sent to the desktop} other{{count} characters sent to the desktop}}'**
  String clipSent(int count);

  /// No description provided for @clipGot.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 character copied from the desktop} other{{count} characters copied from the desktop}}'**
  String clipGot(int count);

  /// No description provided for @clipPhoneEmpty.
  ///
  /// In en, this message translates to:
  /// **'This phone\'s clipboard has no text'**
  String get clipPhoneEmpty;

  /// No description provided for @clipDesktopEmpty.
  ///
  /// In en, this message translates to:
  /// **'The desktop\'s clipboard is empty'**
  String get clipDesktopEmpty;

  /// No description provided for @clipNotText.
  ///
  /// In en, this message translates to:
  /// **'The desktop\'s clipboard holds no text'**
  String get clipNotText;

  /// No description provided for @clipTooLarge.
  ///
  /// In en, this message translates to:
  /// **'Too long for the clipboard ({kb} KB at most)'**
  String clipTooLarge(String kb);

  /// No description provided for @clipNoSession.
  ///
  /// In en, this message translates to:
  /// **'Nobody is logged in on the desktop\'s screen'**
  String get clipNoSession;

  /// No description provided for @clipNoTool.
  ///
  /// In en, this message translates to:
  /// **'wl-clipboard is missing on the desktop'**
  String get clipNoTool;

  /// No description provided for @clipNoSetup.
  ///
  /// In en, this message translates to:
  /// **'Set up the Terminal first: the clipboard uses its connection'**
  String get clipNoSetup;

  /// No description provided for @clipUnreachable.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t reach the desktop: {detail}'**
  String clipUnreachable(String detail);

  /// No description provided for @clipFailed.
  ///
  /// In en, this message translates to:
  /// **'The desktop\'s clipboard failed: {detail}'**
  String clipFailed(String detail);

  /// No description provided for @clipHint.
  ///
  /// In en, this message translates to:
  /// **'Sends this phone\'s clipboard to the desktop, or brings the desktop\'s here. Text only, and only when you tap.'**
  String get clipHint;

  /// No description provided for @clipLastTitle.
  ///
  /// In en, this message translates to:
  /// **'Last transfer'**
  String get clipLastTitle;

  /// No description provided for @clipNothingYet.
  ///
  /// In en, this message translates to:
  /// **'Nothing yet'**
  String get clipNothingYet;

  /// No description provided for @clipLastSent.
  ///
  /// In en, this message translates to:
  /// **'to desktop · {time}'**
  String clipLastSent(String time);

  /// No description provided for @clipLastGot.
  ///
  /// In en, this message translates to:
  /// **'from desktop · {time}'**
  String clipLastGot(String time);

  /// No description provided for @moreMirroring.
  ///
  /// In en, this message translates to:
  /// **'Mirroring'**
  String get moreMirroring;

  /// No description provided for @moreMirroringSub.
  ///
  /// In en, this message translates to:
  /// **'This phone\'s notifications on the desktop'**
  String get moreMirroringSub;

  /// No description provided for @mirrorTitle.
  ///
  /// In en, this message translates to:
  /// **'Notification mirroring'**
  String get mirrorTitle;

  /// No description provided for @mirrorHint.
  ///
  /// In en, this message translates to:
  /// **'Shows the notifications of the apps you choose on the desktop, and takes them away there when they leave this phone. Nothing is stored on the way.'**
  String get mirrorHint;

  /// No description provided for @mirrorUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Notification mirroring is not available on this device'**
  String get mirrorUnavailable;

  /// No description provided for @mirrorNoAccess.
  ///
  /// In en, this message translates to:
  /// **'Delve is not allowed to read notifications'**
  String get mirrorNoAccess;

  /// No description provided for @mirrorOpenSettings.
  ///
  /// In en, this message translates to:
  /// **'Settings'**
  String get mirrorOpenSettings;

  /// No description provided for @mirrorRestrictedHelp.
  ///
  /// In en, this message translates to:
  /// **'If the switch there is greyed out: tap it once and confirm the note, then open the system\'s Settings → Apps → Delve yourself, ⋮ → Allow restricted settings, and come back to the switch.'**
  String get mirrorRestrictedHelp;

  /// No description provided for @mirrorSettingsFailed.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t open the system settings'**
  String get mirrorSettingsFailed;

  /// No description provided for @mirrorEnabled.
  ///
  /// In en, this message translates to:
  /// **'Mirror to the desktop'**
  String get mirrorEnabled;

  /// No description provided for @mirrorEnabledSub.
  ///
  /// In en, this message translates to:
  /// **'Sends the chosen apps\' notifications while this is on'**
  String get mirrorEnabledSub;

  /// No description provided for @mirrorEnableFailed.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t change mirroring'**
  String get mirrorEnableFailed;

  /// No description provided for @mirrorBattery.
  ///
  /// In en, this message translates to:
  /// **'Allow Delve to run without battery limits, or Android may hold notifications back while the phone sleeps'**
  String get mirrorBattery;

  /// No description provided for @mirrorStatusTitle.
  ///
  /// In en, this message translates to:
  /// **'Status'**
  String get mirrorStatusTitle;

  /// No description provided for @mirrorAccess.
  ///
  /// In en, this message translates to:
  /// **'Notification access'**
  String get mirrorAccess;

  /// No description provided for @mirrorAllowed.
  ///
  /// In en, this message translates to:
  /// **'allowed'**
  String get mirrorAllowed;

  /// No description provided for @mirrorNotAllowed.
  ///
  /// In en, this message translates to:
  /// **'not allowed'**
  String get mirrorNotAllowed;

  /// No description provided for @mirrorListener.
  ///
  /// In en, this message translates to:
  /// **'Listener'**
  String get mirrorListener;

  /// No description provided for @mirrorListenerOn.
  ///
  /// In en, this message translates to:
  /// **'running'**
  String get mirrorListenerOn;

  /// No description provided for @mirrorListenerOff.
  ///
  /// In en, this message translates to:
  /// **'not running'**
  String get mirrorListenerOff;

  /// No description provided for @mirrorDesk.
  ///
  /// In en, this message translates to:
  /// **'Desktop agent'**
  String get mirrorDesk;

  /// No description provided for @mirrorDeskConnected.
  ///
  /// In en, this message translates to:
  /// **'connected'**
  String get mirrorDeskConnected;

  /// No description provided for @mirrorDeskAway.
  ///
  /// In en, this message translates to:
  /// **'not connected'**
  String get mirrorDeskAway;

  /// No description provided for @mirrorDeskUnknown.
  ///
  /// In en, this message translates to:
  /// **'unknown'**
  String get mirrorDeskUnknown;

  /// No description provided for @mirrorLastSent.
  ///
  /// In en, this message translates to:
  /// **'Last sent'**
  String get mirrorLastSent;

  /// No description provided for @mirrorNothingYet.
  ///
  /// In en, this message translates to:
  /// **'nothing yet'**
  String get mirrorNothingYet;

  /// No description provided for @mirrorLastFailed.
  ///
  /// In en, this message translates to:
  /// **'{reason} · {time}'**
  String mirrorLastFailed(String reason, String time);

  /// No description provided for @mirrorApps.
  ///
  /// In en, this message translates to:
  /// **'Apps'**
  String get mirrorApps;

  /// No description provided for @mirrorNoApps.
  ///
  /// In en, this message translates to:
  /// **'No app has posted a notification since Delve was allowed to read them. An app shows up here after its first one.'**
  String get mirrorNoApps;

  /// No description provided for @mirrorAppLast.
  ///
  /// In en, this message translates to:
  /// **'last notification {time}'**
  String mirrorAppLast(String time);

  /// No description provided for @mirrorCodesNote.
  ///
  /// In en, this message translates to:
  /// **'One-time codes stay hidden: Android does not show their content to Delve, so the desktop only says that one arrived.'**
  String get mirrorCodesNote;

  /// No description provided for @mirrorRefresh.
  ///
  /// In en, this message translates to:
  /// **'Refresh'**
  String get mirrorRefresh;

  /// No description provided for @moreAbout.
  ///
  /// In en, this message translates to:
  /// **'About me'**
  String get moreAbout;

  /// No description provided for @moreAboutSub.
  ///
  /// In en, this message translates to:
  /// **'What the agent knows about you'**
  String get moreAboutSub;

  /// No description provided for @personaTitle.
  ///
  /// In en, this message translates to:
  /// **'About me'**
  String get personaTitle;

  /// No description provided for @personaHint.
  ///
  /// In en, this message translates to:
  /// **'What the agent on your desktop knows about you. It always gets everything here: the core with every chat, a topic file when a question needs it.'**
  String get personaHint;

  /// No description provided for @personaNoStore.
  ///
  /// In en, this message translates to:
  /// **'The desktop has no profile directory yet (delve-infra, the personal profile step)'**
  String get personaNoStore;

  /// No description provided for @personaLoadFailed.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t load the profile: {reason}'**
  String personaLoadFailed(String reason);

  /// No description provided for @personaSaveFailed.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t save: {reason}'**
  String personaSaveFailed(String reason);

  /// No description provided for @personaRefresh.
  ///
  /// In en, this message translates to:
  /// **'Refresh'**
  String get personaRefresh;

  /// No description provided for @personaCloud.
  ///
  /// In en, this message translates to:
  /// **'Cloud'**
  String get personaCloud;

  /// No description provided for @personaCloudRule.
  ///
  /// In en, this message translates to:
  /// **'Nothing here goes to a cloud model unless its Cloud switch is on. The switch is only about General chats; the agent gets every item either way.'**
  String get personaCloudRule;

  /// No description provided for @personaCore.
  ///
  /// In en, this message translates to:
  /// **'Core'**
  String get personaCore;

  /// No description provided for @personaCoreNote.
  ///
  /// In en, this message translates to:
  /// **'Part of every agent chat.'**
  String get personaCoreNote;

  /// No description provided for @personaNoSections.
  ///
  /// In en, this message translates to:
  /// **'No section yet'**
  String get personaNoSections;

  /// No description provided for @personaAddSection.
  ///
  /// In en, this message translates to:
  /// **'Add a section'**
  String get personaAddSection;

  /// No description provided for @personaTopics.
  ///
  /// In en, this message translates to:
  /// **'Topic files'**
  String get personaTopics;

  /// No description provided for @personaTopicsNote.
  ///
  /// In en, this message translates to:
  /// **'More detail the agent opens on its own. The line under a title is what it sees in its list of files.'**
  String get personaTopicsNote;

  /// No description provided for @personaNoTopics.
  ///
  /// In en, this message translates to:
  /// **'No topic file yet'**
  String get personaNoTopics;

  /// No description provided for @personaAddTopic.
  ///
  /// In en, this message translates to:
  /// **'Add a topic file'**
  String get personaAddTopic;

  /// No description provided for @personaSent.
  ///
  /// In en, this message translates to:
  /// **'What is sent'**
  String get personaSent;

  /// No description provided for @personaToAgent.
  ///
  /// In en, this message translates to:
  /// **'Agent chats'**
  String get personaToAgent;

  /// No description provided for @personaToGeneral.
  ///
  /// In en, this message translates to:
  /// **'General chats'**
  String get personaToGeneral;

  /// No description provided for @personaChars.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 character} other{{count} characters}}'**
  String personaChars(int count);

  /// No description provided for @personaNothing.
  ///
  /// In en, this message translates to:
  /// **'nothing'**
  String get personaNothing;

  /// No description provided for @personaPreviewAgent.
  ///
  /// In en, this message translates to:
  /// **'A new agent chat starts with this'**
  String get personaPreviewAgent;

  /// No description provided for @personaPreviewGeneral.
  ///
  /// In en, this message translates to:
  /// **'Sent with every General message'**
  String get personaPreviewGeneral;

  /// No description provided for @personaPreviewEmpty.
  ///
  /// In en, this message translates to:
  /// **'Nothing is sent.'**
  String get personaPreviewEmpty;

  /// No description provided for @personaNewChats.
  ///
  /// In en, this message translates to:
  /// **'A change applies to the chats you start after it. A running chat keeps the profile it started with.'**
  String get personaNewChats;

  /// No description provided for @personaSectionNew.
  ///
  /// In en, this message translates to:
  /// **'New section'**
  String get personaSectionNew;

  /// No description provided for @personaSectionEdit.
  ///
  /// In en, this message translates to:
  /// **'Section'**
  String get personaSectionEdit;

  /// No description provided for @personaTopicNew.
  ///
  /// In en, this message translates to:
  /// **'New topic file'**
  String get personaTopicNew;

  /// No description provided for @personaTopicEdit.
  ///
  /// In en, this message translates to:
  /// **'Topic file'**
  String get personaTopicEdit;

  /// No description provided for @personaFieldTitle.
  ///
  /// In en, this message translates to:
  /// **'Title'**
  String get personaFieldTitle;

  /// No description provided for @personaFieldText.
  ///
  /// In en, this message translates to:
  /// **'Text'**
  String get personaFieldText;

  /// No description provided for @personaFieldSummary.
  ///
  /// In en, this message translates to:
  /// **'Summary'**
  String get personaFieldSummary;

  /// No description provided for @personaFieldSummaryHelper.
  ///
  /// In en, this message translates to:
  /// **'One line: what is in the file'**
  String get personaFieldSummaryHelper;

  /// No description provided for @personaGeneralSwitch.
  ///
  /// In en, this message translates to:
  /// **'Also send to the cloud'**
  String get personaGeneralSwitch;

  /// No description provided for @personaGeneralSwitchSub.
  ///
  /// In en, this message translates to:
  /// **'On: General chats send it to their cloud model. Off: only the agent on your desktop gets it.'**
  String get personaGeneralSwitchSub;

  /// No description provided for @personaSave.
  ///
  /// In en, this message translates to:
  /// **'Save'**
  String get personaSave;

  /// No description provided for @personaDelete.
  ///
  /// In en, this message translates to:
  /// **'Delete'**
  String get personaDelete;

  /// No description provided for @personaDeleteTitle.
  ///
  /// In en, this message translates to:
  /// **'Delete \"{name}\"?'**
  String personaDeleteTitle(String name);

  /// No description provided for @personaDeleteBody.
  ///
  /// In en, this message translates to:
  /// **'This cannot be undone.'**
  String get personaDeleteBody;

  /// No description provided for @personaFile.
  ///
  /// In en, this message translates to:
  /// **'File: {name}.md'**
  String personaFile(String name);

  /// No description provided for @personaNameTaken.
  ///
  /// In en, this message translates to:
  /// **'A topic file with this name exists already'**
  String get personaNameTaken;

  /// No description provided for @personaNameEmpty.
  ///
  /// In en, this message translates to:
  /// **'The title needs a letter or a digit'**
  String get personaNameEmpty;

  /// No description provided for @personaTitleEmpty.
  ///
  /// In en, this message translates to:
  /// **'Give it a title'**
  String get personaTitleEmpty;

  /// No description provided for @personaTextEmpty.
  ///
  /// In en, this message translates to:
  /// **'Write something first'**
  String get personaTextEmpty;

  /// No description provided for @moreNewsSub.
  ///
  /// In en, this message translates to:
  /// **'What the agent found for you'**
  String get moreNewsSub;

  /// No description provided for @newsTitle.
  ///
  /// In en, this message translates to:
  /// **'News'**
  String get newsTitle;

  /// No description provided for @newsNew.
  ///
  /// In en, this message translates to:
  /// **'{n} new'**
  String newsNew(int n);

  /// No description provided for @newsMustRead.
  ///
  /// In en, this message translates to:
  /// **'Must read'**
  String get newsMustRead;

  /// No description provided for @newsYourSetup.
  ///
  /// In en, this message translates to:
  /// **'Your setup'**
  String get newsYourSetup;

  /// No description provided for @newsReleases.
  ///
  /// In en, this message translates to:
  /// **'Releases'**
  String get newsReleases;

  /// No description provided for @newsSources.
  ///
  /// In en, this message translates to:
  /// **'{n} sources'**
  String newsSources(int n);

  /// No description provided for @newsFirstRound.
  ///
  /// In en, this message translates to:
  /// **'The first stories arrive after the next round'**
  String get newsFirstRound;

  /// No description provided for @newsNothingNew.
  ///
  /// In en, this message translates to:
  /// **'Nothing new · last round {time}'**
  String newsNothingNew(String time);

  /// No description provided for @newsNothingNewShort.
  ///
  /// In en, this message translates to:
  /// **'Nothing new'**
  String get newsNothingNewShort;

  /// No description provided for @newsLastWeek.
  ///
  /// In en, this message translates to:
  /// **'Last week'**
  String get newsLastWeek;

  /// No description provided for @newsMissed.
  ///
  /// In en, this message translates to:
  /// **'{n, plural, =1{1 story you missed} other{{n} stories you missed}}'**
  String newsMissed(int n);

  /// No description provided for @newsFailingFeeds.
  ///
  /// In en, this message translates to:
  /// **'{n, plural, =1{1 feed is failing} other{{n} feeds are failing}}'**
  String newsFailingFeeds(int n);

  /// No description provided for @newsAll.
  ///
  /// In en, this message translates to:
  /// **'All'**
  String get newsAll;

  /// No description provided for @newsSaved.
  ///
  /// In en, this message translates to:
  /// **'Saved'**
  String get newsSaved;

  /// No description provided for @newsLastRound.
  ///
  /// In en, this message translates to:
  /// **'Last round {time} · {n} stories today'**
  String newsLastRound(String time, int n);

  /// No description provided for @newsStoriesToday.
  ///
  /// In en, this message translates to:
  /// **'{n} stories today'**
  String newsStoriesToday(int n);

  /// No description provided for @newsTopicStatus.
  ///
  /// In en, this message translates to:
  /// **'{count} today · {week} this week'**
  String newsTopicStatus(int count, int week);

  /// No description provided for @newsSavedCount.
  ///
  /// In en, this message translates to:
  /// **'{n, plural, =1{1 saved} other{{n} saved}}'**
  String newsSavedCount(int n);

  /// No description provided for @newsLastWeekStatus.
  ///
  /// In en, this message translates to:
  /// **'{n, plural, =1{1 story you did not open, best first} other{{n} stories you did not open, best first}}'**
  String newsLastWeekStatus(int n);

  /// No description provided for @newsShowAll.
  ///
  /// In en, this message translates to:
  /// **'Show all {n}'**
  String newsShowAll(int n);

  /// No description provided for @newsNothingToday.
  ///
  /// In en, this message translates to:
  /// **'Nothing in the last 24 h'**
  String get newsNothingToday;

  /// No description provided for @newsLoadOlder.
  ///
  /// In en, this message translates to:
  /// **'Load older'**
  String get newsLoadOlder;

  /// No description provided for @newsToday.
  ///
  /// In en, this message translates to:
  /// **'{n} today'**
  String newsToday(int n);

  /// No description provided for @newsYesterday.
  ///
  /// In en, this message translates to:
  /// **'Yesterday'**
  String get newsYesterday;

  /// No description provided for @newsEmptyTitle.
  ///
  /// In en, this message translates to:
  /// **'No stories yet'**
  String get newsEmptyTitle;

  /// No description provided for @newsEmptyBody.
  ///
  /// In en, this message translates to:
  /// **'The agent collects every hour. Stories scored 5 or more show here.'**
  String get newsEmptyBody;

  /// No description provided for @newsEmptySavedTitle.
  ///
  /// In en, this message translates to:
  /// **'Nothing saved yet'**
  String get newsEmptySavedTitle;

  /// No description provided for @newsEmptySavedBody.
  ///
  /// In en, this message translates to:
  /// **'Save a story from its menu or from the reading view.'**
  String get newsEmptySavedBody;

  /// No description provided for @newsEmptyTopicsOff.
  ///
  /// In en, this message translates to:
  /// **'Every topic is off'**
  String get newsEmptyTopicsOff;

  /// No description provided for @newsEmptyTopicsOffBody.
  ///
  /// In en, this message translates to:
  /// **'Switch a topic on in the News settings.'**
  String get newsEmptyTopicsOffBody;

  /// No description provided for @newsLoadFailed.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t load the news: {error}'**
  String newsLoadFailed(String error);

  /// No description provided for @newsStoryFailed.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t load the story: {error}'**
  String newsStoryFailed(String error);

  /// No description provided for @newsActionFailed.
  ///
  /// In en, this message translates to:
  /// **'That didn\'t work: {error}'**
  String newsActionFailed(String error);

  /// No description provided for @newsMoreLikeThis.
  ///
  /// In en, this message translates to:
  /// **'More like this'**
  String get newsMoreLikeThis;

  /// No description provided for @newsLessLikeThis.
  ///
  /// In en, this message translates to:
  /// **'Less like this'**
  String get newsLessLikeThis;

  /// No description provided for @newsHideSource.
  ///
  /// In en, this message translates to:
  /// **'Hide {name}'**
  String newsHideSource(String name);

  /// No description provided for @newsSourceHidden.
  ///
  /// In en, this message translates to:
  /// **'{name} hidden'**
  String newsSourceHidden(String name);

  /// No description provided for @newsSave.
  ///
  /// In en, this message translates to:
  /// **'Save'**
  String get newsSave;

  /// No description provided for @newsRemoveFromSaved.
  ///
  /// In en, this message translates to:
  /// **'Remove from saved'**
  String get newsRemoveFromSaved;

  /// No description provided for @newsSavedSnack.
  ///
  /// In en, this message translates to:
  /// **'Saved'**
  String get newsSavedSnack;

  /// No description provided for @newsRemovedFromSaved.
  ///
  /// In en, this message translates to:
  /// **'Removed from saved'**
  String get newsRemovedFromSaved;

  /// No description provided for @newsCopyLink.
  ///
  /// In en, this message translates to:
  /// **'Copy link'**
  String get newsCopyLink;

  /// No description provided for @newsUndo.
  ///
  /// In en, this message translates to:
  /// **'Undo'**
  String get newsUndo;

  /// No description provided for @newsAiSummary.
  ///
  /// In en, this message translates to:
  /// **'AI summary'**
  String get newsAiSummary;

  /// No description provided for @newsWhy.
  ///
  /// In en, this message translates to:
  /// **'Why'**
  String get newsWhy;

  /// No description provided for @newsAiDisclaimer.
  ///
  /// In en, this message translates to:
  /// **'Written by the local model. It can contain errors.'**
  String get newsAiDisclaimer;

  /// No description provided for @newsFromExcerpt.
  ///
  /// In en, this message translates to:
  /// **'from the feed\'s excerpt'**
  String get newsFromExcerpt;

  /// No description provided for @newsPeekNoSummary.
  ///
  /// In en, this message translates to:
  /// **'No summary yet'**
  String get newsPeekNoSummary;

  /// No description provided for @newsPeekFetching.
  ///
  /// In en, this message translates to:
  /// **'Fetching the text'**
  String get newsPeekFetching;

  /// No description provided for @newsTextFrom.
  ///
  /// In en, this message translates to:
  /// **'text from {publisher}'**
  String newsTextFrom(String publisher);

  /// No description provided for @newsSummaryPending.
  ///
  /// In en, this message translates to:
  /// **'The summary is written when llama-server is idle.'**
  String get newsSummaryPending;

  /// No description provided for @newsFromTheFeed.
  ///
  /// In en, this message translates to:
  /// **'From the feed'**
  String get newsFromTheFeed;

  /// No description provided for @newsTeaserOnly.
  ///
  /// In en, this message translates to:
  /// **'Only the feed\'s teaser is here.'**
  String get newsTeaserOnly;

  /// No description provided for @newsTeaserOnlySub.
  ///
  /// In en, this message translates to:
  /// **'Fetch text has the agent read the article now; the summary follows when llama-server is idle.'**
  String get newsTeaserOnlySub;

  /// No description provided for @newsFetchText.
  ///
  /// In en, this message translates to:
  /// **'Fetch text'**
  String get newsFetchText;

  /// No description provided for @newsQueuedWord.
  ///
  /// In en, this message translates to:
  /// **'queued'**
  String get newsQueuedWord;

  /// No description provided for @newsQueued.
  ///
  /// In en, this message translates to:
  /// **'Fetching text · within the hour'**
  String get newsQueued;

  /// No description provided for @newsQueuedSub.
  ///
  /// In en, this message translates to:
  /// **'The desktop couldn\'t start it now, so the hourly round brings it.'**
  String get newsQueuedSub;

  /// No description provided for @newsNoText.
  ///
  /// In en, this message translates to:
  /// **'No article text'**
  String get newsNoText;

  /// No description provided for @newsTryAgain.
  ///
  /// In en, this message translates to:
  /// **'Try again'**
  String get newsTryAgain;

  /// No description provided for @newsReasonRobots.
  ///
  /// In en, this message translates to:
  /// **'The site doesn\'t allow automatic reading (robots.txt).'**
  String get newsReasonRobots;

  /// No description provided for @newsReasonNoText.
  ///
  /// In en, this message translates to:
  /// **'The page builds itself with scripts or asked for a bot check, so no text came back.'**
  String get newsReasonNoText;

  /// No description provided for @newsReasonUnresolved.
  ///
  /// In en, this message translates to:
  /// **'The Google News link didn\'t lead to an article.'**
  String get newsReasonUnresolved;

  /// No description provided for @newsReasonHttp.
  ///
  /// In en, this message translates to:
  /// **'The site refused the request (HTTP {code}).'**
  String newsReasonHttp(String code);

  /// No description provided for @newsReasonTimeout.
  ///
  /// In en, this message translates to:
  /// **'The agent didn\'t get to it within a day.'**
  String get newsReasonTimeout;

  /// No description provided for @newsReasonOther.
  ///
  /// In en, this message translates to:
  /// **'The agent couldn\'t read it ({code}).'**
  String newsReasonOther(String code);

  /// No description provided for @newsTextSize.
  ///
  /// In en, this message translates to:
  /// **'{chars} characters'**
  String newsTextSize(String chars);

  /// No description provided for @newsTextSizeAt.
  ///
  /// In en, this message translates to:
  /// **'{chars} characters · text fetched {time}'**
  String newsTextSizeAt(String chars, String time);

  /// No description provided for @newsTextFromHere.
  ///
  /// In en, this message translates to:
  /// **'text from here'**
  String get newsTextFromHere;

  /// No description provided for @newsReleasesToday.
  ///
  /// In en, this message translates to:
  /// **'{n, plural, =1{1 release} other{{n} releases}}'**
  String newsReleasesToday(int n);

  /// No description provided for @newsReleasesNote.
  ///
  /// In en, this message translates to:
  /// **'A day of releases is one row. It has no article text and no summary.'**
  String get newsReleasesNote;

  /// No description provided for @newsOpenOriginal.
  ///
  /// In en, this message translates to:
  /// **'Open original'**
  String get newsOpenOriginal;

  /// No description provided for @newsOpenReleases.
  ///
  /// In en, this message translates to:
  /// **'Open releases on GitHub'**
  String get newsOpenReleases;

  /// No description provided for @newsOpensInBrowser.
  ///
  /// In en, this message translates to:
  /// **'{host} · opens in your browser'**
  String newsOpensInBrowser(String host);

  /// No description provided for @newsTeach.
  ///
  /// In en, this message translates to:
  /// **'Teach the agent'**
  String get newsTeach;

  /// No description provided for @newsMoreCaption.
  ///
  /// In en, this message translates to:
  /// **'More like this · counts from the next round'**
  String get newsMoreCaption;

  /// No description provided for @newsLessCaption.
  ///
  /// In en, this message translates to:
  /// **'Less like this · counts from the next round'**
  String get newsLessCaption;

  /// No description provided for @newsDayToday.
  ///
  /// In en, this message translates to:
  /// **'Today'**
  String get newsDayToday;

  /// No description provided for @newsRoundsHourly.
  ///
  /// In en, this message translates to:
  /// **'Rounds run every hour'**
  String get newsRoundsHourly;

  /// No description provided for @newsFetchingWord.
  ///
  /// In en, this message translates to:
  /// **'fetching'**
  String get newsFetchingWord;

  /// No description provided for @newsFetchingNow.
  ///
  /// In en, this message translates to:
  /// **'Fetching the text now'**
  String get newsFetchingNow;

  /// No description provided for @newsFetchingNowSub.
  ///
  /// In en, this message translates to:
  /// **'Usually under a minute. It appears here by itself.'**
  String get newsFetchingNowSub;

  /// No description provided for @newsSettingsTitle.
  ///
  /// In en, this message translates to:
  /// **'News settings'**
  String get newsSettingsTitle;

  /// No description provided for @newsSettingsOpen.
  ///
  /// In en, this message translates to:
  /// **'Open News settings'**
  String get newsSettingsOpen;

  /// No description provided for @newsSettingsLoadFailed.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t load the News settings: {error}'**
  String newsSettingsLoadFailed(String error);

  /// No description provided for @newsSettingsSaveFailed.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t save: {error}'**
  String newsSettingsSaveFailed(String error);

  /// No description provided for @newsSetTopics.
  ///
  /// In en, this message translates to:
  /// **'Topics'**
  String get newsSetTopics;

  /// No description provided for @newsSetTopicsNote.
  ///
  /// In en, this message translates to:
  /// **'drag to reorder · tap for the description'**
  String get newsSetTopicsNote;

  /// No description provided for @newsTopicSources.
  ///
  /// In en, this message translates to:
  /// **'{n, plural, =1{1 source} other{{n} sources}}'**
  String newsTopicSources(int n);

  /// No description provided for @newsTopicStories.
  ///
  /// In en, this message translates to:
  /// **'{n, plural, =1{1 story in 24 h} other{{n} stories in 24 h}}'**
  String newsTopicStories(int n);

  /// No description provided for @newsTopicDrag.
  ///
  /// In en, this message translates to:
  /// **'Drag to reorder {name}'**
  String newsTopicDrag(String name);

  /// No description provided for @newsTopicEditorLabel.
  ///
  /// In en, this message translates to:
  /// **'What you care about'**
  String get newsTopicEditorLabel;

  /// No description provided for @newsTopicEditorNote.
  ///
  /// In en, this message translates to:
  /// **'The model reads this when it scores a story. Used from the next round.'**
  String get newsTopicEditorNote;

  /// No description provided for @newsTopicSave.
  ///
  /// In en, this message translates to:
  /// **'Save'**
  String get newsTopicSave;

  /// No description provided for @newsSetFeeds.
  ///
  /// In en, this message translates to:
  /// **'Feeds'**
  String get newsSetFeeds;

  /// No description provided for @newsFeedsFailingNote.
  ///
  /// In en, this message translates to:
  /// **'{n} · {failing} failing'**
  String newsFeedsFailingNote(int n, int failing);

  /// No description provided for @newsFeedsHint.
  ///
  /// In en, this message translates to:
  /// **'Failing feeds first. Tap a feed for its last answer.'**
  String get newsFeedsHint;

  /// No description provided for @newsFeedStatusOk.
  ///
  /// In en, this message translates to:
  /// **'ok'**
  String get newsFeedStatusOk;

  /// No description provided for @newsFeedStatusNotModified.
  ///
  /// In en, this message translates to:
  /// **'not modified'**
  String get newsFeedStatusNotModified;

  /// No description provided for @newsFeedStatusSkipped.
  ///
  /// In en, this message translates to:
  /// **'skipped'**
  String get newsFeedStatusSkipped;

  /// No description provided for @newsFeedStatusError.
  ///
  /// In en, this message translates to:
  /// **'error'**
  String get newsFeedStatusError;

  /// No description provided for @newsFeedStatusNever.
  ///
  /// In en, this message translates to:
  /// **'not checked yet'**
  String get newsFeedStatusNever;

  /// No description provided for @newsFeedInRow.
  ///
  /// In en, this message translates to:
  /// **'{n} in a row'**
  String newsFeedInRow(int n);

  /// No description provided for @newsFeedChecked.
  ///
  /// In en, this message translates to:
  /// **'checked {time}'**
  String newsFeedChecked(String time);

  /// No description provided for @newsFeedKindFeed.
  ///
  /// In en, this message translates to:
  /// **'RSS'**
  String get newsFeedKindFeed;

  /// No description provided for @newsFeedKindGoogle.
  ///
  /// In en, this message translates to:
  /// **'Google News'**
  String get newsFeedKindGoogle;

  /// No description provided for @newsFeedKindReleases.
  ///
  /// In en, this message translates to:
  /// **'Releases'**
  String get newsFeedKindReleases;

  /// No description provided for @newsFeedTitle.
  ///
  /// In en, this message translates to:
  /// **'Feed'**
  String get newsFeedTitle;

  /// No description provided for @newsFeedFailedRounds.
  ///
  /// In en, this message translates to:
  /// **'{n, plural, =1{This feed failed the last round} other{This feed has failed {n} rounds in a row}}'**
  String newsFeedFailedRounds(int n);

  /// No description provided for @newsFeedCopyAddress.
  ///
  /// In en, this message translates to:
  /// **'Copy the address'**
  String get newsFeedCopyAddress;

  /// No description provided for @newsFeedAddressCopied.
  ///
  /// In en, this message translates to:
  /// **'Address copied'**
  String get newsFeedAddressCopied;

  /// No description provided for @newsFeedRowStatus.
  ///
  /// In en, this message translates to:
  /// **'Status'**
  String get newsFeedRowStatus;

  /// No description provided for @newsFeedRowAnswer.
  ///
  /// In en, this message translates to:
  /// **'Last answer'**
  String get newsFeedRowAnswer;

  /// No description provided for @newsFeedRowErrors.
  ///
  /// In en, this message translates to:
  /// **'Errors in a row'**
  String get newsFeedRowErrors;

  /// No description provided for @newsFeedRowChecked.
  ///
  /// In en, this message translates to:
  /// **'Last checked'**
  String get newsFeedRowChecked;

  /// No description provided for @newsFeedRowLastStory.
  ///
  /// In en, this message translates to:
  /// **'Last story'**
  String get newsFeedRowLastStory;

  /// No description provided for @newsFeedRowTopic.
  ///
  /// In en, this message translates to:
  /// **'Topic'**
  String get newsFeedRowTopic;

  /// No description provided for @newsFeedRowKind.
  ///
  /// In en, this message translates to:
  /// **'Kind'**
  String get newsFeedRowKind;

  /// No description provided for @newsFeedNone.
  ///
  /// In en, this message translates to:
  /// **'none yet'**
  String get newsFeedNone;

  /// No description provided for @newsFeedAnswerItems.
  ///
  /// In en, this message translates to:
  /// **'{items} items · {fresh} new'**
  String newsFeedAnswerItems(int items, int fresh);

  /// No description provided for @newsFeedCollect.
  ///
  /// In en, this message translates to:
  /// **'Collect from this feed'**
  String get newsFeedCollect;

  /// No description provided for @newsFeedDelete.
  ///
  /// In en, this message translates to:
  /// **'Delete feed'**
  String get newsFeedDelete;

  /// No description provided for @newsFeedDeleteNote.
  ///
  /// In en, this message translates to:
  /// **'Deleting removes the feed from the desktop. Its stories stay until they age out after 30 days.'**
  String get newsFeedDeleteNote;

  /// No description provided for @newsFeedDeleteTitle.
  ///
  /// In en, this message translates to:
  /// **'Delete this feed?'**
  String get newsFeedDeleteTitle;

  /// No description provided for @newsFeedDeleteBody.
  ///
  /// In en, this message translates to:
  /// **'{address} is no longer read. Its stories stay until they age out.'**
  String newsFeedDeleteBody(String address);

  /// No description provided for @newsFeedDeleteConfirm.
  ///
  /// In en, this message translates to:
  /// **'Delete'**
  String get newsFeedDeleteConfirm;

  /// No description provided for @newsFeedDeleted.
  ///
  /// In en, this message translates to:
  /// **'Feed deleted'**
  String get newsFeedDeleted;

  /// No description provided for @newsFeedGone.
  ///
  /// In en, this message translates to:
  /// **'This feed is not on the desktop any more.'**
  String get newsFeedGone;

  /// No description provided for @newsSetDigestPush.
  ///
  /// In en, this message translates to:
  /// **'Digest and push'**
  String get newsSetDigestPush;

  /// No description provided for @newsDigestTime.
  ///
  /// In en, this message translates to:
  /// **'Digest time'**
  String get newsDigestTime;

  /// No description provided for @newsDigestTimeSub.
  ///
  /// In en, this message translates to:
  /// **'The day\'s first stories are ready by then'**
  String get newsDigestTimeSub;

  /// No description provided for @newsMustReadPush.
  ///
  /// In en, this message translates to:
  /// **'Must-read push'**
  String get newsMustReadPush;

  /// No description provided for @newsMustReadPushSub.
  ///
  /// In en, this message translates to:
  /// **'Score 9 only · between {time} and 22:00'**
  String newsMustReadPushSub(String time);

  /// No description provided for @newsPushMax.
  ///
  /// In en, this message translates to:
  /// **'At most per day'**
  String get newsPushMax;

  /// No description provided for @newsPushMaxSub.
  ///
  /// In en, this message translates to:
  /// **'0 turns the push off for the day'**
  String get newsPushMaxSub;

  /// No description provided for @newsPushFewer.
  ///
  /// In en, this message translates to:
  /// **'Fewer'**
  String get newsPushFewer;

  /// No description provided for @newsPushMoreTooltip.
  ///
  /// In en, this message translates to:
  /// **'More'**
  String get newsPushMoreTooltip;

  /// No description provided for @newsPushPhoneOff.
  ///
  /// In en, this message translates to:
  /// **'This phone shows them once Settings → Notifications → News is on.'**
  String get newsPushPhoneOff;

  /// No description provided for @settingsNotifyNews.
  ///
  /// In en, this message translates to:
  /// **'News'**
  String get settingsNotifyNews;

  /// No description provided for @settingsNotifyNewsSub.
  ///
  /// In en, this message translates to:
  /// **'{n, plural, =0{Must-reads are off for now (the daily limit is 0)} =1{At most 1 must-read a day} other{At most {n} must-reads a day}}'**
  String settingsNotifyNewsSub(int n);

  /// No description provided for @settingsNotifyNewsSubPlain.
  ///
  /// In en, this message translates to:
  /// **'Must-read stories, a few a day'**
  String get settingsNotifyNewsSubPlain;

  /// No description provided for @notifyChannelNews.
  ///
  /// In en, this message translates to:
  /// **'News'**
  String get notifyChannelNews;

  /// No description provided for @notifyChannelNewsDesc.
  ///
  /// In en, this message translates to:
  /// **'Must-read stories the agent found'**
  String get notifyChannelNewsDesc;

  /// No description provided for @notifyNewsSave.
  ///
  /// In en, this message translates to:
  /// **'Save'**
  String get notifyNewsSave;

  /// No description provided for @notifyNewsSaveFailed.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t save: {error}'**
  String notifyNewsSaveFailed(String error);

  /// No description provided for @desktopKeyArea.
  ///
  /// In en, this message translates to:
  /// **'Ctrl+{digit}'**
  String desktopKeyArea(String digit);

  /// No description provided for @desktopKeySettings.
  ///
  /// In en, this message translates to:
  /// **'Ctrl+,'**
  String get desktopKeySettings;

  /// No description provided for @desktopKeyNewChat.
  ///
  /// In en, this message translates to:
  /// **'Ctrl+N'**
  String get desktopKeyNewChat;

  /// No description provided for @railSearch.
  ///
  /// In en, this message translates to:
  /// **'Search'**
  String get railSearch;

  /// No description provided for @paletteHint.
  ///
  /// In en, this message translates to:
  /// **'Search chats, news, pages and actions'**
  String get paletteHint;

  /// No description provided for @paletteNow.
  ///
  /// In en, this message translates to:
  /// **'Now'**
  String get paletteNow;

  /// No description provided for @paletteGoTo.
  ///
  /// In en, this message translates to:
  /// **'Go to'**
  String get paletteGoTo;

  /// No description provided for @paletteRecent.
  ///
  /// In en, this message translates to:
  /// **'Recent chats'**
  String get paletteRecent;

  /// No description provided for @paletteChats.
  ///
  /// In en, this message translates to:
  /// **'Chats'**
  String get paletteChats;

  /// No description provided for @palettePages.
  ///
  /// In en, this message translates to:
  /// **'Pages'**
  String get palettePages;

  /// No description provided for @paletteActions.
  ///
  /// In en, this message translates to:
  /// **'Actions'**
  String get paletteActions;

  /// No description provided for @paletteArchived.
  ///
  /// In en, this message translates to:
  /// **'Archived'**
  String get paletteArchived;

  /// No description provided for @paletteNewAgent.
  ///
  /// In en, this message translates to:
  /// **'New Agent chat'**
  String get paletteNewAgent;

  /// No description provided for @paletteNewGeneral.
  ///
  /// In en, this message translates to:
  /// **'New General chat'**
  String get paletteNewGeneral;

  /// No description provided for @paletteRefresh.
  ///
  /// In en, this message translates to:
  /// **'Refresh this page'**
  String get paletteRefresh;

  /// No description provided for @paletteSwitchModel.
  ///
  /// In en, this message translates to:
  /// **'Switch the local model'**
  String get paletteSwitchModel;

  /// No description provided for @paletteMove.
  ///
  /// In en, this message translates to:
  /// **'Move'**
  String get paletteMove;

  /// No description provided for @paletteOpen.
  ///
  /// In en, this message translates to:
  /// **'Open'**
  String get paletteOpen;

  /// No description provided for @shortcutsTitle.
  ///
  /// In en, this message translates to:
  /// **'Keyboard shortcuts'**
  String get shortcutsTitle;

  /// No description provided for @shortcutsGo.
  ///
  /// In en, this message translates to:
  /// **'Go to'**
  String get shortcutsGo;

  /// No description provided for @shortcutsPalette.
  ///
  /// In en, this message translates to:
  /// **'Command palette'**
  String get shortcutsPalette;

  /// No description provided for @shortcutsSheet.
  ///
  /// In en, this message translates to:
  /// **'This list'**
  String get shortcutsSheet;

  /// No description provided for @shortcutsPanes.
  ///
  /// In en, this message translates to:
  /// **'Panes and lists'**
  String get shortcutsPanes;

  /// No description provided for @shortcutsList.
  ///
  /// In en, this message translates to:
  /// **'Show or hide the list column'**
  String get shortcutsList;

  /// No description provided for @shortcutsInspector.
  ///
  /// In en, this message translates to:
  /// **'Show or hide the inspector'**
  String get shortcutsInspector;

  /// No description provided for @shortcutsNextTab.
  ///
  /// In en, this message translates to:
  /// **'Next inspector tab'**
  String get shortcutsNextTab;

  /// No description provided for @shortcutsUsage.
  ///
  /// In en, this message translates to:
  /// **'Usage of the open chat'**
  String get shortcutsUsage;

  /// No description provided for @shortcutsFind.
  ///
  /// In en, this message translates to:
  /// **'Search the list or the chat'**
  String get shortcutsFind;

  /// No description provided for @shortcutsRefresh.
  ///
  /// In en, this message translates to:
  /// **'Refresh'**
  String get shortcutsRefresh;

  /// No description provided for @shortcutsRows.
  ///
  /// In en, this message translates to:
  /// **'Next / previous row'**
  String get shortcutsRows;

  /// No description provided for @shortcutsArchive.
  ///
  /// In en, this message translates to:
  /// **'Archive the open chat'**
  String get shortcutsArchive;

  /// No description provided for @shortcutsUndo.
  ///
  /// In en, this message translates to:
  /// **'Undo the archive'**
  String get shortcutsUndo;

  /// No description provided for @shortcutsOverlay.
  ///
  /// In en, this message translates to:
  /// **'Close an overlay pane · back to the list'**
  String get shortcutsOverlay;

  /// No description provided for @shortcutsEnterRow.
  ///
  /// In en, this message translates to:
  /// **'Open the row, or into the content'**
  String get shortcutsEnterRow;

  /// No description provided for @shortcutsPane.
  ///
  /// In en, this message translates to:
  /// **'Next / previous pane'**
  String get shortcutsPane;

  /// No description provided for @shortcutsRowMenu.
  ///
  /// In en, this message translates to:
  /// **'Menu of the selected row'**
  String get shortcutsRowMenu;

  /// No description provided for @shortcutsDock.
  ///
  /// In en, this message translates to:
  /// **'Terminal dock'**
  String get shortcutsDock;

  /// No description provided for @shortcutsDockToggle.
  ///
  /// In en, this message translates to:
  /// **'Open the dock, focus it, close it'**
  String get shortcutsDockToggle;

  /// No description provided for @shortcutsDockBack.
  ///
  /// In en, this message translates to:
  /// **'Give the focus back'**
  String get shortcutsDockBack;

  /// No description provided for @shortcutsChat.
  ///
  /// In en, this message translates to:
  /// **'Chat'**
  String get shortcutsChat;

  /// No description provided for @shortcutsSend.
  ///
  /// In en, this message translates to:
  /// **'Send'**
  String get shortcutsSend;

  /// No description provided for @shortcutsNewLine.
  ///
  /// In en, this message translates to:
  /// **'New line'**
  String get shortcutsNewLine;

  /// No description provided for @shortcutsAttach.
  ///
  /// In en, this message translates to:
  /// **'Attach a file'**
  String get shortcutsAttach;

  /// No description provided for @shortcutsPasteImage.
  ///
  /// In en, this message translates to:
  /// **'Paste an image or files'**
  String get shortcutsPasteImage;

  /// No description provided for @shortcutsStop.
  ///
  /// In en, this message translates to:
  /// **'Stop the run'**
  String get shortcutsStop;

  /// No description provided for @shortcutsThinking.
  ///
  /// In en, this message translates to:
  /// **'Thinking on / off'**
  String get shortcutsThinking;

  /// No description provided for @shortcutsApprovals.
  ///
  /// In en, this message translates to:
  /// **'Approvals'**
  String get shortcutsApprovals;

  /// No description provided for @shortcutsAllow.
  ///
  /// In en, this message translates to:
  /// **'Allow once (a focused approval)'**
  String get shortcutsAllow;

  /// No description provided for @shortcutsDeny.
  ///
  /// In en, this message translates to:
  /// **'Deny (a focused approval)'**
  String get shortcutsDeny;

  /// No description provided for @shortcutsEditors.
  ///
  /// In en, this message translates to:
  /// **'Editors'**
  String get shortcutsEditors;

  /// No description provided for @shortcutsSave.
  ///
  /// In en, this message translates to:
  /// **'Save'**
  String get shortcutsSave;

  /// No description provided for @shortcutsCancel.
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get shortcutsCancel;

  /// No description provided for @shortcutsOpen.
  ///
  /// In en, this message translates to:
  /// **'Open'**
  String get shortcutsOpen;

  /// No description provided for @shortcutsFolderUp.
  ///
  /// In en, this message translates to:
  /// **'Up a folder'**
  String get shortcutsFolderUp;

  /// No description provided for @shortcutsSelectAll.
  ///
  /// In en, this message translates to:
  /// **'Select all'**
  String get shortcutsSelectAll;

  /// No description provided for @shortcutsClip.
  ///
  /// In en, this message translates to:
  /// **'Copy · cut · paste'**
  String get shortcutsClip;

  /// No description provided for @shortcutsRename.
  ///
  /// In en, this message translates to:
  /// **'Rename'**
  String get shortcutsRename;

  /// No description provided for @shortcutsTrash.
  ///
  /// In en, this message translates to:
  /// **'Move to the trash'**
  String get shortcutsTrash;

  /// No description provided for @shortcutsNoteSelect.
  ///
  /// In en, this message translates to:
  /// **'Pick a note'**
  String get shortcutsNoteSelect;

  /// No description provided for @shortcutsNoteRange.
  ///
  /// In en, this message translates to:
  /// **'Pick the notes up to it'**
  String get shortcutsNoteRange;

  /// No description provided for @shortcutsDelete.
  ///
  /// In en, this message translates to:
  /// **'Delete permanently'**
  String get shortcutsDelete;

  /// No description provided for @shortcutsUpload.
  ///
  /// In en, this message translates to:
  /// **'Upload'**
  String get shortcutsUpload;

  /// No description provided for @paletteEmpty.
  ///
  /// In en, this message translates to:
  /// **'Nothing matches “{query}”'**
  String paletteEmpty(String query);

  /// No description provided for @paletteRun.
  ///
  /// In en, this message translates to:
  /// **'Running {time}'**
  String paletteRun(String time);

  /// No description provided for @paletteApprovalWaits.
  ///
  /// In en, this message translates to:
  /// **'Agent waits {time}'**
  String paletteApprovalWaits(String time);

  /// No description provided for @paletteApprovalLate.
  ///
  /// In en, this message translates to:
  /// **'Approvable until {time}'**
  String paletteApprovalLate(String time);

  /// No description provided for @paletteSettingsPage.
  ///
  /// In en, this message translates to:
  /// **'Settings · {section}'**
  String paletteSettingsPage(String section);

  /// No description provided for @desktopInspectorToggle.
  ///
  /// In en, this message translates to:
  /// **'Inspector (Ctrl+I)'**
  String get desktopInspectorToggle;

  /// No description provided for @desktopInspectorClose.
  ///
  /// In en, this message translates to:
  /// **'Close the inspector'**
  String get desktopInspectorClose;

  /// No description provided for @desktopChatsEmpty.
  ///
  /// In en, this message translates to:
  /// **'No chat open'**
  String get desktopChatsEmpty;

  /// No description provided for @desktopChatsEmptySub.
  ///
  /// In en, this message translates to:
  /// **'Pick one from the list or start a new one'**
  String get desktopChatsEmptySub;

  /// No description provided for @desktopStatusConnected.
  ///
  /// In en, this message translates to:
  /// **'Connected'**
  String get desktopStatusConnected;

  /// No description provided for @desktopStatusReconnecting.
  ///
  /// In en, this message translates to:
  /// **'Reconnecting…'**
  String get desktopStatusReconnecting;

  /// No description provided for @desktopStatusOfflineSince.
  ///
  /// In en, this message translates to:
  /// **'Offline · last seen {time}'**
  String desktopStatusOfflineSince(String time);

  /// No description provided for @desktopStatusApprovals.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 approval · {clock}} other{{count} approvals · {clock}}}'**
  String desktopStatusApprovals(int count, String clock);

  /// No description provided for @desktopStatusLate.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 late approval · until {time}} other{{count} late approvals · until {time}}}'**
  String desktopStatusLate(int count, String time);

  /// No description provided for @desktopStatusRun.
  ///
  /// In en, this message translates to:
  /// **'run {clock}'**
  String desktopStatusRun(String clock);

  /// No description provided for @desktopStatusSwitching.
  ///
  /// In en, this message translates to:
  /// **'switching {clock}'**
  String desktopStatusSwitching(String clock);

  /// No description provided for @desktopStatusLlamaStopped.
  ///
  /// In en, this message translates to:
  /// **'llama-server stopped'**
  String get desktopStatusLlamaStopped;

  /// No description provided for @desktopStatusSlotBusy.
  ///
  /// In en, this message translates to:
  /// **'slot busy'**
  String get desktopStatusSlotBusy;

  /// No description provided for @desktopStatusSlotIdle.
  ///
  /// In en, this message translates to:
  /// **'slot idle'**
  String get desktopStatusSlotIdle;

  /// No description provided for @desktopRowMore.
  ///
  /// In en, this message translates to:
  /// **'More actions'**
  String get desktopRowMore;

  /// No description provided for @desktopRowOpen.
  ///
  /// In en, this message translates to:
  /// **'Open'**
  String get desktopRowOpen;

  /// No description provided for @desktopInspectorRun.
  ///
  /// In en, this message translates to:
  /// **'Run'**
  String get desktopInspectorRun;

  /// No description provided for @desktopInspectorNoRun.
  ///
  /// In en, this message translates to:
  /// **'No run in this chat yet'**
  String get desktopInspectorNoRun;

  /// No description provided for @desktopInspectorNoSteps.
  ///
  /// In en, this message translates to:
  /// **'No tool steps in this run'**
  String get desktopInspectorNoSteps;

  /// No description provided for @desktopInspectorNoOutput.
  ///
  /// In en, this message translates to:
  /// **'No output'**
  String get desktopInspectorNoOutput;

  /// No description provided for @desktopInspectorContext.
  ///
  /// In en, this message translates to:
  /// **'Context'**
  String get desktopInspectorContext;

  /// No description provided for @desktopDropToAttach.
  ///
  /// In en, this message translates to:
  /// **'Drop to attach'**
  String get desktopDropToAttach;

  /// No description provided for @desktopDropHint.
  ///
  /// In en, this message translates to:
  /// **'Photos and files · up to {max} per message'**
  String desktopDropHint(int max);

  /// No description provided for @desktopComposerAttach.
  ///
  /// In en, this message translates to:
  /// **'Attach a file (Ctrl+O)'**
  String get desktopComposerAttach;

  /// No description provided for @desktopMenuCopy.
  ///
  /// In en, this message translates to:
  /// **'Copy'**
  String get desktopMenuCopy;

  /// No description provided for @desktopMenuCopyCommand.
  ///
  /// In en, this message translates to:
  /// **'Copy command'**
  String get desktopMenuCopyCommand;

  /// No description provided for @desktopMenuCopyOutput.
  ///
  /// In en, this message translates to:
  /// **'Copy output'**
  String get desktopMenuCopyOutput;

  /// No description provided for @desktopMenuShowInInspector.
  ///
  /// In en, this message translates to:
  /// **'Show in inspector'**
  String get desktopMenuShowInInspector;

  /// No description provided for @desktopMenuShowRun.
  ///
  /// In en, this message translates to:
  /// **'Show the run in the inspector'**
  String get desktopMenuShowRun;

  /// No description provided for @desktopInspectorThinking.
  ///
  /// In en, this message translates to:
  /// **'Thinking'**
  String get desktopInspectorThinking;

  /// No description provided for @desktopInspectorReasoningLater.
  ///
  /// In en, this message translates to:
  /// **'The reasoning arrives when the run ends'**
  String get desktopInspectorReasoningLater;

  /// No description provided for @desktopInspectorModel.
  ///
  /// In en, this message translates to:
  /// **'Model'**
  String get desktopInspectorModel;

  /// No description provided for @desktopInspectorLatest.
  ///
  /// In en, this message translates to:
  /// **'Latest run'**
  String get desktopInspectorLatest;

  /// No description provided for @desktopDraft.
  ///
  /// In en, this message translates to:
  /// **'Draft'**
  String get desktopDraft;

  /// No description provided for @desktopFindHint.
  ///
  /// In en, this message translates to:
  /// **'Find in this chat'**
  String get desktopFindHint;

  /// No description provided for @desktopFindCount.
  ///
  /// In en, this message translates to:
  /// **'{at} / {count}'**
  String desktopFindCount(int at, int count);

  /// No description provided for @desktopFindNone.
  ///
  /// In en, this message translates to:
  /// **'No matches'**
  String get desktopFindNone;

  /// No description provided for @desktopFindTooltip.
  ///
  /// In en, this message translates to:
  /// **'Find in the chat (Ctrl+F)'**
  String get desktopFindTooltip;

  /// No description provided for @desktopFindNewer.
  ///
  /// In en, this message translates to:
  /// **'Newer match (Shift+Enter)'**
  String get desktopFindNewer;

  /// No description provided for @desktopFindOlder.
  ///
  /// In en, this message translates to:
  /// **'Older match (Enter)'**
  String get desktopFindOlder;

  /// No description provided for @desktopFindClose.
  ///
  /// In en, this message translates to:
  /// **'Close (Esc)'**
  String get desktopFindClose;

  /// No description provided for @desktopArchivedEmpty.
  ///
  /// In en, this message translates to:
  /// **'No archived chats. Archive one with E or from its row.'**
  String get desktopArchivedEmpty;

  /// No description provided for @desktopRefresh.
  ///
  /// In en, this message translates to:
  /// **'Refresh (Ctrl+R)'**
  String get desktopRefresh;

  /// No description provided for @desktopKeyAllow.
  ///
  /// In en, this message translates to:
  /// **'Ctrl+Enter'**
  String get desktopKeyAllow;

  /// No description provided for @desktopKeyDeny.
  ///
  /// In en, this message translates to:
  /// **'Ctrl+⌫'**
  String get desktopKeyDeny;

  /// No description provided for @desktopApprovalsTitle.
  ///
  /// In en, this message translates to:
  /// **'Needs approval'**
  String get desktopApprovalsTitle;

  /// No description provided for @desktopApprovalsWaiting.
  ///
  /// In en, this message translates to:
  /// **'{count} waiting'**
  String desktopApprovalsWaiting(int count);

  /// No description provided for @desktopApprovalsShowAll.
  ///
  /// In en, this message translates to:
  /// **'Show all {count}'**
  String desktopApprovalsShowAll(int count);

  /// No description provided for @desktopApprovalsDeadlines.
  ///
  /// In en, this message translates to:
  /// **'expires in the agent {agent} · approvable until {until}'**
  String desktopApprovalsDeadlines(String agent, String until);

  /// No description provided for @desktopApprovalsLate.
  ///
  /// In en, this message translates to:
  /// **'Agent stopped waiting at {at} · approvable until {until}'**
  String desktopApprovalsLate(String at, String until);

  /// No description provided for @desktopApprovalsFailed.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t send the answer: {reason}'**
  String desktopApprovalsFailed(String reason);

  /// No description provided for @desktopApprovalsYou.
  ///
  /// In en, this message translates to:
  /// **'You · this device'**
  String get desktopApprovalsYou;

  /// No description provided for @newsStoryTab.
  ///
  /// In en, this message translates to:
  /// **'Story'**
  String get newsStoryTab;

  /// No description provided for @newsOpenTopic.
  ///
  /// In en, this message translates to:
  /// **'Open topic'**
  String get newsOpenTopic;

  /// No description provided for @newsTopicTab.
  ///
  /// In en, this message translates to:
  /// **'Topic'**
  String get newsTopicTab;

  /// No description provided for @desktopNewsEmpty.
  ///
  /// In en, this message translates to:
  /// **'No story open'**
  String get desktopNewsEmpty;

  /// No description provided for @desktopNewsEmptySub.
  ///
  /// In en, this message translates to:
  /// **'Pick one from the list'**
  String get desktopNewsEmptySub;

  /// No description provided for @desktopWatchesEmpty.
  ///
  /// In en, this message translates to:
  /// **'No watch open'**
  String get desktopWatchesEmpty;

  /// No description provided for @desktopWatchesEmptySub.
  ///
  /// In en, this message translates to:
  /// **'Pick one from the list'**
  String get desktopWatchesEmptySub;

  /// No description provided for @desktopNotesEmpty.
  ///
  /// In en, this message translates to:
  /// **'No note open'**
  String get desktopNotesEmpty;

  /// No description provided for @desktopNotesEmptySub.
  ///
  /// In en, this message translates to:
  /// **'Pick one from the list, or press Ctrl+N for a new one'**
  String get desktopNotesEmptySub;

  /// No description provided for @desktopWatchNext.
  ///
  /// In en, this message translates to:
  /// **'next {when}'**
  String desktopWatchNext(String when);

  /// No description provided for @watchTabHits.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =0{Hits} other{Hits · {count}}}'**
  String watchTabHits(int count);

  /// No description provided for @watchTabRejected.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =0{Rejected} other{Rejected · {count}}}'**
  String watchTabRejected(int count);

  /// No description provided for @watchTabWaiting.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =0{Waiting} other{Waiting · {count}}}'**
  String watchTabWaiting(int count);

  /// No description provided for @desktopWatchNoRejected.
  ///
  /// In en, this message translates to:
  /// **'Nothing rejected yet.'**
  String get desktopWatchNoRejected;

  /// No description provided for @desktopWatchNoWaiting.
  ///
  /// In en, this message translates to:
  /// **'Nothing waits for the judge.'**
  String get desktopWatchNoWaiting;

  /// No description provided for @watchHitTab.
  ///
  /// In en, this message translates to:
  /// **'Hit'**
  String get watchHitTab;

  /// No description provided for @desktopWatchHitGone.
  ///
  /// In en, this message translates to:
  /// **'This listing is not loaded any more.'**
  String get desktopWatchHitGone;

  /// No description provided for @desktopWatchSeen.
  ///
  /// In en, this message translates to:
  /// **'seen {when}'**
  String desktopWatchSeen(String when);

  /// No description provided for @desktopWatchJudge.
  ///
  /// In en, this message translates to:
  /// **'Judge'**
  String get desktopWatchJudge;

  /// No description provided for @desktopWatchListing.
  ///
  /// In en, this message translates to:
  /// **'Listing'**
  String get desktopWatchListing;

  /// No description provided for @desktopSchedulesEmpty.
  ///
  /// In en, this message translates to:
  /// **'No schedule open'**
  String get desktopSchedulesEmpty;

  /// No description provided for @desktopSchedulesEmptySub.
  ///
  /// In en, this message translates to:
  /// **'Pick one from the list'**
  String get desktopSchedulesEmptySub;

  /// No description provided for @desktopScheduleDetails.
  ///
  /// In en, this message translates to:
  /// **'Details'**
  String get desktopScheduleDetails;

  /// No description provided for @desktopScheduleCron.
  ///
  /// In en, this message translates to:
  /// **'Cron'**
  String get desktopScheduleCron;

  /// No description provided for @desktopScheduleLastRun.
  ///
  /// In en, this message translates to:
  /// **'Last run'**
  String get desktopScheduleLastRun;

  /// No description provided for @desktopScheduleRunsTab.
  ///
  /// In en, this message translates to:
  /// **'Runs'**
  String get desktopScheduleRunsTab;

  /// No description provided for @desktopScheduleOlderRuns.
  ///
  /// In en, this message translates to:
  /// **'Load older'**
  String get desktopScheduleOlderRuns;

  /// No description provided for @desktopScheduleBriefRuns.
  ///
  /// In en, this message translates to:
  /// **'The brief is written without a run: each one is a card on the Dashboard.'**
  String get desktopScheduleBriefRuns;

  /// No description provided for @desktopScheduleRunsOld.
  ///
  /// In en, this message translates to:
  /// **'This server lists only the last run; the rest needs a backend with API 22.'**
  String get desktopScheduleRunsOld;

  /// No description provided for @settingsRememberPanes.
  ///
  /// In en, this message translates to:
  /// **'Remember pane widths'**
  String get settingsRememberPanes;

  /// No description provided for @settingsRememberPanesSub.
  ///
  /// In en, this message translates to:
  /// **'Each area\'s list and inspector widths, and whether they are open, across starts'**
  String get settingsRememberPanesSub;

  /// No description provided for @settingsInspectorDefault.
  ///
  /// In en, this message translates to:
  /// **'Open the inspector by default'**
  String get settingsInspectorDefault;

  /// No description provided for @settingsInspectorDefaultSub.
  ///
  /// In en, this message translates to:
  /// **'Where a page has one: a chat\'s run, a story\'s sources, a watch\'s listing'**
  String get settingsInspectorDefaultSub;

  /// No description provided for @settingsTextSize.
  ///
  /// In en, this message translates to:
  /// **'Text size'**
  String get settingsTextSize;

  /// No description provided for @settingsTextSizeSub.
  ///
  /// In en, this message translates to:
  /// **'Only the text grows; panes and icons keep their size'**
  String get settingsTextSizeSub;

  /// No description provided for @settingsTextSizeSystem.
  ///
  /// In en, this message translates to:
  /// **'System'**
  String get settingsTextSizeSystem;

  /// No description provided for @desktopPersonaOverview.
  ///
  /// In en, this message translates to:
  /// **'Overview'**
  String get desktopPersonaOverview;

  /// No description provided for @desktopPersonaSaved.
  ///
  /// In en, this message translates to:
  /// **'Saved'**
  String get desktopPersonaSaved;

  /// No description provided for @desktopApprovalsEmpty.
  ///
  /// In en, this message translates to:
  /// **'No approval open'**
  String get desktopApprovalsEmpty;

  /// No description provided for @desktopApprovalsEmptySub.
  ///
  /// In en, this message translates to:
  /// **'Pick one from the list'**
  String get desktopApprovalsEmptySub;

  /// No description provided for @desktopApprovalWaitingWord.
  ///
  /// In en, this message translates to:
  /// **'Waiting'**
  String get desktopApprovalWaitingWord;

  /// No description provided for @desktopApprovalLateWord.
  ///
  /// In en, this message translates to:
  /// **'Late'**
  String get desktopApprovalLateWord;

  /// No description provided for @desktopApprovalUntil.
  ///
  /// In en, this message translates to:
  /// **'approvable until {time}'**
  String desktopApprovalUntil(String time);

  /// No description provided for @desktopApprovalWhy.
  ///
  /// In en, this message translates to:
  /// **'Why the agent asks'**
  String get desktopApprovalWhy;

  /// No description provided for @desktopApprovalGone.
  ///
  /// In en, this message translates to:
  /// **'This approval is not stored on this device any more.'**
  String get desktopApprovalGone;

  /// No description provided for @desktopDockToBottom.
  ///
  /// In en, this message translates to:
  /// **'Move to the dock (Ctrl+`)'**
  String get desktopDockToBottom;

  /// No description provided for @desktopDockOpenInFull.
  ///
  /// In en, this message translates to:
  /// **'Open in the Terminal area'**
  String get desktopDockOpenInFull;

  /// No description provided for @desktopDockClose.
  ///
  /// In en, this message translates to:
  /// **'Close the dock (Ctrl+`)'**
  String get desktopDockClose;

  /// No description provided for @desktopDockNotReady.
  ///
  /// In en, this message translates to:
  /// **'The terminal is set up in the Terminal area.'**
  String get desktopDockNotReady;

  /// No description provided for @desktopDockOpenTerminal.
  ///
  /// In en, this message translates to:
  /// **'Open Terminal'**
  String get desktopDockOpenTerminal;

  /// No description provided for @desktopFilesRoot.
  ///
  /// In en, this message translates to:
  /// **'File system'**
  String get desktopFilesRoot;

  /// No description provided for @desktopFileInfo.
  ///
  /// In en, this message translates to:
  /// **'Info'**
  String get desktopFileInfo;

  /// No description provided for @desktopFileModified.
  ///
  /// In en, this message translates to:
  /// **'Modified'**
  String get desktopFileModified;

  /// No description provided for @desktopFileNoPreview.
  ///
  /// In en, this message translates to:
  /// **'No preview for this kind of file.'**
  String get desktopFileNoPreview;

  /// No description provided for @desktopFileOpenWhole.
  ///
  /// In en, this message translates to:
  /// **'Open the whole file'**
  String get desktopFileOpenWhole;

  /// No description provided for @desktopFilePreviewFailed.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t load the preview: {reason}'**
  String desktopFilePreviewFailed(String reason);

  /// No description provided for @desktopFileItems.
  ///
  /// In en, this message translates to:
  /// **'Contents'**
  String get desktopFileItems;

  /// No description provided for @desktopFilePermissions.
  ///
  /// In en, this message translates to:
  /// **'Permissions'**
  String get desktopFilePermissions;

  /// No description provided for @desktopFileOwner.
  ///
  /// In en, this message translates to:
  /// **'Owner'**
  String get desktopFileOwner;

  /// No description provided for @desktopFileWhere.
  ///
  /// In en, this message translates to:
  /// **'Where'**
  String get desktopFileWhere;

  /// No description provided for @desktopFilePath.
  ///
  /// In en, this message translates to:
  /// **'Path'**
  String get desktopFilePath;

  /// No description provided for @desktopFileLink.
  ///
  /// In en, this message translates to:
  /// **'Link to'**
  String get desktopFileLink;

  /// No description provided for @desktopFileFilesystem.
  ///
  /// In en, this message translates to:
  /// **'File system'**
  String get desktopFileFilesystem;

  /// No description provided for @desktopFileFolders.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 folder} other{{count} folders}}'**
  String desktopFileFolders(int count);

  /// No description provided for @desktopFilesDropTo.
  ///
  /// In en, this message translates to:
  /// **'Drop to upload to {folder}'**
  String desktopFilesDropTo(String folder);

  /// No description provided for @desktopFilesDropSkipped.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{A folder was left out: only files are uploaded.} other{{count} folders were left out: only files are uploaded.}}'**
  String desktopFilesDropSkipped(int count);

  /// No description provided for @desktopFileFiles.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 file} other{{count} files}}'**
  String desktopFileFiles(int count);

  /// No description provided for @navInbox.
  ///
  /// In en, this message translates to:
  /// **'Inbox'**
  String get navInbox;

  /// No description provided for @inboxOpen.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 open} other{{count} open}}'**
  String inboxOpen(int count);

  /// No description provided for @inboxKindApproval.
  ///
  /// In en, this message translates to:
  /// **'Approval'**
  String get inboxKindApproval;

  /// No description provided for @inboxKindLateApproval.
  ///
  /// In en, this message translates to:
  /// **'Late approval'**
  String get inboxKindLateApproval;

  /// No description provided for @inboxKindWatchHit.
  ///
  /// In en, this message translates to:
  /// **'Watch hit'**
  String get inboxKindWatchHit;

  /// No description provided for @inboxKindFeedFailing.
  ///
  /// In en, this message translates to:
  /// **'Feed failing'**
  String get inboxKindFeedFailing;

  /// No description provided for @inboxKindSwitchFailed.
  ///
  /// In en, this message translates to:
  /// **'Model switch failed'**
  String get inboxKindSwitchFailed;

  /// No description provided for @inboxKindScheduleFailed.
  ///
  /// In en, this message translates to:
  /// **'Schedule failed'**
  String get inboxKindScheduleFailed;

  /// No description provided for @inboxDone.
  ///
  /// In en, this message translates to:
  /// **'Done'**
  String get inboxDone;

  /// No description provided for @inboxCleared.
  ///
  /// In en, this message translates to:
  /// **'Cleared'**
  String get inboxCleared;

  /// No description provided for @inboxDoneFailed.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t clear it: {reason}'**
  String inboxDoneFailed(String reason);

  /// No description provided for @inboxUndoFailed.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t bring it back: {reason}'**
  String inboxUndoFailed(String reason);

  /// No description provided for @inboxLoadFailed.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t load the Inbox: {reason}'**
  String inboxLoadFailed(String reason);

  /// No description provided for @inboxDoneToday.
  ///
  /// In en, this message translates to:
  /// **'Done today'**
  String get inboxDoneToday;

  /// No description provided for @inboxDoneCount.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 done today} other{{count} done today}}'**
  String inboxDoneCount(int count);

  /// No description provided for @inboxClearedAt.
  ///
  /// In en, this message translates to:
  /// **'Cleared {time}'**
  String inboxClearedAt(String time);

  /// No description provided for @inboxEmptyTitle.
  ///
  /// In en, this message translates to:
  /// **'Nothing needs you'**
  String get inboxEmptyTitle;

  /// No description provided for @inboxEmptySub.
  ///
  /// In en, this message translates to:
  /// **'Approvals, watch hits, must-reads and what failed show here'**
  String get inboxEmptySub;

  /// No description provided for @inboxEmptyDone.
  ///
  /// In en, this message translates to:
  /// **'The last item was cleared at {time} · {done}'**
  String inboxEmptyDone(String time, String done);

  /// No description provided for @inboxLastCleared.
  ///
  /// In en, this message translates to:
  /// **'Last item cleared at {time}'**
  String inboxLastCleared(String time);

  /// No description provided for @desktopInboxEmpty.
  ///
  /// In en, this message translates to:
  /// **'No item open'**
  String get desktopInboxEmpty;

  /// No description provided for @desktopInboxEmptySub.
  ///
  /// In en, this message translates to:
  /// **'Pick one from the list'**
  String get desktopInboxEmptySub;

  /// No description provided for @inboxHeader.
  ///
  /// In en, this message translates to:
  /// **'Inbox · {index} of {count}'**
  String inboxHeader(int index, int count);

  /// No description provided for @inboxHeaderDone.
  ///
  /// In en, this message translates to:
  /// **'Inbox · done today'**
  String get inboxHeaderDone;

  /// No description provided for @inboxPrevious.
  ///
  /// In en, this message translates to:
  /// **'Previous (K)'**
  String get inboxPrevious;

  /// No description provided for @inboxNext.
  ///
  /// In en, this message translates to:
  /// **'Next (J)'**
  String get inboxNext;

  /// No description provided for @inboxGone.
  ///
  /// In en, this message translates to:
  /// **'This item is not in the Inbox any more.'**
  String get inboxGone;

  /// No description provided for @inboxHintMove.
  ///
  /// In en, this message translates to:
  /// **'move'**
  String get inboxHintMove;

  /// No description provided for @inboxHintOpen.
  ///
  /// In en, this message translates to:
  /// **'open'**
  String get inboxHintOpen;

  /// No description provided for @inboxHintDone.
  ///
  /// In en, this message translates to:
  /// **'done'**
  String get inboxHintDone;

  /// No description provided for @inboxHintUndo.
  ///
  /// In en, this message translates to:
  /// **'undo'**
  String get inboxHintUndo;

  /// No description provided for @inboxOpenWatch.
  ///
  /// In en, this message translates to:
  /// **'Open watch'**
  String get inboxOpenWatch;

  /// No description provided for @inboxOpenInNews.
  ///
  /// In en, this message translates to:
  /// **'Open in News'**
  String get inboxOpenInNews;

  /// No description provided for @inboxOpenFeed.
  ///
  /// In en, this message translates to:
  /// **'Open the feed'**
  String get inboxOpenFeed;

  /// No description provided for @inboxOpenSystem.
  ///
  /// In en, this message translates to:
  /// **'Open System'**
  String get inboxOpenSystem;

  /// No description provided for @inboxOpenSchedule.
  ///
  /// In en, this message translates to:
  /// **'Open the schedule'**
  String get inboxOpenSchedule;

  /// No description provided for @inboxWatchTab.
  ///
  /// In en, this message translates to:
  /// **'Watch'**
  String get inboxWatchTab;

  /// No description provided for @inboxSwitchBack.
  ///
  /// In en, this message translates to:
  /// **'back on {model}'**
  String inboxSwitchBack(String model);

  /// No description provided for @inboxSwitchDown.
  ///
  /// In en, this message translates to:
  /// **'llama-server is down'**
  String get inboxSwitchDown;

  /// No description provided for @inboxScheduleMissed.
  ///
  /// In en, this message translates to:
  /// **'missed its time'**
  String get inboxScheduleMissed;

  /// No description provided for @inboxScheduleFailed.
  ///
  /// In en, this message translates to:
  /// **'the last run failed'**
  String get inboxScheduleFailed;

  /// No description provided for @inboxScheduleMissedBody.
  ///
  /// In en, this message translates to:
  /// **'Its time passed without a run: the desktop was off or the server was not running.'**
  String get inboxScheduleMissedBody;

  /// No description provided for @inboxScheduleFailedBody.
  ///
  /// In en, this message translates to:
  /// **'Its last run failed.'**
  String get inboxScheduleFailedBody;

  /// No description provided for @inboxFactAddress.
  ///
  /// In en, this message translates to:
  /// **'Address'**
  String get inboxFactAddress;

  /// No description provided for @inboxFactLastWorked.
  ///
  /// In en, this message translates to:
  /// **'Last worked'**
  String get inboxFactLastWorked;

  /// No description provided for @inboxFactReason.
  ///
  /// In en, this message translates to:
  /// **'Reason'**
  String get inboxFactReason;

  /// No description provided for @inboxFactWhen.
  ///
  /// In en, this message translates to:
  /// **'When'**
  String get inboxFactWhen;

  /// No description provided for @inboxFactAskedBy.
  ///
  /// In en, this message translates to:
  /// **'Asked by'**
  String get inboxFactAskedBy;

  /// No description provided for @inboxFactNextRun.
  ///
  /// In en, this message translates to:
  /// **'Next run'**
  String get inboxFactNextRun;

  /// No description provided for @shortcutsDoneOrArchive.
  ///
  /// In en, this message translates to:
  /// **'Done (Inbox) · archive the open chat'**
  String get shortcutsDoneOrArchive;

  /// No description provided for @shortcutsUndoDone.
  ///
  /// In en, this message translates to:
  /// **'Undo Done / the archive'**
  String get shortcutsUndoDone;

  /// No description provided for @inboxLeaves.
  ///
  /// In en, this message translates to:
  /// **'leaves the list'**
  String get inboxLeaves;

  /// No description provided for @inboxBlockMore.
  ///
  /// In en, this message translates to:
  /// **'+ {count} more'**
  String inboxBlockMore(int count);

  /// No description provided for @inboxBlockAbove.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{The approval is in the card above} other{The {count} approvals are in the card above}}'**
  String inboxBlockAbove(int count);

  /// No description provided for @inboxBlockMoreAbove.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{+ {more} more · the approval is in the card above} other{+ {more} more · the {count} approvals are in the card above}}'**
  String inboxBlockMoreAbove(int more, int count);

  /// No description provided for @inboxBlockEmptyCleared.
  ///
  /// In en, this message translates to:
  /// **'Nothing needs you · last cleared {time}'**
  String inboxBlockEmptyCleared(String time);

  /// No description provided for @inboxBlockSwitch.
  ///
  /// In en, this message translates to:
  /// **'Model switch'**
  String get inboxBlockSwitch;

  /// No description provided for @inboxBlockSchedule.
  ///
  /// In en, this message translates to:
  /// **'Schedule'**
  String get inboxBlockSchedule;

  /// No description provided for @schedulesMissed.
  ///
  /// In en, this message translates to:
  /// **'Missed its last time'**
  String get schedulesMissed;

  /// No description provided for @schedulesMissedWhy.
  ///
  /// In en, this message translates to:
  /// **'Missed its last time: the desktop was off or the server was not running.'**
  String get schedulesMissedWhy;

  /// No description provided for @notifyChannelTerminal.
  ///
  /// In en, this message translates to:
  /// **'Terminal'**
  String get notifyChannelTerminal;

  /// No description provided for @notifyChannelTerminalDesc.
  ///
  /// In en, this message translates to:
  /// **'Commands that finished in the desktop\'s terminals'**
  String get notifyChannelTerminalDesc;

  /// No description provided for @notifyTerminalDone.
  ///
  /// In en, this message translates to:
  /// **'✓ Finished in {time}'**
  String notifyTerminalDone(String time);

  /// No description provided for @notifyTerminalFailed.
  ///
  /// In en, this message translates to:
  /// **'✗ Exit {code} after {time}'**
  String notifyTerminalFailed(int code, String time);

  /// No description provided for @settingsNotifyTerminal.
  ///
  /// In en, this message translates to:
  /// **'Finished commands'**
  String get settingsNotifyTerminal;

  /// No description provided for @settingsNotifyTerminalSub.
  ///
  /// In en, this message translates to:
  /// **'When a command in a terminal of the desktop ends after {after} or more'**
  String settingsNotifyTerminalSub(String after);

  /// No description provided for @settingsJobsNotifyAfter.
  ///
  /// In en, this message translates to:
  /// **'Notify after'**
  String get settingsJobsNotifyAfter;

  /// No description provided for @settingsJobsNotifyAfterSub.
  ///
  /// In en, this message translates to:
  /// **'{after}: shorter commands end without a notification'**
  String settingsJobsNotifyAfterSub(String after);

  /// No description provided for @settingsJobsCommand.
  ///
  /// In en, this message translates to:
  /// **'Command in the notification'**
  String get settingsJobsCommand;

  /// No description provided for @settingsJobsCommandSub.
  ///
  /// In en, this message translates to:
  /// **'Off: only that a command ended, where and how'**
  String get settingsJobsCommandSub;

  /// No description provided for @settingsJobsShowAfter.
  ///
  /// In en, this message translates to:
  /// **'On the Dashboard after'**
  String get settingsJobsShowAfter;

  /// No description provided for @settingsJobsShowAfterSub.
  ///
  /// In en, this message translates to:
  /// **'{after}: a running command is listed once it ran this long'**
  String settingsJobsShowAfterSub(String after);

  /// No description provided for @jobsTitle.
  ///
  /// In en, this message translates to:
  /// **'Running'**
  String get jobsTitle;

  /// No description provided for @jobsRunning.
  ///
  /// In en, this message translates to:
  /// **'{n, plural, =1{1 command} other{{n} commands}}'**
  String jobsRunning(int n);

  /// No description provided for @jobsMore.
  ///
  /// In en, this message translates to:
  /// **'{n, plural, =1{and 1 more} other{and {n} more}}'**
  String jobsMore(int n);

  /// No description provided for @jobsNoCommand.
  ///
  /// In en, this message translates to:
  /// **'A command (its text stayed on the desktop)'**
  String get jobsNoCommand;

  /// No description provided for @jobsCount.
  ///
  /// In en, this message translates to:
  /// **'{done} / {total}'**
  String jobsCount(String done, String total);

  /// No description provided for @jobsLeft.
  ///
  /// In en, this message translates to:
  /// **'about {time} left'**
  String jobsLeft(String time);

  /// No description provided for @moreMachine.
  ///
  /// In en, this message translates to:
  /// **'Machine'**
  String get moreMachine;

  /// No description provided for @moreMachineSub.
  ///
  /// In en, this message translates to:
  /// **'Services, disks, errors'**
  String get moreMachineSub;

  /// No description provided for @machineServices.
  ///
  /// In en, this message translates to:
  /// **'Services'**
  String get machineServices;

  /// No description provided for @machineDisks.
  ///
  /// In en, this message translates to:
  /// **'Disks'**
  String get machineDisks;

  /// No description provided for @machineErrors.
  ///
  /// In en, this message translates to:
  /// **'Errors'**
  String get machineErrors;

  /// No description provided for @machineErrors24h.
  ///
  /// In en, this message translates to:
  /// **'Errors (24 h)'**
  String get machineErrors24h;

  /// No description provided for @machineStateOk.
  ///
  /// In en, this message translates to:
  /// **'ok'**
  String get machineStateOk;

  /// No description provided for @machineStateWarn.
  ///
  /// In en, this message translates to:
  /// **'warning'**
  String get machineStateWarn;

  /// No description provided for @machineStateAlert.
  ///
  /// In en, this message translates to:
  /// **'alert'**
  String get machineStateAlert;

  /// No description provided for @machineStateUnknown.
  ///
  /// In en, this message translates to:
  /// **'unknown'**
  String get machineStateUnknown;

  /// No description provided for @machineLoadFailed.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t load the machine\'s state: {reason}'**
  String machineLoadFailed(String reason);

  /// No description provided for @machineUnitsRunning.
  ///
  /// In en, this message translates to:
  /// **'{running} of {total} running'**
  String machineUnitsRunning(int running, int total);

  /// No description provided for @machineUnitsFailed.
  ///
  /// In en, this message translates to:
  /// **'{n} failed'**
  String machineUnitsFailed(int n);

  /// No description provided for @machineNotAvailable.
  ///
  /// In en, this message translates to:
  /// **'not available'**
  String get machineNotAvailable;

  /// No description provided for @machineUsedPct.
  ///
  /// In en, this message translates to:
  /// **'{pct} % used'**
  String machineUsedPct(String pct);

  /// No description provided for @machineUnusedAttention.
  ///
  /// In en, this message translates to:
  /// **'{n, plural, =1{1 unused disk needs attention} other{{n} unused disks need attention}}'**
  String machineUnusedAttention(int n);

  /// No description provided for @machineUnusedDisks.
  ///
  /// In en, this message translates to:
  /// **'Unused disks'**
  String get machineUnusedDisks;

  /// No description provided for @machineNeedAttention.
  ///
  /// In en, this message translates to:
  /// **'{n, plural, =1{1 needs attention} other{{n} need attention}}'**
  String machineNeedAttention(int n);

  /// No description provided for @machineOpenTimeline.
  ///
  /// In en, this message translates to:
  /// **'Open the Timeline'**
  String get machineOpenTimeline;

  /// No description provided for @machineSmartRead.
  ///
  /// In en, this message translates to:
  /// **'SMART read {time}'**
  String machineSmartRead(String time);

  /// No description provided for @machineScopeSystem.
  ///
  /// In en, this message translates to:
  /// **'System'**
  String get machineScopeSystem;

  /// No description provided for @machineScopeOperator.
  ///
  /// In en, this message translates to:
  /// **'Desktop user'**
  String get machineScopeOperator;

  /// No description provided for @machineScopeAgent.
  ///
  /// In en, this message translates to:
  /// **'Agent'**
  String get machineScopeAgent;

  /// No description provided for @machineScopeNoAnswer.
  ///
  /// In en, this message translates to:
  /// **'No answer: {reason}'**
  String machineScopeNoAnswer(String reason);

  /// No description provided for @machineHelperUnavailable.
  ///
  /// In en, this message translates to:
  /// **'The desktop\'s helper does not answer'**
  String get machineHelperUnavailable;

  /// No description provided for @machineHelperOld.
  ///
  /// In en, this message translates to:
  /// **'The desktop\'s helper is too old for this'**
  String get machineHelperOld;

  /// No description provided for @machineNoUnits.
  ///
  /// In en, this message translates to:
  /// **'No watched units'**
  String get machineNoUnits;

  /// No description provided for @machineFailedWord.
  ///
  /// In en, this message translates to:
  /// **'failed'**
  String get machineFailedWord;

  /// No description provided for @machineRestarts.
  ///
  /// In en, this message translates to:
  /// **'{n, plural, =1{1 restart} other{{n} restarts}}'**
  String machineRestarts(int n);

  /// No description provided for @machineFilesystems.
  ///
  /// In en, this message translates to:
  /// **'File systems'**
  String get machineFilesystems;

  /// No description provided for @machineDrives.
  ///
  /// In en, this message translates to:
  /// **'Drives'**
  String get machineDrives;

  /// No description provided for @machineFsUsed.
  ///
  /// In en, this message translates to:
  /// **'{used} of {size}'**
  String machineFsUsed(String used, String size);

  /// No description provided for @machineFsFree.
  ///
  /// In en, this message translates to:
  /// **'{free} free'**
  String machineFsFree(String free);

  /// No description provided for @machineFsAlso.
  ///
  /// In en, this message translates to:
  /// **'also {mounts}'**
  String machineFsAlso(String mounts);

  /// No description provided for @machineBtrfsData.
  ///
  /// In en, this message translates to:
  /// **'Data'**
  String get machineBtrfsData;

  /// No description provided for @machineBtrfsMetadata.
  ///
  /// In en, this message translates to:
  /// **'Metadata'**
  String get machineBtrfsMetadata;

  /// No description provided for @machineBtrfsUnallocated.
  ///
  /// In en, this message translates to:
  /// **'Unallocated'**
  String get machineBtrfsUnallocated;

  /// No description provided for @machineBtrfsErrors.
  ///
  /// In en, this message translates to:
  /// **'Error counters'**
  String get machineBtrfsErrors;

  /// No description provided for @machineDiskInUse.
  ///
  /// In en, this message translates to:
  /// **'in use'**
  String get machineDiskInUse;

  /// No description provided for @machineDiskUnused.
  ///
  /// In en, this message translates to:
  /// **'not mounted'**
  String get machineDiskUnused;

  /// No description provided for @machineDiskAsleep.
  ///
  /// In en, this message translates to:
  /// **'asleep'**
  String get machineDiskAsleep;

  /// No description provided for @machineReasonDead.
  ///
  /// In en, this message translates to:
  /// **'The kernel gave up on it'**
  String get machineReasonDead;

  /// No description provided for @machineReasonSmartFailed.
  ///
  /// In en, this message translates to:
  /// **'SMART check failed'**
  String get machineReasonSmartFailed;

  /// No description provided for @machineReasonCriticalWarning.
  ///
  /// In en, this message translates to:
  /// **'Critical warning'**
  String get machineReasonCriticalWarning;

  /// No description provided for @machineReasonSpareLow.
  ///
  /// In en, this message translates to:
  /// **'Spare blocks below the threshold'**
  String get machineReasonSpareLow;

  /// No description provided for @machineReasonWornOut.
  ///
  /// In en, this message translates to:
  /// **'Worn out'**
  String get machineReasonWornOut;

  /// No description provided for @machineReasonPending.
  ///
  /// In en, this message translates to:
  /// **'Pending sectors'**
  String get machineReasonPending;

  /// No description provided for @machineReasonUncorrectable.
  ///
  /// In en, this message translates to:
  /// **'Uncorrectable sectors'**
  String get machineReasonUncorrectable;

  /// No description provided for @machineReasonReallocated.
  ///
  /// In en, this message translates to:
  /// **'Reallocated sectors'**
  String get machineReasonReallocated;

  /// No description provided for @machineReasonReadErrors.
  ///
  /// In en, this message translates to:
  /// **'Read errors'**
  String get machineReasonReadErrors;

  /// No description provided for @machineReasonWearHigh.
  ///
  /// In en, this message translates to:
  /// **'Wear above 90 %'**
  String get machineReasonWearHigh;

  /// No description provided for @machineReasonHot.
  ///
  /// In en, this message translates to:
  /// **'Hot'**
  String get machineReasonHot;

  /// No description provided for @machineReasonUnreadable.
  ///
  /// In en, this message translates to:
  /// **'SMART could not be read'**
  String get machineReasonUnreadable;

  /// No description provided for @machineReasonNoSmart.
  ///
  /// In en, this message translates to:
  /// **'No SMART data'**
  String get machineReasonNoSmart;

  /// No description provided for @machineReasonSpaceLow.
  ///
  /// In en, this message translates to:
  /// **'Nearly full'**
  String get machineReasonSpaceLow;

  /// No description provided for @machineReasonSpaceCritical.
  ///
  /// In en, this message translates to:
  /// **'Almost no space left'**
  String get machineReasonSpaceCritical;

  /// No description provided for @machineReasonBtrfsErrors.
  ///
  /// In en, this message translates to:
  /// **'btrfs error counters above zero'**
  String get machineReasonBtrfsErrors;

  /// No description provided for @machineReasonMetadataLow.
  ///
  /// In en, this message translates to:
  /// **'Metadata nearly full'**
  String get machineReasonMetadataLow;

  /// No description provided for @machineSmartModel.
  ///
  /// In en, this message translates to:
  /// **'Model'**
  String get machineSmartModel;

  /// No description provided for @machineSmartFirmware.
  ///
  /// In en, this message translates to:
  /// **'Firmware'**
  String get machineSmartFirmware;

  /// No description provided for @machineSmartSize.
  ///
  /// In en, this message translates to:
  /// **'Size'**
  String get machineSmartSize;

  /// No description provided for @machineSmartTemp.
  ///
  /// In en, this message translates to:
  /// **'Temperature'**
  String get machineSmartTemp;

  /// No description provided for @machineSmartCheck.
  ///
  /// In en, this message translates to:
  /// **'SMART check'**
  String get machineSmartCheck;

  /// No description provided for @machineSmartPassed.
  ///
  /// In en, this message translates to:
  /// **'passed'**
  String get machineSmartPassed;

  /// No description provided for @machineSmartPowerOn.
  ///
  /// In en, this message translates to:
  /// **'Power-on time'**
  String get machineSmartPowerOn;

  /// No description provided for @machineSmartCycles.
  ///
  /// In en, this message translates to:
  /// **'Power cycles'**
  String get machineSmartCycles;

  /// No description provided for @machineSmartWear.
  ///
  /// In en, this message translates to:
  /// **'Wear'**
  String get machineSmartWear;

  /// No description provided for @machineSmartSpare.
  ///
  /// In en, this message translates to:
  /// **'Spare'**
  String get machineSmartSpare;

  /// No description provided for @machineSmartMediaErrors.
  ///
  /// In en, this message translates to:
  /// **'Media errors'**
  String get machineSmartMediaErrors;

  /// No description provided for @machineSmartErrorLog.
  ///
  /// In en, this message translates to:
  /// **'Error log entries'**
  String get machineSmartErrorLog;

  /// No description provided for @machineSmartUnsafe.
  ///
  /// In en, this message translates to:
  /// **'Unsafe shutdowns'**
  String get machineSmartUnsafe;

  /// No description provided for @machineSmartReallocated.
  ///
  /// In en, this message translates to:
  /// **'Reallocated sectors'**
  String get machineSmartReallocated;

  /// No description provided for @machineSmartPending.
  ///
  /// In en, this message translates to:
  /// **'Pending sectors'**
  String get machineSmartPending;

  /// No description provided for @machineSmartOffline.
  ///
  /// In en, this message translates to:
  /// **'Offline uncorrectable'**
  String get machineSmartOffline;

  /// No description provided for @machineSmartReported.
  ///
  /// In en, this message translates to:
  /// **'Reported uncorrectable'**
  String get machineSmartReported;

  /// No description provided for @machineSmartCrc.
  ///
  /// In en, this message translates to:
  /// **'CRC errors'**
  String get machineSmartCrc;

  /// No description provided for @machineSmartRpm.
  ///
  /// In en, this message translates to:
  /// **'{rpm} rpm'**
  String machineSmartRpm(int rpm);

  /// No description provided for @machineErrorsSummary.
  ///
  /// In en, this message translates to:
  /// **'{n, plural, =0{No errors in the last 24 hours} =1{1 entry in the last 24 hours} other{{n} entries in the last 24 hours}}'**
  String machineErrorsSummary(int n);

  /// No description provided for @machineErrorsTruncated.
  ///
  /// In en, this message translates to:
  /// **'The day had more than could be read; the newest are counted'**
  String get machineErrorsTruncated;

  /// No description provided for @machineErrorsLoadFailed.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t load the errors: {reason}'**
  String machineErrorsLoadFailed(String reason);

  /// No description provided for @machineErrorTimes.
  ///
  /// In en, this message translates to:
  /// **'{n} ×'**
  String machineErrorTimes(int n);

  /// No description provided for @machineLastMessage.
  ///
  /// In en, this message translates to:
  /// **'Last message'**
  String get machineLastMessage;

  /// No description provided for @machineOpenLog.
  ///
  /// In en, this message translates to:
  /// **'Open log'**
  String get machineOpenLog;

  /// No description provided for @machineLogWatchedOnly.
  ///
  /// In en, this message translates to:
  /// **'The log opens for watched and failed units only.'**
  String get machineLogWatchedOnly;

  /// No description provided for @machineLogEmpty.
  ///
  /// In en, this message translates to:
  /// **'No lines'**
  String get machineLogEmpty;

  /// No description provided for @machineLogFailed.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t load the log: {reason}'**
  String machineLogFailed(String reason);

  /// No description provided for @timelineTitle.
  ///
  /// In en, this message translates to:
  /// **'Timeline'**
  String get timelineTitle;

  /// No description provided for @moreTimelineSub.
  ///
  /// In en, this message translates to:
  /// **'What happened on the machine'**
  String get moreTimelineSub;

  /// No description provided for @timelineEmpty.
  ///
  /// In en, this message translates to:
  /// **'Nothing has happened yet'**
  String get timelineEmpty;

  /// No description provided for @timelineEmptyFiltered.
  ///
  /// In en, this message translates to:
  /// **'Nothing of this kind yet'**
  String get timelineEmptyFiltered;

  /// No description provided for @timelineLoadFailed.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t load the timeline: {reason}'**
  String timelineLoadFailed(String reason);

  /// No description provided for @timelineFilterAll.
  ///
  /// In en, this message translates to:
  /// **'All'**
  String get timelineFilterAll;

  /// No description provided for @timelineFilterSystem.
  ///
  /// In en, this message translates to:
  /// **'System'**
  String get timelineFilterSystem;

  /// No description provided for @timelineFilterLlama.
  ///
  /// In en, this message translates to:
  /// **'Llama'**
  String get timelineFilterLlama;

  /// No description provided for @timelineFilterRuns.
  ///
  /// In en, this message translates to:
  /// **'Runs'**
  String get timelineFilterRuns;

  /// No description provided for @timelineFilterPackages.
  ///
  /// In en, this message translates to:
  /// **'Packages'**
  String get timelineFilterPackages;

  /// No description provided for @timelineFilterIncidents.
  ///
  /// In en, this message translates to:
  /// **'Incidents'**
  String get timelineFilterIncidents;

  /// No description provided for @timelineFilterAlerts.
  ///
  /// In en, this message translates to:
  /// **'Alerts'**
  String get timelineFilterAlerts;

  /// No description provided for @timelineFilterLabel.
  ///
  /// In en, this message translates to:
  /// **'Show: {kind}'**
  String timelineFilterLabel(String kind);

  /// No description provided for @timelineToday.
  ///
  /// In en, this message translates to:
  /// **'Today'**
  String get timelineToday;

  /// No description provided for @timelineYesterday.
  ///
  /// In en, this message translates to:
  /// **'Yesterday'**
  String get timelineYesterday;

  /// No description provided for @timelineLoadOlder.
  ///
  /// In en, this message translates to:
  /// **'Show older'**
  String get timelineLoadOlder;

  /// No description provided for @timelinePackagesFailed.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t load the packages: {reason}'**
  String timelinePackagesFailed(String reason);

  /// No description provided for @timelinePackagesNone.
  ///
  /// In en, this message translates to:
  /// **'No package is named'**
  String get timelinePackagesNone;

  /// No description provided for @timelinePackagesTruncated.
  ///
  /// In en, this message translates to:
  /// **'Not every package is named.'**
  String get timelinePackagesTruncated;

  /// No description provided for @timelineWarnings.
  ///
  /// In en, this message translates to:
  /// **'{n, plural, =1{1 warning} other{{n} warnings}}'**
  String timelineWarnings(int n);

  /// No description provided for @timelinePacnew.
  ///
  /// In en, this message translates to:
  /// **'{n, plural, =1{1 .pacnew file} other{{n} .pacnew files}}'**
  String timelinePacnew(int n);

  /// No description provided for @alertsTitle.
  ///
  /// In en, this message translates to:
  /// **'Alerts'**
  String get alertsTitle;

  /// No description provided for @alertsOpen.
  ///
  /// In en, this message translates to:
  /// **'{n, plural, =1{1 open} other{{n} open}}'**
  String alertsOpen(int n);

  /// No description provided for @alertsMore.
  ///
  /// In en, this message translates to:
  /// **'{n, plural, =1{and 1 more} other{and {n} more}}'**
  String alertsMore(int n);

  /// No description provided for @alertSeverityWarn.
  ///
  /// In en, this message translates to:
  /// **'warning'**
  String get alertSeverityWarn;

  /// No description provided for @alertSeverityAlert.
  ///
  /// In en, this message translates to:
  /// **'alert'**
  String get alertSeverityAlert;

  /// No description provided for @alertAck.
  ///
  /// In en, this message translates to:
  /// **'Acknowledge'**
  String get alertAck;

  /// No description provided for @alertAckFailed.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t acknowledge: {error}'**
  String alertAckFailed(String error);

  /// No description provided for @notifyAlertEscalated.
  ///
  /// In en, this message translates to:
  /// **'Now an alert'**
  String get notifyAlertEscalated;

  /// No description provided for @notifyChannelAlerts.
  ///
  /// In en, this message translates to:
  /// **'Alerts'**
  String get notifyChannelAlerts;

  /// No description provided for @notifyChannelAlertsDesc.
  ///
  /// In en, this message translates to:
  /// **'Something wrong on the desktop: a full disk, a service that is down, a hot GPU'**
  String get notifyChannelAlertsDesc;

  /// No description provided for @settingsNotifyAlerts.
  ///
  /// In en, this message translates to:
  /// **'Alerts'**
  String get settingsNotifyAlerts;

  /// No description provided for @settingsNotifyAlertsSub.
  ///
  /// In en, this message translates to:
  /// **'When something on the desktop goes wrong, and again when it gets worse'**
  String get settingsNotifyAlertsSub;

  /// No description provided for @machineAlertsTitle.
  ///
  /// In en, this message translates to:
  /// **'Active alerts'**
  String get machineAlertsTitle;

  /// No description provided for @alertAckedBy.
  ///
  /// In en, this message translates to:
  /// **'acknowledged by {device} · {time}'**
  String alertAckedBy(String device, String time);

  /// No description provided for @alertAcked.
  ///
  /// In en, this message translates to:
  /// **'acknowledged · {time}'**
  String alertAcked(String time);

  /// No description provided for @briefActiveAlerts.
  ///
  /// In en, this message translates to:
  /// **'{n, plural, =1{1 active alert} other{{n} active alerts}}'**
  String briefActiveAlerts(int n);

  /// No description provided for @briefAlertsMore.
  ///
  /// In en, this message translates to:
  /// **'+{n}'**
  String briefAlertsMore(int n);

  /// No description provided for @desktopStatusAlerts.
  ///
  /// In en, this message translates to:
  /// **'{n, plural, =1{1 alert} other{{n} alerts}}'**
  String desktopStatusAlerts(int n);

  /// No description provided for @quickTitle.
  ///
  /// In en, this message translates to:
  /// **'Ask Delve'**
  String get quickTitle;

  /// No description provided for @quickHint.
  ///
  /// In en, this message translates to:
  /// **'Ask the agent'**
  String get quickHint;

  /// No description provided for @quickContinue.
  ///
  /// In en, this message translates to:
  /// **'Continue in Delve'**
  String get quickContinue;

  /// No description provided for @quickKeys.
  ///
  /// In en, this message translates to:
  /// **'Enter sends · Shift+Enter new line · Esc closes · Ctrl+O continues in Delve'**
  String get quickKeys;

  /// No description provided for @quickStop.
  ///
  /// In en, this message translates to:
  /// **'Stop'**
  String get quickStop;

  /// No description provided for @quickConnecting.
  ///
  /// In en, this message translates to:
  /// **'connecting…'**
  String get quickConnecting;

  /// No description provided for @quickNotPaired.
  ///
  /// In en, this message translates to:
  /// **'This computer is not paired yet - open Delve and pair it first.'**
  String get quickNotPaired;

  /// No description provided for @quickServerTooOld.
  ///
  /// In en, this message translates to:
  /// **'The server is too old for this app - update it, then open Delve.'**
  String get quickServerTooOld;

  /// No description provided for @quickRegion.
  ///
  /// In en, this message translates to:
  /// **'Region of the screen'**
  String get quickRegion;

  /// No description provided for @quickRegionFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not cut out a region - slurp and grim are needed'**
  String get quickRegionFailed;

  /// No description provided for @assistTitle.
  ///
  /// In en, this message translates to:
  /// **'Delve assistant'**
  String get assistTitle;

  /// No description provided for @assistHint.
  ///
  /// In en, this message translates to:
  /// **'Ask the agent…'**
  String get assistHint;

  /// No description provided for @assistFollowUpHint.
  ///
  /// In en, this message translates to:
  /// **'Ask a follow-up…'**
  String get assistFollowUpHint;

  /// No description provided for @assistContinue.
  ///
  /// In en, this message translates to:
  /// **'Continue in Delve'**
  String get assistContinue;

  /// No description provided for @assistAdd.
  ///
  /// In en, this message translates to:
  /// **'Attach'**
  String get assistAdd;

  /// No description provided for @assistThinking.
  ///
  /// In en, this message translates to:
  /// **'Thinking'**
  String get assistThinking;

  /// No description provided for @assistVoice.
  ///
  /// In en, this message translates to:
  /// **'Speak'**
  String get assistVoice;

  /// No description provided for @assistSend.
  ///
  /// In en, this message translates to:
  /// **'Send'**
  String get assistSend;

  /// No description provided for @assistStop.
  ///
  /// In en, this message translates to:
  /// **'Stop the run'**
  String get assistStop;

  /// No description provided for @assistListening.
  ///
  /// In en, this message translates to:
  /// **'Listening…'**
  String get assistListening;

  /// No description provided for @assistTranscribing.
  ///
  /// In en, this message translates to:
  /// **'Transcribing…'**
  String get assistTranscribing;

  /// No description provided for @assistVoiceStop.
  ///
  /// In en, this message translates to:
  /// **'Stop listening'**
  String get assistVoiceStop;

  /// No description provided for @assistSending.
  ///
  /// In en, this message translates to:
  /// **'Sending…'**
  String get assistSending;

  /// No description provided for @assistUndo.
  ///
  /// In en, this message translates to:
  /// **'Undo'**
  String get assistUndo;

  /// No description provided for @assistEditSpoken.
  ///
  /// In en, this message translates to:
  /// **'Edit what you said'**
  String get assistEditSpoken;

  /// No description provided for @assistVoiceServerOld.
  ///
  /// In en, this message translates to:
  /// **'Voice needs a newer server - update it, then try again.'**
  String get assistVoiceServerOld;

  /// No description provided for @assistVoiceNothing.
  ///
  /// In en, this message translates to:
  /// **'Didn\'t catch that - tap the microphone and try again.'**
  String get assistVoiceNothing;

  /// No description provided for @assistVoiceUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Speech recognition isn\'t running on the computer.'**
  String get assistVoiceUnavailable;

  /// No description provided for @assistVoiceFailed.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t recognise that.'**
  String get assistVoiceFailed;

  /// No description provided for @assistVoiceBadAudio.
  ///
  /// In en, this message translates to:
  /// **'The computer couldn\'t take that recording - try again.'**
  String get assistVoiceBadAudio;

  /// No description provided for @assistVoiceUnreachable.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t reach the server with the recording.'**
  String get assistVoiceUnreachable;

  /// No description provided for @assistVoiceRetry.
  ///
  /// In en, this message translates to:
  /// **'Retry'**
  String get assistVoiceRetry;

  /// No description provided for @assistMicDenied.
  ///
  /// In en, this message translates to:
  /// **'Delve needs the microphone to hear you - allow it when asked.'**
  String get assistMicDenied;

  /// No description provided for @assistMicBlocked.
  ///
  /// In en, this message translates to:
  /// **'The microphone is off for Delve in the phone\'s settings.'**
  String get assistMicBlocked;

  /// No description provided for @assistMicSettings.
  ///
  /// In en, this message translates to:
  /// **'Open settings'**
  String get assistMicSettings;

  /// No description provided for @assistMicBusy.
  ///
  /// In en, this message translates to:
  /// **'The microphone is in use by another app.'**
  String get assistMicBusy;

  /// No description provided for @assistReadAloud.
  ///
  /// In en, this message translates to:
  /// **'Read aloud'**
  String get assistReadAloud;

  /// No description provided for @assistStopReading.
  ///
  /// In en, this message translates to:
  /// **'Stop reading'**
  String get assistStopReading;

  /// No description provided for @assistReadNoVoice.
  ///
  /// In en, this message translates to:
  /// **'Can\'t read aloud - the computer\'s voice is off and the phone has no Hungarian voice.'**
  String get assistReadNoVoice;

  /// No description provided for @assistAttachments.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 attachment} other{{count} attachments}}'**
  String assistAttachments(int count);

  /// No description provided for @assistQueuedStopped.
  ///
  /// In en, this message translates to:
  /// **'llama-server is stopped - the question waits until it runs.'**
  String get assistQueuedStopped;

  /// No description provided for @assistQueuedLoading.
  ///
  /// In en, this message translates to:
  /// **'The model is loading - the question waits.'**
  String get assistQueuedLoading;

  /// No description provided for @assistStartLlama.
  ///
  /// In en, this message translates to:
  /// **'Start llama-server'**
  String get assistStartLlama;

  /// No description provided for @assistStartFailed.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t start llama-server: {reason}'**
  String assistStartFailed(String reason);

  /// No description provided for @assistCancelMessage.
  ///
  /// In en, this message translates to:
  /// **'Cancel message'**
  String get assistCancelMessage;

  /// No description provided for @assistNoConnection.
  ///
  /// In en, this message translates to:
  /// **'No connection to the server - check Tailscale.'**
  String get assistNoConnection;

  /// No description provided for @assistNotPairedTitle.
  ///
  /// In en, this message translates to:
  /// **'Delve is not paired yet'**
  String get assistNotPairedTitle;

  /// No description provided for @assistNotPairedText.
  ///
  /// In en, this message translates to:
  /// **'Pair this phone with your server in the app first; then the assistant answers here.'**
  String get assistNotPairedText;

  /// No description provided for @assistOpenToPair.
  ///
  /// In en, this message translates to:
  /// **'Open Delve to pair'**
  String get assistOpenToPair;

  /// No description provided for @assistServerTooOldTitle.
  ///
  /// In en, this message translates to:
  /// **'The server is too old'**
  String get assistServerTooOldTitle;

  /// No description provided for @assistServerTooOldText.
  ///
  /// In en, this message translates to:
  /// **'Update the server, then open Delve once.'**
  String get assistServerTooOldText;

  /// No description provided for @assistOpenDelve.
  ///
  /// In en, this message translates to:
  /// **'Open Delve'**
  String get assistOpenDelve;

  /// No description provided for @assistOfflineHold.
  ///
  /// In en, this message translates to:
  /// **'The computer is off – hold Send to save it as a note'**
  String get assistOfflineHold;

  /// No description provided for @assistNoteSaved.
  ///
  /// In en, this message translates to:
  /// **'Saved to {folder}'**
  String assistNoteSaved(String folder);

  /// No description provided for @assistNoteOpen.
  ///
  /// In en, this message translates to:
  /// **'Open'**
  String get assistNoteOpen;

  /// No description provided for @assistNoteFailed.
  ///
  /// In en, this message translates to:
  /// **'The note could not be saved on this phone.'**
  String get assistNoteFailed;

  /// No description provided for @assistScreenChip.
  ///
  /// In en, this message translates to:
  /// **'Screen · {app}'**
  String assistScreenChip(String app);

  /// No description provided for @assistScreenThisApp.
  ///
  /// In en, this message translates to:
  /// **'this app'**
  String get assistScreenThisApp;

  /// No description provided for @assistScreenOff.
  ///
  /// In en, this message translates to:
  /// **'Screen · turned off in Settings'**
  String get assistScreenOff;

  /// No description provided for @assistScreenBlocked.
  ///
  /// In en, this message translates to:
  /// **'Screen · not allowed by this app'**
  String get assistScreenBlocked;

  /// No description provided for @assistScreenUnreadable.
  ///
  /// In en, this message translates to:
  /// **'Screen · nothing the model can read'**
  String get assistScreenUnreadable;

  /// No description provided for @assistScreenTextTag.
  ///
  /// In en, this message translates to:
  /// **'{label} · text'**
  String assistScreenTextTag(String label);

  /// No description provided for @assistScreenAttach.
  ///
  /// In en, this message translates to:
  /// **'Attach the screen'**
  String get assistScreenAttach;

  /// No description provided for @assistScreenRemove.
  ///
  /// In en, this message translates to:
  /// **'Remove the screen'**
  String get assistScreenRemove;

  /// No description provided for @assistScreenOptions.
  ///
  /// In en, this message translates to:
  /// **'What goes with the screen'**
  String get assistScreenOptions;

  /// No description provided for @assistScreenMenuText.
  ///
  /// In en, this message translates to:
  /// **'Text only'**
  String get assistScreenMenuText;

  /// No description provided for @assistScreenMenuTextSub.
  ///
  /// In en, this message translates to:
  /// **'Fast · {count} characters'**
  String assistScreenMenuTextSub(int count);

  /// No description provided for @assistScreenMenuNoText.
  ///
  /// In en, this message translates to:
  /// **'No text on this screen'**
  String get assistScreenMenuNoText;

  /// No description provided for @assistScreenMenuShot.
  ///
  /// In en, this message translates to:
  /// **'Text and screenshot'**
  String get assistScreenMenuShot;

  /// No description provided for @assistScreenMenuShotSub.
  ///
  /// In en, this message translates to:
  /// **'The model needs 4-10 s to read it'**
  String get assistScreenMenuShotSub;

  /// No description provided for @assistScreenMenuNoShot.
  ///
  /// In en, this message translates to:
  /// **'No screenshot of this screen'**
  String get assistScreenMenuNoShot;

  /// No description provided for @assistScreenFailed.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t attach the screen - tap it to try again.'**
  String get assistScreenFailed;

  /// No description provided for @assistScreenNoRoom.
  ///
  /// In en, this message translates to:
  /// **'At most {max} attachments go with a question - remove one to add the screen.'**
  String assistScreenNoRoom(int max);

  /// No description provided for @settingsAssistant.
  ///
  /// In en, this message translates to:
  /// **'Assistant'**
  String get settingsAssistant;

  /// No description provided for @settingsAssistantSub.
  ///
  /// In en, this message translates to:
  /// **'The phone\'s assistant: screen and voice'**
  String get settingsAssistantSub;

  /// No description provided for @assistantIsDefault.
  ///
  /// In en, this message translates to:
  /// **'Default assistant'**
  String get assistantIsDefault;

  /// No description provided for @assistantNotDefault.
  ///
  /// In en, this message translates to:
  /// **'Not the default assistant'**
  String get assistantNotDefault;

  /// No description provided for @assistantIsDefaultText.
  ///
  /// In en, this message translates to:
  /// **'Holding the power button opens Delve over the app on screen.'**
  String get assistantIsDefaultText;

  /// No description provided for @assistantNotDefaultText.
  ///
  /// In en, this message translates to:
  /// **'Choose Delve as the digital assistant app; then holding the power button opens it over the app on screen.'**
  String get assistantNotDefaultText;

  /// No description provided for @assistantOpenSystem.
  ///
  /// In en, this message translates to:
  /// **'Open the system setting'**
  String get assistantOpenSystem;

  /// No description provided for @assistantUnavailable.
  ///
  /// In en, this message translates to:
  /// **'The assistant is only on the phone.'**
  String get assistantUnavailable;

  /// No description provided for @assistantSaveFailed.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t save the setting.'**
  String get assistantSaveFailed;

  /// No description provided for @assistantSystemFailed.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t open the system setting.'**
  String get assistantSystemFailed;

  /// No description provided for @assistantVoice.
  ///
  /// In en, this message translates to:
  /// **'Voice'**
  String get assistantVoice;

  /// No description provided for @assistantListen.
  ///
  /// In en, this message translates to:
  /// **'Listen when opened'**
  String get assistantListen;

  /// No description provided for @assistantListenSub.
  ///
  /// In en, this message translates to:
  /// **'The assistant starts listening as it opens.'**
  String get assistantListenSub;

  /// No description provided for @assistantSendSpoken.
  ///
  /// In en, this message translates to:
  /// **'Send what I said'**
  String get assistantSendSpoken;

  /// No description provided for @assistantSendSpokenSub.
  ///
  /// In en, this message translates to:
  /// **'After 1 s, with Undo.'**
  String get assistantSendSpokenSub;

  /// No description provided for @assistantReadAloud.
  ///
  /// In en, this message translates to:
  /// **'Read answers aloud'**
  String get assistantReadAloud;

  /// No description provided for @assistantReadAloudSub.
  ///
  /// In en, this message translates to:
  /// **'Only when the question was spoken - the computer\'s voice, or the phone\'s when it can\'t.'**
  String get assistantReadAloudSub;

  /// No description provided for @assistantScreen.
  ///
  /// In en, this message translates to:
  /// **'Screen'**
  String get assistantScreen;

  /// No description provided for @assistantSeeScreen.
  ///
  /// In en, this message translates to:
  /// **'Let Delve see the screen'**
  String get assistantSeeScreen;

  /// No description provided for @assistantSeeScreenSub.
  ///
  /// In en, this message translates to:
  /// **'Sent only when attached with the Screen chip.'**
  String get assistantSeeScreenSub;

  /// No description provided for @assistantWhenAttached.
  ///
  /// In en, this message translates to:
  /// **'When attached, send'**
  String get assistantWhenAttached;

  /// No description provided for @assistantShotSub.
  ///
  /// In en, this message translates to:
  /// **'The text and a picture - the model needs 4-10 s to read it.'**
  String get assistantShotSub;

  /// No description provided for @assistantTextSub.
  ///
  /// In en, this message translates to:
  /// **'Fast; pictures, maps and games say little as text.'**
  String get assistantTextSub;

  /// No description provided for @assistantLastOpening.
  ///
  /// In en, this message translates to:
  /// **'Last opening (times)'**
  String get assistantLastOpening;

  /// No description provided for @screenContextTitle.
  ///
  /// In en, this message translates to:
  /// **'The phone screen'**
  String get screenContextTitle;

  /// No description provided for @screenContextNoText.
  ///
  /// In en, this message translates to:
  /// **'No text came from this app.'**
  String get screenContextNoText;

  /// No description provided for @screenContextTruncated.
  ///
  /// In en, this message translates to:
  /// **'There was more text on the screen than this.'**
  String get screenContextTruncated;

  /// No description provided for @screenContextCopy.
  ///
  /// In en, this message translates to:
  /// **'Copy text'**
  String get screenContextCopy;

  /// No description provided for @moreSectionDesktop.
  ///
  /// In en, this message translates to:
  /// **'Desktop'**
  String get moreSectionDesktop;

  /// No description provided for @moreSectionAgent.
  ///
  /// In en, this message translates to:
  /// **'Agent'**
  String get moreSectionAgent;

  /// No description provided for @moreSectionBetween.
  ///
  /// In en, this message translates to:
  /// **'Between devices'**
  String get moreSectionBetween;

  /// No description provided for @moreSectionApp.
  ///
  /// In en, this message translates to:
  /// **'App'**
  String get moreSectionApp;

  /// No description provided for @moreLineServicesDown.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 service down} other{{count} services down}}'**
  String moreLineServicesDown(int count);

  /// No description provided for @moreLineHermesDegraded.
  ///
  /// In en, this message translates to:
  /// **'Hermes degraded'**
  String get moreLineHermesDegraded;

  /// No description provided for @moreLineDegrees.
  ///
  /// In en, this message translates to:
  /// **'{value} °C'**
  String moreLineDegrees(String value);

  /// No description provided for @moreLineUnitsOk.
  ///
  /// In en, this message translates to:
  /// **'All units ok'**
  String get moreLineUnitsOk;

  /// No description provided for @moreLineFailedUnits.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 failed unit} other{{count} failed units}}'**
  String moreLineFailedUnits(int count);

  /// No description provided for @moreLineDisk.
  ///
  /// In en, this message translates to:
  /// **'disk {pct} %'**
  String moreLineDisk(String pct);

  /// No description provided for @moreLineTimeline.
  ///
  /// In en, this message translates to:
  /// **'last {time} · {what}'**
  String moreLineTimeline(String time, String what);

  /// No description provided for @moreLineTokens.
  ///
  /// In en, this message translates to:
  /// **'{tokens} tok'**
  String moreLineTokens(String tokens);

  /// No description provided for @moreLineActive.
  ///
  /// In en, this message translates to:
  /// **'{count} active'**
  String moreLineActive(int count);

  /// No description provided for @moreLineNext.
  ///
  /// In en, this message translates to:
  /// **'next {time}'**
  String moreLineNext(String time);

  /// No description provided for @moreLineFailed.
  ///
  /// In en, this message translates to:
  /// **'{count} failed'**
  String moreLineFailed(int count);

  /// No description provided for @moreLineNewHits.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 new hit} other{{count} new hits}}'**
  String moreLineNewHits(int count);

  /// No description provided for @moreLineErrors.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 error} other{{count} errors}}'**
  String moreLineErrors(int count);

  /// No description provided for @moreLineToday.
  ///
  /// In en, this message translates to:
  /// **'{count} today'**
  String moreLineToday(int count);

  /// No description provided for @moreLineUnread.
  ///
  /// In en, this message translates to:
  /// **'{count} unread'**
  String moreLineUnread(int count);

  /// No description provided for @moreLineSections.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 section} other{{count} sections}}'**
  String moreLineSections(int count);

  /// No description provided for @moreLineTopics.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 topic} other{{count} topics}}'**
  String moreLineTopics(int count);

  /// No description provided for @moreLineSentAt.
  ///
  /// In en, this message translates to:
  /// **'to the desktop · {time}'**
  String moreLineSentAt(String time);

  /// No description provided for @moreLineFetchedAt.
  ///
  /// In en, this message translates to:
  /// **'from the desktop · {time}'**
  String moreLineFetchedAt(String time);

  /// No description provided for @moreLineMirrorOn.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{On · 1 app} other{On · {count} apps}}'**
  String moreLineMirrorOn(int count);

  /// No description provided for @moreLineMirrorOff.
  ///
  /// In en, this message translates to:
  /// **'Off'**
  String get moreLineMirrorOff;

  /// No description provided for @moreLineServer.
  ///
  /// In en, this message translates to:
  /// **'server {version}'**
  String moreLineServer(String version);

  /// No description provided for @moreLineUnreachable.
  ///
  /// In en, this message translates to:
  /// **'Server unreachable'**
  String get moreLineUnreachable;

  /// No description provided for @settingsHaptics.
  ///
  /// In en, this message translates to:
  /// **'Haptics'**
  String get settingsHaptics;

  /// No description provided for @settingsHapticsSub.
  ///
  /// In en, this message translates to:
  /// **'{level} · how the phone answers your touch'**
  String settingsHapticsSub(String level);

  /// No description provided for @hapticsLevelFull.
  ///
  /// In en, this message translates to:
  /// **'Full'**
  String get hapticsLevelFull;

  /// No description provided for @hapticsLevelSubtle.
  ///
  /// In en, this message translates to:
  /// **'Subtle'**
  String get hapticsLevelSubtle;

  /// No description provided for @hapticsLevelOff.
  ///
  /// In en, this message translates to:
  /// **'Off'**
  String get hapticsLevelOff;

  /// No description provided for @hapticsLevelHint.
  ///
  /// In en, this message translates to:
  /// **'Subtle plays every buzz at 60 % and leaves out the teeth of a drag. The phone\'s Touch feedback setting applies too.'**
  String get hapticsLevelHint;

  /// No description provided for @hapticsLevelHintIos.
  ///
  /// In en, this message translates to:
  /// **'Subtle plays every buzz at 60 % and leaves out the teeth of a drag.'**
  String get hapticsLevelHintIos;

  /// No description provided for @hapticsSectionLevel.
  ///
  /// In en, this message translates to:
  /// **'Strength'**
  String get hapticsSectionLevel;

  /// No description provided for @hapticsSectionDevice.
  ///
  /// In en, this message translates to:
  /// **'This phone'**
  String get hapticsSectionDevice;

  /// No description provided for @hapticsSectionRecipes.
  ///
  /// In en, this message translates to:
  /// **'Recipes'**
  String get hapticsSectionRecipes;

  /// No description provided for @hapticsSectionMeasure.
  ///
  /// In en, this message translates to:
  /// **'Measurements'**
  String get hapticsSectionMeasure;

  /// No description provided for @hapticsDeviceUnknown.
  ///
  /// In en, this message translates to:
  /// **'The phone does not say what its vibrator can do.'**
  String get hapticsDeviceUnknown;

  /// No description provided for @hapticsPlay.
  ///
  /// In en, this message translates to:
  /// **'Play'**
  String get hapticsPlay;

  /// No description provided for @hapticsReset.
  ///
  /// In en, this message translates to:
  /// **'Reset'**
  String get hapticsReset;

  /// No description provided for @hapticsStrength.
  ///
  /// In en, this message translates to:
  /// **'strength'**
  String get hapticsStrength;

  /// No description provided for @hapticsPause.
  ///
  /// In en, this message translates to:
  /// **'pause before'**
  String get hapticsPause;

  /// No description provided for @hapticsGesture.
  ///
  /// In en, this message translates to:
  /// **'gesture'**
  String get hapticsGesture;

  /// No description provided for @hapticsLatency.
  ///
  /// In en, this message translates to:
  /// **'Tap latency'**
  String get hapticsLatency;

  /// No description provided for @hapticsLatencyHint.
  ///
  /// In en, this message translates to:
  /// **'Tap the pad a few times: each tap plays segment. Does the buzz land with your finger?'**
  String get hapticsLatencyHint;

  /// No description provided for @hapticsFrames.
  ///
  /// In en, this message translates to:
  /// **'Frame meter'**
  String get hapticsFrames;

  /// No description provided for @hapticsFramesHint.
  ///
  /// In en, this message translates to:
  /// **'Start it, use the app for up to a minute (swipe a chat, switch tabs, scroll a long chat), then come back and stop it.'**
  String get hapticsFramesHint;

  /// No description provided for @hapticsFramesStart.
  ///
  /// In en, this message translates to:
  /// **'Start'**
  String get hapticsFramesStart;

  /// No description provided for @hapticsFramesStop.
  ///
  /// In en, this message translates to:
  /// **'Stop'**
  String get hapticsFramesStop;

  /// No description provided for @hapticsFramesRecording.
  ///
  /// In en, this message translates to:
  /// **'Recording · {frames} frames'**
  String hapticsFramesRecording(int frames);

  /// No description provided for @hapticsKeyboard.
  ///
  /// In en, this message translates to:
  /// **'Keyboard'**
  String get hapticsKeyboard;

  /// No description provided for @hapticsKeyboardHint.
  ///
  /// In en, this message translates to:
  /// **'Tap the field, wait, then close the keyboard: does the app\'s bottom move with it frame by frame?'**
  String get hapticsKeyboardHint;

  /// No description provided for @hapticsKeyboardField.
  ///
  /// In en, this message translates to:
  /// **'Tap here'**
  String get hapticsKeyboardField;

  /// No description provided for @hapticsCopyReport.
  ///
  /// In en, this message translates to:
  /// **'Copy report'**
  String get hapticsCopyReport;

  /// Pull to refresh (H2a): what the refresh brought, beside the level
  ///
  /// In en, this message translates to:
  /// **'{count} new'**
  String refreshNew(int count);

  /// Pull to refresh (H2a): nothing new came
  ///
  /// In en, this message translates to:
  /// **'up to date'**
  String get refreshUpToDate;

  /// Pull to refresh (H2a): after 4 s of loading; the seconds since it started
  ///
  /// In en, this message translates to:
  /// **'still checking · {seconds} s'**
  String refreshStillChecking(int seconds);

  /// Pull to refresh (H2a): the refresh failed (the page says why)
  ///
  /// In en, this message translates to:
  /// **'couldn\'t check'**
  String get refreshFailed;

  /// Chat (H2b): the pill over the composer when new items arrived below while scrolled up; an arrow icon stands before it
  ///
  /// In en, this message translates to:
  /// **'{count} new'**
  String chatNewBelow(int count);

  /// No description provided for @moreActions.
  ///
  /// In en, this message translates to:
  /// **'Actions'**
  String get moreActions;

  /// No description provided for @moreActionsSub.
  ///
  /// In en, this message translates to:
  /// **'Restart, check, clean, reboot'**
  String get moreActionsSub;

  /// No description provided for @actionsTitle.
  ///
  /// In en, this message translates to:
  /// **'Actions'**
  String get actionsTitle;

  /// No description provided for @actionsLoadFailed.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t load the actions: {reason}'**
  String actionsLoadFailed(String reason);

  /// No description provided for @actionsSectionAgent.
  ///
  /// In en, this message translates to:
  /// **'Agent'**
  String get actionsSectionAgent;

  /// No description provided for @actionsSectionMachine.
  ///
  /// In en, this message translates to:
  /// **'Computer'**
  String get actionsSectionMachine;

  /// No description provided for @actionsSectionPower.
  ///
  /// In en, this message translates to:
  /// **'Power'**
  String get actionsSectionPower;

  /// No description provided for @actionHermesRestart.
  ///
  /// In en, this message translates to:
  /// **'Restart Hermes'**
  String get actionHermesRestart;

  /// No description provided for @actionHermesRestartSub.
  ///
  /// In en, this message translates to:
  /// **'The agent\'s gateway starts again'**
  String get actionHermesRestartSub;

  /// No description provided for @actionUpdatesCheck.
  ///
  /// In en, this message translates to:
  /// **'Check for updates'**
  String get actionUpdatesCheck;

  /// No description provided for @actionUpdatesCheckSub.
  ///
  /// In en, this message translates to:
  /// **'The update check runs now; its card comes as usual'**
  String get actionUpdatesCheckSub;

  /// No description provided for @actionWaterLevel.
  ///
  /// In en, this message translates to:
  /// **'Read the water level'**
  String get actionWaterLevel;

  /// No description provided for @actionWaterLevelSub.
  ///
  /// In en, this message translates to:
  /// **'The water level is read now'**
  String get actionWaterLevelSub;

  /// No description provided for @actionSmartRefresh.
  ///
  /// In en, this message translates to:
  /// **'Check the disks'**
  String get actionSmartRefresh;

  /// No description provided for @actionSmartRefreshSub.
  ///
  /// In en, this message translates to:
  /// **'Every disk\'s SMART is read now, not at the next turn'**
  String get actionSmartRefreshSub;

  /// No description provided for @actionPacmanCache.
  ///
  /// In en, this message translates to:
  /// **'Clean the package cache'**
  String get actionPacmanCache;

  /// No description provided for @actionPacmanCacheSub.
  ///
  /// In en, this message translates to:
  /// **'Old packages leave pacman\'s cache; the newest two of each stay'**
  String get actionPacmanCacheSub;

  /// No description provided for @actionReboot.
  ///
  /// In en, this message translates to:
  /// **'Reboot the computer'**
  String get actionReboot;

  /// No description provided for @actionRebootSub.
  ///
  /// In en, this message translates to:
  /// **'It restarts 10 s later; a report comes when it is back'**
  String get actionRebootSub;

  /// No description provided for @actionRunning.
  ///
  /// In en, this message translates to:
  /// **'Running…'**
  String get actionRunning;

  /// No description provided for @actionLastDone.
  ///
  /// In en, this message translates to:
  /// **'{time} · done'**
  String actionLastDone(String time);

  /// No description provided for @actionLastStarted.
  ///
  /// In en, this message translates to:
  /// **'{time} · started'**
  String actionLastStarted(String time);

  /// No description provided for @actionLastFailed.
  ///
  /// In en, this message translates to:
  /// **'{time} · failed'**
  String actionLastFailed(String time);

  /// No description provided for @actionLastCache.
  ///
  /// In en, this message translates to:
  /// **'{time} · {size} freed'**
  String actionLastCache(String time, String size);

  /// No description provided for @actionRun.
  ///
  /// In en, this message translates to:
  /// **'Run'**
  String get actionRun;

  /// No description provided for @actionEndsRun.
  ///
  /// In en, this message translates to:
  /// **'A run is in progress: it ends.'**
  String get actionEndsRun;

  /// No description provided for @actionQueuedWait.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 queued run waits until it is back.} other{{count} queued runs wait until it is back.}}'**
  String actionQueuedWait(int count);

  /// No description provided for @actionCacheChecking.
  ///
  /// In en, this message translates to:
  /// **'Looking at the cache…'**
  String get actionCacheChecking;

  /// No description provided for @actionCachePreview.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 package · {size} to free} other{{count} packages · {size} to free}}'**
  String actionCachePreview(int count, String size);

  /// No description provided for @actionCacheNothing.
  ///
  /// In en, this message translates to:
  /// **'Nothing to remove: only the newest two of each package are there.'**
  String get actionCacheNothing;

  /// No description provided for @actionCacheUnknown.
  ///
  /// In en, this message translates to:
  /// **'The computer could not say what would go.'**
  String get actionCacheUnknown;

  /// No description provided for @actionBusy.
  ///
  /// In en, this message translates to:
  /// **'pacman is running – try again when it is done.'**
  String get actionBusy;

  /// No description provided for @actionRebootTitle.
  ///
  /// In en, this message translates to:
  /// **'Reboot the computer?'**
  String get actionRebootTitle;

  /// No description provided for @actionRebootStops.
  ///
  /// In en, this message translates to:
  /// **'This stops:'**
  String get actionRebootStops;

  /// No description provided for @actionRebootRuns.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{the run in progress} other{{count} runs in progress}}'**
  String actionRebootRuns(int count);

  /// No description provided for @actionRebootQueued.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 queued run waits} other{{count} queued runs wait}}'**
  String actionRebootQueued(int count);

  /// No description provided for @actionRebootJobs.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 command running in a terminal} other{{count} commands running in terminals}}'**
  String actionRebootJobs(int count);

  /// No description provided for @actionRebootTerminal.
  ///
  /// In en, this message translates to:
  /// **'the terminal\'s tmux sessions'**
  String get actionRebootTerminal;

  /// No description provided for @actionRebootNoWake.
  ///
  /// In en, this message translates to:
  /// **'If it does not come back, it cannot be woken from here.'**
  String get actionRebootNoWake;

  /// No description provided for @actionRebootHold.
  ///
  /// In en, this message translates to:
  /// **'Hold to reboot'**
  String get actionRebootHold;

  /// No description provided for @actionRebootHolding.
  ///
  /// In en, this message translates to:
  /// **'Keep holding…'**
  String get actionRebootHolding;

  /// No description provided for @actionDoneHermes.
  ///
  /// In en, this message translates to:
  /// **'Hermes restarted'**
  String get actionDoneHermes;

  /// No description provided for @actionDoneUpdates.
  ///
  /// In en, this message translates to:
  /// **'Update check started'**
  String get actionDoneUpdates;

  /// No description provided for @actionDoneWater.
  ///
  /// In en, this message translates to:
  /// **'Water level check started'**
  String get actionDoneWater;

  /// No description provided for @actionDoneSmart.
  ///
  /// In en, this message translates to:
  /// **'Disk check started'**
  String get actionDoneSmart;

  /// No description provided for @actionDoneCache.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =0{Nothing to remove} =1{1 package removed · {size} freed} other{{count} packages removed · {size} freed}}'**
  String actionDoneCache(int count, String size);

  /// No description provided for @actionDoneReboot.
  ///
  /// In en, this message translates to:
  /// **'Rebooting in {seconds} s – a report comes when it is back'**
  String actionDoneReboot(int seconds);

  /// No description provided for @actionDoneRebootAlready.
  ///
  /// In en, this message translates to:
  /// **'A reboot is already on its way'**
  String get actionDoneRebootAlready;

  /// No description provided for @actionFailed.
  ///
  /// In en, this message translates to:
  /// **'{name} failed: {reason}'**
  String actionFailed(String name, String reason);

  /// No description provided for @actionRunStarted.
  ///
  /// In en, this message translates to:
  /// **'A run started meanwhile – open it again to decide.'**
  String get actionRunStarted;

  /// No description provided for @actionInProgress.
  ///
  /// In en, this message translates to:
  /// **'It is already running.'**
  String get actionInProgress;

  /// No description provided for @actionJobMissing.
  ///
  /// In en, this message translates to:
  /// **'The agent has no such cron job.'**
  String get actionJobMissing;

  /// No description provided for @actionNotInstalled.
  ///
  /// In en, this message translates to:
  /// **'Not set up on the computer: {reason}'**
  String actionNotInstalled(String reason);

  /// No description provided for @moreLineAction.
  ///
  /// In en, this message translates to:
  /// **'{time} · {what}'**
  String moreLineAction(String time, String what);

  /// No description provided for @moreLineActionHermes.
  ///
  /// In en, this message translates to:
  /// **'Hermes restarted'**
  String get moreLineActionHermes;

  /// No description provided for @moreLineActionUpdates.
  ///
  /// In en, this message translates to:
  /// **'updates checked'**
  String get moreLineActionUpdates;

  /// No description provided for @moreLineActionWater.
  ///
  /// In en, this message translates to:
  /// **'water level read'**
  String get moreLineActionWater;

  /// No description provided for @moreLineActionSmart.
  ///
  /// In en, this message translates to:
  /// **'disks checked'**
  String get moreLineActionSmart;

  /// No description provided for @moreLineActionCache.
  ///
  /// In en, this message translates to:
  /// **'cache cleaned'**
  String get moreLineActionCache;

  /// No description provided for @moreLineActionReboot.
  ///
  /// In en, this message translates to:
  /// **'rebooted'**
  String get moreLineActionReboot;

  /// No description provided for @moreLineActionFailed.
  ///
  /// In en, this message translates to:
  /// **'{what} failed'**
  String moreLineActionFailed(String what);

  /// No description provided for @moreLineMust.
  ///
  /// In en, this message translates to:
  /// **'{count} must-read'**
  String moreLineMust(int count);

  /// No description provided for @systemCpu.
  ///
  /// In en, this message translates to:
  /// **'CPU'**
  String get systemCpu;

  /// No description provided for @wakeDown.
  ///
  /// In en, this message translates to:
  /// **'The computer doesn\'t answer.'**
  String get wakeDown;

  /// No description provided for @wakeAction.
  ///
  /// In en, this message translates to:
  /// **'Wake'**
  String get wakeAction;

  /// No description provided for @wakeSending.
  ///
  /// In en, this message translates to:
  /// **'Waking the computer…'**
  String get wakeSending;

  /// No description provided for @wakeSent.
  ///
  /// In en, this message translates to:
  /// **'Wake-up sent at {time} – the computer is starting, give it a minute or two.'**
  String wakeSent(String time);

  /// No description provided for @wakeAgain.
  ///
  /// In en, this message translates to:
  /// **'Again'**
  String get wakeAgain;

  /// No description provided for @wakeUnreachable.
  ///
  /// In en, this message translates to:
  /// **'The waking device doesn\'t answer either – check Tailscale on the phone.'**
  String get wakeUnreachable;

  /// No description provided for @wakeRefused.
  ///
  /// In en, this message translates to:
  /// **'The waking device refused the key – it was set up again; connect to the computer once to refresh it.'**
  String get wakeRefused;

  /// No description provided for @wakeFailed.
  ///
  /// In en, this message translates to:
  /// **'The waking device could not send the wake-up.'**
  String get wakeFailed;

  /// No description provided for @wakeRetry.
  ///
  /// In en, this message translates to:
  /// **'Retry'**
  String get wakeRetry;

  /// No description provided for @actionPowerOff.
  ///
  /// In en, this message translates to:
  /// **'Power off the computer'**
  String get actionPowerOff;

  /// No description provided for @actionPowerOffSub.
  ///
  /// In en, this message translates to:
  /// **'It powers off 10 s later'**
  String get actionPowerOffSub;

  /// No description provided for @actionPowerOffTitle.
  ///
  /// In en, this message translates to:
  /// **'Power off the computer?'**
  String get actionPowerOffTitle;

  /// No description provided for @actionPowerOffWake.
  ///
  /// In en, this message translates to:
  /// **'It can be turned on again from More.'**
  String get actionPowerOffWake;

  /// No description provided for @actionPowerOffNoWake.
  ///
  /// In en, this message translates to:
  /// **'It cannot be turned on again from here.'**
  String get actionPowerOffNoWake;

  /// No description provided for @actionPowerOffHold.
  ///
  /// In en, this message translates to:
  /// **'Hold to power off'**
  String get actionPowerOffHold;

  /// No description provided for @actionDonePowerOff.
  ///
  /// In en, this message translates to:
  /// **'Powering off in {seconds} s'**
  String actionDonePowerOff(int seconds);

  /// No description provided for @actionDonePowerOffAlready.
  ///
  /// In en, this message translates to:
  /// **'A power-off is already on its way'**
  String get actionDonePowerOffAlready;

  /// No description provided for @actionDonePowerOffWarn.
  ///
  /// In en, this message translates to:
  /// **'Powering off in {seconds} s – if Wake was pressed in the last 2 minutes, it may start again'**
  String actionDonePowerOffWarn(int seconds);

  /// No description provided for @actionGoingDown.
  ///
  /// In en, this message translates to:
  /// **'A reboot or a power-off is already on its way.'**
  String get actionGoingDown;

  /// No description provided for @actionRebootWake.
  ///
  /// In en, this message translates to:
  /// **'If it does not come back, Wake can start it.'**
  String get actionRebootWake;

  /// No description provided for @moreLineActionPowerOff.
  ///
  /// In en, this message translates to:
  /// **'powered off'**
  String get moreLineActionPowerOff;

  /// No description provided for @powerTitle.
  ///
  /// In en, this message translates to:
  /// **'Computer'**
  String get powerTitle;

  /// No description provided for @powerOn.
  ///
  /// In en, this message translates to:
  /// **'On'**
  String get powerOn;

  /// No description provided for @powerOnJustNow.
  ///
  /// In en, this message translates to:
  /// **'On · just now'**
  String get powerOnJustNow;

  /// No description provided for @powerOnFor.
  ///
  /// In en, this message translates to:
  /// **'On · {uptime}'**
  String powerOnFor(String uptime);

  /// No description provided for @powerUptimeMinutes.
  ///
  /// In en, this message translates to:
  /// **'{minutes} min'**
  String powerUptimeMinutes(int minutes);

  /// No description provided for @powerUptimeHours.
  ///
  /// In en, this message translates to:
  /// **'{hours} h {minutes} min'**
  String powerUptimeHours(int hours, int minutes);

  /// No description provided for @powerUptimeWholeHours.
  ///
  /// In en, this message translates to:
  /// **'{hours} h'**
  String powerUptimeWholeHours(int hours);

  /// No description provided for @powerUptimeDays.
  ///
  /// In en, this message translates to:
  /// **'{days} d {hours} h'**
  String powerUptimeDays(int days, int hours);

  /// No description provided for @powerUptimeWholeDays.
  ///
  /// In en, this message translates to:
  /// **'{days} d'**
  String powerUptimeWholeDays(int days);

  /// No description provided for @powerStarting.
  ///
  /// In en, this message translates to:
  /// **'Starting… {time}'**
  String powerStarting(String time);

  /// No description provided for @powerNotAnswering.
  ///
  /// In en, this message translates to:
  /// **'On · Delve isn\'t answering ›'**
  String get powerNotAnswering;

  /// No description provided for @powerShuttingDown.
  ///
  /// In en, this message translates to:
  /// **'Shutting down…'**
  String get powerShuttingDown;

  /// No description provided for @powerShuttingDownIn.
  ///
  /// In en, this message translates to:
  /// **'Shutting down… {seconds} s'**
  String powerShuttingDownIn(int seconds);

  /// No description provided for @powerOffSince.
  ///
  /// In en, this message translates to:
  /// **'Off since {time}'**
  String powerOffSince(String time);

  /// No description provided for @powerOff.
  ///
  /// In en, this message translates to:
  /// **'Off'**
  String get powerOff;

  /// No description provided for @powerNoAnswer.
  ///
  /// In en, this message translates to:
  /// **'Doesn\'t answer'**
  String get powerNoAnswer;

  /// No description provided for @powerCantReach.
  ///
  /// In en, this message translates to:
  /// **'Can\'t reach home ↻'**
  String get powerCantReach;

  /// No description provided for @powerChecking.
  ///
  /// In en, this message translates to:
  /// **'Checking…'**
  String get powerChecking;

  /// No description provided for @powerHolding.
  ///
  /// In en, this message translates to:
  /// **'Keep holding…'**
  String get powerHolding;

  /// No description provided for @powerOnButton.
  ///
  /// In en, this message translates to:
  /// **'On'**
  String get powerOnButton;

  /// No description provided for @powerOffButton.
  ///
  /// In en, this message translates to:
  /// **'Off'**
  String get powerOffButton;

  /// No description provided for @powerOnHint.
  ///
  /// In en, this message translates to:
  /// **'Turn the computer on'**
  String get powerOnHint;

  /// No description provided for @powerOffHint.
  ///
  /// In en, this message translates to:
  /// **'Hold to turn the computer off'**
  String get powerOffHint;

  /// No description provided for @powerEnds.
  ///
  /// In en, this message translates to:
  /// **'Ends {what}'**
  String powerEnds(String what);

  /// No description provided for @powerEndsRuns.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 run} other{{count} runs}}'**
  String powerEndsRuns(int count);

  /// No description provided for @powerEndsJobs.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 terminal command} other{{count} terminal commands}}'**
  String powerEndsJobs(int count);

  /// No description provided for @powerPiWarning.
  ///
  /// In en, this message translates to:
  /// **'If Wake was pressed in the last 2 minutes, the computer may start again.'**
  String get powerPiWarning;

  /// No description provided for @powerTileOn.
  ///
  /// In en, this message translates to:
  /// **'On'**
  String get powerTileOn;

  /// No description provided for @powerTileOff.
  ///
  /// In en, this message translates to:
  /// **'Off'**
  String get powerTileOff;

  /// No description provided for @powerTileAgain.
  ///
  /// In en, this message translates to:
  /// **'Again · {seconds}'**
  String powerTileAgain(int seconds);

  /// No description provided for @powerTileStopsRun.
  ///
  /// In en, this message translates to:
  /// **'Stops a run'**
  String get powerTileStopsRun;

  /// No description provided for @powerTileShuttingDown.
  ///
  /// In en, this message translates to:
  /// **'Shutting down'**
  String get powerTileShuttingDown;

  /// No description provided for @powerTileNoAnswer.
  ///
  /// In en, this message translates to:
  /// **'No answer'**
  String get powerTileNoAnswer;

  /// No description provided for @powerTileCheck.
  ///
  /// In en, this message translates to:
  /// **'Check'**
  String get powerTileCheck;

  /// No description provided for @powerTileChecking.
  ///
  /// In en, this message translates to:
  /// **'Checking…'**
  String get powerTileChecking;

  /// No description provided for @powerTileWakeFailed.
  ///
  /// In en, this message translates to:
  /// **'Wake failed'**
  String get powerTileWakeFailed;

  /// No description provided for @powerTileDescOff.
  ///
  /// In en, this message translates to:
  /// **'Computer is off. Turn on.'**
  String get powerTileDescOff;

  /// No description provided for @powerTileDescStarting.
  ///
  /// In en, this message translates to:
  /// **'Computer is starting. Tap to check.'**
  String get powerTileDescStarting;

  /// No description provided for @powerTileDescOn.
  ///
  /// In en, this message translates to:
  /// **'Computer is on. Turn off.'**
  String get powerTileDescOn;

  /// No description provided for @powerTileDescArmed.
  ///
  /// In en, this message translates to:
  /// **'Turn-off armed. Tap again to power off.'**
  String get powerTileDescArmed;

  /// No description provided for @powerTileDescArmedRun.
  ///
  /// In en, this message translates to:
  /// **'Turn-off armed, a run is active. Tap again to power off and stop it.'**
  String get powerTileDescArmedRun;

  /// No description provided for @powerTileDescShuttingDown.
  ///
  /// In en, this message translates to:
  /// **'Computer is shutting down. Tap to check.'**
  String get powerTileDescShuttingDown;

  /// No description provided for @powerTileDescNoAnswer.
  ///
  /// In en, this message translates to:
  /// **'Delve isn\'t answering. Open the connection log.'**
  String get powerTileDescNoAnswer;

  /// No description provided for @powerTileDescUnknown.
  ///
  /// In en, this message translates to:
  /// **'Can\'t reach home. Tap to check again.'**
  String get powerTileDescUnknown;

  /// No description provided for @powerTileDescChecking.
  ///
  /// In en, this message translates to:
  /// **'Checking the computer.'**
  String get powerTileDescChecking;

  /// No description provided for @powerTileDescWakeFailed.
  ///
  /// In en, this message translates to:
  /// **'Wake failed. Open Delve.'**
  String get powerTileDescWakeFailed;

  /// No description provided for @notesTitle.
  ///
  /// In en, this message translates to:
  /// **'Notes'**
  String get notesTitle;

  /// No description provided for @moreNotesSub.
  ///
  /// In en, this message translates to:
  /// **'Text and checklists, on the phone first'**
  String get moreNotesSub;

  /// No description provided for @moreLineOpenTasks.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 open task} other{{count} open tasks}}'**
  String moreLineOpenTasks(int count);

  /// No description provided for @notesSearchHint.
  ///
  /// In en, this message translates to:
  /// **'Search notes'**
  String get notesSearchHint;

  /// No description provided for @notesSearchClose.
  ///
  /// In en, this message translates to:
  /// **'Close search'**
  String get notesSearchClose;

  /// No description provided for @notesAll.
  ///
  /// In en, this message translates to:
  /// **'All'**
  String get notesAll;

  /// No description provided for @notesAllLabel.
  ///
  /// In en, this message translates to:
  /// **'All notes'**
  String get notesAllLabel;

  /// No description provided for @notesChipLabel.
  ///
  /// In en, this message translates to:
  /// **'Folder {folder}'**
  String notesChipLabel(String folder);

  /// No description provided for @notesPinned.
  ///
  /// In en, this message translates to:
  /// **'Pinned'**
  String get notesPinned;

  /// No description provided for @notesOthers.
  ///
  /// In en, this message translates to:
  /// **'Others'**
  String get notesOthers;

  /// No description provided for @notesDropToPin.
  ///
  /// In en, this message translates to:
  /// **'Drop here to pin'**
  String get notesDropToPin;

  /// No description provided for @notesDropToUnpin.
  ///
  /// In en, this message translates to:
  /// **'Drop here to unpin'**
  String get notesDropToUnpin;

  /// No description provided for @notesDragToFolder.
  ///
  /// In en, this message translates to:
  /// **'→ {folder}'**
  String notesDragToFolder(String folder);

  /// No description provided for @notesNew.
  ///
  /// In en, this message translates to:
  /// **'New note'**
  String get notesNew;

  /// No description provided for @notesCardEmpty.
  ///
  /// In en, this message translates to:
  /// **'Empty note'**
  String get notesCardEmpty;

  /// No description provided for @notesCardMore.
  ///
  /// In en, this message translates to:
  /// **'{count} more'**
  String notesCardMore(int count);

  /// No description provided for @notesCardChecked.
  ///
  /// In en, this message translates to:
  /// **'{count} checked'**
  String notesCardChecked(int count);

  /// No description provided for @notesAgentMark.
  ///
  /// In en, this message translates to:
  /// **'Delve · {time}'**
  String notesAgentMark(String time);

  /// No description provided for @notesFoundIn.
  ///
  /// In en, this message translates to:
  /// **'{count} in {folder}'**
  String notesFoundIn(int count, String folder);

  /// No description provided for @notesAllFolders.
  ///
  /// In en, this message translates to:
  /// **'All folders'**
  String get notesAllFolders;

  /// No description provided for @notesNoResults.
  ///
  /// In en, this message translates to:
  /// **'Nothing matches'**
  String get notesNoResults;

  /// No description provided for @notesNoResultsIn.
  ///
  /// In en, this message translates to:
  /// **'Nothing in {folder} matches'**
  String notesNoResultsIn(String folder);

  /// No description provided for @notesNoResultsBody.
  ///
  /// In en, this message translates to:
  /// **'‘{query}’ is not in any note.'**
  String notesNoResultsBody(String query);

  /// No description provided for @notesNoResultsBodyIn.
  ///
  /// In en, this message translates to:
  /// **'‘{query}’ is not in any note of this folder.'**
  String notesNoResultsBodyIn(String query);

  /// No description provided for @notesSearchAll.
  ///
  /// In en, this message translates to:
  /// **'Search all folders'**
  String get notesSearchAll;

  /// No description provided for @notesEmptyTitle.
  ///
  /// In en, this message translates to:
  /// **'No notes yet'**
  String get notesEmptyTitle;

  /// No description provided for @notesEmptyBody.
  ///
  /// In en, this message translates to:
  /// **'Notes live on this phone and sync with the computer. Tap + to write one, or hold Send in the assistant.'**
  String get notesEmptyBody;

  /// No description provided for @notesEmptyFolder.
  ///
  /// In en, this message translates to:
  /// **'Nothing in {folder}'**
  String notesEmptyFolder(String folder);

  /// No description provided for @notesEmptyFolderNotes.
  ///
  /// In en, this message translates to:
  /// **'Tap + to add the first note.'**
  String get notesEmptyFolderNotes;

  /// No description provided for @notesEmptyFolderTasks.
  ///
  /// In en, this message translates to:
  /// **'Tap + to add the first task.'**
  String get notesEmptyFolderTasks;

  /// No description provided for @notesEmptyBodyDesktop.
  ///
  /// In en, this message translates to:
  /// **'Notes live on this computer and sync with the phone. Press Ctrl+N to write one, or hold Send in the phone\'s assistant.'**
  String get notesEmptyBodyDesktop;

  /// No description provided for @notesEmptyFolderNotesDesktop.
  ///
  /// In en, this message translates to:
  /// **'Press Ctrl+N to add the first note.'**
  String get notesEmptyFolderNotesDesktop;

  /// No description provided for @notesEmptyFolderTasksDesktop.
  ///
  /// In en, this message translates to:
  /// **'Press Ctrl+N to add the first task.'**
  String get notesEmptyFolderTasksDesktop;

  /// No description provided for @notesNewFolder.
  ///
  /// In en, this message translates to:
  /// **'New folder'**
  String get notesNewFolder;

  /// No description provided for @notesFolderName.
  ///
  /// In en, this message translates to:
  /// **'Name'**
  String get notesFolderName;

  /// No description provided for @notesFolderType.
  ///
  /// In en, this message translates to:
  /// **'Type'**
  String get notesFolderType;

  /// No description provided for @notesKindNotes.
  ///
  /// In en, this message translates to:
  /// **'Notes'**
  String get notesKindNotes;

  /// No description provided for @notesKindNotesBody.
  ///
  /// In en, this message translates to:
  /// **'Ordinary notes'**
  String get notesKindNotesBody;

  /// No description provided for @notesKindChecklist.
  ///
  /// In en, this message translates to:
  /// **'Checklist'**
  String get notesKindChecklist;

  /// No description provided for @notesKindChecklistBody.
  ///
  /// In en, this message translates to:
  /// **'Every note is a task'**
  String get notesKindChecklistBody;

  /// No description provided for @notesCreate.
  ///
  /// In en, this message translates to:
  /// **'Create'**
  String get notesCreate;

  /// No description provided for @notesPin.
  ///
  /// In en, this message translates to:
  /// **'Pin'**
  String get notesPin;

  /// No description provided for @notesUnpin.
  ///
  /// In en, this message translates to:
  /// **'Unpin'**
  String get notesUnpin;

  /// No description provided for @notesTitleHint.
  ///
  /// In en, this message translates to:
  /// **'Title'**
  String get notesTitleHint;

  /// No description provided for @notesBodyHint.
  ///
  /// In en, this message translates to:
  /// **'Note'**
  String get notesBodyHint;

  /// No description provided for @notesEdited.
  ///
  /// In en, this message translates to:
  /// **'Edited {time}'**
  String notesEdited(String time);

  /// No description provided for @notesEditedSynced.
  ///
  /// In en, this message translates to:
  /// **'Edited {time} · synced'**
  String notesEditedSynced(String time);

  /// No description provided for @notesEditedLocal.
  ///
  /// In en, this message translates to:
  /// **'Edited {time} · not synced yet'**
  String notesEditedLocal(String time);

  /// No description provided for @notesMissing.
  ///
  /// In en, this message translates to:
  /// **'This note isn\'t here any more.'**
  String get notesMissing;

  /// No description provided for @notesTooLarge.
  ///
  /// In en, this message translates to:
  /// **'This note is too long – 100 KB at most.'**
  String get notesTooLarge;

  /// No description provided for @notesFolders.
  ///
  /// In en, this message translates to:
  /// **'Folders'**
  String get notesFolders;

  /// No description provided for @notesTrash.
  ///
  /// In en, this message translates to:
  /// **'Trash'**
  String get notesTrash;

  /// No description provided for @notesSelect.
  ///
  /// In en, this message translates to:
  /// **'Select'**
  String get notesSelect;

  /// No description provided for @notesSelected.
  ///
  /// In en, this message translates to:
  /// **'{count} selected'**
  String notesSelected(int count);

  /// No description provided for @notesMove.
  ///
  /// In en, this message translates to:
  /// **'Move'**
  String get notesMove;

  /// No description provided for @notesDelete.
  ///
  /// In en, this message translates to:
  /// **'Delete'**
  String get notesDelete;

  /// No description provided for @notesSelectAll.
  ///
  /// In en, this message translates to:
  /// **'Select all'**
  String get notesSelectAll;

  /// No description provided for @notesDuplicate.
  ///
  /// In en, this message translates to:
  /// **'Duplicate'**
  String get notesDuplicate;

  /// No description provided for @notesUndo.
  ///
  /// In en, this message translates to:
  /// **'Undo'**
  String get notesUndo;

  /// No description provided for @notesMovedTo.
  ///
  /// In en, this message translates to:
  /// **'Moved to {folder}'**
  String notesMovedTo(String folder);

  /// No description provided for @notesTrashed.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 note moved to Trash} other{{count} notes moved to Trash}}'**
  String notesTrashed(int count);

  /// No description provided for @notesDuplicated.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 note duplicated} other{{count} notes duplicated}}'**
  String notesDuplicated(int count);

  /// No description provided for @notesDone.
  ///
  /// In en, this message translates to:
  /// **'Done · {count}'**
  String notesDone(int count);

  /// No description provided for @notesQuickAddHint.
  ///
  /// In en, this message translates to:
  /// **'Add a task'**
  String get notesQuickAddHint;

  /// No description provided for @notesTick.
  ///
  /// In en, this message translates to:
  /// **'Done'**
  String get notesTick;

  /// No description provided for @notesUntick.
  ///
  /// In en, this message translates to:
  /// **'Not done'**
  String get notesUntick;

  /// No description provided for @notesMoveTo.
  ///
  /// In en, this message translates to:
  /// **'Move to'**
  String get notesMoveTo;

  /// No description provided for @notesCurrent.
  ///
  /// In en, this message translates to:
  /// **'current'**
  String get notesCurrent;

  /// No description provided for @notesRenameTitle.
  ///
  /// In en, this message translates to:
  /// **'Rename folder'**
  String get notesRenameTitle;

  /// No description provided for @notesSave.
  ///
  /// In en, this message translates to:
  /// **'Save'**
  String get notesSave;

  /// No description provided for @notesDeleteFolderTitle.
  ///
  /// In en, this message translates to:
  /// **'Delete ‘{folder}’?'**
  String notesDeleteFolderTitle(String folder);

  /// No description provided for @notesDeleteFolderBody.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =0{It has no notes.} =1{Its note is not deleted.} other{Its {count} notes are not deleted.}}'**
  String notesDeleteFolderBody(int count);

  /// No description provided for @notesDeleteFolderMove.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{Move 1 note to {folder}} other{Move {count} notes to {folder}}}'**
  String notesDeleteFolderMove(int count, String folder);

  /// No description provided for @notesDeleteFolder.
  ///
  /// In en, this message translates to:
  /// **'Delete folder'**
  String get notesDeleteFolder;

  /// No description provided for @notesFolderDefault.
  ///
  /// In en, this message translates to:
  /// **'default'**
  String get notesFolderDefault;

  /// No description provided for @notesFoldersNote.
  ///
  /// In en, this message translates to:
  /// **'Drag to reorder: the chips follow this order. ‘{folder}’ can be renamed, not deleted.'**
  String notesFoldersNote(String folder);

  /// No description provided for @notesRename.
  ///
  /// In en, this message translates to:
  /// **'Rename'**
  String get notesRename;

  /// No description provided for @notesToChecklist.
  ///
  /// In en, this message translates to:
  /// **'Change to Checklist'**
  String get notesToChecklist;

  /// No description provided for @notesToNotes.
  ///
  /// In en, this message translates to:
  /// **'Change to Notes'**
  String get notesToNotes;

  /// No description provided for @notesTrashEmpty.
  ///
  /// In en, this message translates to:
  /// **'Empty'**
  String get notesTrashEmpty;

  /// No description provided for @notesTrashLine.
  ///
  /// In en, this message translates to:
  /// **'Deleted notes stay here for 30 days. Tap one to restore it or delete it for good.'**
  String get notesTrashLine;

  /// No description provided for @notesTrashNothing.
  ///
  /// In en, this message translates to:
  /// **'The Trash is empty'**
  String get notesTrashNothing;

  /// No description provided for @notesDaysLeft.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 day left} other{{count} days left}}'**
  String notesDaysLeft(int count);

  /// No description provided for @notesLastDay.
  ///
  /// In en, this message translates to:
  /// **'Goes today'**
  String get notesLastDay;

  /// No description provided for @notesRestore.
  ///
  /// In en, this message translates to:
  /// **'Restore'**
  String get notesRestore;

  /// No description provided for @notesRestored.
  ///
  /// In en, this message translates to:
  /// **'Note restored'**
  String get notesRestored;

  /// No description provided for @notesDeleteForGood.
  ///
  /// In en, this message translates to:
  /// **'Delete for good'**
  String get notesDeleteForGood;

  /// No description provided for @notesDeletedForGood.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 note deleted for good} other{{count} notes deleted for good}}'**
  String notesDeletedForGood(int count);

  /// No description provided for @notesEmptyTrashTitle.
  ///
  /// In en, this message translates to:
  /// **'Empty the Trash?'**
  String get notesEmptyTrashTitle;

  /// No description provided for @notesEmptyTrashBody.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 note is deleted for good.} other{{count} notes are deleted for good.}}'**
  String notesEmptyTrashBody(int count);

  /// No description provided for @notesItemHint.
  ///
  /// In en, this message translates to:
  /// **'List item'**
  String get notesItemHint;

  /// No description provided for @notesMoveToMenu.
  ///
  /// In en, this message translates to:
  /// **'Move to…'**
  String get notesMoveToMenu;

  /// No description provided for @notesFolderPill.
  ///
  /// In en, this message translates to:
  /// **'Folder {folder}, move the note'**
  String notesFolderPill(String folder);

  /// No description provided for @notesConflict.
  ///
  /// In en, this message translates to:
  /// **'This note changed in two places at once. This copy is {by}\'s; the other is ‘{note}’.'**
  String notesConflict(String by, String note);

  /// No description provided for @notesConflictOriginal.
  ///
  /// In en, this message translates to:
  /// **'This note changed in two places at once. This copy is {by}\'s; the other one is the original note.'**
  String notesConflictOriginal(String by);

  /// No description provided for @notesBarItem.
  ///
  /// In en, this message translates to:
  /// **'Checklist item'**
  String get notesBarItem;

  /// No description provided for @notesBarHide.
  ///
  /// In en, this message translates to:
  /// **'Hide the keyboard'**
  String get notesBarHide;

  /// No description provided for @chatsFilterProjects.
  ///
  /// In en, this message translates to:
  /// **'Projects'**
  String get chatsFilterProjects;

  /// No description provided for @chatsFilterProjectsLabel.
  ///
  /// In en, this message translates to:
  /// **'Show projects'**
  String get chatsFilterProjectsLabel;

  /// No description provided for @projectsSearch.
  ///
  /// In en, this message translates to:
  /// **'Search projects'**
  String get projectsSearch;

  /// No description provided for @projectsSearchHint.
  ///
  /// In en, this message translates to:
  /// **'Search names and descriptions'**
  String get projectsSearchHint;

  /// No description provided for @projectsNoMatch.
  ///
  /// In en, this message translates to:
  /// **'No projects match “{query}”'**
  String projectsNoMatch(String query);

  /// No description provided for @projectsLoadFailed.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t load the projects: {reason}'**
  String projectsLoadFailed(String reason);

  /// No description provided for @projectsEmpty.
  ///
  /// In en, this message translates to:
  /// **'No projects yet'**
  String get projectsEmpty;

  /// No description provided for @projectsEmptyBody.
  ///
  /// In en, this message translates to:
  /// **'A project keeps chats that belong together, with a shared memory, files and an instruction. Tap + to make the first one.'**
  String get projectsEmptyBody;

  /// No description provided for @projectsArchivedEmpty.
  ///
  /// In en, this message translates to:
  /// **'No archived projects'**
  String get projectsArchivedEmpty;

  /// No description provided for @projectsArchivedEmptyBody.
  ///
  /// In en, this message translates to:
  /// **'Archive a project from its page\'s menu. It keeps its chats, memory and files, and can be restored.'**
  String get projectsArchivedEmptyBody;

  /// No description provided for @projectsArchivedStrip.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{Archived · 1 project} other{Archived · {count} projects}}'**
  String projectsArchivedStrip(int count);

  /// No description provided for @projectChats.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =0{No chats} =1{1 chat} other{{count} chats}}'**
  String projectChats(int count);

  /// No description provided for @projectLive.
  ///
  /// In en, this message translates to:
  /// **'{count} live'**
  String projectLive(int count);

  /// No description provided for @projectSuggestions.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 suggestion} other{{count} suggestions}}'**
  String projectSuggestions(int count);

  /// No description provided for @projectLocalOnly.
  ///
  /// In en, this message translates to:
  /// **'Local only'**
  String get projectLocalOnly;

  /// No description provided for @projectLocalOnlySub.
  ///
  /// In en, this message translates to:
  /// **'No General chat can start here'**
  String get projectLocalOnlySub;

  /// No description provided for @projectNew.
  ///
  /// In en, this message translates to:
  /// **'New project'**
  String get projectNew;

  /// No description provided for @projectName.
  ///
  /// In en, this message translates to:
  /// **'Name'**
  String get projectName;

  /// No description provided for @projectDescription.
  ///
  /// In en, this message translates to:
  /// **'Description'**
  String get projectDescription;

  /// No description provided for @projectDescriptionHint.
  ///
  /// In en, this message translates to:
  /// **'Optional, one line'**
  String get projectDescriptionHint;

  /// No description provided for @projectTemplate.
  ///
  /// In en, this message translates to:
  /// **'Template'**
  String get projectTemplate;

  /// No description provided for @projectTemplateLabel.
  ///
  /// In en, this message translates to:
  /// **'{template} template'**
  String projectTemplateLabel(String template);

  /// No description provided for @projectTemplateNone.
  ///
  /// In en, this message translates to:
  /// **'None'**
  String get projectTemplateNone;

  /// No description provided for @projectTemplateCoding.
  ///
  /// In en, this message translates to:
  /// **'Coding'**
  String get projectTemplateCoding;

  /// No description provided for @projectTemplateResearch.
  ///
  /// In en, this message translates to:
  /// **'Research'**
  String get projectTemplateResearch;

  /// No description provided for @projectTemplateMachine.
  ///
  /// In en, this message translates to:
  /// **'Machine'**
  String get projectTemplateMachine;

  /// No description provided for @projectTemplateNoneBody.
  ///
  /// In en, this message translates to:
  /// **'Chats start as Agent, without an instruction.'**
  String get projectTemplateNoneBody;

  /// No description provided for @projectTemplateAgentBody.
  ///
  /// In en, this message translates to:
  /// **'Chats start as Agent, with this instruction:'**
  String get projectTemplateAgentBody;

  /// No description provided for @projectTemplateGeneralBody.
  ///
  /// In en, this message translates to:
  /// **'Chats start as General, with this instruction. It goes to the cloud model too:'**
  String get projectTemplateGeneralBody;

  /// No description provided for @projectCreate.
  ///
  /// In en, this message translates to:
  /// **'Create'**
  String get projectCreate;

  /// No description provided for @projectCreateFailed.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t make the project: {reason}'**
  String projectCreateFailed(String reason);

  /// No description provided for @projectNewChat.
  ///
  /// In en, this message translates to:
  /// **'New chat in {project}'**
  String projectNewChat(String project);

  /// No description provided for @projectSearch.
  ///
  /// In en, this message translates to:
  /// **'Search in the project'**
  String get projectSearch;

  /// No description provided for @projectMenu.
  ///
  /// In en, this message translates to:
  /// **'Project menu'**
  String get projectMenu;

  /// No description provided for @projectMenuEdit.
  ///
  /// In en, this message translates to:
  /// **'Edit'**
  String get projectMenuEdit;

  /// No description provided for @projectEdit.
  ///
  /// In en, this message translates to:
  /// **'Edit project'**
  String get projectEdit;

  /// No description provided for @projectSave.
  ///
  /// In en, this message translates to:
  /// **'Save'**
  String get projectSave;

  /// No description provided for @projectSaveFailed.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t save the project: {reason}'**
  String projectSaveFailed(String reason);

  /// No description provided for @projectArchived.
  ///
  /// In en, this message translates to:
  /// **'Project archived'**
  String get projectArchived;

  /// No description provided for @projectArchiveFailed.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t archive the project: {reason}'**
  String projectArchiveFailed(String reason);

  /// No description provided for @projectRestored.
  ///
  /// In en, this message translates to:
  /// **'Project restored'**
  String get projectRestored;

  /// No description provided for @projectRestoreFailed.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t restore the project: {reason}'**
  String projectRestoreFailed(String reason);

  /// No description provided for @projectDelete.
  ///
  /// In en, this message translates to:
  /// **'Delete'**
  String get projectDelete;

  /// No description provided for @projectDeleteTitle.
  ///
  /// In en, this message translates to:
  /// **'Delete {project}?'**
  String projectDeleteTitle(String project);

  /// No description provided for @projectDeleteBody.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =0{Its memory and files are deleted. This can\'t be undone.} =1{Its memory and files are deleted. Its chat stays, without a project. This can\'t be undone.} other{Its memory and files are deleted. Its {count} chats stay, without a project. This can\'t be undone.}}'**
  String projectDeleteBody(int count);

  /// No description provided for @projectDeleted.
  ///
  /// In en, this message translates to:
  /// **'Project deleted'**
  String get projectDeleted;

  /// No description provided for @projectDeleteFailed.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t delete the project: {reason}'**
  String projectDeleteFailed(String reason);

  /// No description provided for @projectGone.
  ///
  /// In en, this message translates to:
  /// **'This project is gone'**
  String get projectGone;

  /// No description provided for @projectGoneBody.
  ///
  /// In en, this message translates to:
  /// **'It was deleted. Its chats are in Chats, without a project.'**
  String get projectGoneBody;

  /// No description provided for @projectNoChats.
  ///
  /// In en, this message translates to:
  /// **'No chats in this project'**
  String get projectNoChats;

  /// No description provided for @projectNoChatsBody.
  ///
  /// In en, this message translates to:
  /// **'Start the first one with the New chat button.'**
  String get projectNoChatsBody;

  /// No description provided for @projectContext.
  ///
  /// In en, this message translates to:
  /// **'Project context'**
  String get projectContext;

  /// No description provided for @projectContextUnit.
  ///
  /// In en, this message translates to:
  /// **'tokens'**
  String get projectContextUnit;

  /// No description provided for @projectMemory.
  ///
  /// In en, this message translates to:
  /// **'Memory'**
  String get projectMemory;

  /// No description provided for @projectEntries.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =0{No entries} =1{1 entry} other{{count} entries}}'**
  String projectEntries(int count);

  /// No description provided for @projectNoFiles.
  ///
  /// In en, this message translates to:
  /// **'No files'**
  String get projectNoFiles;

  /// No description provided for @projectTimeline.
  ///
  /// In en, this message translates to:
  /// **'Timeline'**
  String get projectTimeline;

  /// No description provided for @projectTimelineLine.
  ///
  /// In en, this message translates to:
  /// **'What happened in it'**
  String get projectTimelineLine;

  /// No description provided for @projectSettings.
  ///
  /// In en, this message translates to:
  /// **'Settings'**
  String get projectSettings;

  /// No description provided for @projectInstruction.
  ///
  /// In en, this message translates to:
  /// **'Instruction'**
  String get projectInstruction;

  /// No description provided for @projectNoInstruction.
  ///
  /// In en, this message translates to:
  /// **'No instruction'**
  String get projectNoInstruction;

  /// No description provided for @projectFolders.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 folder} other{{count} folders}}'**
  String projectFolders(int count);

  /// No description provided for @memoryAdd.
  ///
  /// In en, this message translates to:
  /// **'Add'**
  String get memoryAdd;

  /// No description provided for @memoryAddHint.
  ///
  /// In en, this message translates to:
  /// **'Accepted at once'**
  String get memoryAddHint;

  /// No description provided for @memoryAddTo.
  ///
  /// In en, this message translates to:
  /// **'Add to project memory'**
  String get memoryAddTo;

  /// No description provided for @memoryAdded.
  ///
  /// In en, this message translates to:
  /// **'Added to the memory as #{no}'**
  String memoryAdded(int no);

  /// No description provided for @memoryAccept.
  ///
  /// In en, this message translates to:
  /// **'Accept'**
  String get memoryAccept;

  /// No description provided for @memoryAcceptAll.
  ///
  /// In en, this message translates to:
  /// **'Accept all'**
  String get memoryAcceptAll;

  /// No description provided for @memoryReject.
  ///
  /// In en, this message translates to:
  /// **'Reject'**
  String get memoryReject;

  /// No description provided for @memoryEdit.
  ///
  /// In en, this message translates to:
  /// **'Edit'**
  String get memoryEdit;

  /// No description provided for @memoryFold.
  ///
  /// In en, this message translates to:
  /// **'Fold the suggestions'**
  String get memoryFold;

  /// No description provided for @memoryNew.
  ///
  /// In en, this message translates to:
  /// **'New entry'**
  String get memoryNew;

  /// No description provided for @memoryEntry.
  ///
  /// In en, this message translates to:
  /// **'Entry'**
  String get memoryEntry;

  /// No description provided for @memorySuggestion.
  ///
  /// In en, this message translates to:
  /// **'Suggestion'**
  String get memorySuggestion;

  /// No description provided for @memoryText.
  ///
  /// In en, this message translates to:
  /// **'Text'**
  String get memoryText;

  /// No description provided for @memoryKind.
  ///
  /// In en, this message translates to:
  /// **'Kind'**
  String get memoryKind;

  /// No description provided for @memoryFact.
  ///
  /// In en, this message translates to:
  /// **'fact'**
  String get memoryFact;

  /// No description provided for @memoryDecision.
  ///
  /// In en, this message translates to:
  /// **'decision'**
  String get memoryDecision;

  /// No description provided for @memoryOpen.
  ///
  /// In en, this message translates to:
  /// **'open'**
  String get memoryOpen;

  /// No description provided for @memoryPreference.
  ///
  /// In en, this message translates to:
  /// **'preference'**
  String get memoryPreference;

  /// No description provided for @memoryTodo.
  ///
  /// In en, this message translates to:
  /// **'to do'**
  String get memoryTodo;

  /// No description provided for @memoryClose.
  ///
  /// In en, this message translates to:
  /// **'close'**
  String get memoryClose;

  /// No description provided for @memoryClosed.
  ///
  /// In en, this message translates to:
  /// **'closed'**
  String get memoryClosed;

  /// No description provided for @memoryFacts.
  ///
  /// In en, this message translates to:
  /// **'Facts'**
  String get memoryFacts;

  /// No description provided for @memoryDecisions.
  ///
  /// In en, this message translates to:
  /// **'Decisions'**
  String get memoryDecisions;

  /// No description provided for @memoryOpens.
  ///
  /// In en, this message translates to:
  /// **'Open'**
  String get memoryOpens;

  /// No description provided for @memoryPreferences.
  ///
  /// In en, this message translates to:
  /// **'Preferences'**
  String get memoryPreferences;

  /// No description provided for @memoryTodos.
  ///
  /// In en, this message translates to:
  /// **'To do'**
  String get memoryTodos;

  /// No description provided for @memoryClosedHead.
  ///
  /// In en, this message translates to:
  /// **'Closed'**
  String get memoryClosedHead;

  /// No description provided for @memoryCloud.
  ///
  /// In en, this message translates to:
  /// **'Cloud'**
  String get memoryCloud;

  /// No description provided for @memoryCloudSub.
  ///
  /// In en, this message translates to:
  /// **'Goes to General chats of this project'**
  String get memoryCloudSub;

  /// No description provided for @memoryCloudLocalOnly.
  ///
  /// In en, this message translates to:
  /// **'The project is Local only'**
  String get memoryCloudLocalOnly;

  /// No description provided for @memorySourceYou.
  ///
  /// In en, this message translates to:
  /// **'you'**
  String get memorySourceYou;

  /// No description provided for @memorySourceAgent.
  ///
  /// In en, this message translates to:
  /// **'agent'**
  String get memorySourceAgent;

  /// No description provided for @memorySourceHandoff.
  ///
  /// In en, this message translates to:
  /// **'handoff'**
  String get memorySourceHandoff;

  /// No description provided for @memorySourceDigest.
  ///
  /// In en, this message translates to:
  /// **'digest'**
  String get memorySourceDigest;

  /// No description provided for @memoryFromAgent.
  ///
  /// In en, this message translates to:
  /// **'from the agent'**
  String get memoryFromAgent;

  /// No description provided for @memoryFromHandoff.
  ///
  /// In en, this message translates to:
  /// **'from the handoff of {date}'**
  String memoryFromHandoff(String date);

  /// No description provided for @memoryFromDigest.
  ///
  /// In en, this message translates to:
  /// **'from the digest'**
  String get memoryFromDigest;

  /// No description provided for @memoryClosesNo.
  ///
  /// In en, this message translates to:
  /// **'Closes #{no}'**
  String memoryClosesNo(int no);

  /// No description provided for @memoryCloseMore.
  ///
  /// In en, this message translates to:
  /// **'Close…'**
  String get memoryCloseMore;

  /// No description provided for @memoryClosingNote.
  ///
  /// In en, this message translates to:
  /// **'Closing note'**
  String get memoryClosingNote;

  /// No description provided for @memoryCloseEntry.
  ///
  /// In en, this message translates to:
  /// **'Close entry'**
  String get memoryCloseEntry;

  /// No description provided for @memoryReopen.
  ///
  /// In en, this message translates to:
  /// **'Reopen'**
  String get memoryReopen;

  /// No description provided for @memoryDeleteTitle.
  ///
  /// In en, this message translates to:
  /// **'Delete #{no}?'**
  String memoryDeleteTitle(int no);

  /// No description provided for @memoryDeleteBody.
  ///
  /// In en, this message translates to:
  /// **'The entry leaves the memory for good. To keep it as done, close it.'**
  String get memoryDeleteBody;

  /// No description provided for @memorySaveFailed.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t save the entry: {reason}'**
  String memorySaveFailed(String reason);

  /// No description provided for @memoryEmpty.
  ///
  /// In en, this message translates to:
  /// **'No memory yet'**
  String get memoryEmpty;

  /// No description provided for @memoryEmptyBody.
  ///
  /// In en, this message translates to:
  /// **'What the project should remember: facts, decisions, open items. Tap +, or long-press a message in a chat.'**
  String get memoryEmptyBody;
}

class _AppLocalizationsDelegate
    extends LocalizationsDelegate<AppLocalizations> {
  const _AppLocalizationsDelegate();

  @override
  Future<AppLocalizations> load(Locale locale) {
    return SynchronousFuture<AppLocalizations>(lookupAppLocalizations(locale));
  }

  @override
  bool isSupported(Locale locale) =>
      <String>['en'].contains(locale.languageCode);

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}

AppLocalizations lookupAppLocalizations(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'en':
      return AppLocalizationsEn();
  }

  throw FlutterError(
    'AppLocalizations.delegate failed to load unsupported locale "$locale". This is likely '
    'an issue with the localizations generation tool. Please file an issue '
    'on GitHub with a reproducible sample app and the gen-l10n configuration '
    'that was used.',
  );
}
