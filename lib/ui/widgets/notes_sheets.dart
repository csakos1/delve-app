import 'package:flutter/material.dart';

import '../../api/models/notes.dart';
import '../../app/layout.dart';
import '../../haptics/haptics.dart';
import '../../l10n/app_localizations.dart';
import '../../notes/notes_database.dart';
import '../../notes/notes_repository.dart';
import '../../theme/delve_notes.dart';
import '../../theme/delve_theme.dart';
import '../desktop/layers.dart' show showDesktopDialog;
import 'delve_sheet.dart';
import 'note_card.dart';
import 'page_scaffolds.dart';

// The Notes sheets and dialogs (J4a, J4b): New folder, Move to, Rename,
// Delete folder, Empty the Trash. J7b (N1156): in the desktop layout New
// folder and Move to are the Workbench's dialog – it has no bottom sheet.

/// A new folder as the sheet gives it.
typedef NewNoteFolder = ({String name, NoteKind kind});

/// New folder (38-13): the name and the type – Notes (“Ordinary notes”) or
/// Checklist (“Every note is a task”) – Cancel · Create. A plain sheet: one
/// types in it (Ákos 12-06).
Future<NewNoteFolder?> showNewNoteFolder(BuildContext context) =>
    DesktopLayout.of(context)
    ? showDesktopDialog<NewNoteFolder>(
        context,
        // its field takes the focus
        takeFocus: false,
        builder: (_) => const _NewFolderSheet(dialog: true),
      )
    : showModalBottomSheet<NewNoteFolder>(
        context: context,
        isScrollControlled: true,
        useSafeArea: true,
        builder: (_) => const _NewFolderSheet(),
      );

class _NewFolderSheet extends StatefulWidget {
  const _NewFolderSheet({this.dialog = false});

  /// The desktop's dialog: its own room above the title (no sheet's top).
  final bool dialog;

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
        widget.dialog ? DelveTokens.space6 : DelveTokens.space2,
        DelveTokens.space6,
        DelveTokens.space6 +
            (widget.dialog ? 0 : MediaQuery.viewInsetsOf(context).bottom),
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
          borderRadius: BorderRadius.circular(DelveNotes.typeCardRadius),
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

/// What the Move to sheet gives: a folder's id, or [newFolder].
const String kMoveToNewFolder = '+new';

/// Move to (38-14): the folders, 52 dp rows – the glyph and the name; the
/// current one says “current” with a `signal` check – a hairline, then
/// **New folder**. [current]: the folder the notes are in (null: several).
/// Gives the folder's id or [kMoveToNewFolder].
Future<String?> showMoveToFolder(
  BuildContext context, {
  required List<NoteFolderRow> folders,
  String? current,
}) => DesktopLayout.of(context)
    ? showDesktopDialog<String>(
        context,
        width: _moveToDialogWidth,
        builder: (context) =>
            _moveTo(context, folders: folders, current: current, dialog: true),
      )
    : showDelveSheet<String>(
        context: context,
        showDragHandle: true,
        isScrollControlled: true,
        builder: (context) =>
            _moveTo(context, folders: folders, current: current),
      );

/// The desktop's Move to dialog is this wide (J7b).
const double _moveToDialogWidth = 360;

/// Move to's list: the sheet's on the phone, the dialog's on the desktop
/// ([dialog]: its own room above the title, as the sheet's handle gives).
Widget _moveTo(
  BuildContext context, {
  required List<NoteFolderRow> folders,
  required String? current,
  bool dialog = false,
}) {
  final l = AppLocalizations.of(context);
  final cs = context.colors;
  final d = context.delve;
  Widget row({
    required Key key,
    required IconData icon,
    required String name,
    required VoidCallback? onTap,
    bool here = false,
  }) => InkWell(
    key: key,
    onTap: onTap,
    child: SizedBox(
      height: DelveNotes.moveRow,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: DelveTokens.space5),
        child: Row(
          children: [
            SymbolIcon(icon, size: 22, color: cs.onSurfaceVariant),
            const SizedBox(width: DelveTokens.space4),
            Expanded(
              child: Text(
                name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: context.text.bodyLarge,
              ),
            ),
            if (here) ...[
              Text(
                l.notesCurrent,
                style: context.text.labelMedium!.copyWith(color: d.textMuted),
              ),
              const SizedBox(width: DelveTokens.space2),
              SymbolIcon(DelveIcons.check, size: 20, color: d.signal),
            ],
          ],
        ),
      ),
    ),
  );
  return SafeArea(
    child: ConstrainedBox(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.sizeOf(context).height * 0.8,
      ),
      child: SingleChildScrollView(
        key: const Key('notes.moveTo'),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: EdgeInsets.fromLTRB(
                DelveTokens.space5,
                dialog ? DelveTokens.space5 : 0,
                DelveTokens.space5,
                DelveTokens.space2,
              ),
              child: Text(l.notesMoveTo, style: context.text.titleLarge),
            ),
            for (final f in folders)
              row(
                key: Key('notes.moveTo.${f.id}'),
                icon: NoteKind.of(f.kind) == NoteKind.checklist
                    ? NoteIcons.checklistFolder
                    : NoteIcons.notesFolder,
                name: f.name,
                here: f.id == current,
                onTap: f.id == current
                    ? null
                    : () => Navigator.of(context).pop(f.id),
              ),
            const Divider(height: DelveTokens.hairline),
            row(
              key: const Key('notes.moveTo.new'),
              icon: DelveIcons.add,
              name: l.notesNewFolder,
              onTap: () => Navigator.of(context).pop(kMoveToNewFolder),
            ),
            const SizedBox(height: DelveTokens.space2),
          ],
        ),
      ),
    ),
  );
}

/// Rename a folder: one field, Cancel · Save. Gives the clean name.
Future<String?> showRenameNoteFolder(BuildContext context, String name) =>
    showDialog<String>(
      context: context,
      builder: (_) => _RenameDialog(name: name),
    );

class _RenameDialog extends StatefulWidget {
  const _RenameDialog({required this.name});

  final String name;

  @override
  State<_RenameDialog> createState() => _RenameDialogState();
}

class _RenameDialogState extends State<_RenameDialog> {
  late final _name = TextEditingController(text: widget.name);

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  String get _clean => _name.text.replaceAll(RegExp(r'\s+'), ' ').trim();

  void _save() {
    final name = _clean;
    if (name.isEmpty) return;
    Navigator.of(context).pop(name);
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    return AlertDialog(
      key: const Key('notes.rename'),
      title: Text(l.notesRenameTitle),
      content: TextField(
        key: const Key('notes.renameField'),
        controller: _name,
        autofocus: true,
        maxLength: kNoteFolderNameMax,
        textCapitalization: TextCapitalization.sentences,
        decoration: InputDecoration(
          labelText: l.notesFolderName,
          counterText: '',
        ),
        onChanged: (_) => setState(() {}),
        onSubmitted: (_) => _save(),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(l.cancel),
        ),
        TextButton(
          key: const Key('notes.renameSave'),
          onPressed: _clean.isEmpty ? null : _save,
          child: Text(l.notesSave),
        ),
      ],
    );
  }
}

/// Delete a folder (38-12): “Delete ‘Lola’?” · “Its 6 notes are not
/// deleted.” · the row “Move 6 notes to Notes” · Cancel · **Delete folder**
/// (`alert-fg`). True to delete.
Future<bool> confirmDeleteNoteFolder(
  BuildContext context, {
  required String name,
  required int notes,
  required String into,
}) async {
  final ok = await showDialog<bool>(
    context: context,
    builder: (context) {
      final l = AppLocalizations.of(context);
      final cs = context.colors;
      final d = context.delve;
      return AlertDialog(
        key: const Key('notes.deleteFolder'),
        title: Text(l.notesDeleteFolderTitle(name)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(l.notesDeleteFolderBody(notes)),
            if (notes > 0) ...[
              const SizedBox(height: DelveTokens.space4),
              Row(
                children: [
                  SymbolIcon(
                    NoteIcons.move,
                    size: DelveTokens.iconMd,
                    color: cs.onSurfaceVariant,
                  ),
                  const SizedBox(width: DelveTokens.space3),
                  Expanded(
                    child: Text(
                      l.notesDeleteFolderMove(notes, into),
                      style: context.text.bodyMedium!.copyWith(
                        color: cs.onSurface,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: Text(l.cancel),
          ),
          FilledButton(
            key: const Key('notes.deleteFolderConfirm'),
            style: FilledButton.styleFrom(
              backgroundColor: d.alertFg,
              foregroundColor: cs.onError,
            ),
            onPressed: () => Navigator.of(context).pop(true),
            child: Text(l.notesDeleteFolder),
          ),
        ],
      );
    },
  );
  return ok ?? false;
}

/// Empty the Trash: “Empty the Trash?” · how many go for good · Cancel ·
/// **Delete for good** (`alert-fg`). True to empty.
Future<bool> confirmEmptyNotesTrash(BuildContext context, int notes) async {
  final ok = await showDialog<bool>(
    context: context,
    builder: (context) {
      final l = AppLocalizations.of(context);
      return AlertDialog(
        key: const Key('notes.emptyTrash'),
        title: Text(l.notesEmptyTrashTitle),
        content: Text(l.notesEmptyTrashBody(notes)),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: Text(l.cancel),
          ),
          TextButton(
            key: const Key('notes.emptyTrashConfirm'),
            style: TextButton.styleFrom(foregroundColor: context.delve.alertFg),
            onPressed: () => Navigator.of(context).pop(true),
            child: Text(l.notesDeleteForGood),
          ),
        ],
      );
    },
  );
  return ok ?? false;
}
