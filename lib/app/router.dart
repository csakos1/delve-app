import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../api/models/models.dart' show AlertTarget;
import '../haptics/probe.dart';
import '../theme/delve_container.dart';
import '../ui/screens/actions_screen.dart';
import '../ui/screens/approvals_screen.dart';
import '../ui/screens/archived_chats_screen.dart';
import '../ui/screens/assistant_settings_screen.dart';
import '../ui/screens/chat_screen.dart';
import '../ui/screens/chats_screen.dart';
import '../ui/screens/clipboard_screen.dart';
import '../ui/screens/connection_log_screen.dart';
import '../ui/screens/dashboard_screen.dart';
import '../ui/screens/file_preview_screen.dart';
import '../ui/screens/files_screen.dart';
import '../ui/screens/folder_picker_screen.dart';
import '../ui/screens/general_chat_screen.dart';
import '../ui/screens/general_settings_screen.dart';
import '../ui/screens/haptics_screen.dart';
import '../ui/screens/machine_screen.dart';
import '../ui/screens/mirror_screen.dart';
import '../ui/screens/more_screen.dart';
import '../ui/screens/news_screen.dart';
import '../ui/screens/news_settings_screen.dart';
import '../ui/screens/news_story_screen.dart';
import '../ui/screens/note_editor_screen.dart';
import '../ui/screens/notes_folders_screen.dart';
import '../ui/screens/notes_screen.dart';
import '../ui/screens/notes_trash_screen.dart';
import '../ui/screens/observability_screen.dart';
import '../ui/screens/pairing_screen.dart';
import '../ui/screens/persona_screen.dart';
import '../ui/screens/project_memory_screen.dart';
import '../ui/screens/project_screen.dart';
import '../ui/screens/schedule_editor_screen.dart';
import '../ui/screens/schedules_screen.dart';
import '../ui/screens/server_too_old_screen.dart';
import '../ui/screens/settings_screen.dart';
import '../ui/screens/share_screen.dart';
import '../ui/screens/splash_screen.dart';
import '../ui/screens/system_screen.dart';
import '../ui/screens/terminal_screen.dart';
import '../ui/screens/terminal_settings_screen.dart';
import '../ui/screens/timeline_screen.dart';
import '../ui/screens/trash_screen.dart';
import '../ui/screens/watch_detail_screen.dart';
import '../ui/screens/watches_screen.dart';
import '../ui/shell/app_shell.dart';
import 'desktop_router.dart';
import 'layout.dart';
import 'session.dart';

/// Route paths. Top-level screens live in the shell (bottom nav: Chats ·
/// Terminal · Files · Dashboard · More); Chat, Approvals, the file preview
/// and the More sub-pages are pushed on the root navigator, so they have
/// none.
abstract final class Routes {
  static const splash = '/splash';
  static const pair = '/pair';
  static const serverTooOld = '/server-too-old';
  static const chats = '/chats';
  static const terminal = '/terminal';
  static const files = '/files';

  /// 23h, with the entry as `extra`.
  static const filePreview = '/files/preview';

  /// 23i: the desktop's trash, from the Files ⋮ menu.
  static const filesTrash = '/files/trash';
  static const dashboard = '/dashboard';
  static const more = '/more';

  /// The desktop's Inbox (L2e, API 23): what needs the reader; one item in
  /// the content ([inboxItem], its id is `<kind>:<ref>`). The phone has
  /// none.
  static const inbox = '/inbox';
  static String inboxItem(String id) => '$inbox/${Uri.encodeComponent(id)}';

  /// 11 Approvals: from the Chats header (and notifications), back to Chats.
  static const approvals = '/chats/approvals';

  /// The desktop's Approvals with one approval in the content (L2c3c).
  static String approval(String requestId) =>
      '$approvals/${Uri.encodeComponent(requestId)}';
  static const newChat = '/chats/new';
  static String chat(String id) => '/chats/c/${Uri.encodeComponent(id)}';

  /// 24: a General chat (on this phone).
  static String generalChat(String id) => '/chats/g/${Uri.encodeComponent(id)}';

  /// A project's page (PR2a-2), from the Projects list. The desktop has none
  /// yet (PR3).
  static String project(String id) => '/chats/p/${Uri.encodeComponent(id)}';

  /// Its memory (PR2b-1), from its Memory tile.
  static String projectMemory(String id) => '${project(id)}/memory';
  static const system = '/more/system';

  /// The machine's own state (C1): from the Dashboard's Machine card and
  /// from More.
  static const machine = '/more/machine';

  /// What happened on the machine (C2): from the Machine screen and from
  /// More; in the desktop layout a page of the Machine area.
  static const timeline = '/more/timeline';

  /// The quick actions (C4): from More; in the desktop layout an area of
  /// its own.
  static const actions = '/more/actions';
  static const schedules = '/more/schedules';
  static const newSchedule = '/more/schedules/new';
  static String editSchedule(String id) =>
      '/more/schedules/edit/${Uri.encodeComponent(id)}';

  /// The desktop's page of one schedule (its runs in the inspector).
  static String schedule(String id) =>
      '/more/schedules/${Uri.encodeComponent(id)}';
  static const observability = '/more/observability';
  static const watches = '/more/watches';

  /// Notes (J4a): the page, a note, a new note (in [folder]; none: the
  /// default one).
  static const notes = '/more/notes';
  static const notesFolders = '$notes/folders';
  static const notesTrash = '$notes/trash';
  static String note(String id) => '$notes/${Uri.encodeComponent(id)}';
  static String newNote({String? folder}) => folder == null
      ? '$notes/new'
      : Uri(path: '$notes/new', queryParameters: {'folder': folder}).toString();

  /// News (N2): the page, last week's list, one story's reading view.
  static const news = '/more/news';
  static const newsWeekly = '/more/news?view=weekly';
  static String newsStory(int id) => '/more/news/story/$id';

  /// News settings (N2c): from the News page's gear and the Dashboard's
  /// failing-feeds row; one feed from there.
  static const newsSettings = '/more/news/settings';
  static String newsFeed(String id) =>
      '/more/news/feed/${Uri.encodeComponent(id)}';

  /// The desktop's News list filtered to one topic (L2c2: Open topic).
  static String newsTopic(String topic) =>
      Uri(path: news, queryParameters: {'topic': topic}).toString();

  /// The desktop's News settings: one [section] (`topics`, `feeds`, `push`),
  /// with a [topic]'s description editor in the inspector (L2c2).
  static String newsSettingsAt(String section, {String? topic}) => Uri(
    path: newsSettings,
    queryParameters: {'section': section, 'topic': ?topic},
  ).toString();
  static String watch(String slug) =>
      '/more/watches/${Uri.encodeComponent(slug)}';

  /// The desktop's watch with one listing selected (the Hit inspector).
  static String watchHit(String slug, int id) => '${watch(slug)}?hit=$id';
  static const settings = '/more/settings';

  /// The desktop's Settings: one [section] in the content (L2c3).
  static String settingsAt(String section) =>
      Uri(path: settings, queryParameters: {'section': section}).toString();
  static const connectionLog = '/more/settings/log';

  /// 22h Terminal settings: from Settings and from the Terminal tab.
  static const terminalSettings = '/more/settings/terminal';

  /// 24g Settings → General (the OpenRouter key).
  static const generalSettings = '/more/settings/general';

  /// 28P-k Settings → Assistant (V1b, the phone).
  static const assistantSettings = '/more/settings/assistant';

  /// Settings → Haptics (H0, the phone): the level and the lab.
  static const hapticsSettings = '/more/settings/haptics';
  static const archived = '/more/archived';

  /// The desktop's clipboard (DA1): from More.
  static const clipboard = '/more/clipboard';

  /// This phone's notifications on the desktop (DA2b): from More.
  static const mirroring = '/more/mirroring';

  /// What the agent knows about its user (P1): from More.
  static const about = '/more/about';

  /// The desktop's About me with one [item] in the content (L2c3b): `s3`,
  /// `t:<name>`, `new-section`, `new-topic`, `agent`, `general`; null the
  /// overview.
  static String aboutAt(String? item) => item == null
      ? about
      : Uri(path: about, queryParameters: {'item': item}).toString();

  /// Share to Delve (design 17), on the root navigator.
  static const share = '/share';

  /// 23k2: Share → Save to desktop folder, the files as `extra`.
  static const shareSave = '/share/save';

  /// Screens that are only reachable in one session state.
  static const gates = {splash, pair, serverTooOld};
}

/// Where an alert opens (C3): its target's page.
String alertRoute(AlertTarget target) => switch (target) {
  AlertTarget.machine => Routes.machine,
  AlertTarget.system => Routes.system,
  AlertTarget.timeline => Routes.timeline,
  AlertTarget.settings => Routes.settings,
};

/// Where the session state sends the user; null = stay.
String? sessionRedirect(SessionState session, String location) {
  final target = switch (session) {
    SessionLoading() => Routes.splash,
    SessionUnpaired() => Routes.pair,
    SessionServerTooOld() => Routes.serverTooOld,
    SessionPaired() => Routes.gates.contains(location) ? Routes.chats : null,
  };
  return target == location ? null : target;
}

GoRouter buildRouter({
  required ValueListenable<SessionState> session,
  String initialLocation = Routes.splash,
}) {
  final rootKey = GlobalKey<NavigatorState>(debugLabel: 'root');
  return GoRouter(
    navigatorKey: rootKey,
    initialLocation: initialLocation,
    refreshListenable: session,
    redirect: (context, state) =>
        sessionRedirect(session.value, state.matchedLocation),
    routes: [
      GoRoute(path: Routes.splash, builder: (_, _) => const SplashScreen()),
      GoRoute(path: Routes.pair, builder: (_, _) => const PairingScreen()),
      GoRoute(
        path: Routes.serverTooOld,
        builder: (_, _) => const ServerTooOldScreen(),
      ),
      GoRoute(
        path: Routes.share,
        builder: (_, _) => const ShareScreen(),
        routes: [
          GoRoute(
            path: 'save',
            redirect: (_, state) =>
                pickArgsOf(state.extra) == null ? Routes.share : null,
            builder: (_, state) =>
                FolderPickerScreen(files: pickArgsOf(state.extra)!),
          ),
        ],
      ),
      StatefulShellRoute.indexedStack(
        // H5-0d: the lab's probes (the shell around the tabs); H5-0e: why
        // it rebuilds from outside
        builder: (context, state, shell) => CostProbe(
          label: 'shell',
          child: DepProbe(
            label: 'app',
            child: AppShell(shell: shell),
          ),
        ),
        branches: [
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: Routes.chats,
                // H5-0: the lab's probes (a tab's first build, a page)
                builder: (_, _) => const CostProbe(
                  label: 'tab.chats',
                  child: DepProbe(label: 'chats', child: ChatsScreen()),
                ),
                routes: [
                  GoRoute(
                    path: 'new',
                    parentNavigatorKey: rootKey,
                    // `extra`: the first message's outbox id when it was
                    // sent from Share to Delve, or a draft (New watch,
                    // Change in chat). H5a-8: a [DelvePage] – opened from
                    // New watch it grows out of it; as a new chat moves to
                    // its conversation (`replace`: the same page key) it
                    // stays the same page
                    pageBuilder: (_, state) => _page(
                      state,
                      CostProbe(
                        label: 'page.chat',
                        child: ChatScreen(
                          conversationId: null,
                          firstClientMsgId: switch (state.extra) {
                            final String id => id,
                            _ => null,
                          },
                          draft: switch (state.extra) {
                            final NewChatDraft d => d,
                            _ => null,
                          },
                        ),
                      ),
                    ),
                  ),
                  GoRoute(
                    path: 'c/:id',
                    parentNavigatorKey: rootKey,
                    // H5a-8, H5b-1: opened from a Now card or a row it grows
                    // out of it
                    pageBuilder: (_, state) => _page(
                      state,
                      CostProbe(
                        label: 'page.chat',
                        child: ChatScreen(
                          conversationId: state.pathParameters['id'],
                        ),
                      ),
                    ),
                  ),
                  GoRoute(
                    path: 'g/:id',
                    parentNavigatorKey: rootKey,
                    // H5b-1: opened from its row it grows out of it
                    pageBuilder: (_, state) => _page(
                      state,
                      CostProbe(
                        label: 'page.general',
                        child: GeneralChatScreen(
                          chatId: state.pathParameters['id'],
                        ),
                      ),
                    ),
                  ),
                  GoRoute(
                    path: 'p/:id',
                    parentNavigatorKey: rootKey,
                    // opened from its row it grows out of it
                    pageBuilder: (_, state) => _page(
                      state,
                      ProjectScreen(projectId: state.pathParameters['id']!),
                    ),
                    routes: [
                      GoRoute(
                        path: 'memory',
                        parentNavigatorKey: rootKey,
                        // it grows out of its tile
                        pageBuilder: (_, state) => _page(
                          state,
                          ProjectMemoryScreen(
                            projectId: state.pathParameters['id']!,
                          ),
                        ),
                      ),
                    ],
                  ),
                  GoRoute(
                    path: 'approvals',
                    parentNavigatorKey: rootKey,
                    builder: (_, _) => const ApprovalsScreen(),
                  ),
                ],
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: Routes.terminal,
                builder: (_, _) => const CostProbe(
                  label: 'tab.terminal',
                  child: DepProbe(label: 'terminal', child: TerminalScreen()),
                ),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: Routes.files,
                builder: (_, _) => const CostProbe(
                  label: 'tab.files',
                  child: DepProbe(label: 'files', child: FilesScreen()),
                ),
                routes: [
                  GoRoute(
                    path: 'preview',
                    parentNavigatorKey: rootKey,
                    redirect: (_, state) => previewArgsOf(state.extra) == null
                        ? Routes.files
                        : null,
                    // H5a-8: opened from a file's row it grows out of its
                    // icon tile
                    pageBuilder: (_, state) => _page(
                      state,
                      CostProbe(
                        label: 'page.preview',
                        child: FilePreviewScreen(
                          args: previewArgsOf(state.extra)!,
                        ),
                      ),
                    ),
                  ),
                  GoRoute(
                    path: 'trash',
                    parentNavigatorKey: rootKey,
                    builder: (_, _) => const TrashScreen(),
                  ),
                ],
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: Routes.dashboard,
                builder: (_, _) => const CostProbe(
                  label: 'tab.dashboard',
                  child: DepProbe(label: 'dash', child: DashboardScreen()),
                ),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: Routes.more,
                builder: (_, _) => const CostProbe(
                  label: 'tab.more',
                  child: DepProbe(label: 'more', child: MoreScreen()),
                ),
                routes: [
                  for (final page in MorePage.values)
                    GoRoute(
                      path: page.segment,
                      parentNavigatorKey: rootKey,
                      // H5a-6: opened from its More tile, the page grows
                      // out of it (a [DelvePage]); from anywhere else it
                      // opens as any page
                      pageBuilder: (_, state) => _page(
                        state,
                        // H5-0d: the lab's probes (a More page)
                        CostProbe(
                          label: 'more.${page.segment}',
                          child: switch (page) {
                            MorePage.settings => const SettingsScreen(),
                            MorePage.archived => const ArchivedChatsScreen(),
                            MorePage.system => const SystemScreen(),
                            MorePage.machine => const MachineScreen(),
                            MorePage.timeline => const TimelineScreen(),
                            MorePage.actions => const ActionsScreen(),
                            MorePage.schedules => const SchedulesScreen(),
                            MorePage.observability =>
                              const ObservabilityScreen(),
                            MorePage.watches => const WatchesScreen(),
                            MorePage.news => NewsScreen(
                              weekly:
                                  state.uri.queryParameters['view'] == 'weekly',
                            ),
                            MorePage.clipboard => const ClipboardScreen(),
                            MorePage.mirroring => const MirrorScreen(),
                            MorePage.about => const PersonaScreen(),
                            MorePage.notes => const NotesScreen(),
                          },
                        ),
                      ),
                      routes: [
                        if (page == MorePage.settings) ...[
                          GoRoute(
                            path: 'log',
                            parentNavigatorKey: rootKey,
                            builder: (_, _) => const ConnectionLogScreen(),
                          ),
                          GoRoute(
                            path: 'terminal',
                            parentNavigatorKey: rootKey,
                            builder: (_, _) => const TerminalSettingsScreen(),
                          ),
                          GoRoute(
                            path: 'general',
                            parentNavigatorKey: rootKey,
                            builder: (_, _) => const GeneralSettingsScreen(),
                          ),
                          GoRoute(
                            path: 'assistant',
                            parentNavigatorKey: rootKey,
                            builder: (_, _) => const AssistantSettingsScreen(),
                          ),
                          GoRoute(
                            path: 'haptics',
                            parentNavigatorKey: rootKey,
                            builder: (_, _) => const HapticsScreen(),
                          ),
                        ],
                        if (page == MorePage.news) ...[
                          GoRoute(
                            path: 'story/:id',
                            parentNavigatorKey: rootKey,
                            builder: (_, state) => NewsStoryScreen(
                              id: int.parse(state.pathParameters['id']!),
                            ),
                          ),
                          GoRoute(
                            path: 'settings',
                            parentNavigatorKey: rootKey,
                            builder: (_, _) => const NewsSettingsScreen(),
                          ),
                          GoRoute(
                            path: 'feed/:id',
                            parentNavigatorKey: rootKey,
                            builder: (_, state) =>
                                NewsFeedScreen(id: state.pathParameters['id']!),
                          ),
                        ],
                        if (page == MorePage.notes) ...[
                          // J4a: a new note grows out of the button, a note
                          // out of its card (a [DelvePage])
                          GoRoute(
                            path: 'new',
                            parentNavigatorKey: rootKey,
                            pageBuilder: (_, state) => _page(
                              state,
                              NoteEditorScreen(
                                folderId: state.uri.queryParameters['folder'],
                              ),
                            ),
                          ),
                          // J4b: before ':id' – they are not notes
                          GoRoute(
                            path: 'folders',
                            parentNavigatorKey: rootKey,
                            builder: (_, _) => const NotesFoldersScreen(),
                          ),
                          GoRoute(
                            path: 'trash',
                            parentNavigatorKey: rootKey,
                            builder: (_, _) => const NotesTrashScreen(),
                          ),
                          GoRoute(
                            path: ':id',
                            parentNavigatorKey: rootKey,
                            pageBuilder: (_, state) => _page(
                              state,
                              NoteEditorScreen(
                                noteId: state.pathParameters['id'],
                              ),
                            ),
                          ),
                        ],
                        if (page == MorePage.watches)
                          GoRoute(
                            path: ':slug',
                            parentNavigatorKey: rootKey,
                            builder: (_, state) => WatchDetailScreen(
                              slug: state.pathParameters['slug']!,
                            ),
                          ),
                        if (page == MorePage.schedules) ...[
                          GoRoute(
                            path: 'new',
                            parentNavigatorKey: rootKey,
                            builder: (_, _) => const ScheduleEditorScreen(),
                          ),
                          GoRoute(
                            path: 'edit/:id',
                            parentNavigatorKey: rootKey,
                            builder: (_, state) => ScheduleEditorScreen(
                              scheduleId: state.pathParameters['id'],
                            ),
                          ),
                        ],
                      ],
                    ),
                ],
              ),
            ],
          ),
        ],
      ),
    ],
  );
}

/// A page as go_router makes one for a `builder` (name, arguments,
/// restoration id), as a [DelvePage]: opened from a [ContainerSource] (the
/// tap claimed for its location), it grows out of it (H5a-6; H5a-8: a
/// file's preview, a chat, a new chat; H5b-1: a General chat).
Page<void> _page(GoRouterState state, Widget child) => DelvePage<void>(
  key: state.pageKey,
  name: state.name ?? state.path,
  arguments: <String, String>{
    ...state.pathParameters,
    ...state.uri.queryParameters,
  },
  restorationId: state.pageKey.value,
  origin: ContainerOrigins.claim(state.pageKey, state.uri),
  child: child,
);

/// The phone layout's router (the bottom navigation), driven by the session
/// state.
final phoneRouterProvider = Provider<GoRouter>((ref) {
  final session = ValueNotifier<SessionState>(ref.read(sessionProvider));
  ref.listen(sessionProvider, (_, next) => session.value = next);
  final router = buildRouter(session: session);
  ref.onDispose(() {
    router.dispose();
    session.dispose();
  });
  return router;
});

/// The router of the layout in use: the phone's, or on a computer 720 dp and
/// wider the desktop's (L2). Both take the same [Routes]; the hosts
/// (notifications, shares, transfers) read this one when they navigate.
final routerProvider = Provider<GoRouter>(
  (ref) => ref.watch(desktopLayoutProvider)
      ? ref.watch(desktopRouterProvider)
      : ref.watch(phoneRouterProvider),
);
