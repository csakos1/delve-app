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
import '../widgets/notes_masonry.dart';
import '../widgets/page_scaffolds.dart';

/// The [ContainerSource] id of the Notes page's new-note button: a new
/// note grows out of it (as New watch's chat, H5b).
const notesNewSource = 'notes.new';

/// A new folder as the sheet gives it.
typedef NewNoteFolder = ({String name, NoteKind kind});

/// 38 Notes (N1, round 18; J4a): a sub-page of More. Under the bar the
/// search (local, accent-insensitive: “halo” finds “háló”) and the folder
/// chips (All · the folders · `+`: New folder); then the notes in a
/// two-column staggered grid – “Pinned” first when there is a pinned one,
/// then “Others”, the newest change first. The new-note button (the ink
/// FAB) is at the bottom right; a new note grows out of it, a card opens
/// its note. A pull syncs with the computer.
///
/// The notes are the phone's (J3): everything here works with the computer
/// off.
class NotesScreen extends ConsumerStatefulWidget {
  const NotesScreen({super.key});

  @override
  ConsumerState<NotesScreen> createState() => _NotesScreenState();
}

class _NotesScreenState extends ConsumerState<NotesScreen> {
  /// The chip: a folder's id, null for All.
  String? _folder;

  /// The search's scope chip: every folder instead of the chip's.
  bool _allFolders = false;

  final _query = TextEditingController();
  final _focus = FocusNode(debugLabel: 'notes.search');

  @override
  void initState() {
    super.initState();
    _query.addListener(_changed);
    _focus.addListener(_changed);
  }

  @override
  void dispose() {
    _query.dispose();
    _focus.dispose();
    super.dispose();
  }

  void _changed() {
    if (mounted) setState(() {});
  }

  /// A pull: one sync now; false when it cannot (the computer is off, an
  /// older server) or failed.
  Future<bool> _pull() async {
    final sync = ref.read(notesSyncProvider.notifier);
    if (!sync.canSync) return false;
    await sync.syncNow();
    return ref.read(notesSyncProvider).failedAt == null;
  }

  void _open(NoteRow note) =>
      context.open(Routes.note(note.id), from: noteSource(note.id));

  void _new(String? folder) =>
      context.open(Routes.newNote(folder: folder), from: notesNewSource);

  void _select(String? folder) => setState(() => _folder = folder);

  Future<void> _newFolder() async {
    final made = await showNewNoteFolder(context);
    if (made == null || !mounted) return;
    try {
      final id = await ref
          .read(notesRepositoryProvider)
          .createFolder(made.name, kind: made.kind);
      if (mounted) setState(() => _folder = id);
    } on NoteFolderNameEmpty {
      // the sheet does not let an empty name through
    }
  }

  /// Close: the search empty, the scope back to the chip.
  void _closeSearch() {
    _allFolders = false;
    _query.clear();
    _focus.unfocus();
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
    final sections = notes == null
        ? const NotesSections()
        : notesSections(notes, folder: scope?.id, words: words, folders: byId);
    final keyboard = MediaQuery.viewInsetsOf(context).bottom > 0;
    final fabShown = !keyboard && !_focus.hasFocus;
    final bottom = MediaQuery.paddingOf(context).bottom;
    final now = DateTime.now();

    Widget grid(List<NoteRow> list, String name) => Padding(
      padding: const EdgeInsets.symmetric(horizontal: DelveNotes.gridMargin),
      child: NotesMasonry(
        key: Key('notes.grid.$name'),
        columns: DelveNotes.gridColumns,
        gap: DelveNotes.gridGap,
        spacing: DelveNotes.gridGap,
        children: [
          for (final n in list)
            NoteCard(
              key: ValueKey('note.${n.id}'),
              note: n,
              now: now,
              words: words,
              onTap: () => _open(n),
            ),
        ],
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
    ];
    if (notes == null) {
      // still reading the notes: nothing yet (no empty state that flashes)
    } else if (notes.isEmpty && !searching) {
      children.add(
        _Empty(
          key: const Key('notes.empty'),
          icon: NoteIcons.note,
          title: l.notesEmptyTitle,
          body: l.notesEmptyBody,
        ),
      );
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
      final checklist = NoteKind.of(folder.kind) == NoteKind.checklist;
      children.add(
        _Empty(
          key: const Key('notes.emptyFolder'),
          icon: checklist ? NoteIcons.checklistFolder : NoteIcons.notesFolder,
          title: l.notesEmptyFolder(folder.name),
          body: checklist ? l.notesEmptyFolderTasks : l.notesEmptyFolderNotes,
        ),
      );
    } else if (sections.pinned.isNotEmpty) {
      children
        ..add(label(l.notesPinned, 'pinned'))
        ..add(grid(sections.pinned, 'pinned'));
      if (sections.others.isNotEmpty) {
        children
          ..add(label(l.notesOthers, 'others'))
          ..add(grid(sections.others, 'others'));
      }
    } else {
      children
        ..add(const SizedBox(height: DelveTokens.space3))
        ..add(grid(sections.others, 'others'));
    }

    return Scaffold(
      appBar: SubPageBar(title: l.notesTitle),
      body: Stack(
        children: [
          Positioned.fill(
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
          Positioned(
            right: DelveNotes.fabRight,
            bottom: DelveNotes.fabBottom + bottom,
            // it leaves while the keyboard is up (the search, H5b's way)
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
                  child: _NewNoteButton(onPressed: () => _new(folder?.id)),
                ),
              ),
            ),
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
  const _NewNoteButton({required this.onPressed});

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

/// New folder (38-13): the name and the type – Notes (“Ordinary notes”) or
/// Checklist (“Every note is a task”) – Cancel · Create. A plain sheet: one
/// types in it (Ákos 12-06).
Future<NewNoteFolder?> showNewNoteFolder(BuildContext context) =>
    showModalBottomSheet<NewNoteFolder>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => const _NewFolderSheet(),
    );

class _NewFolderSheet extends StatefulWidget {
  const _NewFolderSheet();

  @override
  State<_NewFolderSheet> createState() => _NewFolderSheetState();
}

class _NewFolderSheetState extends State<_NewFolderSheet> {
  final _name = TextEditingController();
  NoteKind _kind = NoteKind.notes;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  String get _clean => _name.text.replaceAll(RegExp(r'\s+'), ' ').trim();

  void _create() {
    final name = _clean;
    if (name.isEmpty) return;
    Navigator.of(context).pop<NewNoteFolder>((name: name, kind: _kind));
  }

  void _type(NoteKind kind) {
    if (kind == _kind) return;
    context.haptic(HapticRecipe.segment);
    setState(() => _kind = kind);
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final d = context.delve;
    return Padding(
      padding: EdgeInsets.fromLTRB(
        DelveTokens.space6,
        DelveTokens.space2,
        DelveTokens.space6,
        DelveTokens.space6 + MediaQuery.viewInsetsOf(context).bottom,
      ),
      child: Column(
        key: const Key('notes.newFolder'),
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            l.notesNewFolder,
            style: context.text.titleLarge!.copyWith(
              fontSize: 22,
              height: 28 / 22,
            ),
          ),
          const SizedBox(height: DelveTokens.space4),
          TextField(
            key: const Key('notes.folderName'),
            controller: _name,
            autofocus: true,
            maxLength: kNoteFolderNameMax,
            textCapitalization: TextCapitalization.sentences,
            textInputAction: TextInputAction.done,
            decoration: InputDecoration(
              labelText: l.notesFolderName,
              counterText: '',
            ),
            onChanged: (_) => setState(() {}),
            onSubmitted: (_) => _create(),
          ),
          const SizedBox(height: DelveTokens.space4),
          Text(
            l.notesFolderType,
            style: context.text.labelMedium!.copyWith(color: d.textMuted),
          ),
          const SizedBox(height: DelveTokens.space2),
          IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(
                  child: _TypeCard(
                    key: const Key('notes.type.notes'),
                    icon: NoteIcons.notesFolder,
                    title: l.notesKindNotes,
                    body: l.notesKindNotesBody,
                    selected: _kind == NoteKind.notes,
                    onTap: () => _type(NoteKind.notes),
                  ),
                ),
                const SizedBox(width: DelveTokens.space2),
                Expanded(
                  child: _TypeCard(
                    key: const Key('notes.type.checklist'),
                    icon: NoteIcons.checklistFolder,
                    title: l.notesKindChecklist,
                    body: l.notesKindChecklistBody,
                    selected: _kind == NoteKind.checklist,
                    onTap: () => _type(NoteKind.checklist),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: DelveTokens.space6),
          Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              TextButton(
                key: const Key('notes.folderCancel'),
                onPressed: () => Navigator.of(context).pop(),
                child: Text(l.cancel),
              ),
              const SizedBox(width: DelveTokens.space2),
              FilledButton(
                key: const Key('notes.folderCreate'),
                onPressed: _clean.isEmpty ? null : _create,
                child: Text(l.notesCreate),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// A folder type's card: radius 12; the chosen one `accent-container`, no
/// check.
class _TypeCard extends StatelessWidget {
  const _TypeCard({
    super.key,
    required this.icon,
    required this.title,
    required this.body,
    required this.selected,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String body;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final cs = context.colors;
    final d = context.delve;
    final fg = selected ? cs.onPrimaryContainer : cs.onSurfaceVariant;
    return Semantics(
      selected: selected,
      button: true,
      label: '$title, $body',
      excludeSemantics: true,
      child: Material(
        color: selected ? cs.primaryContainer : Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(DelveTokens.rmd),
          side: selected
              ? BorderSide.none
              : BorderSide(color: cs.outlineVariant),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(DelveTokens.space3),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SymbolIcon(icon, size: 22, color: fg, filled: selected),
                const SizedBox(height: DelveTokens.space2),
                Text(
                  title,
                  style: context.text.titleSmall!.copyWith(
                    color: selected ? cs.onPrimaryContainer : cs.onSurface,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  body,
                  style: context.text.bodySmall!.copyWith(
                    color: selected ? cs.onPrimaryContainer : d.textMuted,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
