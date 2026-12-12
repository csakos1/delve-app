import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'note_text.dart';
import 'notes_database.dart';
import 'notes_providers.dart';

/// The live folders: the default one first, then in their order (J4a: the
/// chips).
final noteFoldersProvider = StreamProvider<List<NoteFolderRow>>(
  (ref) => ref.watch(notesDatabaseProvider).watchFolders(),
);

/// The live notes (not in the Trash), the newest change first.
final liveNotesProvider = StreamProvider<List<NoteRow>>(
  (ref) => ref.watch(notesDatabaseProvider).watchLiveNotes(),
);

/// The live folders by id.
final noteFolderMapProvider = Provider<Map<String, NoteFolderRow>>(
  (ref) => {
    for (final f
        in ref.watch(noteFoldersProvider).value ?? const <NoteFolderRow>[])
      f.id: f,
  },
);

/// More's Notes tile: null until the notes have been read.
final notesOverviewProvider = Provider<NotesOverview?>((ref) {
  final notes = ref.watch(liveNotesProvider).value;
  if (notes == null) return null;
  return NotesOverview.of(notes, ref.watch(noteFolderMapProvider));
});

/// The notes in the Trash, the last one thrown away first (J4b).
final notesTrashProvider = StreamProvider<List<NoteRow>>(
  (ref) => ref.watch(notesDatabaseProvider).watchTrash(),
);
