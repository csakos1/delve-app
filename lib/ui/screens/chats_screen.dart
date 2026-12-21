import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/physics.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/chat_list.dart';
import '../../app/layout.dart';
import '../../app/platform.dart';
import '../../app/projects.dart';
import '../../app/providers.dart';
import '../../app/router.dart';
import '../../data/db/database.dart';
import '../../general/general_database.dart';
import '../../general/general_providers.dart';
import '../../haptics/haptics.dart';
import '../../haptics/probe.dart';
import '../../l10n/app_localizations.dart';
import '../../sync/connection_status.dart';
import '../../sync/sync_providers.dart';
import '../../theme/delve_theme.dart';
import '../desktop/desktop_row.dart';
import '../desktop/intake.dart';
import '../desktop/layers.dart';
import '../desktop/panes.dart' show KeyCap;
import '../format.dart';
import '../general/general_format.dart';
import '../general/general_widgets.dart';
import '../shell/app_shell.dart' show kChatsBranch;
import '../shell/nav_bar.dart';
import '../widgets/chat_row.dart';
import '../widgets/chats_header.dart';
import '../widgets/connection_ui.dart';
import '../widgets/delve_refresh.dart';
import '../widgets/page_scaffolds.dart';
import '../widgets/projects_sheets.dart';
import '../widgets/projects_ui.dart';
import '../widgets/skeleton.dart';
import '../widgets/status_ui.dart';
import '../widgets/swipe_reveal.dart';

/// 02 Chats: the conversation list (02a), swipe to archive (02b), empty
/// (02c), reconnecting banner (02d) and the first-load skeleton (20a). On
/// the phone the header is H2 (round 13e): the kind switch Agent · General
/// (no “All”) and the Archived button – the archive is a mode of this list
/// (its strip, a swipe to the right restores; Back or a tap on the open
/// Chats tab ends it). Its rows are R6 · Live first (round 14): the chats
/// that need an approval, run or wait as cards under Now, the rest as quiet
/// rows under Recent, each with its context level. The switch's third
/// segment, Projects (round 20, C1), shows the projects in place of the
/// chats ([ProjectsBody]); the bar's button then makes a project.
///
/// In the desktop layout it is the Chats list column (L2a): the open chat's
/// row is selected, New chat is a header button (no FAB), Approvals has its
/// own rail item, and Archived is the foot row – a filter of the list
/// (L2b2), with Unarchive (and Delete for General) on hover. J / K / ↓ / ↑
/// open the next / previous chat, E archives the open one, Ctrl+Z undoes.
class ChatsScreen extends ConsumerStatefulWidget {
  const ChatsScreen({super.key, this.selected});

  /// The desktop's open chat: `c:<id>`, `g:<id>` or `new` (null: none).
  final String? selected;

  @override
  ConsumerState<ChatsScreen> createState() => _ChatsScreenState();
}

class _ChatsScreenState extends ConsumerState<ChatsScreen> {
  final _search = TextEditingController();
  bool _searching = false;

  /// The list shows the archived chats: the desktop's foot row (L2b2), the
  /// phone's Archived button (H2). Not remembered: Back and a tap on the
  /// open Chats tab end it on the phone.
  bool _archived = false;

  /// The desktop's last archive, for Ctrl+Z: `c:<id>` or `g:<id>`.
  String? _undo;

  /// The rows as shown (`c:<id>` / `g:<id>`), for J / K.
  List<String> _rows = const [];

  /// R6 (the phone): what was under Now and every chat shown at the last
  /// build; a chat that changed side since leaves its old place shrinking
  /// ([_leavingNow], [_leavingRecent]) while it grows in at the new one
  /// ([_arriving]) – Ákos, 12-05: at once, with a short motion.
  bool _sectionsShown = false;
  Set<String> _wasNow = const {};
  Map<String, _Entry> _lastEntries = const {};
  final Map<String, _Entry> _leavingNow = {};
  final Map<String, _Entry> _leavingRecent = {};
  final Set<String> _arriving = {};
  Timer? _sectionMove;

  /// H2a: the rows that settle where they land (out of Now into Recent, or
  /// back by Undo), and what each says as it does.
  final Set<String> _settling = {};
  final Map<String, _Feel> _feel = {};

  /// Undo was tapped: these rows (`c:<id>` / `g:<id>`) settle back in
  /// their place with a snap (when the server has them back).
  final Map<String, DateTime> _returning = {};

  /// The phone's one open swipe (`c:<id>` / `g:<id>`); a scroll closes it.
  final _openSwipe = ValueNotifier<String?>(null);

  late final ListCommandSlot _keys;
  late final ListCommands _commands = ListCommands(
    next: () => _step(1),
    previous: () => _step(-1),
    archive: _archiveOpen,
    undo: _undoArchive,
  );

  @override
  void initState() {
    super.initState();
    _keys = ref.read(listCommandSlotProvider);
  }

  @override
  void dispose() {
    _sectionMove?.cancel();
    _openSwipe.dispose();
    _keys.unregister(this);
    _search.dispose();
    super.dispose();
  }

  /// R6: where a chat stands under Now – an approval first, then running,
  /// then waiting in the queue; null: not live (General never is).
  static int? _liveRank(_Entry e) {
    final item = e.agent;
    if (item == null) return null;
    if (item.approvalCommand != null) return 0;
    if (item.activeRuns > 0) return 1;
    if (item.queuedRuns > 0) return 2;
    return null;
  }

  static int _byLive(_Entry a, _Entry b) {
    final rank = _liveRank(a)!.compareTo(_liveRank(b)!);
    return rank != 0 ? rank : b.at.compareTo(a.at);
  }

  void _forgetSections() {
    _sectionMove?.cancel();
    _sectionsShown = false;
    _wasNow = const {};
    _lastEntries = const {};
    _leavingNow.clear();
    _leavingRecent.clear();
    _arriving.clear();
    _settling.clear();
    _feel.clear();
  }

  /// How long a row's word waits for its landing, an Undo for its row.
  static const Duration _feelWait = Duration(seconds: 2);
  static const Duration _returnWait = Duration(seconds: 10);

  /// A run ended without going through: no confirm.
  static const Set<String> _unhappyRuns = {'failed', 'stopped', 'cancelled'};

  /// [entry] left Now: if this phone sent to it and the list is in sight,
  /// its row confirms as it settles – when the run went through (H2a; the
  /// list's own row says how the last run ended).
  void _runEnded(_Entry entry, {required bool visible}) {
    final item = entry.agent;
    if (item == null) return;
    final mine = ref.read(sentHereProvider).take(item.conversation.id);
    final status = item.lastRunStatus;
    if (!mine || !visible || status == null || _unhappyRuns.contains(status)) {
      return;
    }
    _feel[entry.id] = (
      recipe: HapticRecipe.confirm,
      strength: 0.5,
      at: DateTime.now(),
    );
  }

  /// [id]'s row has settled: what it has to say, if the list is in sight.
  void _landed(String id) {
    final feel = _feel.remove(id);
    if (feel != null) _say(feel);
  }

  void _say(_Feel feel) {
    if (!mounted) return;
    if (DateTime.now().difference(feel.at) > _feelWait) return;
    final life = WidgetsBinding.instance.lifecycleState;
    if (life != null && life != AppLifecycleState.resumed) return;
    if (!TickerMode.getValuesNotifier(context).value.enabled) return;
    context.haptic(feel.recipe, strength: feel.strength);
  }

  /// R6 · Live first (round 14, Ákos 12-05), the phone's list: the chats
  /// that need an approval, run or wait as cards under “Now · N”
  /// (approval, running, queued; newest first in each), the rest as quiet
  /// rows under “Recent”; nothing live – no heads. A chat that changes
  /// side moves at once, with the short motion of [_SectionMotion]. In the
  /// archive and in search ([sectioned] false): quiet rows only.
  List<_Slot> _sections(List<_Entry> shown, {required bool sectioned}) {
    if (!sectioned) {
      _forgetSections();
      return [for (final e in shown) _Slot.entry(e)];
    }
    final now = [
      for (final e in shown)
        if (_liveRank(e) != null) e,
    ]..sort(_byLive);
    final nowIds = {for (final e in now) e.id};
    final byId = {for (final e in shown) e.id: e};
    // the list in sight (its tab on top, nothing pushed over it) – read,
    // not depended on (H5a-4): a page pushed over the list or popped off it
    // does not rebuild it
    final visible = TickerMode.getValuesNotifier(context).value.enabled;
    if (_sectionsShown) {
      var moved = false;
      // out of Now, still in the list: the card shrinks, the row grows in
      // and settles (H2a)
      for (final id in _wasNow.difference(nowIds)) {
        final was = _lastEntries[id];
        if (was != null && byId.containsKey(id)) {
          _leavingNow[id] = was;
          _arriving.add(id);
          _settling.add(id);
          _runEnded(byId[id]!, visible: visible);
          moved = true;
        }
      }
      // back by Undo: it grows in where it lands and settles with a snap
      final at = DateTime.now();
      _returning.removeWhere((_, asked) => at.difference(asked) > _returnWait);
      for (final id in byId.keys) {
        if (!_lastEntries.containsKey(id) && _returning.remove(id) != null) {
          _arriving.add(id);
          _settling.add(id);
          if (visible) {
            _feel[id] = (recipe: HapticRecipe.snap, strength: 0.5, at: at);
          }
          moved = true;
        }
      }
      // into Now from the list: the row shrinks, the card grows in
      for (final id in nowIds.difference(_wasNow)) {
        final was = _lastEntries[id];
        if (was != null) {
          _leavingRecent[id] = was;
          _arriving.add(id);
          moved = true;
        }
      }
      if (moved) {
        _sectionMove?.cancel();
        _sectionMove = Timer(_SectionMotion.duration, () {
          if (!mounted) return;
          setState(() {
            _leavingNow.clear();
            _leavingRecent.clear();
            _arriving.clear();
            _settling.clear();
          });
        });
      }
    }
    // a chat back on its side before the motion ended has no shadow there
    _leavingNow.removeWhere((id, _) => nowIds.contains(id));
    _leavingRecent.removeWhere((id, _) => !nowIds.contains(id));
    _sectionsShown = true;
    _wasNow = nowIds;
    _lastEntries = byId;

    final nowSide = [...now, ..._leavingNow.values]..sort(_byLive);
    final recentSide = [
      for (final e in shown)
        if (!nowIds.contains(e.id)) e,
      ..._leavingRecent.values,
    ]..sort((a, b) => b.at.compareTo(a.at));
    _SectionMove motion(_Entry e, Map<String, _Entry> leaving) =>
        leaving[e.id] == e
        ? _SectionMove.leave
        : _arriving.contains(e.id)
        ? _SectionMove.arrive
        : _SectionMove.none;
    bool settles(_Entry e, Map<String, _Entry> leaving) =>
        motion(e, leaving) == _SectionMove.arrive && _settling.contains(e.id);
    return [
      if (nowSide.isNotEmpty) ...[
        _Slot.head(_SectionHead.now, count: nowSide.length),
        for (final e in nowSide)
          _Slot.entry(
            e,
            card: true,
            move: motion(e, _leavingNow),
            settle: settles(e, _leavingNow),
          ),
        const _Slot.head(_SectionHead.recent),
      ],
      for (final e in recentSide)
        _Slot.entry(
          e,
          move: motion(e, _leavingRecent),
          settle: settles(e, _leavingRecent),
        ),
    ];
  }

  bool get _inArchive => _archived;

  /// The chat a row key opens.
  static String _routeOf(String row) => row.startsWith('g:')
      ? Routes.generalChat(row.substring(2))
      : Routes.chat(row.substring(2));

  /// J / K: the next / previous row opens.
  void _step(int by) {
    if (_rows.isEmpty) return;
    final at = _rows.indexOf(widget.selected ?? '');
    final next = at < 0
        ? (by > 0 ? 0 : _rows.length - 1)
        : (at + by).clamp(0, _rows.length - 1);
    if (next != at) context.go(_routeOf(_rows[next]));
  }

  /// Where to go once [gone] has left the list (taken before it leaves):
  /// the row that takes its place, or the empty content.
  String _routeAfter(String gone) {
    final at = _rows.indexOf(gone);
    final rest = [..._rows]..remove(gone);
    if (rest.isEmpty || at < 0) return Routes.chats;
    return _routeOf(rest[at.clamp(0, rest.length - 1)]);
  }

  /// E: the open chat is archived.
  void _archiveOpen() {
    final open = widget.selected;
    if (_inArchive || open == null || !_rows.contains(open)) return;
    if (open.startsWith('g:')) {
      unawaited(_archiveGeneral(open.substring(2)));
    } else {
      unawaited(_archive(open.substring(2)));
    }
  }

  /// Ctrl+Z: the last archive is undone.
  void _undoArchive() {
    final row = _undo;
    if (row == null) return;
    _undo = null;
    final id = row.substring(2);
    if (row.startsWith('g:')) {
      unawaited(
        ref.read(generalChatServiceProvider).archive(id, archived: false),
      );
    } else {
      unawaited(_restore(ref.read(chatListPagerProvider(false).notifier), id));
    }
  }

  /// The foot row: the archive in the list, or back.
  void _toggleArchived() {
    setState(() => _archived = !_archived);
    if (_archived) unawaited(_refresh());
  }

  void _toggleSearch() => setState(() {
    _searching = !_searching;
    if (!_searching) _search.clear();
  });

  /// [returning]: the row (`c:<id>` / `g:<id>`) Undo puts back.
  void _snack(String text, {SnackBarAction? action, String? returning}) {
    // H1a: Undo puts the row back – a soft snap as it does; on the phone's
    // list (H2a) when the row has settled back in its place
    final undo = action == null
        ? null
        : SnackBarAction(
            label: action.label,
            onPressed: () {
              if (mounted) {
                if (returning != null &&
                    !DesktopLayout.of(context) &&
                    !_archived &&
                    _search.text.trim().isEmpty) {
                  _returning[returning] = DateTime.now();
                } else {
                  context.haptic(HapticRecipe.snap, strength: 0.5);
                }
              }
              action.onPressed();
            },
          );
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        action == null
            ? SnackBar(content: Text(text))
            // an action would keep the bar up until tapped: Undo goes by
            // itself too
            : SnackBar(
                content: Text(text),
                action: undo,
                persist: false,
                duration: DelveTokens.undoSnack,
              ),
      );
  }

  /// False when it failed (the pull says so too).
  Future<bool> _refresh() async {
    final l = AppLocalizations.of(context);
    try {
      await ref.read(chatListPagerProvider(_inArchive).notifier).refresh();
    } on Exception catch (e) {
      if (mounted) _snack(l.chatsRefreshFailed(apiErrorText(l, e)));
      return false;
    }
    return true;
  }

  Future<void> _loadMore() async {
    final l = AppLocalizations.of(context);
    try {
      await ref.read(chatListPagerProvider(_inArchive).notifier).loadMore();
    } on Exception catch (e) {
      if (mounted) _snack(l.chatsRefreshFailed(apiErrorText(l, e)));
    }
  }

  /// Archives first and lets the row go only when the server agreed.
  Future<bool> _archive(String id) async {
    final l = AppLocalizations.of(context);
    final pager = ref.read(chatListPagerProvider(false).notifier);
    final after = _routeAfter('c:$id');
    try {
      await pager.setArchived(id, archived: true);
    } on Exception catch (e) {
      if (mounted) _snack(l.chatsArchiveFailed(apiErrorText(l, e)));
      return false;
    }
    _archivedOnDesktop('c:$id', after);
    if (mounted) {
      _snack(
        l.chatsArchived,
        action: SnackBarAction(
          label: l.chatsUndo,
          onPressed: () => unawaited(_restore(pager, id)),
        ),
        returning: 'c:$id',
      );
    }
    return true;
  }

  /// A General chat is archived on this phone: nothing to wait for.
  Future<bool> _archiveGeneral(String id) async {
    final l = AppLocalizations.of(context);
    final service = ref.read(generalChatServiceProvider);
    final after = _routeAfter('g:$id');
    await service.archive(id);
    _archivedOnDesktop('g:$id', after);
    if (mounted) {
      _snack(
        l.chatsArchived,
        action: SnackBarAction(
          label: l.chatsUndo,
          onPressed: () => unawaited(service.archive(id, archived: false)),
        ),
        returning: 'g:$id',
      );
    }
    return true;
  }

  /// The desktop: Ctrl+Z can undo [row]'s archive; the open chat makes way
  /// for [after].
  void _archivedOnDesktop(String row, String after) {
    if (!mounted || !DesktopLayout.of(context)) return;
    _undo = row;
    if (widget.selected == row) context.go(after);
  }

  /// The archive (phone): a swipe to the right restores; the row goes only
  /// when the server agreed.
  Future<bool> _restoreRow(String id) async {
    final l = AppLocalizations.of(context);
    final pager = ref.read(chatListPagerProvider(true).notifier);
    try {
      await pager.setArchived(id, archived: false);
    } on Exception catch (e) {
      if (mounted) _snack(l.archivedRestoreFailed(apiErrorText(l, e)));
      return false;
    }
    if (mounted) {
      _snack(
        l.archivedRestored,
        action: SnackBarAction(
          label: l.chatsUndo,
          onPressed: () => unawaited(_archiveAgain(pager, id)),
        ),
      );
    }
    return true;
  }

  /// The archive (phone): a General chat back (on this phone).
  Future<bool> _restoreGeneralRow(String id) async {
    await _unarchiveGeneral(id);
    return true;
  }

  /// The archive (desktop): an agent chat back to the list.
  Future<void> _unarchive(String id) async {
    final l = AppLocalizations.of(context);
    final pager = ref.read(chatListPagerProvider(true).notifier);
    try {
      await pager.setArchived(id, archived: false);
    } on Exception catch (e) {
      if (mounted) _snack(l.archivedRestoreFailed(apiErrorText(l, e)));
      return;
    }
    if (mounted) {
      _snack(
        l.archivedRestored,
        action: SnackBarAction(
          label: l.chatsUndo,
          onPressed: () => unawaited(_archiveAgain(pager, id)),
        ),
      );
    }
  }

  Future<void> _archiveAgain(ChatListPager pager, String id) async {
    final l = AppLocalizations.of(context);
    try {
      await pager.setArchived(id, archived: true);
    } on Exception catch (e) {
      if (mounted) _snack(l.chatsArchiveFailed(apiErrorText(l, e)));
    }
  }

  /// The archive (desktop): a General chat back to the list.
  Future<void> _unarchiveGeneral(String id) async {
    final l = AppLocalizations.of(context);
    final service = ref.read(generalChatServiceProvider);
    await service.archive(id, archived: false);
    if (mounted) {
      _snack(
        l.archivedRestored,
        action: SnackBarAction(
          label: l.chatsUndo,
          onPressed: () => unawaited(service.archive(id)),
        ),
      );
    }
  }

  /// The archive (desktop): a General chat deleted, after the dialog.
  Future<void> _deleteGeneral(GeneralChatRow g) async {
    final l = AppLocalizations.of(context);
    final ok = await showDesktopConfirm(
      context,
      title: l.generalDeleteTitle,
      body: l.generalDeleteBody,
      action: l.generalMenuDelete,
      destructive: true,
    );
    if (!ok || !mounted) return;
    final after = _routeAfter('g:${g.id}');
    await ref.read(generalChatServiceProvider).deleteChat(g.id);
    if (!mounted) return;
    if (widget.selected == 'g:${g.id}') context.go(after);
    _snack(l.generalDeleted);
  }

  void _setFilter(ChatsFilter f) => unawaited(
    ref
        .read(generalDatabaseProvider)
        .setMeta(GeneralMetaKeys.chatsFilter, f.name),
  );

  Future<void> _restore(ChatListPager pager, String id) async {
    final l = AppLocalizations.of(context);
    try {
      await pager.setArchived(id, archived: false);
    } on Exception catch (e) {
      if (mounted) _snack(l.chatsArchiveFailed(apiErrorText(l, e)));
    }
  }

  /// The bar's + with Projects on: a new project, which is then in sight.
  Future<void> _newProject() async {
    if (!mounted) return;
    final made = await showNewProject(context);
    if (made != null && mounted && _archived) {
      setState(() => _archived = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final cs = context.colors;
    final desktop = DesktopLayout.of(context);
    if (desktop) {
      // Ctrl+F (L2b): the search field opens
      ref.listen(desktopFindProvider, (_, _) {
        if (!_searching) _toggleSearch();
      });
    }
    final archive = _archived;
    if (desktop) _keys.register(this, _commands);
    if (!desktop) {
      // a tap on the open Chats tab leaves the archive
      ref.listen(navReselectProvider, (_, next) {
        if (next.branch == kChatsBranch && _archived) {
          setState(() => _archived = false);
        }
      });
    }
    final items = ref.watch(chatListProvider(archive)).value;
    final status =
        ref.watch(connectionStatusProvider).value ?? ConnectionStatus.initial;
    final neverLoaded = ref.watch(
      syncStateProvider.select((s) => s.value?.lastSeq == null),
    );
    final paging = ref.watch(chatListPagerProvider(archive));
    final pending = ref.watch(answerableApprovalCountProvider).value ?? 0;
    // General (24): its chats live on this phone; the filter chips show
    // once a key is saved
    final hasKey = ref.watch(generalKeyProvider).value != null;
    // Projects (PR2a): the phone's third segment, with or without a key
    final hasProjects = !desktop && ref.watch(projectsSupportedProvider);
    final filter = chatsFilterShown(
      chatsFilterOf(
        ref.watch(generalMetaProvider(GeneralMetaKeys.chatsFilter)).value,
      ),
      general: hasKey,
      projects: hasProjects,
    );
    final projectsOn = filter == ChatsFilter.projects;
    final projectsView = projectsOn ? ref.watch(projectsProvider) : null;
    final projects = projectsView?.list(archived: archive);
    // nothing archived at all (known once the archive was fetched): the
    // phone's Archived button stays in place, disabled
    final archivePaging = ref.watch(chatListPagerProvider(true));
    final nothingArchived =
        !archive &&
        (projectsOn
            ? projectsView?.archived?.isEmpty ?? false
            : archivePaging.fetched &&
                  !archivePaging.loading &&
                  (ref.watch(chatListProvider(true)).value?.isEmpty ?? false) &&
                  (ref.watch(generalChatsProvider(true)).value?.isEmpty ??
                      true));
    final general =
        ref.watch(generalChatsProvider(archive)).value ??
        const <GeneralChatRow>[];
    final models = {
      for (final m
          in ref.watch(generalModelsProvider).value ?? const <OrModelRow>[])
        m.id: m,
    };

    final connecting = switch (status.phase) {
      ConnectionPhase.connecting || ConnectionPhase.awaitingHello => true,
      ConnectionPhase.live => status.resyncing,
      _ => false,
    };
    final agentItems = filter == ChatsFilter.general || projectsOn
        ? const <ChatListItem>[]
        : items ?? const <ChatListItem>[];
    final generalItems = filter == ChatsFilter.agent || projectsOn
        ? const <GeneralChatRow>[]
        : general;
    final agentMore =
        !paging.exhausted && agentItems.length >= ChatListPager.pageSize;
    final skeleton =
        !archive &&
        !projectsOn &&
        filter != ChatsFilter.general &&
        generalItems.isEmpty &&
        (items == null || (items.isEmpty && neverLoaded && connecting));
    final empty = projectsOn
        ? projects?.isEmpty ?? true
        : !skeleton && agentItems.isEmpty && generalItems.isEmpty;
    final retrying =
        status.phase == ConnectionPhase.backoff ||
        ((status.phase == ConnectionPhase.connecting ||
                status.phase == ConnectionPhase.awaitingHello) &&
            status.attempt > 0);

    final query = _search.text.trim().toLowerCase();
    // while older agent pages are still to come, General chats older than
    // the oldest loaded agent chat wait for them (the list stays in order)
    final floor = agentMore && agentItems.isNotEmpty
        ? agentItems
              .map((i) => i.conversation.updatedAt)
              .reduce((a, b) => a.isBefore(b) ? a : b)
        : null;
    final shown = <_Entry>[
      for (final item in agentItems)
        if (query.isEmpty || _matches(item, query)) _Entry.agent(item),
      for (final g in generalItems)
        if ((floor == null || !g.updatedAt.isBefore(floor)) &&
            (query.isEmpty || _matchesGeneral(g, query)))
          _Entry.general(g),
    ]..sort((a, b) => b.at.compareTo(a.at));
    _rows = [
      for (final e in shown)
        if (e.general case final g?)
          'g:${g.id}'
        else
          'c:${e.agent!.conversation.id}',
    ];
    // the desktop's new chat: a draft row on top (27W-2h)
    final draft = desktop && !archive && widget.selected == 'new';

    final Widget body;
    if (projectsOn) {
      // the chats are out of sight: none of them moves when they are back
      _forgetSections();
      body = ProjectsBody(archived: archive, query: _search.text);
    } else if (skeleton) {
      body = const _SkeletonList();
    } else if (archive && items == null) {
      // the archive's first page is on its way
      body = const SizedBox.shrink();
    } else if (desktop && empty && !draft) {
      // the desktop's compact empty states (27W-2b)
      body = archive
          ? _DesktopEmpty(
              icon: DelveIcons.archive,
              title: l.desktopArchivedEmpty,
            )
          : filter == ChatsFilter.general
          ? _DesktopEmpty(icon: DelveIcons.cloud, title: l.chatsGeneralEmpty)
          : _DesktopEmpty(
              icon: DelveIcons.forum,
              title: l.chatsEmptyTitle,
              newChat: true,
            );
    } else if (desktop && shown.isEmpty && !draft) {
      body = _DesktopEmpty(
        icon: DelveIcons.search,
        title: l.chatsNoMatch(_search.text.trim()),
      );
    } else if (archive && empty) {
      body = ChatsArchiveEmpty(kind: filter);
    } else if (empty && filter == ChatsFilter.general) {
      body = Center(
        child: Text(
          l.chatsGeneralEmpty,
          key: const Key('chats.generalEmpty'),
          style: context.text.bodyMedium!.copyWith(
            color: context.colors.onSurfaceVariant,
          ),
        ),
      );
    } else if (empty) {
      body = _EmptyState(onNewChat: () => context.open(Routes.newChat));
    } else if (shown.isEmpty) {
      body = Center(
        child: Padding(
          padding: const EdgeInsets.all(DelveTokens.space6),
          child: Text(
            l.chatsNoMatch(_search.text.trim()),
            textAlign: TextAlign.center,
            style: context.text.bodyMedium!.copyWith(
              color: context.colors.onSurfaceVariant,
            ),
          ),
        ),
      );
    } else {
      final more = query.isEmpty && agentMore;
      final lead = draft ? 1 : 0;
      final slots = desktop
          ? [for (final e in shown) _Slot.entry(e)]
          : _sections(shown, sectioned: !archive && query.isEmpty);
      // the phone: a row keeps its state when the list shifts under it (a
      // ghost above it goes) – its settling lands, an open swipe stays open
      final keyed = <Key, int>{
        if (!desktop)
          for (final (i, slot) in slots.indexed)
            if (slot.entry != null) _Slot.motionKey(slot): lead + i,
      };
      body = DelveRefresh(
        onRefresh: _refresh,
        items: () => _rows,
        // a scroll closes an open swipe
        child: NotificationListener<ScrollStartNotification>(
          onNotification: (n) {
            if (n.dragDetails != null) _openSwipe.value = null;
            return false;
          },
          child: ListView.builder(
            key: const Key('chats.list'),
            physics: const AlwaysScrollableScrollPhysics(),
            // clear of the floating bar (none on the desktop)
            padding: EdgeInsets.only(
              bottom: desktop
                  ? DelveTokens.space2
                  : MediaQuery.paddingOf(context).bottom,
            ),
            itemCount: lead + slots.length + (more ? 1 : 0),
            findChildIndexCallback: desktop ? null : (key) => keyed[key],
            itemBuilder: (context, index) {
              if (draft && index == 0) return const _DraftRow();
              final i = index - lead;
              if (i == slots.length) {
                return LoadMoreFooter(
                  loading: paging.loading,
                  onVisible: _loadMore,
                );
              }
              final slot = slots[i];
              final head = slot.head;
              if (head != null) {
                return _SectionHeadRow(head: head, count: slot.count);
              }
              final entry = slot.entry!;
              final tile = _entryTile(
                entry,
                archive: archive,
                desktop: desktop,
                card: slot.card,
                ghost: slot.move == _SectionMove.leave,
                models: models,
              );
              if (desktop) return tile;
              return _SectionMotion(
                key: _Slot.motionKey(slot),
                move: slot.move,
                settle: slot.settle,
                onLanded: () => _landed(entry.id),
                // H5-0d: the lab's probe (a row of the list)
                child: CostProbe(label: 'chats.row', child: tile),
              );
            },
          ),
        ),
      );
    }

    // the bar's New chat gives way only to the empty page's own button (02c);
    // it stays with General on and none of them, and in the archive; with
    // Projects on it is New project
    final ownNewChat =
        empty && !archive && !projectsOn && filter != ChatsFilter.general;
    if (!desktop) _offerAction(newChat: !ownNewChat, projects: projectsOn);
    final phoneSearch = _searching && !desktop;
    final page = Scaffold(
      backgroundColor: desktop ? cs.surfaceContainerLow : null,
      body: TopLevelPage(
        // the phone's title stays “Chats” in the archive (the strip says it)
        title: archive && desktop ? l.moreArchived : l.navChats,
        large: true,
        background: desktop ? cs.surfaceContainerLow : null,
        // search open (H2): the title row is the field, Approvals beside it
        heading: phoneSearch
            ? ChatsSearchField(
                controller: _search,
                onChanged: () => setState(() {}),
                onClose: _toggleSearch,
                hint: projectsOn ? l.projectsSearchHint : null,
              )
            : null,
        actions: [
          if (!phoneSearch)
            IconButton(
              key: const Key('chats.search'),
              tooltip: _searching
                  ? l.chatsSearchClose
                  : projectsOn
                  ? l.projectsSearch
                  : l.chatsSearch,
              onPressed: (empty && !desktop) || skeleton ? null : _toggleSearch,
              icon: SymbolIcon(
                _searching ? DelveIcons.close : DelveIcons.search,
              ),
            ),
          if (desktop)
            IconButton(
              key: const Key('chats.new'),
              tooltip: l.newChat,
              onPressed: () => context.open(Routes.newChat),
              icon: const SymbolIcon(DelveIcons.edit),
            )
          else
            _ApprovalsButton(pending: pending),
        ],
        // the progress line, the search field, the chips and the banner stay
        // put: in the header, the list's fade under them
        below: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (skeleton ||
                (projectsOn &&
                    !(projectsView?.asked(archived: archive) ?? false)) ||
                (status.resyncing && !retrying))
              const LinearProgressIndicator(key: Key('chats.progress'))
            else
              const SizedBox(height: 2),
            if (_searching && desktop)
              _DesktopSearchField(
                controller: _search,
                onChanged: () => setState(() {}),
                onClose: _toggleSearch,
                touch:
                    ref.watch(platformCapsProvider).kind == DeviceKind.tablet,
              ),
            if (desktop && hasKey)
              ChatsFilterChips(value: filter, onChanged: _setFilter),
            // H2: the kind switch (with a General key or projects) and the
            // Archived button; in the archive its strip
            if (!desktop)
              ChatsControlRow(
                kind: hasKey || hasProjects
                    ? ChatsKindSwitch(
                        value: filter,
                        onChanged: _setFilter,
                        general: hasKey,
                        projects: hasProjects,
                      )
                    : null,
                archived: ChatsArchivedButton(
                  key: const Key('chats.archive.toggle'),
                  on: archive,
                  onPressed: nothingArchived ? null : _toggleArchived,
                ),
              ),
            if (!desktop && archive)
              ChatsArchivedStrip(
                count: projectsOn
                    ? projects?.length ?? 0
                    : agentItems.length + generalItems.length,
                projects: projectsOn,
              ),
            if (retrying && filter != ChatsFilter.general)
              _RetryBanner(status: status, generalWorks: hasKey),
          ],
        ),
        child: desktop
            ? Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Expanded(child: body),
                  _ArchivedRow(selected: archive, onTap: _toggleArchived),
                ],
              )
            : body,
      ),
    );
    if (desktop) return page;
    // Back leaves the archive first
    return PopScope(
      canPop: !_archived,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && _archived) setState(() => _archived = false);
      },
      child: page,
    );
  }

  /// One chat with its swipe: archive to the left, restore to the right in
  /// the archive. The phone ([SwipeReveal], Ákos 12-05): the swipe only
  /// opens the action – a tap on it or a second swipe does it. A mouse
  /// (the desktop) uses the hover action instead. R6: a card under Now
  /// ([card], its action in the card's shape); a [ghost] (leaving its side)
  /// cannot be swiped.
  Widget _entryTile(
    _Entry entry, {
    required bool archive,
    required bool desktop,
    required bool card,
    required bool ghost,
    required Map<String, OrModelRow> models,
  }) {
    final l = AppLocalizations.of(context);
    Widget swipe(String key, Future<bool> Function() action, Widget child) {
      if (desktop) {
        return Dismissible(
          key: ValueKey(key),
          direction: DismissDirection.none,
          confirmDismiss: (_) => action(),
          child: child,
        );
      }
      return SwipeReveal(
        key: ValueKey(key),
        id: key,
        open: _openSwipe,
        start: archive,
        icon: archive ? DelveIcons.unarchive : DelveIcons.archive,
        label: archive ? l.archivedRestore : l.chatsArchive,
        radius: card ? ChatTile.cardRadius : 0,
        enabled: !ghost,
        onAction: action,
        child: child,
      );
    }

    final g = entry.general;
    if (g != null) {
      return swipe(
        'general.${g.id}',
        () => archive ? _restoreGeneralRow(g.id) : _archiveGeneral(g.id),
        GeneralListRow(
          chat: g,
          modelName: modelShortName(g.modelId, models[g.modelId]),
          selected: widget.selected == 'g:${g.id}',
          onArchive: desktop && !archive
              ? () => unawaited(_archiveGeneral(g.id))
              : null,
          onUnarchive: archive
              ? () => unawaited(_unarchiveGeneral(g.id))
              : null,
          onDelete: archive ? () => unawaited(_deleteGeneral(g)) : null,
          // H5b-1: as an agent chat's row
          source: true,
          onTap: () =>
              context.open(Routes.generalChat(g.id), from: generalSource(g.id)),
        ),
      );
    }
    final item = entry.agent!;
    final id = item.conversation.id;
    final row = swipe(
      'chat.$id',
      () => archive ? _restoreRow(id) : _archive(id),
      ChatRow(
        item: item,
        archived: archive,
        card: card,
        // H5a-8, H5b-1: a Now card and a quiet row (Recent, search, the
        // archive) open their chat as a container – not a card leaving Now
        // (the row it became is the source)
        source: !ghost,
        selected: widget.selected == 'c:$id',
        onArchive: desktop && !archive ? () => unawaited(_archive(id)) : null,
        onUnarchive: archive ? () => unawaited(_unarchive(id)) : null,
        onTap: () => context.open(Routes.chat(id), from: chatSource(id)),
      ),
    );
    if (!card) return row;
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        ChatTile.cardMargin,
        0,
        ChatTile.cardMargin,
        ChatTile.cardGap,
      ),
      child: row,
    );
  }

  /// The bar's button: New chat ([newChat]: not while the page shows its
  /// own, 02c), or New project while the [projects] are listed.
  void _offerAction({required bool newChat, required bool projects}) {
    final actions = ref.read(navActionsProvider);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      actions
        ..offerNewProject(projects ? _newProject : null)
        ..set(kChatsBranch, on: newChat);
    });
  }

  static bool _matchesGeneral(GeneralChatRow g, String query) => [
    g.title,
    g.preview,
  ].any((s) => s != null && s.toLowerCase().contains(query));

  static bool _matches(ChatListItem item, String query) {
    final c = item.conversation;
    return [
      c.title,
      item.firstUserText,
      item.lastText,
      item.approvalCommand,
    ].any((s) => s != null && s.toLowerCase().contains(query));
  }
}

/// 02d: the socket keeps failing; "Details" opens the connection log.
class _RetryBanner extends StatelessWidget {
  const _RetryBanner({required this.status, this.generalWorks = false});

  final ConnectionStatus status;

  /// General chats do not need the desktop (24a): the banner says so.
  final bool generalWorks;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final view = ConnectionView.of(l, status);
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        DelveTokens.space4,
        DelveTokens.space2,
        DelveTokens.space4,
        DelveTokens.space2,
      ),
      child: StatusBanner(
        key: const Key('chats.banner'),
        kind: StatusKind.warn,
        icon: view.icon,
        text: generalWorks ? '${view.text} ${l.chatsGeneralWorks}' : view.text,
        actionLabel: l.chatsDetails,
        onAction: () => context.open(Routes.connectionLog),
      ),
    );
  }
}

/// The desktop list column's foot (L2a): Archived chats – a filter of the
/// list (L2b2), `surface-3` while it is on.
class _ArchivedRow extends StatelessWidget {
  const _ArchivedRow({required this.selected, required this.onTap});

  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final cs = context.colors;
    return Material(
      color: selected ? cs.surfaceContainerHigh : cs.surfaceContainerLow,
      child: InkWell(
        key: const Key('chats.archived'),
        onTap: onTap,
        child: Container(
          height: 36,
          padding: const EdgeInsets.symmetric(horizontal: DelveTokens.space4),
          decoration: BoxDecoration(
            border: Border(
              top: BorderSide(
                color: cs.outlineVariant,
                width: DelveTokens.hairline,
              ),
            ),
          ),
          child: Row(
            children: [
              SymbolIcon(
                DelveIcons.archive,
                size: DelveTokens.iconSm,
                color: cs.onSurfaceVariant,
              ),
              const SizedBox(width: DelveTokens.space2),
              Text(
                l.moreArchived,
                style: DelveDesktopText.control.copyWith(
                  color: cs.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// The desktop list column's empty states (27W-2b): no chats, a filter or
/// a search with nothing in it, the empty archive – an icon and a line,
/// New chat with its key where it helps.
class _DesktopEmpty extends StatelessWidget {
  const _DesktopEmpty({
    required this.icon,
    required this.title,
    this.newChat = false,
  });

  final IconData icon;
  final String title;
  final bool newChat;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    return Center(
      key: const Key('chats.desktopEmpty'),
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(DelveTokens.space6),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            SymbolIcon(icon, size: 30, color: context.delve.textDisabled),
            const SizedBox(height: 10),
            Text(
              title,
              textAlign: TextAlign.center,
              style: context.text.titleSmall,
            ),
            if (newChat) ...[
              const SizedBox(height: DelveTokens.space3),
              FilledButton.tonal(
                key: const Key('chats.emptyNew'),
                onPressed: () => context.open(Routes.newChat),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(l.newChat),
                    const SizedBox(width: DelveTokens.space2),
                    KeyCap(l.desktopKeyNewChat),
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// The desktop's new chat in the list (27W-2h): a selected draft row on top
/// until its first message makes it a chat.
class _DraftRow extends StatelessWidget {
  const _DraftRow();

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final cs = context.colors;
    return DesktopRowFrame(
      key: const Key('chats.row.draft'),
      selected: true,
      onTap: () {},
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            l.newChat,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: DelveDesktopText.rowTitle.copyWith(color: cs.onSurface),
          ),
          const SizedBox(height: 2),
          Text(
            l.desktopDraft,
            style: DelveDesktopText.rowSecondary.copyWith(
              color: context.delve.textMuted,
            ),
          ),
        ],
      ),
    );
  }
}

/// The desktop list's search (Ctrl+F): a 36 px field under the header; Esc
/// closes it.
class _DesktopSearchField extends StatefulWidget {
  const _DesktopSearchField({
    required this.controller,
    required this.onChanged,
    required this.onClose,
    this.touch = false,
  });

  final TextEditingController controller;
  final VoidCallback onChanged;
  final VoidCallback onClose;

  /// The iPad (I1c): a finger's field – 40 high, the text and the icon the
  /// phone's size; the mouse's stays as it was.
  final bool touch;

  @override
  State<_DesktopSearchField> createState() => _DesktopSearchFieldState();
}

class _DesktopSearchFieldState extends State<_DesktopSearchField> {
  final FocusNode _focus = FocusNode(debugLabel: 'chats.search');

  @override
  void initState() {
    super.initState();
    // the shell holds the focus: asked for, not autofocus
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _focus.requestFocus();
    });
  }

  @override
  void dispose() {
    _focus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final cs = context.colors;
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 6, 12, 6),
      child: CallbackShortcuts(
        bindings: {
          const SingleActivator(LogicalKeyboardKey.escape): widget.onClose,
        },
        child: SizedBox(
          height: widget.touch ? 40 : 36,
          child: TextField(
            key: const Key('chats.searchField'),
            controller: widget.controller,
            focusNode: _focus,
            textInputAction: TextInputAction.search,
            style: widget.touch
                ? context.text.bodyLarge
                : context.text.bodyMedium,
            onChanged: (_) => widget.onChanged(),
            // the iPad: the field fills its 40, the text in the middle (the
            // mouse's is its line high, whatever the density)
            expands: widget.touch,
            minLines: null,
            maxLines: widget.touch ? null : 1,
            keyboardType: TextInputType.text,
            textAlignVertical: widget.touch ? TextAlignVertical.center : null,
            decoration: InputDecoration(
              isDense: true,
              hintText: l.chatsSearchHint,
              contentPadding: const EdgeInsets.symmetric(horizontal: 10),
              prefixIcon: SymbolIcon(
                DelveIcons.search,
                size: widget.touch ? 20 : 16,
              ),
              prefixIconConstraints: BoxConstraints(
                minWidth: widget.touch ? 40 : 32,
              ),
              filled: true,
              fillColor: cs.surfaceContainer,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(DelveDesktop.buttonRadius),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// 02c.
class _EmptyState extends StatelessWidget {
  const _EmptyState({required this.onNewChat});

  final VoidCallback onNewChat;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(DelveTokens.space8),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            SymbolIcon(
              DelveIcons.forum,
              size: 40,
              color: context.delve.textMuted,
            ),
            const SizedBox(height: DelveTokens.space4),
            Text(
              l.chatsEmptyTitle,
              textAlign: TextAlign.center,
              style: context.text.titleLarge,
            ),
            const SizedBox(height: DelveTokens.space2),
            Text(
              l.chatsEmptyBody,
              textAlign: TextAlign.center,
              style: context.text.bodyMedium!.copyWith(
                color: context.colors.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: DelveTokens.space6),
            FilledButton.icon(
              key: const Key('chats.emptyNew'),
              onPressed: onNewChat,
              icon: const SymbolIcon(DelveIcons.edit, size: DelveTokens.iconMd),
              label: Text(l.newChat),
            ),
          ],
        ),
      ),
    );
  }
}

/// 20a: seven placeholder rows.
class _SkeletonList extends StatelessWidget {
  const _SkeletonList();

  static const _titles = <double>[230, 150, 205, 125, 215, 170, 140];
  static const _previews = <double>[340, 310, 280, 350, 255, 325, 270];

  @override
  Widget build(BuildContext context) {
    final cs = context.colors;
    return SkeletonPulse(
      child: ListView(
        key: const Key('chats.skeleton'),
        physics: const NeverScrollableScrollPhysics(),
        children: [
          for (var i = 0; i < _titles.length; i++)
            Container(
              margin: const EdgeInsets.only(left: DelveTokens.space4),
              padding: const EdgeInsets.fromLTRB(
                0,
                DelveTokens.space4,
                DelveTokens.space4,
                DelveTokens.space3,
              ),
              decoration: BoxDecoration(
                border: Border(
                  bottom: BorderSide(
                    color: cs.outlineVariant,
                    width: DelveTokens.hairline,
                  ),
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Align(
                          alignment: Alignment.centerLeft,
                          child: SkeletonBlock(width: _titles[i], height: 12),
                        ),
                      ),
                      const SizedBox(width: DelveTokens.space3),
                      const SkeletonBlock(width: 32, height: 10),
                    ],
                  ),
                  const SizedBox(height: DelveTokens.space3),
                  FractionallySizedBox(
                    widthFactor: _previews[i] / 416,
                    child: const SkeletonBlock(
                      width: double.infinity,
                      height: 10,
                      strong: false,
                    ),
                  ),
                  const SizedBox(height: DelveTokens.space3),
                  const SkeletonBlock(width: 96, height: 2, strong: false),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

/// The Approvals inbox (11) from the Chats header, with the waiting count.
class _ApprovalsButton extends StatelessWidget {
  const _ApprovalsButton({required this.pending});

  final int pending;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final icon = SymbolIcon(DelveIcons.approvals, filled: pending > 0);
    return IconButton(
      key: const Key('chats.approvals'),
      tooltip: pending > 0
          ? '${l.navApprovals}, ${l.approvalsBadge(pending)}'
          : l.navApprovals,
      onPressed: () => context.push(Routes.approvals),
      icon: pending > 0
          ? Badge(
              key: const Key('chats.approvals.badge'),
              label: Text('$pending'),
              backgroundColor: context.delve.warnFg,
              textColor: context.colors.onTertiary,
              textStyle: context.text.labelSmall,
              largeSize: DelveTokens.approvalsBadge,
              child: icon,
            )
          : icon,
    );
  }
}

/// One row of the Chats list: an agent conversation or a General chat.
class _Entry {
  _Entry.agent(ChatListItem this.agent)
    : general = null,
      at = agent.conversation.updatedAt;
  _Entry.general(GeneralChatRow this.general)
    : agent = null,
      at = general.updatedAt;

  final ChatListItem? agent;
  final GeneralChatRow? general;
  final DateTime at;

  /// `c:<id>` or `g:<id>`.
  String get id =>
      general != null ? 'g:${general!.id}' : 'c:${agent!.conversation.id}';
}

/// The heads of the phone's list (R6).
enum _SectionHead { now, recent }

/// How a chat that just changed side moves (R6).
enum _SectionMove { none, arrive, leave }

/// What a row says as it settles (H2a): a recipe, its strength, and when
/// it was asked for.
typedef _Feel = ({HapticRecipe recipe, double strength, DateTime at});

/// One item of the list: a head, or a chat – a card under Now or a row.
class _Slot {
  const _Slot.head(_SectionHead this.head, {this.count = 0})
    : entry = null,
      card = false,
      move = _SectionMove.none,
      settle = false;
  const _Slot.entry(
    _Entry this.entry, {
    this.card = false,
    this.move = _SectionMove.none,
    this.settle = false,
  }) : head = null,
       count = 0;

  final _SectionHead? head;
  final int count;
  final _Entry? entry;
  final bool card;
  final _SectionMove move;

  /// It settles as it arrives (H2a).
  final bool settle;

  /// A chat's key in the phone's list: its side, and whether it leaves.
  static Key motionKey(_Slot slot) => ValueKey(
    '${slot.card ? 'now' : 'recent'}'
    '${slot.move == _SectionMove.leave ? '-out' : ''}'
    ':${slot.entry!.id}',
  );
}

/// “Now · 3” (8 above, 6 below) and “Recent” (12 under the last card's
/// 8, 6 below): labelMedium `text-muted`, 16 from the edge, as the rows
/// (R6; the design had 18).
class _SectionHeadRow extends StatelessWidget {
  const _SectionHeadRow({required this.head, required this.count});

  final _SectionHead head;
  final int count;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final now = head == _SectionHead.now;
    return Padding(
      padding: EdgeInsets.fromLTRB(
        ChatTile.rowInset,
        now ? 8 : 12,
        ChatTile.rowInset,
        6,
      ),
      child: Text(
        now ? l.chatsSectionNow(count) : l.chatsSectionRecent,
        key: Key(now ? 'chats.now' : 'chats.recent'),
        style: context.text.labelMedium!.copyWith(
          color: context.delve.textMuted,
        ),
      ),
    );
  }
}

/// A chat changing side (R6): it grows in at its new place and shrinks
/// away from the old one, in [duration], easeInOutCubic; at once with
/// animations off. A leaving one takes no taps.
///
/// [settle] (H2a): as it grows in it also settles – from [sink] up to its
/// size on the gentle spring – and [onLanded] says when it has (at once
/// with animations off).
class _SectionMotion extends StatefulWidget {
  const _SectionMotion({
    super.key,
    required this.move,
    required this.child,
    this.settle = false,
    this.onLanded,
  });

  static const Duration duration = Duration(milliseconds: 220);

  /// Where a settling row starts (scale).
  static const double sink = 0.97;

  final _SectionMove move;
  final Widget child;
  final bool settle;
  final VoidCallback? onLanded;

  @override
  State<_SectionMotion> createState() => _SectionMotionState();
}

class _SectionMotionState extends State<_SectionMotion>
    with TickerProviderStateMixin {
  // both made in initState: a lazy one would be made (a ticker!) in dispose
  late final AnimationController _c;
  late final CurvedAnimation _size;

  /// The settling (scale), H2a.
  late final AnimationController _rest;
  final _landing = SpringLanding();
  bool _settling = false;
  bool _started = false;

  @override
  void initState() {
    super.initState();
    _c = AnimationController(
      vsync: this,
      duration: _SectionMotion.duration,
      value: widget.move == _SectionMove.arrive ? 0 : 1,
    );
    _size = CurvedAnimation(parent: _c, curve: Curves.easeInOutCubic);
    _rest = AnimationController.unbounded(vsync: this, value: 1)
      ..addListener(_restTick);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    final move = widget.move;
    if (move == _SectionMove.none) return;
    final to = move == _SectionMove.arrive ? 1.0 : 0.0;
    final reduced = MediaQuery.disableAnimationsOf(context);
    if (reduced) {
      _c.value = to;
    } else {
      unawaited(_c.animateTo(to));
    }
    if (!widget.settle || move != _SectionMove.arrive) return;
    if (reduced) {
      // nothing moves; it has landed all the same
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) widget.onLanded?.call();
      });
      return;
    }
    _rest.value = _SectionMotion.sink;
    _settling = true;
    unawaited(
      _rest.animateWith(
        SpringSimulation(
          DelveMotion.gentle,
          _SectionMotion.sink,
          1,
          0,
          snapToEnd: true,
        ),
      ),
    );
  }

  /// A frame of the settling: [_SectionMotion.onLanded] when it lands.
  void _restTick() {
    if (!_settling) return;
    final peak = _landing.sample(
      run: this,
      value: _rest.value,
      velocity: _rest.velocity,
      target: 1,
      swings: DelveMotion.swings(DelveMotion.gentle),
      done: !_rest.isAnimating,
    );
    if (peak == null) return;
    _settling = false;
    widget.onLanded?.call();
  }

  @override
  void dispose() {
    _size.dispose();
    _c.dispose();
    _rest.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final child = widget.move == _SectionMove.leave
        ? IgnorePointer(child: widget.child)
        : widget.child;
    return SizeTransition(
      sizeFactor: _size,
      axisAlignment: -1,
      child: FadeTransition(
        opacity: _c,
        child: AnimatedBuilder(
          animation: _rest,
          builder: (context, row) =>
              Transform.scale(scale: _rest.value, child: row),
          child: child,
        ),
      ),
    );
  }
}
