import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../l10n/app_localizations.dart';
import '../../notes/notes_database.dart';
import '../../notes/notes_providers.dart';
import '../../notes/notes_repository.dart';
import '../../theme/delve_notes.dart';
import '../../theme/delve_theme.dart';
import '../format.dart';
import '../widgets/note_card.dart';
import '../widgets/page_scaffolds.dart';

/// A note open (J4a, for now): the title (Inter 600, 20 / 28) and the body
/// as plain text (16 / 24; an item is its `- [ ] ` line), pin in the bar;
/// saving is continuous ([DelveNotes.editorSave] after the last keystroke,
/// and on the way out). The J5a's block editor takes its place.
///
/// [noteId] null: a new note, made in [folderId] (none: the default
/// folder) with its first letter; one left empty is not kept.
class NoteEditorScreen extends ConsumerStatefulWidget {
  const NoteEditorScreen({super.key, this.noteId, this.folderId});

  final String? noteId;
  final String? folderId;

  @override
  ConsumerState<NoteEditorScreen> createState() => _NoteEditorScreenState();
}

class _NoteEditorScreenState extends ConsumerState<NoteEditorScreen> {
  final _title = TextEditingController();
  final _body = TextEditingController();

  /// Read once: the writes need it after the page has gone.
  late final NotesRepository _repo;
  late final NotesDatabase _db;

  /// The note's id once it exists.
  String? _id;

  /// Made here, by this page.
  bool _made = false;

  /// The note as it was read (who changed it last, when).
  NoteRow? _note;
  bool _loaded = false;
  bool _missing = false;
  bool _pinned = false;

  /// Typed since the last write.
  bool _dirty = false;
  Timer? _save;

  /// The write under way: the next waits for it.
  Future<void> _writing = Future<void>.value();

  @override
  void initState() {
    super.initState();
    _repo = ref.read(notesRepositoryProvider);
    _db = ref.read(notesDatabaseProvider);
    _id = widget.noteId;
    if (_id case final id?) {
      unawaited(_load(id));
    } else {
      _loaded = true;
    }
    _title.addListener(_typed);
    _body.addListener(_typed);
  }

  Future<void> _load(String id) async {
    final note = await _db.note(id);
    if (!mounted) return;
    setState(() {
      if (note == null || note.purged) {
        _missing = true;
      } else {
        _note = note;
        _pinned = note.pinned;
        // before [_loaded]: filling the fields is not typing
        _title.text = note.title;
        _body.text = note.body;
      }
      _loaded = true;
    });
  }

  @override
  void dispose() {
    _save?.cancel();
    _title.removeListener(_typed);
    _body.removeListener(_typed);
    // what was typed last is written after the page has gone
    unawaited(_flush(leaving: true));
    _title.dispose();
    _body.dispose();
    super.dispose();
  }

  void _typed() {
    if (!_loaded || _missing) return;
    _dirty = true;
    _save?.cancel();
    _save = Timer(DelveNotes.editorSave, () => unawaited(_flush()));
  }

  /// Writes what was typed (one write at a time). [leaving]: the page has
  /// gone – a note made here and left empty goes.
  Future<void> _flush({bool leaving = false}) {
    final title = _title.text;
    final body = _body.text;
    final dirty = _dirty;
    _dirty = false;
    final next = _writing.then((_) => _write(title, body, dirty, leaving));
    _writing = next.then<void>((_) {}, onError: (Object _) {});
    return next;
  }

  Future<void> _write(
    String title,
    String body,
    bool dirty,
    bool leaving,
  ) async {
    final empty = title.trim().isEmpty && body.trim().isEmpty;
    try {
      final id = _id;
      if (id == null) {
        if (!dirty || empty) return;
        final made = await _repo.createNote(
          folderId: widget.folderId,
          title: title,
          body: body,
          pinned: _pinned,
        );
        _id = made;
        _made = true;
        // back: into its card (where the list put it), not the button
        if (mounted) DelvePageRoute.retarget(context, noteSource(made));
        return;
      }
      if (dirty) await _repo.editNote(id, title: title, body: body);
      if (leaving && _made && empty) await _repo.purgeNote(id);
    } on NoteTooLarge {
      if (!mounted) return;
      final l = AppLocalizations.of(context);
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(l.notesTooLarge)));
    } on Object catch (e) {
      debugPrint('notes: editor: $e');
    }
  }

  Future<void> _togglePin() async {
    final pinned = !_pinned;
    setState(() => _pinned = pinned);
    final id = _id;
    if (id == null) return; // a new note takes it when it is made
    await _writing;
    try {
      await _repo.editNote(id, pinned: pinned);
    } on Object catch (e) {
      debugPrint('notes: pin: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final cs = context.colors;
    final d = context.delve;
    final note = _note;
    final now = DateTime.now();
    final foot = context.text.labelMedium!.copyWith(color: d.textMuted);
    return Scaffold(
      appBar: SubPageBar(
        actions: [
          if (!_missing)
            IconButton(
              key: const Key('noteEditor.pin'),
              tooltip: _pinned ? l.notesUnpin : l.notesPin,
              onPressed: () => unawaited(_togglePin()),
              icon: SymbolIcon(NoteIcons.pin, filled: _pinned),
            ),
        ],
      ),
      body: _missing
          ? Center(
              child: Padding(
                padding: const EdgeInsets.all(DelveTokens.space8),
                child: Text(
                  l.notesMissing,
                  key: const Key('noteEditor.missing'),
                  textAlign: TextAlign.center,
                  style: context.text.bodyMedium!.copyWith(
                    color: cs.onSurfaceVariant,
                  ),
                ),
              ),
            )
          : !_loaded
          ? const SizedBox.shrink()
          : ListView(
              key: const Key('noteEditor.list'),
              padding: const EdgeInsets.fromLTRB(
                DelveNotes.editorMargin,
                DelveNotes.editorTitleTop,
                DelveNotes.editorMargin,
                DelveNotes.footBottom,
              ),
              children: [
                TextField(
                  key: const Key('noteEditor.title'),
                  controller: _title,
                  maxLines: null,
                  maxLength: kNoteTitleMax,
                  textCapitalization: TextCapitalization.sentences,
                  textInputAction: TextInputAction.next,
                  style: DelveNotes.editorTitle.copyWith(color: cs.onSurface),
                  decoration: _plain(
                    l.notesTitleHint,
                    DelveNotes.editorTitle.copyWith(color: d.textDisabled),
                  ),
                ),
                const SizedBox(height: DelveNotes.paragraphGap),
                TextField(
                  key: const Key('noteEditor.body'),
                  controller: _body,
                  // a new note: the keyboard comes up
                  autofocus: widget.noteId == null,
                  maxLines: null,
                  minLines: 3,
                  keyboardType: TextInputType.multiline,
                  textCapitalization: TextCapitalization.sentences,
                  style: DelveNotes.editorBody.copyWith(color: cs.onSurface),
                  decoration: _plain(
                    l.notesBodyHint,
                    DelveNotes.editorBody.copyWith(color: d.textDisabled),
                  ),
                ),
                if (note != null) ...[
                  const SizedBox(height: DelveTokens.space6),
                  Row(
                    key: const Key('noteEditor.foot'),
                    children: [
                      if (note.updatedBy == kNoteAgent) ...[
                        SymbolIcon(
                          NoteIcons.agent,
                          size: DelveNotes.agentIcon,
                          color: d.signal,
                        ),
                        const SizedBox(width: DelveTokens.space1),
                        Text(
                          l.notesAgentMark(clockTime(note.updatedAt, now)),
                          style: foot.copyWith(color: d.signal),
                        ),
                      ],
                      const Spacer(),
                      Text(
                        l.notesEdited(clockTime(note.updatedAt, now)),
                        style: foot,
                      ),
                    ],
                  ),
                ],
              ],
            ),
    );
  }

  static InputDecoration _plain(String hint, TextStyle hintStyle) =>
      InputDecoration(
        hintText: hint,
        hintStyle: hintStyle,
        border: InputBorder.none,
        enabledBorder: InputBorder.none,
        focusedBorder: InputBorder.none,
        filled: false,
        isDense: true,
        contentPadding: EdgeInsets.zero,
        counterText: '',
      );
}
