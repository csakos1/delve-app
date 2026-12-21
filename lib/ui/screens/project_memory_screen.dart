import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../api/models/models.dart';
import '../../app/chat_list.dart';
import '../../app/project_page.dart';
import '../../app/projects.dart';
import '../../data/db/database.dart';
import '../../haptics/haptics.dart';
import '../../l10n/app_localizations.dart';
import '../../theme/delve_memory.dart';
import '../../theme/delve_projects.dart';
import '../../theme/delve_theme.dart';
import '../format.dart';
import '../widgets/chat_row.dart';
import '../widgets/delve_refresh.dart';
import '../widgets/memory_sheets.dart';
import '../widgets/memory_ui.dart';
import '../widgets/page_scaffolds.dart';
import '../widgets/projects_ui.dart';
import '../widgets/rolling_text.dart';

/// Where an entry stands on the page.
enum _Place { suggestions, open, todo, decision, preference, fact, closed }

/// An entry that has left its place, for as long as it moves out.
typedef _Leaving = ({
  ProjectMemory entry,
  _Place place,
  MemoryMove move,
  Duration delay,
});

/// How far the card, or the closed entries, are open.
enum _Fold { shut, opening, open, closing }

/// A project's memory (PR2b-1; round 20, 40; the phone): the size of the
/// project's context, the suggestions in a card, the entries by kind –
/// newest first – and the closed ones, folded away. A tap opens an entry;
/// the ink button adds one.
///
/// The page shows what the server has said (server first), and moves what
/// has changed since: an accepted suggestion leaves to the right and drops
/// into its section, a rejected one to the left, an entry closed or
/// reopened folds here and comes there – also when it was changed on
/// another device or by the agent.
class ProjectMemoryScreen extends ConsumerStatefulWidget {
  const ProjectMemoryScreen({super.key, required this.projectId});

  final String projectId;

  @override
  ConsumerState<ProjectMemoryScreen> createState() =>
      _ProjectMemoryScreenState();
}

class _ProjectMemoryScreenState extends ConsumerState<ProjectMemoryScreen> {
  _Fold _card = _Fold.shut;
  _Fold _closed = _Fold.shut;

  /// The entries the server is asked about.
  final Set<String> _busy = {};

  /// By id: what leaves now, and what has just come.
  final Map<String, _Leaving> _leaving = {};
  final Set<String> _fresh = {};

  String get _id => widget.projectId;

  ProjectPageController get _page =>
      ref.read(projectPageProvider(_id).notifier);

  bool get _still => MediaQuery.disableAnimationsOf(context);

  void _snack(String text) => ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(text)));

  /// False when it failed (the pull says so too).
  Future<bool> _pull() async {
    final l = AppLocalizations.of(context);
    try {
      await _page.refresh();
    } on Exception catch (e) {
      // a project that is gone: the page says so itself
      if (mounted && !ref.read(projectPageProvider(_id)).gone) {
        _snack(l.chatsRefreshFailed(apiErrorText(l, e)));
      }
      return false;
    }
    return true;
  }

  // --- what has moved ---------------------------------------------------------

  /// Null: not shown – a rejected suggestion, and an accepted one that
  /// closed another entry.
  static _Place? _placeOf(ProjectMemory e) => switch (e.state) {
    MemoryState.proposed => _Place.suggestions,
    MemoryState.closed => _Place.closed,
    MemoryState.rejected => null,
    MemoryState.accepted when e.closesId != null => null,
    MemoryState.accepted => _placeOfKind(e.kind),
  };

  static _Place _placeOfKind(MemoryKind kind) => switch (kind) {
    MemoryKind.open => _Place.open,
    MemoryKind.todo => _Place.todo,
    MemoryKind.decision => _Place.decision,
    MemoryKind.preference => _Place.preference,
    MemoryKind.fact => _Place.fact,
  };

  /// The page's memory changed from [was] to [now]: what stood somewhere
  /// else, or nowhere, moves.
  void _moved(ProjectDetail? was, ProjectDetail? now) {
    if (was == null || now == null || _still) return;
    if (identical(was.memory, now.memory)) return;
    final before = {for (final e in was.memory) e.id: e};
    final after = {for (final e in now.memory) e.id: e};
    final waits = after.values.any((e) => _placeOf(e) == _Place.suggestions);
    // what is folded away moves unseen; the card itself leaves with its last
    bool seen(_Place place) => switch (place) {
      _Place.closed => _closed != _Fold.shut,
      _Place.suggestions => _card != _Fold.shut || !waits,
      _ => true,
    };
    setState(() {
      var accepted = 0;
      for (final e in before.values) {
        final place = _placeOf(e);
        final next = after[e.id];
        if (place == null || !seen(place)) continue;
        if (next != null && _placeOf(next) == place) continue;
        final move = place != _Place.suggestions
            ? MemoryMove.fold
            : switch (next?.state) {
                MemoryState.accepted => MemoryMove.accept,
                MemoryState.rejected => MemoryMove.reject,
                _ => MemoryMove.fold,
              };
        _leaving[e.id] = (
          entry: e,
          place: place,
          move: move,
          delay: move == MemoryMove.accept
              ? DelveMemory.stagger * accepted++
              : Duration.zero,
        );
        _fresh.remove(e.id);
      }
      for (final e in after.values) {
        final place = _placeOf(e);
        if (place == null) continue;
        if (_leaving[e.id]?.place == place) _leaving.remove(e.id);
        final old = before[e.id];
        if (old != null && _placeOf(old) == place) continue;
        if (place != _Place.suggestions && seen(place)) _fresh.add(e.id);
      }
    });
  }

  static bool _stands(List<ProjectMemory>? list, String id) =>
      list?.any((e) => e.id == id) ?? false;

  void _left(String id) => setState(() => _leaving.remove(id));

  /// [place] is folded away or gone: nothing leaves it any more.
  void _forget(_Place place) =>
      _leaving.removeWhere((_, e) => e.place == place);

  _Fold _toggled(_Fold fold) => switch (fold) {
    _Fold.shut || _Fold.closing => _still ? _Fold.open : _Fold.opening,
    _Fold.open || _Fold.opening => _still ? _Fold.shut : _Fold.closing,
  };

  static _Fold _landed(_Fold fold) => switch (fold) {
    _Fold.opening || _Fold.open => _Fold.open,
    _Fold.closing || _Fold.shut => _Fold.shut,
  };

  static MemoryMove _foldMove(_Fold fold) => switch (fold) {
    _Fold.opening => MemoryMove.arrive,
    _Fold.closing => MemoryMove.fold,
    _Fold.open || _Fold.shut => MemoryMove.none,
  };

  static bool _opens(_Fold fold) => fold == _Fold.open || fold == _Fold.opening;

  // --- what one does ----------------------------------------------------------

  /// Asks the server to move [entry] to [state]; the page follows its answer.
  Future<void> _put(
    ProjectMemory entry,
    MemoryState state,
    HapticRecipe feel, {
    double strength = 1,
  }) async {
    if (_busy.contains(entry.id)) return;
    final l = AppLocalizations.of(context);
    setState(() => _busy.add(entry.id));
    try {
      final done = await _page.patchMemory(
        entry.id,
        ProjectMemoryPatch(state: state),
      );
      if (mounted && done != null) context.haptic(feel, strength: strength);
    } on Exception catch (e) {
      _failed(l, e);
    } finally {
      if (mounted) setState(() => _busy.remove(entry.id));
    }
  }

  Future<void> _acceptAll(List<ProjectMemory> waiting) async {
    final l = AppLocalizations.of(context);
    final ids = {for (final e in waiting) e.id};
    setState(() => _busy.addAll(ids));
    try {
      final (:done, :error) = await _page.acceptMemory(waiting);
      if (!mounted) return;
      if (done.isNotEmpty) context.haptic(HapticRecipe.confirm);
      if (error != null) _failed(l, error);
    } finally {
      if (mounted) setState(() => _busy.removeAll(ids));
    }
  }

  void _failed(AppLocalizations l, Object error) {
    if (!mounted) return;
    _snack(l.memorySaveFailed(apiErrorText(l, error)));
    // it may have been decided somewhere else meanwhile
    unawaited(_page.refreshQuietly());
  }

  Future<void> _open(ProjectMemory entry, String source) async {
    final change = await showMemoryEntry(context, entry: entry, source: source);
    if (change == null || !mounted) return;
    switch (change.event) {
      case MemoryEvent.accepted || MemoryEvent.closed:
        context.haptic(HapticRecipe.confirm);
      case MemoryEvent.added || MemoryEvent.saved || MemoryEvent.deleted:
        break;
    }
  }

  // --- the page ---------------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    ref.listen(
      projectPageProvider(_id),
      (was, now) => _moved(was?.detail, now.detail),
    );
    final view = ref.watch(projectPageProvider(_id));
    final listed = ref.watch(projectsProvider.select((v) => v.find(_id)));
    final project = view.gone ? null : view.detail?.project ?? listed;
    return Scaffold(
      appBar: SubPageBar(title: l.projectMemory, over: project?.name ?? ''),
      body: _body(l, view),
    );
  }

  Widget _body(AppLocalizations l, ProjectPageView view) {
    final detail = view.detail;
    if (detail == null) {
      return ProjectWait(
        view: view,
        onRetry: () => unawaited(_page.refreshQuietly()),
      );
    }
    final titles = {
      for (final archived in const [true, false])
        for (final c
            in ref.watch(chatListProvider(archived)).value ??
                const <ChatListItem>[])
          c.conversation.id: ChatRow.titleOf(c, l.newChat),
    };
    String source(ProjectMemory e) =>
        memorySource(l, e, titles[e.conversationId]);

    final bottom = projectInkBottom(context, ref);
    return Stack(
      children: [
        Positioned.fill(
          child: DelveRefresh(
            onRefresh: _pull,
            // a list of children finds a row by its key: one that moves goes
            // on moving when the rows above it change
            child: ListView(
              key: const Key('memory.list'),
              physics: const AlwaysScrollableScrollPhysics(),
              padding: EdgeInsets.only(
                bottom: bottom + DelveNavBar.button + DelveNavBar.gap,
              ),
              children: _items(l, detail, source),
            ),
          ),
        ),
        Positioned(
          right: DelveNavBar.bottom,
          bottom: bottom,
          child: ProjectInkButton(
            key: const Key('memory.add'),
            icon: DelveIcons.add,
            iconSize: DelveProjects.inkIconAdd,
            label: l.memoryNew,
            onPressed: () => unawaited(showAddMemory(context, projectId: _id)),
          ),
        ),
      ],
    );
  }

  List<Widget> _items(
    AppLocalizations l,
    ProjectDetail detail,
    String Function(ProjectMemory) source,
  ) {
    final standing = {for (final p in _Place.values) p: <ProjectMemory>[]};
    for (final e in detail.memory) {
      standing[_placeOf(e)]?.add(e);
    }
    // with what still leaves them
    final rows = {
      for (final p in _Place.values)
        p: [
          ...?standing[p],
          for (final e in _leaving.values)
            if (e.place == p && !_stands(standing[p], e.entry.id)) e.entry,
        ],
    };
    // the newest number first; suggestions as they were written, the closed
    // ones as they were closed
    final none = DateTime.fromMillisecondsSinceEpoch(0);
    for (final MapEntry(key: place, value: list) in rows.entries) {
      list.sort(
        (a, b) => switch (place) {
          _Place.suggestions => a.no.compareTo(b.no),
          _Place.closed => switch ((b.closedAt ?? none).compareTo(
            a.closedAt ?? none,
          )) {
            0 => b.no.compareTo(a.no),
            final c => c,
          },
          _ => b.no.compareTo(a.no),
        },
      );
    }

    final suggested = rows[_Place.suggestions]!;
    final closed = rows[_Place.closed]!;
    return [
      Padding(
        key: const ValueKey('memory.context'),
        padding: const EdgeInsets.fromLTRB(
          DelveTokens.space4,
          DelveProjects.contextTop,
          DelveTokens.space4,
          DelveProjects.contextBottom,
        ),
        child: ProjectContextLine(block: detail.block),
      ),
      if (suggested.isNotEmpty)
        _suggestions(
          l,
          detail,
          shown: suggested,
          waiting: standing[_Place.suggestions]!,
          source: source,
        ),
      for (final kind in kMemoryOrder)
        ..._section(
          l,
          kind,
          shown: rows[_placeOfKind(kind)]!,
          standing: standing[_placeOfKind(kind)]!,
          source: source,
        ),
      if (closed.isNotEmpty) ..._closedOnes(l, closed, source),
      if (rows.values.every((list) => list.isEmpty))
        ProjectMessage(
          key: const Key('memory.empty'),
          icon: DelveIcons.projectMemory,
          title: l.memoryEmpty,
          body: l.memoryEmptyBody,
        ),
    ];
  }

  Widget _entry(
    ProjectMemory entry,
    _Place place,
    String Function(ProjectMemory) source,
  ) {
    final id = entry.id;
    final leaving = switch (_leaving[id]) {
      final e? when e.place == place => e,
      _ => null,
    };
    final fresh = leaving == null && _fresh.contains(id);
    final from = source(entry);
    return MemoryMotion(
      key: ValueKey('${place.name}/$id'),
      move: leaving?.move ?? (fresh ? MemoryMove.arrive : MemoryMove.none),
      onEnd: leaving == null ? null : () => _left(id),
      child: MemoryLight(
        on: fresh,
        onEnd: () => setState(() => _fresh.remove(id)),
        child: MemoryEntryRow(
          key: Key('memory.entry.$id'),
          entry: entry,
          source: from,
          onTap: () => unawaited(_open(entry, from)),
          onReopen: place != _Place.closed || _busy.contains(id)
              ? null
              : () => unawaited(
                  _put(
                    entry,
                    MemoryState.accepted,
                    HapticRecipe.snap,
                    strength: 0.5,
                  ),
                ),
        ),
      ),
    );
  }

  /// “Decisions · 4” and its entries; the head comes with the first and goes
  /// with the last.
  List<Widget> _section(
    AppLocalizations l,
    MemoryKind kind, {
    required List<ProjectMemory> shown,
    required List<ProjectMemory> standing,
    required String Function(ProjectMemory) source,
  }) {
    if (shown.isEmpty) return const [];
    final count = standing.isEmpty ? shown.length : standing.length;
    return [
      MemoryMotion(
        key: ValueKey('memory.head.${kind.name}'),
        move: standing.isEmpty
            ? MemoryMove.fold
            : shown.every((e) => _fresh.contains(e.id))
            ? MemoryMove.arrive
            : MemoryMove.none,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(
            DelveTokens.space4,
            DelveTokens.space4,
            DelveTokens.space4,
            DelveTokens.space1,
          ),
          child: Align(
            alignment: Alignment.centerLeft,
            child: Semantics(
              header: true,
              child: RollingText(
                '${memoryHead(l, kind)} · $count',
                style: context.text.labelMedium!.copyWith(
                  color: context.delve.textMuted,
                ),
              ),
            ),
          ),
        ),
      ),
      for (final e in shown) _entry(e, _placeOfKind(kind), source),
    ];
  }

  List<Widget> _closedOnes(
    AppLocalizations l,
    List<ProjectMemory> closed,
    String Function(ProjectMemory) source,
  ) {
    final d = context.delve;
    final open = _opens(_closed);
    return [
      const SizedBox(
        key: ValueKey('memory.closed.gap'),
        height: DelveTokens.space3,
      ),
      Semantics(
        key: const ValueKey('memory.closed.row'),
        button: true,
        expanded: open,
        child: InkWell(
          key: const Key('memory.closed'),
          onTap: () => setState(() {
            _forget(_Place.closed);
            _closed = _toggled(_closed);
          }),
          child: Container(
            constraints: const BoxConstraints(minHeight: DelveMemory.closedRow),
            padding: const EdgeInsets.symmetric(horizontal: DelveTokens.space4),
            child: Row(
              children: [
                Expanded(
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: RollingText(
                      '${l.memoryClosedHead} · ${closed.length}',
                      style: context.text.labelMedium!.copyWith(
                        color: d.textMuted,
                      ),
                    ),
                  ),
                ),
                SymbolIcon(
                  open ? DelveIcons.expandLess : DelveIcons.chevronRight,
                  size: DelveProjects.rowChevron,
                  color: d.textMuted,
                ),
              ],
            ),
          ),
        ),
      ),
      if (_closed != _Fold.shut)
        MemoryMotion(
          key: const ValueKey('memory.closed.list'),
          move: _foldMove(_closed),
          onEnd: () => setState(() => _closed = _landed(_closed)),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (final e in closed) _entry(e, _Place.closed, source),
            ],
          ),
        ),
    ];
  }

  // --- the suggestions --------------------------------------------------------

  /// The card: a row that opens it, or its head with Accept all and a row
  /// for each suggestion. It goes with the last one.
  Widget _suggestions(
    AppLocalizations l,
    ProjectDetail detail, {
    required List<ProjectMemory> shown,
    required List<ProjectMemory> waiting,
    required String Function(ProjectMemory) source,
  }) {
    final cs = context.colors;
    final d = context.delve;
    final byId = {for (final e in detail.memory) e.id: e};
    final open = _opens(_card);
    final gone = waiting.isEmpty;
    // the card closes as its last rows do
    final longest = [
      DelveMemory.fold,
      if (_card != _Fold.shut)
        for (final e in _leaving.values)
          if (e.place == _Place.suggestions)
            e.delay +
                (e.move == MemoryMove.fold
                    ? DelveMemory.fold
                    : DelveMemory.leave),
    ].reduce((a, b) => a > b ? a : b);
    final from = memoryProposalsFrom(l, shown, DateTime.now());
    final count = RollingText(
      l.projectSuggestions(gone ? shown.length : waiting.length),
      style: context.text.titleSmall,
    );
    return MemoryMotion(
      key: const ValueKey('memory.suggestions'),
      move: gone ? MemoryMove.fold : MemoryMove.none,
      delay: gone ? longest - DelveMemory.fold : Duration.zero,
      onEnd: gone
          ? () => setState(() {
              _forget(_Place.suggestions);
              _card = _Fold.shut;
            })
          : null,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(
          DelveMemory.cardMargin,
          0,
          DelveMemory.cardMargin,
          DelveTokens.space2,
        ),
        child: Material(
          key: const Key('memory.card'),
          color: cs.surfaceContainerLow,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(DelveMemory.cardRadius),
            side: BorderSide(color: d.signal, width: DelveTokens.hairline),
          ),
          clipBehavior: Clip.antiAlias,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Semantics(
                      button: true,
                      expanded: open,
                      child: InkWell(
                        key: const Key('memory.card.head'),
                        onTap: () => setState(() => _card = _toggled(_card)),
                        child: Container(
                          constraints: BoxConstraints(
                            minHeight: open
                                ? DelveMemory.cardHead
                                : DelveMemory.cardCollapsed,
                          ),
                          padding: const EdgeInsets.only(left: 14, right: 10),
                          child: Row(
                            children: [
                              SymbolIcon(
                                MemoryIcons.suggestions,
                                size: DelveMemory.cardGlyph,
                                color: d.signal,
                              ),
                              const SizedBox(width: 10),
                              if (open)
                                // what Accept all leaves it: large type
                                // takes two lines
                                Expanded(
                                  child: Align(
                                    alignment: Alignment.centerLeft,
                                    child: count,
                                  ),
                                )
                              else ...[
                                count,
                                const SizedBox(width: DelveTokens.space2),
                                Expanded(
                                  child: Text(
                                    from ?? '',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: context.text.labelMedium!.copyWith(
                                      color: d.textMuted,
                                    ),
                                  ),
                                ),
                                SymbolIcon(
                                  DelveIcons.chevronRight,
                                  size: DelveProjects.rowChevron,
                                  color: d.textMuted,
                                ),
                              ],
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                  if (open) ...[
                    TextButton(
                      key: const Key('memory.acceptAll'),
                      onPressed: _busy.isEmpty && waiting.isNotEmpty
                          ? () => unawaited(_acceptAll(waiting))
                          : null,
                      child: Text(l.memoryAcceptAll),
                    ),
                    IconButton(
                      key: const Key('memory.card.shut'),
                      tooltip: l.memoryFold,
                      onPressed: () => setState(() => _card = _toggled(_card)),
                      icon: SymbolIcon(
                        DelveIcons.expandLess,
                        size: DelveProjects.rowChevron,
                        color: d.textMuted,
                      ),
                    ),
                  ],
                ],
              ),
              if (_card != _Fold.shut)
                MemoryMotion(
                  key: const ValueKey('memory.card.rows'),
                  move: _foldMove(_card),
                  onEnd: () => setState(() {
                    _card = _landed(_card);
                    if (_card == _Fold.shut) _forget(_Place.suggestions);
                  }),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      for (final e in shown)
                        _suggestion(e, byId[e.closesId], source(e)),
                    ],
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _suggestion(
    ProjectMemory entry,
    ProjectMemory? closes,
    String source,
  ) {
    final id = entry.id;
    final leaving = switch (_leaving[id]) {
      final e? when e.place == _Place.suggestions => e,
      _ => null,
    };
    return MemoryMotion(
      key: ValueKey('${_Place.suggestions.name}/$id'),
      move: leaving?.move ?? MemoryMove.none,
      delay: leaving?.delay ?? Duration.zero,
      onEnd: leaving == null ? null : () => _left(id),
      child: DecoratedBox(
        decoration: BoxDecoration(
          border: Border(
            top: BorderSide(
              color: context.colors.outlineVariant,
              width: DelveTokens.hairline,
            ),
          ),
        ),
        child: MemorySuggestionRow(
          entry: entry,
          closes: closes,
          busy: leaving != null || _busy.contains(id),
          accepted: leaving?.move == MemoryMove.accept,
          onReject: () =>
              unawaited(_put(entry, MemoryState.rejected, HapticRecipe.whoosh)),
          onEdit: () => unawaited(_open(entry, source)),
          onAccept: () => unawaited(
            _put(entry, MemoryState.accepted, HapticRecipe.confirm),
          ),
        ),
      ),
    );
  }
}
