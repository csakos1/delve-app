import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../api/models/notes.dart';
import '../../app/layout.dart';
import '../../haptics/haptics.dart';
import '../../l10n/app_localizations.dart';
import '../../notes/notes_database.dart';
import '../../notes/notes_list.dart';
import '../../notes/notes_providers.dart';
import '../../notes/notes_repository.dart';
import '../../theme/delve_notes.dart';
import '../../theme/delve_theme.dart';
import '../desktop/desktop_page.dart' show DesktopSubPage;
import '../widgets/note_card.dart';
import '../widgets/notes_sheets.dart';
import '../widgets/page_scaffolds.dart';

/// The folders (38-11, J4b): ⋮ → Folders on the Notes page. `SubPageBar`
/// “Folders” with `add`; one card of 56 dp rows – the drag handle, the type
/// glyph, the name (“default” under the default one), how many notes, ⋮
/// (Rename · Change to Checklist / Notes · Delete). The handle reorders
/// (`pickUp`, `segment 0.4` per place passed, `drop`); the chips follow.
/// The default folder can be renamed, not deleted; a deleted folder's notes
/// go to it.
class NotesFoldersScreen extends ConsumerStatefulWidget {
  const NotesFoldersScreen({super.key});

  @override
  ConsumerState<NotesFoldersScreen> createState() => _NotesFoldersScreenState();
}

class _NotesFoldersScreenState extends ConsumerState<NotesFoldersScreen> {
  /// A drag: where it began, the place it is over now.
  int? _dragFrom;
  int _slot = 0;
  double _downY = 0;

  NotesRepository get _repo => ref.read(notesRepositoryProvider);

  Future<void> _add() async {
    final made = await showNewNoteFolder(context);
    if (made == null) return;
    try {
      await _repo.createFolder(made.name, kind: made.kind);
    } on NoteFolderNameEmpty {
      // the sheet does not let an empty name through
    }
  }

  Future<void> _rename(NoteFolderRow f) async {
    final name = await showRenameNoteFolder(context, f.name);
    if (name == null) return;
    try {
      await _repo.renameFolder(f.id, name);
    } on NoteFolderNameEmpty {
      // the dialog does not let an empty name through
    }
  }

  Future<void> _kind(NoteFolderRow f) async {
    context.haptic(HapticRecipe.segment);
    final checklist = NoteKind.of(f.kind) == NoteKind.checklist;
    await _repo.setFolderKind(
      f.id,
      checklist ? NoteKind.notes : NoteKind.checklist,
    );
  }

  Future<void> _delete(NoteFolderRow f, int notes, String into) async {
    final ok = await confirmDeleteNoteFolder(
      context,
      name: f.name,
      notes: notes,
      into: into,
    );
    if (!ok || !mounted) return;
    context.haptic(HapticRecipe.whoosh);
    await _repo.deleteFolder(f.id);
  }

  void _started(int index) {
    _dragFrom = index;
    _slot = index;
    context.haptic(HapticRecipe.pickUp);
  }

  /// The finger moved while a row is held: a tick per place passed.
  void _dragged(PointerMoveEvent e, int count) {
    final from = _dragFrom;
    if (from == null) return;
    final slot = (from + ((e.position.dy - _downY) / DelveNotes.managerRow))
        .round()
        .clamp(0, count - 1);
    if (slot == _slot) return;
    _slot = slot;
    context.haptic(HapticRecipe.segment, strength: 0.4);
  }

  Future<void> _reorder(List<NoteFolderRow> folders, int from, int to) async {
    final at = to > from ? to - 1 : to;
    _dragFrom = null;
    if (at == from) return;
    context.haptic(HapticRecipe.drop);
    final ids = [for (final f in folders) f.id];
    final moved = ids.removeAt(from);
    ids.insert(at, moved);
    await _repo.reorderFolders(ids);
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final cs = context.colors;
    final d = context.delve;
    final folders =
        ref.watch(noteFoldersProvider).value ?? const <NoteFolderRow>[];
    final counts = <String, int>{};
    for (final n in ref.watch(liveNotesProvider).value ?? const <NoteRow>[]) {
      counts[n.folderId] = (counts[n.folderId] ?? 0) + 1;
    }
    final fallback = folders.where((f) => f.isDefault).firstOrNull;
    final defaultName = fallback?.name ?? kDefaultNoteFolderName;
    final desktop = DesktopLayout.of(context);
    final add = IconButton(
      key: const Key('notes.folders.add'),
      tooltip: l.notesNewFolder,
      icon: SymbolIcon(
        DelveIcons.add,
        size: desktop ? DelveDesktop.iconButtonIcon : DelveTokens.iconLg,
      ),
      onPressed: () => unawaited(_add()),
    );
    final body = ListView(
      key: const Key('notes.folders'),
      padding: const EdgeInsets.fromLTRB(
        DelveTokens.space4,
        SubPageBar.contentTop,
        DelveTokens.space4,
        DelveTokens.space8,
      ),
      children: [
        Material(
          color: cs.surfaceContainerLow,
          borderRadius: BorderRadius.circular(DelveTokens.rlg),
          clipBehavior: Clip.antiAlias,
          child: Listener(
            onPointerDown: (e) => _downY = e.position.dy,
            onPointerMove: (e) => _dragged(e, folders.length),
            child: ReorderableListView(
              key: const Key('notes.folders.list'),
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              buildDefaultDragHandles: false,
              onReorderStart: _started,
              onReorderEnd: (_) => _dragFrom = null,
              onReorder: (from, to) => unawaited(_reorder(folders, from, to)),
              proxyDecorator: (child, _, _) => Material(
                color: cs.surfaceContainer,
                elevation: DelveTokens.materialElevation1,
                borderRadius: BorderRadius.circular(DelveTokens.rmd),
                child: child,
              ),
              children: [
                for (final (i, f) in folders.indexed)
                  _FolderRow(
                    key: ValueKey('notes.folder.${f.id}'),
                    index: i,
                    folder: f,
                    notes: counts[f.id] ?? 0,
                    onRename: () => unawaited(_rename(f)),
                    onKind: () => unawaited(_kind(f)),
                    onDelete: f.isDefault
                        ? null
                        : () => unawaited(
                            _delete(f, counts[f.id] ?? 0, defaultName),
                          ),
                  ),
              ],
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(
            DelveTokens.space2,
            DelveTokens.space3,
            DelveTokens.space2,
            0,
          ),
          child: Text(
            l.notesFoldersNote(defaultName),
            key: const Key('notes.folders.note'),
            style: context.text.bodySmall!.copyWith(color: d.textMuted),
          ),
        ),
      ],
    );
    // J7a: on the desktop a page of the Notes area's content – the 48 dp
    // header with its back to the notes, the detail column
    if (desktop) {
      return DesktopSubPage(title: l.notesFolders, actions: [add], child: body);
    }
    return Scaffold(
      appBar: SubPageBar(title: l.notesFolders, actions: [add]),
      body: body,
    );
  }
}

/// What a folder row's ⋮ does.
enum _FolderAction { rename, kind, delete }

/// A folder (56 dp): `drag_indicator` 22 `textDisabled` · the type glyph 22
/// · the name (bodyLarge) and “default” (labelMedium `text-muted`) · the
/// note count (monoSmall) · ⋮ 44.
class _FolderRow extends StatelessWidget {
  const _FolderRow({
    super.key,
    required this.index,
    required this.folder,
    required this.notes,
    required this.onRename,
    required this.onKind,
    required this.onDelete,
  });

  final int index;
  final NoteFolderRow folder;
  final int notes;
  final VoidCallback onRename;
  final VoidCallback onKind;

  /// Null on the default folder.
  final VoidCallback? onDelete;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final cs = context.colors;
    final d = context.delve;
    final checklist = NoteKind.of(folder.kind) == NoteKind.checklist;
    return Material(
      type: MaterialType.transparency,
      child: SizedBox(
        height: DelveNotes.managerRow,
        child: Row(
          children: [
            ReorderableDragStartListener(
              key: Key('notes.folder.drag.${folder.id}'),
              index: index,
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: DelveTokens.space3,
                  vertical: DelveTokens.space4,
                ),
                child: SymbolIcon(
                  DelveIcons.dragIndicator,
                  size: 22,
                  color: d.textDisabled,
                ),
              ),
            ),
            SymbolIcon(
              checklist ? NoteIcons.checklistFolder : NoteIcons.notesFolder,
              size: 22,
              color: cs.onSurfaceVariant,
            ),
            const SizedBox(width: DelveTokens.space4),
            Expanded(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    folder.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: context.text.bodyLarge,
                  ),
                  if (folder.isDefault)
                    Text(
                      l.notesFolderDefault,
                      style: context.text.labelMedium!.copyWith(
                        color: d.textMuted,
                      ),
                    ),
                ],
              ),
            ),
            Text(
              '$notes',
              key: Key('notes.folder.count.${folder.id}'),
              style: DelveText.monoSmall.copyWith(color: d.textMuted),
            ),
            PopupMenuButton<_FolderAction>(
              key: Key('notes.folder.menu.${folder.id}'),
              tooltip: MaterialLocalizations.of(context).showMenuTooltip,
              icon: const SymbolIcon(DelveIcons.moreVert),
              onSelected: (a) {
                switch (a) {
                  case _FolderAction.rename:
                    onRename();
                  case _FolderAction.kind:
                    onKind();
                  case _FolderAction.delete:
                    onDelete?.call();
                }
              },
              itemBuilder: (_) => [
                PopupMenuItem(
                  key: const Key('notes.folder.rename'),
                  value: _FolderAction.rename,
                  child: Text(l.notesRename),
                ),
                PopupMenuItem(
                  key: const Key('notes.folder.kind'),
                  value: _FolderAction.kind,
                  child: Text(checklist ? l.notesToNotes : l.notesToChecklist),
                ),
                if (onDelete != null)
                  PopupMenuItem(
                    key: const Key('notes.folder.delete'),
                    value: _FolderAction.delete,
                    child: Text(
                      l.notesDelete,
                      style: TextStyle(color: d.alertFg),
                    ),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
