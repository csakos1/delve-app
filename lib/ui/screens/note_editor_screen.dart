import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../api/models/notes.dart';
import '../../app/layout.dart';
import '../../app/router.dart';
import '../../l10n/app_localizations.dart';
import '../../notes/note_blocks.dart';
import '../../notes/notes_database.dart';
import '../../notes/notes_list.dart';
import '../../notes/notes_providers.dart';
import '../../notes/notes_repository.dart';
import '../../theme/delve_notes.dart';
import '../../theme/delve_theme.dart';
import '../desktop/areas.dart' show desktopPlacesProvider;
import '../desktop/notes_area.dart' show notesDeskMadeProvider;
import '../format.dart';
import '../widgets/note_blocks_editor.dart';
import '../widgets/note_card.dart';
import '../widgets/notes_sheets.dart';
import '../widgets/page_scaffolds.dart';
import '../widgets/status_ui.dart';

/// The editor's ⋮ (the bar's and the keyboard bar's).
enum _EditorMenu { pin, move, duplicate, delete }

/// The note a conflict copy came from: a live one in its folder with the
/// title the copy started from (null: renamed meanwhile – then the banner
/// does not name it, #110).
NoteRow? _conflictOriginal(NoteRow copy, String base, List<NoteRow>? notes) {
  for (final n in notes ?? const <NoteRow>[]) {
    if (n.id != copy.id &&
        n.folderId == copy.folderId &&
        n.title.trim() == base) {
      return n;
    }
  }
  return null;
}

/// A note open (J5a; DS 38-15 … 38-20): the bar – back · the folder pill
/// (Move to) · pin · ⋮ (Pin, Move to…, Duplicate, Delete) –, the title
/// (Inter 600, 20 / 28) and the body as blocks ([NoteBlocksEditor]: text and
/// checklist items, “N checked”). While the keyboard is up the keyboard bar
/// rides it: ☐ (the line ↔ an item) · folder · ⋯ · hide. Saving is
/// continuous ([DelveNotes.editorSave] after the last change, and on the way
/// out); there is no Save. A conflict copy says so over its title.
///
/// When the note changes elsewhere (the agent, the computer) while nothing
/// is being typed here, the page follows it.
///
/// [noteId] null: a new note, made in [folderId] (none: the default folder)
/// with its first letter; one left empty is not kept.
///
/// J7a: in the desktop layout the content of the Notes area – the 48 dp
/// pane header (the folder pill at the left; “Edited 16:48 · synced”, pin
/// and ⋯ at the right), the title and the body in the 720 dp reading
/// column, no keyboard bar (J7b: Ctrl+Shift+C makes the caret's line a
/// checklist item, or back); the foot keeps the agent's mark. A new note's
/// page tells the list which note it made ([notesDeskMadeProvider]).
class NoteEditorScreen extends ConsumerStatefulWidget {
  const NoteEditorScreen({super.key, this.noteId, this.folderId});

  final String? noteId;
  final String? folderId;

  @override
  ConsumerState<NoteEditorScreen> createState() => _NoteEditorScreenState();
}

class _NoteEditorScreenState extends ConsumerState<NoteEditorScreen> {
  final _title = TextEditingController();
  final _titleFocus = FocusNode(debugLabel: 'noteEditor.title');
  final _editor = GlobalKey<NoteBlocksEditorState>();

  /// Read once: the writes need it after the page has gone.
  late final NotesRepository _repo;
  late final NotesDatabase _db;

  /// The note's id once it exists.
  String? _id;

  /// Made here, by this page.
  bool _made = false;

  /// The note as last read (who changed it, when, its folder).
  NoteRow? _note;
  bool _loaded = false;
  bool _missing = false;
  bool _pinned = false;

  /// The folder: a new note's before it is made; the note's after.
  String? _folderId;

  /// The body now (the editor's).
  String _body = '';

  /// Filling the title is not typing.
  bool _quiet = false;

  /// Changed since the last write.
  bool _dirty = false;

  /// Deleted here: nothing more is written.
  bool _gone = false;
  Timer? _save;
  StreamSubscription<NoteRow?>? _watch;

  /// The write under way: the next waits for it.
  Future<void> _writing = Future<void>.value();

  @override
  void initState() {
    super.initState();
    _repo = ref.read(notesRepositoryProvider);
    _db = ref.read(notesDatabaseProvider);
    _id = widget.noteId;
    _folderId = widget.folderId;
    if (_id case final id?) {
      // J5b-4: a note opened from its card is in the list already – shown
      // from the first frame, so its title and text are there for the
      // container's flight; the database follows it from then on
      final listed = (ref.read(liveNotesProvider).value ?? const <NoteRow>[])
          .where((n) => n.id == id && !n.purged)
          .firstOrNull;
      if (listed != null) {
        _show(listed);
        _loaded = true;
      }
      unawaited(_load(id));
    } else {
      _loaded = true;
      // the desktop (J7a): a new note's page has made nothing yet – the
      // list marks no card until it does
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && DesktopLayout.of(context)) {
          ref.read(notesDeskMadeProvider.notifier).set(null);
        }
      });
    }
    _title.addListener(_typed);
  }

  Future<void> _load(String id) async {
    final note = await _db.note(id);
    if (!mounted) return;
    if (_note != null) {
      // shown from the list: from here on it is followed as any change
      if (note == null || note.purged) {
        setState(() => _missing = true);
      } else {
        _watch = _db.watchNote(id).listen(_external);
      }
      return;
    }
    setState(() {
      if (note == null || note.purged) {
        _missing = true;
      } else {
        _show(note);
        _watch = _db.watchNote(id).listen(_external);
      }
      _loaded = true;
    });
  }

  void _show(NoteRow note) {
    _note = note;
    _pinned = note.pinned;
    _folderId = note.folderId;
    _body = note.body;
    _quiet = true;
    _title.text = note.title;
    _quiet = false;
  }

  /// The note changed – here (our own write) or elsewhere.
  void _external(NoteRow? note) {
    if (!mounted || _gone) return;
    if (note == null || note.purged) {
      setState(() => _missing = true);
      return;
    }
    setState(() {
      _note = note;
      _folderId = note.folderId;
      if (!_dirty) {
        _pinned = note.pinned;
        final editor = _editor.currentState;
        if (note.body != _body && editor != null && !editor.hasFocus) {
          _body = note.body;
          editor.reset(note.body);
        }
        if (note.title != _title.text && !_titleFocus.hasFocus) {
          _quiet = true;
          _title.text = note.title;
          _quiet = false;
        }
      }
    });
  }

  @override
  void dispose() {
    _save?.cancel();
    unawaited(_watch?.cancel());
    _title.removeListener(_typed);
    // what was typed last is written after the page has gone
    unawaited(_flush(leaving: true));
    _title.dispose();
    _titleFocus.dispose();
    super.dispose();
  }

  void _typed() {
    if (!_loaded || _missing || _quiet) return;
    _later();
  }

  void _bodyChanged(String body) {
    _body = body;
    _later();
  }

  void _later() {
    _dirty = true;
    _save?.cancel();
    _save = Timer(DelveNotes.editorSave, () => unawaited(_flush()));
  }

  /// Writes what changed (one write at a time). [leaving]: the page has
  /// gone – a note made here and left empty goes.
  Future<void> _flush({bool leaving = false}) {
    final title = _title.text;
    final body = _body;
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
    if (_gone) return;
    final empty = title.trim().isEmpty && body.trim().isEmpty;
    try {
      final id = _id;
      if (id == null) {
        if (!dirty || empty) return;
        final made = await _repo.createNote(
          folderId: _folderId,
          title: title,
          body: body,
          pinned: _pinned,
        );
        _id = made;
        _made = true;
        // back: into its card (where the list put it), not the button
        if (mounted) {
          DelvePageRoute.retarget(context, noteSource(made));
          _watch = _db.watchNote(made).listen(_external);
          // the desktop (J7a): the list marks its card, and the area comes
          // back to it (not to an empty new note)
          if (DesktopLayout.of(context)) {
            ref.read(notesDeskMadeProvider.notifier).set(made);
            ref.read(desktopPlacesProvider).remember(Routes.note(made));
          }
        }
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

  /// Move to: the folders' sheet (or a new folder).
  Future<void> _move() async {
    final folders =
        ref.read(noteFoldersProvider).value ?? const <NoteFolderRow>[];
    var to = await showMoveToFolder(
      context,
      folders: folders,
      current: _folderId ?? kDefaultNoteFolderId,
    );
    if (to == kMoveToNewFolder) {
      if (!mounted) return;
      final made = await showNewNoteFolder(context);
      if (made == null) return;
      try {
        to = await _repo.createFolder(made.name, kind: made.kind);
      } on NoteFolderNameEmpty {
        return;
      }
    }
    if (to == null || !mounted) return;
    final into = to;
    setState(() => _folderId = into);
    final id = _id;
    if (id == null) return; // a new note is made there
    await _writing;
    await _repo.moveNote(id, into);
  }

  Future<void> _duplicate() async {
    final l = AppLocalizations.of(context);
    await _flush();
    final id = _id;
    if (id == null) return;
    final copy = await _repo.duplicateNote(id);
    if (copy != null && mounted) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(l.notesDuplicated(1))));
    }
  }

  /// Delete: into the Trash, back to the list – where the snack bar has its
  /// Undo.
  Future<void> _delete() async {
    final l = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final navigator = Navigator.of(context);
    _save?.cancel();
    await _flush();
    _gone = true;
    final id = _id;
    unawaited(navigator.maybePop());
    if (id == null) return;
    await _repo.trashNote(id);
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(l.notesTrashed(1)),
          action: SnackBarAction(
            key: const Key('notes.undo'),
            label: l.notesUndo,
            onPressed: () => unawaited(_repo.restoreNote(id)),
          ),
          persist: false,
          duration: DelveTokens.undoSnack,
        ),
      );
  }

  void _menu(_EditorMenu item) {
    switch (item) {
      case _EditorMenu.pin:
        unawaited(_togglePin());
      case _EditorMenu.move:
        unawaited(_move());
      case _EditorMenu.duplicate:
        unawaited(_duplicate());
      case _EditorMenu.delete:
        unawaited(_delete());
    }
  }

  List<PopupMenuEntry<_EditorMenu>> _menuItems(AppLocalizations l) => [
    PopupMenuItem(
      key: const Key('noteEditor.menu.pin'),
      value: _EditorMenu.pin,
      child: Text(_pinned ? l.notesUnpin : l.notesPin),
    ),
    PopupMenuItem(
      key: const Key('noteEditor.menu.move'),
      value: _EditorMenu.move,
      child: Text(l.notesMoveToMenu),
    ),
    PopupMenuItem(
      key: const Key('noteEditor.menu.duplicate'),
      value: _EditorMenu.duplicate,
      enabled: _id != null,
      child: Text(l.notesDuplicate),
    ),
    PopupMenuItem(
      key: const Key('noteEditor.menu.delete'),
      value: _EditorMenu.delete,
      child: Text(
        l.notesDelete,
        style: TextStyle(color: context.delve.alertFg),
      ),
    ),
  ];

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final cs = context.colors;
    final d = context.delve;
    final note = _note;
    final now = DateTime.now();
    final folder = ref.watch(
      noteFolderMapProvider,
    )[_folderId ?? kDefaultNoteFolderId];
    final keyboard = MediaQuery.viewInsetsOf(context).bottom > 0;
    final conflict = note == null ? null : noteConflict(note.title);
    final original = note == null || conflict == null
        ? null
        : _conflictOriginal(
            note,
            conflict.base,
            ref.watch(liveNotesProvider).value,
          );
    final foot = context.text.labelMedium!.copyWith(color: d.textMuted);
    final desktop = DesktopLayout.of(context);

    final header = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        if (conflict != null)
          Padding(
            padding: const EdgeInsets.only(bottom: DelveTokens.space3),
            child: StatusBanner(
              key: const Key('noteEditor.conflict'),
              kind: StatusKind.info,
              icon: Symbols.sync_problem_rounded,
              text: original != null
                  ? l.notesConflict(conflict.by, original.title.trim())
                  : l.notesConflictOriginal(conflict.by),
            ),
          ),
        // J5b-4: the card's title flies to it
        ContainerText(
          slot: kNoteTitleSlot,
          child: TextField(
            key: const Key('noteEditor.title'),
            controller: _title,
            focusNode: _titleFocus,
            maxLines: null,
            maxLength: kNoteTitleMax,
            textCapitalization: TextCapitalization.sentences,
            textInputAction: TextInputAction.next,
            onSubmitted: (_) => _editor.currentState?.focusFirst(),
            style: DelveNotes.editorTitle.copyWith(color: cs.onSurface),
            decoration: InputDecoration(
              hintText: l.notesTitleHint,
              hintStyle: DelveNotes.editorTitle.copyWith(color: d.textDisabled),
              border: InputBorder.none,
              enabledBorder: InputBorder.none,
              focusedBorder: InputBorder.none,
              filled: false,
              isDense: true,
              contentPadding: EdgeInsets.zero,
              counterText: '',
            ),
          ),
        ),
        const SizedBox(height: DelveNotes.paragraphGap / 2),
      ],
    );
    // the desktop: “Edited” is in the pane header – the foot is the agent's
    final footer = note == null || (desktop && note.updatedBy != kNoteAgent)
        ? const SizedBox.shrink()
        : Padding(
            padding: const EdgeInsets.only(top: DelveTokens.space6),
            child: Row(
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
                if (!desktop)
                  Text(
                    l.notesEdited(clockTime(note.updatedAt, now)),
                    style: foot,
                  ),
              ],
            ),
          );

    Widget body(EdgeInsets padding) => _missing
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
        : NoteBlocksEditor(
            key: _editor,
            body: _body,
            autofocus: widget.noteId == null,
            onChanged: _bodyChanged,
            header: header,
            footer: footer,
            padding: padding,
          );

    if (desktop) {
      // synced: nothing of it waits for an upload
      final status = note == null || _missing
          ? null
          : note.pending == 0
          ? l.notesEditedSynced(clockTime(note.updatedAt, now))
          : l.notesEditedLocal(clockTime(note.updatedAt, now));
      return Scaffold(
        backgroundColor: cs.surface,
        body: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _DeskBar(
              folder: _missing ? null : folder,
              status: status,
              pinned: _pinned,
              onFolder: () => unawaited(_move()),
              onPin: _missing ? null : () => unawaited(_togglePin()),
              menu: _missing ? const [] : _menuItems(l),
              onMenu: _menu,
            ),
            Expanded(
              // J7b: Ctrl+Shift+C – the caret's line becomes a checklist
              // item, or back (the phone's keyboard bar ☐)
              child: CallbackShortcuts(
                bindings: {
                  const SingleActivator(
                    LogicalKeyboardKey.keyC,
                    control: true,
                    shift: true,
                  ): () =>
                      _editor.currentState?.toggleItem(),
                },
                // the reading column (720), centred, the content's gutters
                child: LayoutBuilder(
                  builder: (context, box) {
                    final side = math.max(
                      DelveDesktop.contentGutter,
                      (box.maxWidth - DelveDesktop.readingColumn) / 2,
                    );
                    return body(
                      EdgeInsets.fromLTRB(
                        side,
                        DelveNotes.deskEditorTop,
                        side,
                        DelveNotes.footBottom,
                      ),
                    );
                  },
                ),
              ),
            ),
          ],
        ),
      );
    }

    return Scaffold(
      appBar: SubPageBar(
        actions: [
          if (!_missing && folder != null)
            _FolderPill(folder: folder, onTap: () => unawaited(_move())),
          if (!_missing)
            IconButton(
              key: const Key('noteEditor.pin'),
              tooltip: _pinned ? l.notesUnpin : l.notesPin,
              onPressed: () => unawaited(_togglePin()),
              icon: SymbolIcon(NoteIcons.pin, filled: _pinned),
            ),
          if (!_missing)
            PopupMenuButton<_EditorMenu>(
              key: const Key('noteEditor.menu'),
              tooltip: MaterialLocalizations.of(context).showMenuTooltip,
              icon: const SymbolIcon(DelveIcons.moreVert),
              onSelected: _menu,
              itemBuilder: (_) => _menuItems(l),
            ),
        ],
      ),
      body: _missing || !_loaded
          ? body(EdgeInsets.zero)
          : Column(
              children: [
                Expanded(
                  child: body(
                    const EdgeInsets.fromLTRB(
                      DelveNotes.editorMargin,
                      DelveNotes.editorTitleTop,
                      DelveNotes.editorMargin,
                      DelveNotes.footBottom,
                    ),
                  ),
                ),
                if (keyboard)
                  _KeyboardBar(
                    onItem: () => _editor.currentState?.toggleItem(),
                    onFolder: () => unawaited(_move()),
                    menu: _menuItems(l),
                    onMenu: _menu,
                    onHide: () => FocusScope.of(context).unfocus(),
                  ),
              ],
            ),
    );
  }
}

/// The folder pill (38-16): 32 high, radius 16, 1 dp `outline` – the type
/// glyph (15), the folder's name (labelLarge 13 / 18, `text-secondary`),
/// `expand_more` (18). A tap opens Move to.
class _FolderPill extends StatelessWidget {
  const _FolderPill({required this.folder, required this.onTap});

  final NoteFolderRow folder;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final cs = context.colors;
    final checklist = NoteKind.of(folder.kind) == NoteKind.checklist;
    final style = context.text.labelLarge!.copyWith(
      fontSize: 13,
      height: 18 / 13,
      color: cs.onSurfaceVariant,
    );
    // centred: the bar stretches its actions to its height
    return Center(
      child: Semantics(
        button: true,
        label: l.notesFolderPill(folder.name),
        excludeSemantics: true,
        child: Padding(
          padding: const EdgeInsets.only(right: DelveTokens.space1),
          child: Material(
            type: MaterialType.transparency,
            shape: StadiumBorder(side: BorderSide(color: cs.outline)),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              key: const Key('noteEditor.folder'),
              onTap: onTap,
              child: Container(
                height: DelveNotes.folderPillHeight,
                padding: const EdgeInsets.fromLTRB(12, 0, 8, 0),
                constraints: const BoxConstraints(maxWidth: 180),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    SymbolIcon(
                      checklist
                          ? NoteIcons.checklistFolder
                          : NoteIcons.notesFolder,
                      size: DelveNotes.chipGlyph,
                      color: cs.onSurfaceVariant,
                    ),
                    const SizedBox(width: 6),
                    Flexible(
                      child: Text(
                        folder.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: style,
                      ),
                    ),
                    const SizedBox(width: 2),
                    SymbolIcon(
                      NoteIcons.expand,
                      size: 18,
                      color: cs.onSurfaceVariant,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The desktop's pane header over a note (J7a; 38-27): 48 high – the folder
/// pill at the left (Move to); “Edited 16:48 · synced” (labelMedium,
/// `text-muted`), the pin and ⋯ (the note's menu) at the right.
class _DeskBar extends StatelessWidget {
  const _DeskBar({
    required this.folder,
    required this.status,
    required this.pinned,
    required this.onFolder,
    required this.onPin,
    required this.menu,
    required this.onMenu,
  });

  final NoteFolderRow? folder;
  final String? status;
  final bool pinned;
  final VoidCallback onFolder;

  /// Null: the note is not there (nothing to pin).
  final VoidCallback? onPin;
  final List<PopupMenuEntry<_EditorMenu>> menu;
  final ValueChanged<_EditorMenu> onMenu;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final d = context.delve;
    final pin = onPin;
    return SizedBox(
      key: const Key('noteEditor.deskBar'),
      height: DelveDesktop.paneHeader,
      child: Padding(
        padding: const EdgeInsets.only(left: DelveTokens.space3, right: 10),
        child: Row(
          children: [
            if (folder case final f?) _FolderPill(folder: f, onTap: onFolder),
            const Spacer(),
            if (status case final s?)
              Padding(
                padding: const EdgeInsets.only(right: DelveTokens.space2),
                child: Text(
                  s,
                  key: const Key('noteEditor.status'),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: context.text.labelMedium!.copyWith(color: d.textMuted),
                ),
              ),
            if (pin != null)
              IconButton(
                key: const Key('noteEditor.pin'),
                tooltip: pinned ? l.notesUnpin : l.notesPin,
                onPressed: pin,
                icon: SymbolIcon(
                  NoteIcons.pin,
                  filled: pinned,
                  size: DelveDesktop.iconButtonIcon,
                ),
              ),
            if (menu.isNotEmpty)
              PopupMenuButton<_EditorMenu>(
                key: const Key('noteEditor.menu'),
                tooltip: MaterialLocalizations.of(context).showMenuTooltip,
                icon: const SymbolIcon(
                  DelveIcons.more,
                  size: DelveDesktop.iconButtonIcon,
                ),
                onSelected: onMenu,
                itemBuilder: (_) => menu,
              ),
          ],
        ),
      ),
    );
  }
}

/// The keyboard bar (38-15): 48 high on `surface-1`, a hairline above,
/// riding the keyboard – ☐ (the line ↔ an item) · folder (Move to) · ⋯ (the
/// ⋮ menu) · at the end `keyboard_hide`.
class _KeyboardBar extends StatelessWidget {
  const _KeyboardBar({
    required this.onItem,
    required this.onFolder,
    required this.menu,
    required this.onMenu,
    required this.onHide,
  });

  final VoidCallback onItem;
  final VoidCallback onFolder;
  final List<PopupMenuEntry<_EditorMenu>> menu;
  final ValueChanged<_EditorMenu> onMenu;
  final VoidCallback onHide;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final cs = context.colors;
    // a touch here keeps the keyboard (the field keeps its focus)
    return TextFieldTapRegion(
      child: DecoratedBox(
        key: const Key('noteEditor.keyboardBar'),
        decoration: BoxDecoration(
          color: cs.surfaceContainerLow,
          border: Border(
            top: BorderSide(
              color: cs.outlineVariant,
              width: DelveTokens.hairline,
            ),
          ),
        ),
        child: SizedBox(
          height: DelveNotes.toolbarHeight,
          child: Row(
            children: [
              IconButton(
                key: const Key('noteEditor.bar.item'),
                tooltip: l.notesBarItem,
                icon: const SymbolIcon(Symbols.check_box_outline_blank_rounded),
                onPressed: onItem,
              ),
              IconButton(
                key: const Key('noteEditor.bar.folder'),
                tooltip: l.notesMoveToMenu,
                icon: const SymbolIcon(NoteIcons.folders),
                onPressed: onFolder,
              ),
              PopupMenuButton<_EditorMenu>(
                key: const Key('noteEditor.bar.more'),
                tooltip: MaterialLocalizations.of(context).showMenuTooltip,
                icon: const SymbolIcon(Symbols.more_horiz_rounded),
                onSelected: onMenu,
                itemBuilder: (_) => menu,
              ),
              const Spacer(),
              IconButton(
                key: const Key('noteEditor.bar.hide'),
                tooltip: l.notesBarHide,
                icon: const SymbolIcon(Symbols.keyboard_hide_rounded),
                onPressed: onHide,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
