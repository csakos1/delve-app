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
import '../../theme/delve_notes.dart';
import '../../theme/delve_theme.dart';
import '../desktop/desktop_page.dart' show DesktopSubPage;
import '../widgets/note_card.dart';
import '../widgets/notes_masonry.dart';
import '../widgets/notes_sheets.dart';
import '../widgets/page_scaffolds.dart';

/// How long a note thrown away at [trashedAt] stays in the Trash, in whole
/// days rounded up (0: it goes today).
int noteDaysLeft(DateTime trashedAt, DateTime now) {
  final left = trashedAt.add(DelveNotes.trash).difference(now);
  if (left <= Duration.zero) return 0;
  return (left.inMinutes / Duration.minutesPerDay).ceil();
}

/// The Trash (38-21, J4b): ⋮ → Trash on the Notes page. `SubPageBar`
/// “Trash” with **Empty** (`alert-fg`), a line on how long notes stay, then
/// the cards in the grid, dimmed, each with “27 days left”. A tap opens a
/// two-row menu on the card: Restore · Delete for good.
class NotesTrashScreen extends ConsumerStatefulWidget {
  const NotesTrashScreen({super.key});

  @override
  ConsumerState<NotesTrashScreen> createState() => _NotesTrashScreenState();
}

class _NotesTrashScreenState extends ConsumerState<NotesTrashScreen> {
  void _snack(String text) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(text)));
  }

  Future<void> _empty(int count) async {
    final l = AppLocalizations.of(context);
    final ok = await confirmEmptyNotesTrash(context, count);
    if (!ok || !mounted) return;
    context.haptic(HapticRecipe.whoosh);
    final gone = await ref.read(notesRepositoryProvider).emptyTrash();
    if (mounted) _snack(l.notesDeletedForGood(gone));
  }

  /// The card's menu, on the card: Restore · Delete for good.
  Future<void> _menu(NoteRow note, BuildContext card) async {
    final l = AppLocalizations.of(context);
    final d = context.delve;
    final box = card.findRenderObject() as RenderBox?;
    final overlay =
        Overlay.of(context).context.findRenderObject() as RenderBox?;
    if (box == null || overlay == null) return;
    final rect = Rect.fromPoints(
      box.localToGlobal(Offset.zero, ancestor: overlay),
      box.localToGlobal(box.size.bottomRight(Offset.zero), ancestor: overlay),
    );
    final picked = await showMenu<String>(
      context: context,
      position: RelativeRect.fromRect(rect, Offset.zero & overlay.size),
      items: [
        PopupMenuItem(
          key: const Key('notes.trash.restore'),
          value: 'restore',
          child: Row(
            children: [
              const SymbolIcon(NoteIcons.restore, size: DelveTokens.iconMd),
              const SizedBox(width: DelveTokens.space3),
              Text(l.notesRestore),
            ],
          ),
        ),
        PopupMenuItem(
          key: const Key('notes.trash.delete'),
          value: 'delete',
          child: Row(
            children: [
              SymbolIcon(
                NoteIcons.deleteForever,
                size: DelveTokens.iconMd,
                color: d.alertFg,
              ),
              const SizedBox(width: DelveTokens.space3),
              Text(l.notesDeleteForGood, style: TextStyle(color: d.alertFg)),
            ],
          ),
        ),
      ],
    );
    if (picked == null || !mounted) return;
    final repo = ref.read(notesRepositoryProvider);
    if (picked == 'restore') {
      await repo.restoreNote(note.id);
      if (mounted) _snack(l.notesRestored);
    } else {
      context.haptic(HapticRecipe.whoosh);
      await repo.purgeNote(note.id);
      if (mounted) _snack(l.notesDeletedForGood(1));
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final cs = context.colors;
    final d = context.delve;
    final notes = ref.watch(notesTrashProvider).value;
    final byId = ref.watch(noteFolderMapProvider);
    final now = DateTime.now();

    String foot(NoteRow n) {
      final days = noteDaysLeft(n.trashedAt ?? now, now);
      return days == 0 ? l.notesLastDay : l.notesDaysLeft(days);
    }

    Widget card(NoteRow n) => KeyedSubtree(
      key: ValueKey('note.${n.id}'),
      child: Builder(
        builder: (card) =>
            NoteKind.of(byId[n.folderId]?.kind) == NoteKind.checklist
            ? NoteTaskCard(
                note: n,
                now: now,
                dimmed: true,
                foot: foot(n),
                onTap: () => unawaited(_menu(n, card)),
              )
            : NoteCard(
                note: n,
                now: now,
                dimmed: true,
                foot: foot(n),
                onTap: () => unawaited(_menu(n, card)),
              ),
      ),
    );

    final empty = TextButton(
      key: const Key('notes.trash.empty'),
      style: TextButton.styleFrom(foregroundColor: d.alertFg),
      onPressed: notes == null || notes.isEmpty
          ? null
          : () => unawaited(_empty(notes.length)),
      child: Text(l.notesTrashEmpty),
    );
    final body = ListView(
      key: const Key('notes.trash'),
      padding: const EdgeInsets.only(bottom: DelveTokens.space8),
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(
            DelveNotes.sectionLeft,
            DelveTokens.space2,
            DelveNotes.sectionLeft,
            DelveTokens.space3,
          ),
          child: Text(
            l.notesTrashLine,
            style: context.text.bodySmall!.copyWith(color: d.textMuted),
          ),
        ),
        if (notes != null && notes.isEmpty)
          Padding(
            key: const Key('notes.trash.nothing'),
            padding: const EdgeInsets.only(top: DelveTokens.space8),
            child: Column(
              children: [
                SymbolIcon(NoteIcons.delete, size: 48, color: d.textDisabled),
                const SizedBox(height: DelveTokens.space4),
                Text(
                  l.notesTrashNothing,
                  style: context.text.titleLarge!.copyWith(
                    fontSize: 18,
                    height: 24 / 18,
                    color: cs.onSurface,
                  ),
                ),
              ],
            ),
          )
        else if (notes != null)
          Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: DelveNotes.gridMargin,
            ),
            child: NotesMasonry(
              key: const Key('notes.grid.trash'),
              columns: DelveNotes.gridColumns,
              gap: DelveNotes.gridGap,
              spacing: DelveNotes.gridGap,
              children: [for (final n in notes) card(n)],
            ),
          ),
      ],
    );
    // J7a: on the desktop a page of the Notes area's content – the 48 dp
    // header with its back to the notes, the detail column
    if (DesktopLayout.of(context)) {
      return DesktopSubPage(title: l.notesTrash, actions: [empty], child: body);
    }
    return Scaffold(
      appBar: SubPageBar(title: l.notesTrash, actions: [empty]),
      body: body,
    );
  }
}
