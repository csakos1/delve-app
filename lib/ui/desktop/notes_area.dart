import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../l10n/app_localizations.dart';
import '../../theme/delve_theme.dart';
import '../screens/notes_screen.dart';
import '../widgets/note_card.dart' show NoteIcons;
import 'areas.dart';
import 'list_area.dart';

/// What a Notes [location] shows in the content: a note's id, `new`,
/// `folders` or `trash`; null: nothing (the placeholder).
@visibleForTesting
String? notesPageOf(String location) {
  final segments = Uri.parse(location).pathSegments;
  if (segments.length == 3 && segments[0] == 'more' && segments[1] == 'notes') {
    return segments[2];
  }
  return null;
}

/// The note open in the content for the Notes [page]: none on the
/// placeholder, Folders and Trash; on `new` the one that page has made
/// ([made]) – null until its first letter.
String? openNoteOf(String? page, String? made) => switch (page) {
  null || 'folders' || 'trash' => null,
  'new' => made,
  final String id => id,
};

/// The note a new note's page has made (J7a): the page stays on
/// `/more/notes/new` while it is typed into, and the list marks the new
/// note's card. The editor sets it once the note is made and clears it when
/// a new note's page opens.
class NotesDeskMade extends Notifier<String?> {
  @override
  String? build() => null;

  void set(String? id) => state = id;
}

final notesDeskMadeProvider = NotifierProvider<NotesDeskMade, String?>(
  NotesDeskMade.new,
);

/// Notes in the desktop layout (J7a; Components → Notes → “Desktop
/// (Workbench)”, 38-27): the list pane – its header with `add` and ⋯, the
/// search, the folder chips, the cards in one column – and the open note's
/// editor in the content; New note, Folders and Trash open there too. No
/// inspector.
class NotesArea extends ConsumerWidget {
  const NotesArea({super.key, required this.location, required this.content});

  final String location;
  final Widget content;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final page = notesPageOf(location);
    final made = page == 'new' ? ref.watch(notesDeskMadeProvider) : null;
    return ListArea(
      area: DesktopArea.notes.name,
      // anything in the content (a note, a new note, Folders, Trash): the
      // list overlay closes below 900
      selected: page,
      list: NotesScreen(openNote: openNoteOf(page, made)),
      content: content,
    );
  }
}

/// The content of Notes while no note is open. A Scaffold: it stays under
/// a note's page, so a note deleted there says so (and offers Undo) here.
class NotesPlaceholder extends StatelessWidget {
  const NotesPlaceholder({super.key});

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    return Scaffold(
      backgroundColor: context.colors.surface,
      body: ListPlaceholder(
        key: const Key('notes.placeholder'),
        icon: NoteIcons.note,
        title: l.desktopNotesEmpty,
        hint: l.desktopNotesEmptySub,
      ),
    );
  }
}
