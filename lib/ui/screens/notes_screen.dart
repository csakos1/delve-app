import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../api/models/notes.dart';
import '../../app/layout.dart';
import '../../app/router.dart';
import '../../haptics/haptics.dart';
import '../../l10n/app_localizations.dart';
import '../../notes/note_text.dart';
import '../../notes/notes_database.dart';
import '../../notes/notes_list.dart';
import '../../notes/notes_providers.dart';
import '../../notes/notes_repository.dart';
import '../../theme/delve_notes.dart';
import '../../theme/delve_theme.dart';
import '../general/general_widgets.dart' show DelveFilterChip;
import '../widgets/delve_refresh.dart';
import '../widgets/note_card.dart';
import '../widgets/note_flight.dart';
import '../widgets/notes_masonry.dart';
import '../widgets/notes_sheets.dart';
import '../widgets/page_scaffolds.dart';
import '../widgets/rolling_text.dart';

/// The [ContainerSource] id of the Notes page's new-note button: a new
/// note grows out of it (as New watch's chat, H5b).
const notesNewSource = 'notes.new';

/// A task ticked or unticked in a Checklist folder's view (2491.; #110,
/// N1138): ticked, it rests in its place, then travels [down] – to the top
/// of Done when Done is open, into the “Done · N” row when it is closed;
/// unticked in Done it travels [up] to its place among the open ones.
enum _Tick { rest, down, up }

/// The Notes bar's ⋮.
enum _NotesMenu { folders, trash, select }

/// 38 Notes (N1, round 18; J4a, J4b): a sub-page of More. Under the bar the
/// search (local, accent-insensitive: “halo” finds “háló”) and the folder
/// chips (All · the folders · `+`: New folder); then the notes in a
/// two-column staggered grid – “Pinned” first when there is a pinned one,
/// then “Others”, the newest change first. The new-note button (the ink
/// FAB) is at the bottom right; a new note grows out of it, a card opens
/// its note. A pull syncs with the computer.
///
/// J4b: ⋮ → Folders (the manager), Trash, Select. Select mode (also a long
/// press on a card, until the J5b's menu): the bar becomes × · “3
/// selected” · Pin · Move · Delete · ⋮ (Select all, Duplicate); Back ends
/// it. A Checklist folder shows its notes as tasks – a tick rests 400 ms,
/// then the task travels to “Done · N” under the open ones in one motion
/// (N1138); its new-note button opens the quick-add row (Enter adds a task
/// and stays open).
///
/// The notes are the phone's (J3): everything here works with the computer
/// off.
class NotesScreen extends ConsumerStatefulWidget {
  const NotesScreen({super.key});

  @override
  ConsumerState<NotesScreen> createState() => _NotesScreenState();
}

class _NotesScreenState extends ConsumerState<NotesScreen>
    with TickerProviderStateMixin {
  /// The chip: a folder's id, null for All.
  String? _folder;

  /// The search's scope chip: every folder instead of the chip's.
  bool _allFolders = false;

  final _query = TextEditingController();
  final _focus = FocusNode(debugLabel: 'notes.search');

  /// Select mode and what is selected.
  bool _selecting = false;
  final _selected = <String>{};

  /// A Checklist folder: Done open; the tasks ticked a moment ago.
  bool _doneOpen = false;
  final _ticking = <String, _Tick>{};
  final _tickTimers = <String, Timer>{};

  /// Where a task's card is in a Checklist folder's view: one key per grid
  /// and task (a key never moves between grids); the Done row; the list.
  final _slots = <String, GlobalKey>{};
  final _doneRow = GlobalKey(debugLabel: 'notes.doneRow');
  final _listArea = GlobalKey(debugLabel: 'notes.listArea');

  /// The tasks on their way (N1138).
  final _flights = <String, NoteFlight>{};

  /// Tasks ticked or unticked on this page: the time of their change
  /// before – a tick changes the note, but its card keeps its place while
  /// the page is open (All, search; a Checklist folder goes by when its
  /// tasks were made – #110). Opening the note lets go.
  final _held = <String, DateTime>{};

  /// The quick-add row (a Checklist folder's new-note button): it grows out
  /// of the button ([_quickOpening], the container, J5b); the tasks it adds
  /// drop in under it (those made since [_dropSince]).
  bool _quickAdd = false;
  NoteFlight? _quickOpening;
  bool _quickPending = false;
  DateTime? _dropSince;
  final _fab = GlobalKey(debugLabel: 'notes.fab');
  final _quickRow = GlobalKey(debugLabel: 'notes.quickRow');
  final _quick = TextEditingController();
  final _quickFocus = FocusNode(debugLabel: 'notes.quickAdd');

  @override
  void initState() {
    super.initState();
    _query.addListener(_changed);
    _focus.addListener(_changed);
  }

  @override
  void dispose() {
    for (final t in _tickTimers.values) {
      t.cancel();
    }
    for (final f in _flights.values) {
      f.end();
    }
    _quickOpening?.end();
    _query.dispose();
    _focus.dispose();
    _quick.dispose();
    _quickFocus.dispose();
    super.dispose();
  }

  void _changed() {
    if (mounted) setState(() {});
  }

  NotesRepository get _repo => ref.read(notesRepositoryProvider);

  /// A pull: one sync now; false when it cannot (the computer is off, an
  /// older server) or failed.
  Future<bool> _pull() async {
    final sync = ref.read(notesSyncProvider.notifier);
    if (!sync.canSync) return false;
    await sync.syncNow();
    return ref.read(notesSyncProvider).failedAt == null;
  }

  void _snack(String text, {VoidCallback? undo}) {
    final l = AppLocalizations.of(context);
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        undo == null
            ? SnackBar(content: Text(text))
            // an action would keep the bar up until tapped: Undo goes by
            // itself too
            : SnackBar(
                content: Text(text),
                action: SnackBarAction(
                  key: const Key('notes.undo'),
                  label: l.notesUndo,
                  onPressed: () {
                    context.haptic(HapticRecipe.snap, strength: 0.5);
                    undo();
                  },
                ),
                persist: false,
                duration: DelveTokens.undoSnack,
              ),
      );
  }

  void _open(NoteRow note) {
    _held.remove(note.id);
    context.open(Routes.note(note.id), from: noteSource(note.id));
  }

  void _select(String? folder) {
    _landAll();
    setState(() {
      _stopQuickOpening();
      _dropSince = null;
      _folder = folder;
      _quickAdd = false;
      _doneOpen = false;
    });
  }

  /// The new-note button: a new note – in a Checklist folder the quick-add
  /// row instead.
  void _new(NoteFolderRow? folder) {
    if (folder != null && NoteKind.of(folder.kind) == NoteKind.checklist) {
      _openQuickAdd();
      return;
    }
    context.open(Routes.newNote(folder: folder?.id), from: notesNewSource);
  }

  Future<String?> _newFolder({bool choose = true}) async {
    final made = await showNewNoteFolder(context);
    if (made == null || !mounted) return null;
    try {
      final id = await _repo.createFolder(made.name, kind: made.kind);
      if (mounted && choose) _select(id);
      return id;
    } on NoteFolderNameEmpty {
      return null; // the sheet does not let an empty name through
    }
  }

  /// Close: the search empty, the scope back to the chip.
  void _closeSearch() {
    _allFolders = false;
    _query.clear();
    _focus.unfocus();
  }

  void _menu(_NotesMenu item) {
    switch (item) {
      case _NotesMenu.folders:
        context.open(Routes.notesFolders);
      case _NotesMenu.trash:
        context.open(Routes.notesTrash);
      case _NotesMenu.select:
        _startSelect();
    }
  }

  // ---- Select mode

  void _startSelect([String? id]) {
    context.haptic(HapticRecipe.segment);
    _focus.unfocus();
    setState(() {
      _selecting = true;
      _stopQuickOpening();
      _quickAdd = false;
      if (id != null) _selected.add(id);
    });
  }

  void _endSelect() => setState(() {
    _selecting = false;
    _selected.clear();
  });

  void _toggle(String id) {
    context.haptic(HapticRecipe.segment);
    setState(() {
      if (!_selected.remove(id)) _selected.add(id);
    });
  }

  void _tap(NoteRow note) => _selecting ? _toggle(note.id) : _open(note);

  void _hold(NoteRow note) =>
      _selecting ? _toggle(note.id) : _startSelect(note.id);

  /// The selected notes that are still here.
  List<NoteRow> _chosen() => [
    for (final n in ref.read(liveNotesProvider).value ?? const <NoteRow>[])
      if (_selected.contains(n.id)) n,
  ];

  Future<void> _pinSelected() async {
    final chosen = _chosen();
    if (chosen.isEmpty) return;
    final pin = !chosen.every((n) => n.pinned);
    _endSelect();
    for (final n in chosen) {
      await _repo.editNote(n.id, pinned: pin);
    }
  }

  Future<void> _moveSelected() async {
    final l = AppLocalizations.of(context);
    final chosen = _chosen();
    if (chosen.isEmpty) return;
    final folders =
        ref.read(noteFoldersProvider).value ?? const <NoteFolderRow>[];
    final from = {for (final n in chosen) n.folderId};
    var to = await showMoveToFolder(
      context,
      folders: folders,
      current: from.length == 1 ? from.first : null,
    );
    if (to == kMoveToNewFolder) {
      if (!mounted) return;
      to = await _newFolder(choose: false);
    }
    if (to == null || !mounted) return;
    final into = to;
    final name = ref.read(noteFolderMapProvider)[into]?.name ?? '';
    _endSelect();
    final was = {for (final n in chosen) n.id: n.folderId};
    for (final n in chosen) {
      await _repo.moveNote(n.id, into);
    }
    if (!mounted) return;
    _snack(
      l.notesMovedTo(name),
      undo: () => unawaited(() async {
        for (final e in was.entries) {
          await _repo.moveNote(e.key, e.value);
        }
      }()),
    );
  }

  Future<void> _deleteSelected() async {
    final l = AppLocalizations.of(context);
    final chosen = _chosen();
    if (chosen.isEmpty) return;
    context.haptic(HapticRecipe.whoosh);
    _endSelect();
    for (final n in chosen) {
      await _repo.trashNote(n.id);
    }
    if (!mounted) return;
    _snack(
      l.notesTrashed(chosen.length),
      undo: () => unawaited(() async {
        for (final n in chosen) {
          await _repo.restoreNote(n.id);
        }
      }()),
    );
  }

  Future<void> _duplicateSelected() async {
    final l = AppLocalizations.of(context);
    final chosen = _chosen();
    if (chosen.isEmpty) return;
    _endSelect();
    var made = 0;
    for (final n in chosen) {
      if (await _repo.duplicateNote(n.id) != null) made++;
    }
    if (mounted) _snack(l.notesDuplicated(made));
  }

  // ---- a Checklist folder

  /// A task's check. Ticked, it rests; then, in its folder's view, it
  /// travels down to Done (N1138). Unticked while it rests, it stays;
  /// unticked in Done, it travels up to its place; elsewhere (All, a
  /// search) the card changes in its place.
  void _tick(NoteRow note, {required bool resting}) {
    final id = note.id;
    final tick = _ticking[id];
    final on = tick == null && !note.done;
    _held.putIfAbsent(id, () => note.updatedAt);
    _tickTimers.remove(id)?.cancel();
    if (!on) {
      context.haptic(HapticRecipe.segment);
      unawaited(_repo.editNote(id, done: false));
      if (tick == _Tick.rest) {
        setState(() => _ticking.remove(id));
      } else if (resting && note.done && tick == null) {
        // from Done, up to its place among the open tasks
        _travel(id, _Tick.up, from: globalRectOf(_slot('done', id)));
      }
      return;
    }
    context.haptic(HapticRecipe.confirm, strength: 0.5);
    unawaited(_repo.editNote(id, done: true));
    if (!resting) return;
    setState(() => _ticking[id] = _Tick.rest);
    _tickTimers[id] = Timer(DelveNotes.checkedRest, () {
      _tickTimers.remove(id);
      if (!mounted || _ticking[id] != _Tick.rest) return;
      final pinned = note.pinned ? 'pinned' : 'others';
      _travel(id, _Tick.down, from: globalRectOf(_slot(pinned, id)));
    });
  }

  /// The key of a task's card in the grid [name].
  GlobalKey _slot(String name, String id) => _slots.putIfAbsent(
    '$name.$id',
    () => GlobalKey(debugLabel: 'notes.slot.$name.$id'),
  );

  /// The task [id] goes [way]: its card leaves its grid (the others close
  /// up, N1129) and flies from [from] – to its new card (hidden until it
  /// lands), or into the closed “Done · N” row. With reduced motion, off
  /// screen or nowhere to go: there at once.
  void _travel(String id, _Tick way, {required Rect? from}) {
    _flights.remove(id)?.end();
    final reduced = MediaQuery.disableAnimationsOf(context);
    if (reduced || from == null) {
      setState(() => _ticking.remove(id));
      return;
    }
    final intoRow = way == _Tick.down && !_doneOpen;
    setState(() => _ticking[id] = way);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || _ticking[id] != way) return;
      final area = globalRectOf(_listArea);
      final overlay = Overlay.maybeOf(context);
      final note = (ref.read(liveNotesProvider).value ?? const <NoteRow>[])
          .where((n) => n.id == id)
          .firstOrNull;
      Rect? to() {
        if (intoRow) return globalRectOf(_doneRow);
        final pinned = note?.pinned ?? false;
        return globalRectOf(
          _slot(
            way == _Tick.down ? 'done' : (pinned ? 'pinned' : 'others'),
            id,
          ),
        );
      }

      final first = to();
      if (area == null ||
          overlay == null ||
          note == null ||
          first == null ||
          !area.overlaps(from) ||
          !area.overlaps(first)) {
        setState(() => _ticking.remove(id));
        return;
      }
      final flown = NoteTaskCard(
        key: Key('notes.flight.$id'),
        note: note,
        now: DateTime.now(),
        done: way == _Tick.down,
        onTap: () {},
      );
      _flights[id] = NoteFlight(
        vsync: this,
        overlay: overlay,
        clip: area,
        from: from,
        target: to,
        into: intoRow,
        builder: (_, _) => flown,
        onLanded: () {
          _flights.remove(id);
          if (mounted && _ticking[id] == way) {
            setState(() => _ticking.remove(id));
          }
        },
      );
    });
  }

  /// Every task on its way is there at once (the view changes).
  void _landAll() {
    for (final f in _flights.values) {
      f.end();
    }
    _flights.clear();
    for (final t in _tickTimers.values) {
      t.cancel();
    }
    _tickTimers.clear();
    _ticking.clear();
  }

  /// The quick-add row opens: it grows out of the new-note button – the
  /// button's disc turning into the row's outline on the container's spring
  /// – while the cards under it make room (DS 38, quick-add).
  void _openQuickAdd() {
    final from = globalRectOf(_fab);
    final grows = from != null && !MediaQuery.disableAnimationsOf(context);
    setState(() {
      _quickAdd = true;
      _quickPending = grows;
    });
    _quickFocus.requestFocus();
    if (!grows) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_quickPending) return;
      final area = globalRectOf(_listArea);
      final overlay = Overlay.maybeOf(context);
      if (!_quickAdd || area == null || overlay == null) {
        setState(() => _quickPending = false);
        return;
      }
      _quickOpening?.end();
      late final NoteFlight flight;
      flight = NoteFlight(
        vsync: this,
        overlay: overlay,
        clip: area,
        from: from,
        target: () => globalRectOf(_quickRow),
        resize: true,
        duration: DelvePageRoute.duration,
        curve: DelvePageRoute.curve,
        builder: (context, t) => _QuickAddGrowing(t: t),
        onLanded: () {
          if (mounted && identical(_quickOpening, flight)) {
            setState(() => _quickOpening = null);
          }
        },
      );
      setState(() {
        _quickOpening = flight;
        _quickPending = false;
      });
    });
  }

  /// The quick-add row's growing stops (it closes, the view changes).
  void _stopQuickOpening() {
    _quickOpening?.end();
    _quickOpening = null;
    _quickPending = false;
  }

  Future<void> _addTask(String folder) async {
    final text = _quick.text.replaceAll(RegExp(r'\s+'), ' ').trim();
    if (text.isEmpty) {
      _closeQuickAdd();
      return;
    }
    context.haptic(HapticRecipe.segment);
    _quick.clear();
    _quickFocus.requestFocus();
    _dropSince ??= DateTime.now();
    await _repo.createNote(folderId: folder, title: text);
  }

  void _closeQuickAdd() {
    _quick.clear();
    _quickFocus.unfocus();
    setState(() {
      _stopQuickOpening();
      _quickAdd = false;
      _dropSince = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final d = context.delve;
    final folders =
        ref.watch(noteFoldersProvider).value ?? const <NoteFolderRow>[];
    final byId = ref.watch(noteFolderMapProvider);
    final notes = ref.watch(liveNotesProvider).value;
    // a chip whose folder went (deleted on the computer): All
    final folder = _folder == null ? null : byId[_folder];
    final words = noteSearchWords(_query.text);
    final searching = words.isNotEmpty;
    final scope = searching && _allFolders ? null : folder;
    // a Checklist folder's own view: its tasks, then Done
    final taskFolder =
        folder != null &&
            !searching &&
            NoteKind.of(folder.kind) == NoteKind.checklist
        ? folder
        : null;
    final tasks = taskFolder != null;
    final sections = notes == null || tasks
        ? const NotesSections()
        : notesSections(
            notes,
            folder: scope?.id,
            words: words,
            folders: byId,
            held: _held,
          );
    // resting and on the way up: with the open ones; on the way down: in
    // Done (its card hidden until it lands)
    final taskList = notes != null && taskFolder != null
        ? taskSections(
            notes,
            folder: taskFolder.id,
            ticking: {
              for (final e in _ticking.entries)
                if (e.value != _Tick.down) e.key,
            },
          )
        : const TaskSections();
    final shown = tasks
        ? [
            ...taskList.open.pinned,
            ...taskList.open.others,
            if (_doneOpen) ...taskList.done,
          ]
        : [...sections.pinned, ...sections.others];
    final keyboard = MediaQuery.viewInsetsOf(context).bottom > 0;
    final fabShown = !keyboard && !_focus.hasFocus && !_selecting && !_quickAdd;
    final bottom = MediaQuery.paddingOf(context).bottom;
    final now = DateTime.now();

    Widget card(NoteRow n, String place) {
      final selected = _selecting ? _selected.contains(n.id) : null;
      final Widget c;
      if (NoteKind.of(byId[n.folderId]?.kind) == NoteKind.checklist) {
        final tick = _ticking[n.id];
        c = NoteTaskCard(
          note: n,
          now: now,
          words: words,
          selected: selected,
          done: switch (tick) {
            _Tick.rest || _Tick.down => true,
            _Tick.up => false,
            null => null,
          },
          onTick: _selecting ? null : () => _tick(n, resting: tasks),
          onTap: () => _tap(n),
          onLongPress: () => _hold(n),
        );
        if (tasks) {
          // its place while it flies: kept, not shown (N1138)
          final away =
              (tick == _Tick.down && place == 'done') ||
              (tick == _Tick.up && place != 'done');
          // added from the quick-add row: it drops in under it
          final since = _dropSince;
          final fresh =
              since != null &&
              place != 'done' &&
              !n.createdAt.isBefore(since.subtract(const Duration(seconds: 1)));
          return KeyedSubtree(
            key: ValueKey('note.${n.id}'),
            child: _TaskSlot(
              key: _slot(place, n.id),
              hidden: away,
              child: _DropIn(fresh: fresh, child: c),
            ),
          );
        }
      } else {
        c = NoteCard(
          note: n,
          now: now,
          words: words,
          selected: selected,
          onTap: () => _tap(n),
          onLongPress: () => _hold(n),
        );
      }
      return KeyedSubtree(key: ValueKey('note.${n.id}'), child: c);
    }

    Widget grid(List<NoteRow> list, String name) => Padding(
      padding: const EdgeInsets.symmetric(horizontal: DelveNotes.gridMargin),
      child: NotesMasonry(
        key: Key('notes.grid.$name'),
        columns: DelveNotes.gridColumns,
        gap: DelveNotes.gridGap,
        spacing: DelveNotes.gridGap,
        // the cards glide as the grid changes; not while the search
        // narrows it down (N1129, N1138)
        glide: !searching,
        children: [for (final n in list) card(n, name)],
      ),
    );
    Widget label(String text, String name) => Padding(
      padding: const EdgeInsets.fromLTRB(
        DelveNotes.sectionLeft,
        DelveTokens.space4,
        DelveNotes.sectionLeft,
        DelveNotes.sectionBottom,
      ),
      child: Semantics(
        header: true,
        child: Text(
          text,
          key: Key('notes.section.$name'),
          style: context.text.labelMedium!.copyWith(color: d.textMuted),
        ),
      ),
    );
    void addSections(List<Widget> to, NotesSections s) {
      if (s.pinned.isNotEmpty) {
        to
          ..add(label(l.notesPinned, 'pinned'))
          ..add(grid(s.pinned, 'pinned'));
        if (s.others.isNotEmpty) {
          to
            ..add(label(l.notesOthers, 'others'))
            ..add(grid(s.others, 'others'));
        }
      } else if (s.others.isNotEmpty) {
        to
          ..add(const SizedBox(height: DelveTokens.space3))
          ..add(grid(s.others, 'others'));
      }
    }

    final children = <Widget>[
      Padding(
        padding: const EdgeInsets.fromLTRB(
          DelveNotes.searchMargin,
          DelveNotes.searchTop,
          DelveNotes.searchMargin,
          0,
        ),
        child: _SearchField(
          controller: _query,
          focus: _focus,
          onClose: _closeSearch,
        ),
      ),
      const SizedBox(height: DelveNotes.chipsTop),
      _FolderChips(
        folders: folders,
        selected: folder?.id,
        onSelect: _select,
        onAdd: () => unawaited(_newFolder()),
      ),
      if (searching)
        Padding(
          padding: const EdgeInsets.fromLTRB(
            DelveNotes.sectionLeft,
            DelveTokens.space2,
            DelveNotes.searchMargin,
            0,
          ),
          child: SizedBox(
            height: DelveNotes.chipHeight,
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    scope == null
                        ? l.settingsNotesCount(sections.length)
                        : l.notesFoundIn(sections.length, scope.name),
                    key: const Key('notes.searchCount'),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: context.text.labelMedium!.copyWith(
                      color: d.textMuted,
                    ),
                  ),
                ),
                // on All there is nothing wider to search
                if (folder != null)
                  DelveFilterChip(
                    key: const Key('notes.allFolders'),
                    selected: _allFolders,
                    icon: null,
                    label: l.notesAllFolders,
                    semantics: l.notesAllFolders,
                    onTap: () => setState(() => _allFolders = !_allFolders),
                  ),
              ],
            ),
          ),
        ),
      if (taskFolder != null && _quickAdd)
        _Opening(
          // while it grows out of the button: its room opens, the row waits
          flight: _quickOpening,
          waiting: _quickPending,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(
              DelveNotes.gridMargin,
              DelveNotes.quickAddTop,
              DelveNotes.gridMargin,
              0,
            ),
            child: _QuickAdd(
              key: _quickRow,
              controller: _quick,
              focus: _quickFocus,
              onSubmit: () => unawaited(_addTask(taskFolder.id)),
            ),
          ),
        ),
    ];
    if (notes == null) {
      // still reading the notes: nothing yet (no empty state that flashes)
    } else if (notes.isEmpty && !searching && folder == null) {
      children.add(
        _Empty(
          key: const Key('notes.empty'),
          icon: NoteIcons.note,
          title: l.notesEmptyTitle,
          body: l.notesEmptyBody,
        ),
      );
    } else if (taskFolder != null) {
      if (taskList.isEmpty) {
        children.add(
          _Empty(
            key: const Key('notes.emptyFolder'),
            icon: NoteIcons.checklistFolder,
            title: l.notesEmptyFolder(taskFolder.name),
            body: l.notesEmptyFolderTasks,
          ),
        );
      } else {
        addSections(children, taskList.open);
        if (taskList.done.isNotEmpty) {
          children.add(
            _DoneRow(
              key: _doneRow,
              count: taskList.done.length,
              open: _doneOpen,
              onTap: () => setState(() => _doneOpen = !_doneOpen),
            ),
          );
          if (_doneOpen) children.add(grid(taskList.done, 'done'));
        }
      }
    } else if (sections.isEmpty && searching) {
      children.add(
        _Empty(
          key: const Key('notes.noResults'),
          icon: NoteIcons.searchOff,
          title: scope == null
              ? l.notesNoResults
              : l.notesNoResultsIn(scope.name),
          body: scope == null
              ? l.notesNoResultsBody(_query.text.trim())
              : l.notesNoResultsBodyIn(_query.text.trim()),
          action: scope == null
              ? null
              : OutlinedButton(
                  key: const Key('notes.searchAll'),
                  onPressed: () => setState(() => _allFolders = true),
                  child: Text(l.notesSearchAll),
                ),
        ),
      );
    } else if (sections.isEmpty && folder != null) {
      children.add(
        _Empty(
          key: const Key('notes.emptyFolder'),
          icon: NoteIcons.notesFolder,
          title: l.notesEmptyFolder(folder.name),
          body: l.notesEmptyFolderNotes,
        ),
      );
    } else {
      addSections(children, sections);
    }

    final allPinned =
        _selected.isNotEmpty &&
        (notes ?? const <NoteRow>[])
            .where((n) => _selected.contains(n.id))
            .every((n) => n.pinned);
    return PopScope(
      // Back ends Select mode, closes the quick-add row
      canPop: !_selecting && !_quickAdd,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) return;
        if (_selecting) {
          _endSelect();
        } else if (_quickAdd) {
          _closeQuickAdd();
        }
      },
      child: Scaffold(
        appBar: _selecting
            ? _SelectionBar(
                count: _selected.length,
                allPinned: allPinned,
                onClose: _endSelect,
                onPin: () => unawaited(_pinSelected()),
                onMove: () => unawaited(_moveSelected()),
                onDelete: () => unawaited(_deleteSelected()),
                onSelectAll: () => setState(
                  () => _selected.addAll([for (final n in shown) n.id]),
                ),
                onDuplicate: () => unawaited(_duplicateSelected()),
              )
            : SubPageBar(
                title: l.notesTitle,
                actions: [
                  PopupMenuButton<_NotesMenu>(
                    key: const Key('notes.menu'),
                    tooltip: MaterialLocalizations.of(context).showMenuTooltip,
                    icon: const SymbolIcon(DelveIcons.moreVert),
                    onSelected: _menu,
                    itemBuilder: (_) => [
                      PopupMenuItem(
                        key: const Key('notes.menu.folders'),
                        value: _NotesMenu.folders,
                        child: Text(l.notesFolders),
                      ),
                      PopupMenuItem(
                        key: const Key('notes.menu.trash'),
                        value: _NotesMenu.trash,
                        child: Text(l.notesTrash),
                      ),
                      PopupMenuItem(
                        key: const Key('notes.menu.select'),
                        value: _NotesMenu.select,
                        child: Text(l.notesSelect),
                      ),
                    ],
                  ),
                ],
              ),
        body: Stack(
          children: [
            Positioned.fill(
              // the list's box: a flying task stays inside it (N1138)
              child: KeyedSubtree(
                key: _listArea,
                child: DelveRefresh(
                  onRefresh: _pull,
                  items: () =>
                      ref.read(liveNotesProvider).value?.map((n) => n.id) ??
                      const <String>[],
                  child: ListView(
                    key: const Key('notes.list'),
                    physics: const AlwaysScrollableScrollPhysics(),
                    // clear of the new-note button
                    padding: EdgeInsets.only(
                      bottom:
                          DelveNotes.fab +
                          DelveNotes.fabBottom +
                          DelveTokens.space4 +
                          bottom,
                    ),
                    children: children,
                  ),
                ),
              ),
            ),
            Positioned(
              right: DelveNotes.fabRight,
              bottom: DelveNotes.fabBottom + bottom,
              // it leaves while the keyboard is up, in Select mode and while
              // the quick-add row is open
              child: IgnorePointer(
                ignoring: !fabShown,
                child: AnimatedOpacity(
                  opacity: fabShown ? 1 : 0,
                  duration: DelveTokens.short,
                  curve: DelveTokens.shortCurve,
                  child: AnimatedScale(
                    scale: fabShown ? 1 : 0.6,
                    duration: DelveTokens.short,
                    curve: DelveTokens.shortCurve,
                    child: _NewNoteButton(
                      key: _fab,
                      onPressed: () => _new(folder),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Select mode's bar over the title row (38-10): × · “3 selected” (Jost 500,
/// 20 / 26, tabular) · Pin · Move · Delete · ⋮ (Select all, Duplicate).
class _SelectionBar extends StatelessWidget implements PreferredSizeWidget {
  const _SelectionBar({
    required this.count,
    required this.allPinned,
    required this.onClose,
    required this.onPin,
    required this.onMove,
    required this.onDelete,
    required this.onSelectAll,
    required this.onDuplicate,
  });

  final int count;
  final bool allPinned;
  final VoidCallback onClose;
  final VoidCallback onPin;
  final VoidCallback onMove;
  final VoidCallback onDelete;
  final VoidCallback onSelectAll;
  final VoidCallback onDuplicate;

  @override
  Size get preferredSize => const Size.fromHeight(DelveTokens.topBar);

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final cs = context.colors;
    final some = count > 0;
    return AppBar(
      key: const Key('notes.selectBar'),
      backgroundColor: cs.surface,
      notificationPredicate: (_) => false,
      leading: IconButton(
        key: const Key('notes.select.close'),
        tooltip: MaterialLocalizations.of(context).closeButtonTooltip,
        icon: const SymbolIcon(DelveIcons.close),
        onPressed: onClose,
      ),
      titleSpacing: 0,
      title: Text(
        l.notesSelected(count),
        key: const Key('notes.select.count'),
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: context.text.titleLarge!.copyWith(
          fontFeatures: const [FontFeature.tabularFigures()],
        ),
      ),
      actions: [
        IconButton(
          key: const Key('notes.select.pin'),
          tooltip: allPinned ? l.notesUnpin : l.notesPin,
          icon: SymbolIcon(NoteIcons.pin, filled: allPinned),
          onPressed: some ? onPin : null,
        ),
        IconButton(
          key: const Key('notes.select.move'),
          tooltip: l.notesMove,
          icon: const SymbolIcon(NoteIcons.move),
          onPressed: some ? onMove : null,
        ),
        IconButton(
          key: const Key('notes.select.delete'),
          tooltip: l.notesDelete,
          icon: const SymbolIcon(NoteIcons.delete),
          onPressed: some ? onDelete : null,
        ),
        PopupMenuButton<String>(
          key: const Key('notes.select.more'),
          tooltip: MaterialLocalizations.of(context).showMenuTooltip,
          icon: const SymbolIcon(DelveIcons.moreVert),
          onSelected: (v) => v == 'all' ? onSelectAll() : onDuplicate(),
          itemBuilder: (_) => [
            PopupMenuItem(
              key: const Key('notes.select.all'),
              value: 'all',
              child: Text(l.notesSelectAll),
            ),
            PopupMenuItem(
              key: const Key('notes.select.duplicate'),
              value: 'duplicate',
              enabled: some,
              child: Text(l.notesDuplicate),
            ),
          ],
        ),
      ],
      actionsPadding: const EdgeInsets.only(right: DelveTokens.space1),
    );
  }
}

/// A task's card in a Checklist folder's view; [hidden] while it flies –
/// its place kept, nothing to see or touch (N1138).
class _TaskSlot extends StatelessWidget {
  const _TaskSlot({super.key, required this.hidden, required this.child});

  final bool hidden;
  final Widget child;

  @override
  Widget build(BuildContext context) => IgnorePointer(
    ignoring: hidden,
    child: Opacity(opacity: hidden ? 0 : 1, child: child),
  );
}

/// A part of the page that opens as [flight] goes: its height grows with
/// the way, its content shows when it has landed (null: there).
/// [waiting]: it is about to (closed, not shown). The same widgets either
/// way – what is inside keeps its state.
class _Opening extends StatelessWidget {
  const _Opening({
    required this.flight,
    required this.waiting,
    required this.child,
  });

  final NoteFlight? flight;
  final bool waiting;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final f = flight;
    final way = f?.progress ?? kAlwaysCompleteAnimation;
    return AnimatedBuilder(
      animation: way,
      builder: (context, child) {
        final open = f == null && !waiting;
        return ClipRect(
          child: Align(
            alignment: Alignment.topCenter,
            heightFactor: open ? 1 : (waiting ? 0 : way.value.clamp(0.0, 1.0)),
            child: Opacity(opacity: open ? 1 : 0, child: child),
          ),
        );
      },
      child: child,
    );
  }
}

/// The quick-add row on its way out of the new-note button: the ink disc
/// (radius 30) turns into the row's outline (radius 12, 1 dp `signal`, no
/// fill) – the ink gone by 40 % of the way.
class _QuickAddGrowing extends StatelessWidget {
  const _QuickAddGrowing({required this.t});

  final double t;

  @override
  Widget build(BuildContext context) {
    final cs = context.colors;
    final d = context.delve;
    final w = t.clamp(0.0, 1.0);
    final ink = (1 - w / 0.4).clamp(0.0, 1.0);
    return DecoratedBox(
      decoration: BoxDecoration(
        color: cs.primary.withValues(alpha: ink),
        borderRadius: BorderRadius.circular(
          DelveNotes.fab / 2 + (DelveNotes.cardRadius - DelveNotes.fab / 2) * w,
        ),
        border: Border.all(
          color: d.signal.withValues(alpha: w),
          width: DelveTokens.hairline,
        ),
      ),
    );
  }
}

/// A task card that drops in (a task just added from the quick-add row):
/// from 16 dp above, faded, onto its place; any other card is simply there.
class _DropIn extends StatelessWidget {
  const _DropIn({required this.fresh, required this.child});

  final bool fresh;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final reduced = MediaQuery.disableAnimationsOf(context);
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: fresh && !reduced ? 0.0 : 1.0, end: 1.0),
      duration: const Duration(milliseconds: 220),
      curve: DelveTokens.shortCurve,
      builder: (context, t, child) => Opacity(
        opacity: t,
        child: Transform.translate(
          offset: Offset(0, -16 * (1 - t)),
          child: child,
        ),
      ),
      child: child,
    );
  }
}

/// “Done · 3” under the open tasks (44 dp): `chevron_right` (closed) or
/// `expand_more` (open) 20 + the count (labelLarge 13 / 18, `text-muted`).
class _DoneRow extends StatelessWidget {
  const _DoneRow({
    super.key,
    required this.count,
    required this.open,
    required this.onTap,
  });

  final int count;
  final bool open;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final d = context.delve;
    return Padding(
      padding: const EdgeInsets.only(top: DelveTokens.space2),
      child: Semantics(
        button: true,
        expanded: open,
        child: InkWell(
          key: const Key('notes.done'),
          onTap: onTap,
          child: SizedBox(
            height: DelveNotes.doneRow,
            child: Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: DelveTokens.space4,
              ),
              child: Row(
                children: [
                  SymbolIcon(
                    open ? NoteIcons.expand : DelveIcons.chevronRight,
                    size: DelveTokens.iconMd,
                    color: d.textMuted,
                  ),
                  const SizedBox(width: DelveTokens.space2),
                  RollingLine(
                    l.notesDone(count),
                    textKey: const Key('notes.doneCount'),
                    style: context.text.labelLarge!.copyWith(
                      fontSize: 13,
                      height: 18 / 13,
                      color: d.textMuted,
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

/// The quick-add row of a Checklist folder: 52 high, radius 12, 1 dp
/// `signal`, no fill – a 26 dp ring in `textDisabled`, the field, and
/// `keyboard_return`. Enter adds the task and keeps it open; an empty Enter
/// or Back closes it.
class _QuickAdd extends StatelessWidget {
  const _QuickAdd({
    super.key,
    required this.controller,
    required this.focus,
    required this.onSubmit,
  });

  final TextEditingController controller;
  final FocusNode focus;
  final VoidCallback onSubmit;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final cs = context.colors;
    final d = context.delve;
    final style = context.text.bodyLarge!.copyWith(color: cs.onSurface);
    return Container(
      key: const Key('notes.quickAdd'),
      height: DelveNotes.quickAddHeight,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(DelveNotes.cardRadius),
        border: Border.all(color: d.signal, width: DelveTokens.hairline),
      ),
      padding: const EdgeInsets.symmetric(horizontal: 13),
      child: Row(
        children: [
          Container(
            width: DelveNotes.quickAddRing,
            height: DelveNotes.quickAddRing,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(
                color: d.textDisabled,
                width: DelveNotes.taskCheckStroke,
              ),
            ),
          ),
          const SizedBox(width: DelveNotes.taskGap),
          Expanded(
            child: TextField(
              key: const Key('notes.quickAddField'),
              controller: controller,
              focusNode: focus,
              autofocus: true,
              maxLength: kNoteTitleMax,
              textCapitalization: TextCapitalization.sentences,
              textInputAction: TextInputAction.done,
              style: style,
              decoration: InputDecoration(
                hintText: l.notesQuickAddHint,
                hintStyle: style.copyWith(color: d.textMuted),
                border: InputBorder.none,
                enabledBorder: InputBorder.none,
                focusedBorder: InputBorder.none,
                filled: false,
                isDense: true,
                contentPadding: EdgeInsets.zero,
                counterText: '',
              ),
              // the keyboard stays: the next task comes right after
              onEditingComplete: () {},
              onSubmitted: (_) => onSubmit(),
            ),
          ),
          SymbolIcon(
            NoteIcons.enter,
            size: DelveTokens.iconMd,
            color: d.textMuted,
          ),
        ],
      ),
    );
  }
}

/// The search (Delve's, not the screenshot's): 48 high, `surface-1`,
/// radius 12, `search` 20 + “Search notes”; focused, a 1 dp `signal`
/// border and `close` at its end (it clears the search and lets go).
class _SearchField extends StatelessWidget {
  const _SearchField({
    required this.controller,
    required this.focus,
    required this.onClose,
  });

  final TextEditingController controller;
  final FocusNode focus;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final cs = context.colors;
    final d = context.delve;
    final open = focus.hasFocus || controller.text.isNotEmpty;
    final style = context.text.bodyLarge!.copyWith(color: cs.onSurface);
    // I1c (iOS): a touch on close keeps it the field's
    return TextFieldTapRegion(
      child: Container(
        key: const Key('notes.searchBox'),
        height: DelveNotes.searchHeight,
        decoration: BoxDecoration(
          color: cs.surfaceContainerLow,
          borderRadius: BorderRadius.circular(DelveNotes.searchRadius),
          border: Border.all(
            color: focus.hasFocus ? d.signal : Colors.transparent,
            width: DelveTokens.hairline,
          ),
        ),
        child: Row(
          children: [
            const SizedBox(width: 14),
            SymbolIcon(
              DelveIcons.search,
              size: DelveNotes.searchIcon,
              color: d.textMuted,
            ),
            const SizedBox(width: DelveTokens.space3),
            Expanded(
              child: TextField(
                key: const Key('notes.search'),
                controller: controller,
                focusNode: focus,
                textInputAction: TextInputAction.search,
                style: style,
                decoration: InputDecoration(
                  hintText: l.notesSearchHint,
                  hintStyle: style.copyWith(color: d.textMuted),
                  border: InputBorder.none,
                  enabledBorder: InputBorder.none,
                  focusedBorder: InputBorder.none,
                  filled: false,
                  isDense: true,
                  contentPadding: EdgeInsets.zero,
                ),
              ),
            ),
            if (open)
              IconButton(
                key: const Key('notes.searchClose'),
                tooltip: l.notesSearchClose,
                onPressed: onClose,
                icon: const SymbolIcon(
                  DelveIcons.close,
                  size: DelveTokens.iconMd,
                ),
              )
            else
              const SizedBox(width: DelveTokens.space3),
          ],
        ),
      ),
    );
  }
}

/// The folder chips: one row that scrolls – All · the folders in their
/// order · `+` (New folder). The selected one is `accent-container`, no
/// check; a Checklist folder's chip has the `checklist` glyph.
class _FolderChips extends StatelessWidget {
  const _FolderChips({
    required this.folders,
    required this.selected,
    required this.onSelect,
    required this.onAdd,
  });

  final List<NoteFolderRow> folders;
  final String? selected;
  final ValueChanged<String?> onSelect;
  final VoidCallback onAdd;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    return SizedBox(
      height: DelveNotes.chipHeight,
      child: SingleChildScrollView(
        key: const Key('notes.chips'),
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(
          horizontal: DelveNotes.searchMargin,
        ),
        child: Row(
          children: [
            DelveFilterChip(
              key: const Key('notes.chip.all'),
              selected: selected == null,
              icon: null,
              label: l.notesAll,
              semantics: l.notesAllLabel,
              onTap: () => onSelect(null),
            ),
            for (final f in folders) ...[
              const SizedBox(width: DelveNotes.chipGap),
              DelveFilterChip(
                key: Key('notes.chip.${f.id}'),
                selected: selected == f.id,
                icon: NoteKind.of(f.kind) == NoteKind.checklist
                    ? NoteIcons.checklistFolder
                    : null,
                label: f.name,
                semantics: l.notesChipLabel(f.name),
                onTap: () => onSelect(f.id),
              ),
            ],
            const SizedBox(width: DelveNotes.chipGap),
            _AddChip(onTap: onAdd),
          ],
        ),
      ),
    );
  }
}

/// The chip row's `+`: straight to New folder.
class _AddChip extends StatelessWidget {
  const _AddChip({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final cs = context.colors;
    return Semantics(
      button: true,
      label: l.notesNewFolder,
      excludeSemantics: true,
      child: Material(
        color: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(DelveTokens.rsm),
          side: BorderSide(color: cs.outlineVariant),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          key: const Key('notes.chip.add'),
          onTap: onTap,
          child: SizedBox(
            width: DelveNotes.chipHeight + DelveTokens.space2,
            height: DelveNotes.chipHeight,
            child: Center(
              child: SymbolIcon(
                DelveIcons.add,
                size: 18,
                color: cs.onSurfaceVariant,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The new-note button: the ink FAB (60, round), the [ContainerSource] a
/// new note grows out of – the window the page's colour at once (as New
/// watch's, 2335).
class _NewNoteButton extends StatelessWidget {
  const _NewNoteButton({super.key, required this.onPressed});

  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final cs = context.colors;
    return Tooltip(
      message: l.notesNew,
      child: Semantics(
        button: true,
        label: l.notesNew,
        excludeSemantics: true,
        child: ContainerSource(
          id: notesNewSource,
          radius: DelveNotes.fab / 2,
          color: cs.surface,
          child: Material(
            color: cs.primary,
            shape: const CircleBorder(),
            elevation: DelveTokens.materialElevation1,
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              key: const Key('notes.new'),
              onTap: onPressed,
              child: SizedBox.square(
                dimension: DelveNotes.fab,
                child: Center(
                  child: SymbolIcon(DelveIcons.add, color: cs.onPrimary),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// An empty state: the glyph (48, `textDisabled`), a title (Jost 500,
/// 18 / 24), a line, and an action under it.
class _Empty extends StatelessWidget {
  const _Empty({
    super.key,
    required this.icon,
    required this.title,
    required this.body,
    this.action,
  });

  final IconData icon;
  final String title;
  final String body;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    final cs = context.colors;
    final d = context.delve;
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        DelveTokens.space8,
        DelveTokens.space8 + DelveTokens.space4,
        DelveTokens.space8,
        0,
      ),
      child: Column(
        children: [
          SymbolIcon(icon, size: 48, color: d.textDisabled),
          const SizedBox(height: DelveTokens.space4),
          Text(
            title,
            textAlign: TextAlign.center,
            style: context.text.titleLarge!.copyWith(
              fontSize: 18,
              height: 24 / 18,
            ),
          ),
          const SizedBox(height: DelveTokens.space2),
          Text(
            body,
            textAlign: TextAlign.center,
            style: context.text.bodyMedium!.copyWith(
              color: cs.onSurfaceVariant,
            ),
          ),
          if (action case final a?) ...[
            const SizedBox(height: DelveTokens.space4),
            a,
          ],
        ],
      ),
    );
  }
}
