import 'package:flutter/foundation.dart';

import '../api/models/notes.dart';
import 'notes_database.dart';

// What the list (J4a) reads out of a note: its body's lines (a Markdown
// subset, 2488.: a `- [ ] ` / `- [x] ` line is an item, the rest is text),
// what is open in it, and the search (local, accent-insensitive, 2493.).

/// A checklist line: `- [ ] milk`, `- [x] bread` (leading spaces allowed).
final RegExp _item = RegExp(r'^\s*- \[([ xX])\](?:\s(.*))?$');

/// One line of a body: text, or an item (open or checked).
@immutable
class NoteLine {
  const NoteLine.text(this.text) : item = false, checked = false;
  const NoteLine.item(this.text, {this.checked = false}) : item = true;

  final String text;
  final bool item;
  final bool checked;

  /// [line] as the body has it.
  static NoteLine of(String line) {
    final m = _item.firstMatch(line);
    if (m == null) return NoteLine.text(line);
    return NoteLine.item(
      (m.group(2) ?? '').trimRight(),
      checked: m.group(1) != ' ',
    );
  }

  @override
  bool operator ==(Object other) =>
      other is NoteLine &&
      other.text == text &&
      other.item == item &&
      other.checked == checked;

  @override
  int get hashCode => Object.hash(text, item, checked);

  @override
  String toString() =>
      item ? 'NoteLine.item($text, checked: $checked)' : 'NoteLine($text)';
}

/// The lines of [body] (`\r\n` as `\n`).
List<NoteLine> noteLines(String body) => [
  if (body.isNotEmpty)
    for (final l in body.replaceAll('\r\n', '\n').split('\n')) NoteLine.of(l),
];

/// What a card shows of a body (N1): its text lines (the lines that are not
/// items, blank lines at either end dropped), its open items and how many
/// are checked.
@immutable
class NoteDigest {
  const NoteDigest({
    this.text = const [],
    this.open = const [],
    this.checked = 0,
    this.breaks = const [],
  });

  final List<String> text;
  final List<String> open;
  final int checked;

  /// Where in [text] a new text block begins – an open item stood between
  /// its line and the one before (N1150: the editor has them apart) – in
  /// order, never 0.
  final List<int> breaks;

  bool get isEmpty => text.isEmpty && open.isEmpty && checked == 0;

  static NoteDigest of(String body) {
    final text = <String>[];
    final open = <String>[];
    final breaks = <int>[];
    var checked = 0;
    var parted = false;
    for (final l in noteLines(body)) {
      if (!l.item) {
        if (parted && text.isNotEmpty) breaks.add(text.length);
        parted = false;
        text.add(l.text);
      } else if (l.checked) {
        checked++;
      } else {
        parted = true;
        open.add(l.text);
      }
    }
    var start = 0;
    var end = text.length;
    while (start < end && text[start].trim().isEmpty) {
      start++;
    }
    while (end > start && text[end - 1].trim().isEmpty) {
      end--;
    }
    return NoteDigest(
      text: text.sublist(start, end),
      open: open,
      checked: checked,
      breaks: [
        for (final b in breaks)
          if (b > start && b < end) b - start,
      ],
    );
  }

  /// [text]'s blocks after the first that have a line that is not blank
  /// (N1150), each as where its first such line starts in [text] joined by
  /// line breaks. A blank block counts with the one before (the editor
  /// shares nothing with it).
  List<int> get partStarts {
    if (breaks.isEmpty) return const [];
    final at = <int>[];
    var offset = 0;
    for (final line in text) {
      at.add(offset);
      offset += line.length + 1;
    }
    final starts = <int>[];
    final bounds = [...breaks, text.length];
    for (var i = 0; i < breaks.length; i++) {
      for (var j = bounds[i]; j < bounds[i + 1]; j++) {
        if (text[j].trim().isEmpty) continue;
        starts.add(at[j]);
        break;
      }
    }
    return starts;
  }
}

/// What is open in [note]: in a checklist folder the task itself (1 until
/// it is done), elsewhere its unchecked items – as the server counts a
/// folder's `open` (J1).
int openInNote(NoteRow note, {required bool checklist}) {
  if (checklist) return note.done ? 0 : 1;
  var n = 0;
  for (final l in noteLines(note.body)) {
    if (l.item && !l.checked) n++;
  }
  return n;
}

/// A task's own items (J4b: “2/5” on its card): how many are checked, how
/// many there are.
(int, int) noteItemCount(String body) {
  var checked = 0;
  var all = 0;
  for (final l in noteLines(body)) {
    if (!l.item) continue;
    all++;
    if (l.checked) checked++;
  }
  return (checked, all);
}

/// What a note is called where one line names it: its title, else its first
/// text line, else its first item; empty for an empty note.
String noteName(NoteRow note) {
  final title = note.title.trim();
  if (title.isNotEmpty) return title;
  for (final l in noteLines(note.body)) {
    final t = l.text.trim();
    if (t.isNotEmpty) return t;
  }
  return '';
}

// ---- search

const Map<String, String> _plain = {
  'á': 'a', 'à': 'a', 'â': 'a', 'ä': 'a', 'ã': 'a', 'å': 'a', 'ā': 'a', //
  'ă': 'a', 'ą': 'a', //
  'ç': 'c', 'ć': 'c', 'č': 'c', 'ĉ': 'c', 'ċ': 'c', //
  'ď': 'd', 'đ': 'd', //
  'é': 'e', 'è': 'e', 'ê': 'e', 'ë': 'e', 'ē': 'e', 'ė': 'e', 'ę': 'e', //
  'ě': 'e', //
  'ğ': 'g', 'ĝ': 'g', 'ġ': 'g', 'ģ': 'g', //
  'í': 'i', 'ì': 'i', 'î': 'i', 'ï': 'i', 'ī': 'i', 'į': 'i', 'ı': 'i', //
  'ķ': 'k', 'ĺ': 'l', 'ļ': 'l', 'ľ': 'l', 'ł': 'l', //
  'ñ': 'n', 'ń': 'n', 'ň': 'n', 'ņ': 'n', //
  'ó': 'o', 'ò': 'o', 'ô': 'o', 'ö': 'o', 'õ': 'o', 'ő': 'o', 'ø': 'o', //
  'ō': 'o', //
  'ŕ': 'r', 'ř': 'r', //
  'ś': 's', 'š': 's', 'ş': 's', 'ș': 's', //
  'ť': 't', 'ţ': 't', 'ț': 't', //
  'ú': 'u', 'ù': 'u', 'û': 'u', 'ü': 'u', 'ű': 'u', 'ū': 'u', 'ů': 'u', //
  'ų': 'u', //
  'ý': 'y', 'ÿ': 'y', //
  'ź': 'z', 'ż': 'z', 'ž': 'z',
};

/// [s] in lower case without accents, one character for one – a match's
/// place in it is its place in [s] (“halo” finds “háló” and “Halogén”).
String foldNoteText(String s) {
  final b = StringBuffer();
  for (final c in s.split('')) {
    final lower = c.toLowerCase();
    final one = lower.length == 1 ? lower : c;
    b.write(_plain[one] ?? one);
  }
  return b.toString();
}

/// The words of a search, folded; none for an empty one.
List<String> noteSearchWords(String query) => [
  for (final w in foldNoteText(query.trim()).split(RegExp(r'\s+')))
    if (w.isNotEmpty) w,
];

/// Whether [note] has every word – in its title, its body or its folder's
/// name ([folder]).
bool noteMatches(NoteRow note, List<String> words, {String folder = ''}) {
  if (words.isEmpty) return true;
  final title = foldNoteText(note.title);
  final body = foldNoteText(note.body);
  final name = foldNoteText(folder);
  return words.every(
    (w) => title.contains(w) || body.contains(w) || name.contains(w),
  );
}

/// Where the words are in [text] (start, end): every place, sorted,
/// overlapping ones joined.
List<(int, int)> noteMarks(String text, List<String> words) {
  if (words.isEmpty || text.isEmpty) return const [];
  final folded = foldNoteText(text);
  final found = <(int, int)>[];
  for (final w in words) {
    var at = folded.indexOf(w);
    while (at >= 0) {
      found.add((at, at + w.length));
      at = folded.indexOf(w, at + w.length);
    }
  }
  if (found.isEmpty) return const [];
  found.sort((a, b) => a.$1.compareTo(b.$1));
  final marks = <(int, int)>[found.first];
  for (final m in found.skip(1)) {
    final (start, end) = marks.last;
    if (m.$1 <= end) {
      marks[marks.length - 1] = (start, m.$2 > end ? m.$2 : end);
    } else {
      marks.add(m);
    }
  }
  return marks;
}

/// The text lines a card shows while searching: from the first line with a
/// hit when that lies beyond the [shown]th, else all of them (null: start
/// as it is).
int? noteHitLine(List<String> lines, List<String> words, {int shown = 9}) {
  if (words.isEmpty) return null;
  for (var i = 0; i < lines.length; i++) {
    if (noteMarks(lines[i], words).isNotEmpty) return i >= shown ? i : null;
  }
  return null;
}

// ---- the list

/// J8b: the hand-made order – every list goes by the place a note was put
/// (`position`: the newest made on top, then where a drag left it; an edit
/// does not move it). A note without a place yet (0 – made elsewhere: the
/// agent, an older app; before J8b all of them, until the page gives them
/// one) comes first, as [notes] come; equal places the newest made first.
List<NoteRow> byHand(List<NoteRow> notes) {
  final indexed = [for (var i = 0; i < notes.length; i++) (i, notes[i])];
  indexed.sort((a, b) {
    final c = compareByHand(a.$2, b.$2);
    return c != 0 ? c : a.$1.compareTo(b.$1);
  });
  return [for (final e in indexed) e.$2];
}

/// [byHand]'s order of two notes (0: as they come).
int compareByHand(NoteRow a, NoteRow b) {
  final none = a.position == 0;
  if (none || b.position == 0) {
    return none == (b.position == 0) ? 0 : (none ? -1 : 1);
  }
  final c = a.position.compareTo(b.position);
  return c != 0 ? c : b.createdAt.compareTo(a.createdAt);
}

/// [notes] the newest made first; equal times keep their order (J8b: a
/// checklist folder's tasks without a place).
List<NoteRow> byNewestMade(List<NoteRow> notes) =>
    _newestFirst(notes, (n) => n.createdAt);

/// The notes a list shows, in two sections: the pinned ones and the others,
/// each in the hand-made order ([byHand]).
@immutable
class NotesSections {
  const NotesSections({this.pinned = const [], this.others = const []});

  final List<NoteRow> pinned;
  final List<NoteRow> others;

  bool get isEmpty => pinned.isEmpty && others.isEmpty;
  int get length => pinned.length + others.length;
}

/// [notes] (the newest change first) in [folder] (null: all of them) that
/// have every word, in their sections, in the hand-made order (J8b). [folders]
/// names the folders for the search. [held]: notes ticked on the page – they
/// keep the time of their change before, so a tick does not move a card
/// without a place while the page is open (#110).
NotesSections notesSections(
  List<NoteRow> notes, {
  String? folder,
  List<String> words = const [],
  Map<String, NoteFolderRow> folders = const {},
  Map<String, DateTime> held = const {},
}) {
  final pinned = <NoteRow>[];
  final others = <NoteRow>[];
  final ordered = held.isEmpty
      ? notes
      : _newestFirst(notes, (n) => held[n.id] ?? n.updatedAt);
  for (final n in ordered) {
    if (folder != null && n.folderId != folder) continue;
    if (!noteMatches(n, words, folder: folders[n.folderId]?.name ?? '')) {
      continue;
    }
    (n.pinned ? pinned : others).add(n);
  }
  return NotesSections(pinned: byHand(pinned), others: byHand(others));
}

/// A Checklist folder (J4b): the open tasks in their sections, then the
/// done ones (the newest change first, as [notes] come).
@immutable
class TaskSections {
  const TaskSections({this.open = const NotesSections(), this.done = const []});

  final NotesSections open;
  final List<NoteRow> done;

  bool get isEmpty => open.isEmpty && done.isEmpty;
}

/// [notes] (the newest change first) of the checklist folder [folder].
/// [ticking]: tasks ticked here a moment ago – still with the open ones
/// until they leave (their rest, 2491.). The open tasks go in the hand-made
/// order (J8b; those without a place the newest made first) – a tick or an
/// untick changes a task but does not move it, and an unticked one comes
/// back to its own place (#110); the done ones the newest change first.
TaskSections taskSections(
  List<NoteRow> notes, {
  required String folder,
  Set<String> ticking = const {},
}) {
  final pinned = <NoteRow>[];
  final others = <NoteRow>[];
  final done = <NoteRow>[];
  for (final n in notes) {
    if (n.folderId != folder) continue;
    if (n.done && !ticking.contains(n.id)) {
      done.add(n);
    } else {
      (n.pinned ? pinned : others).add(n);
    }
  }
  return TaskSections(
    open: NotesSections(
      pinned: byHand(byNewestMade(pinned)),
      others: byHand(byNewestMade(others)),
    ),
    done: done,
  );
}

/// [notes] by [at], the newest first; equal times keep their order (a
/// stable sort – Dart's own is not).
List<NoteRow> _newestFirst(List<NoteRow> notes, DateTime Function(NoteRow) at) {
  final indexed = [for (var i = 0; i < notes.length; i++) (i, notes[i])];
  indexed.sort((a, b) {
    final c = at(b.$2).compareTo(at(a.$2));
    return c != 0 ? c : a.$1.compareTo(b.$1);
  });
  return [for (final e in indexed) e.$2];
}

/// More's Notes tile: how many live notes, how much is open, and the last
/// changed note's name.
@immutable
class NotesOverview {
  const NotesOverview({this.notes = 0, this.open = 0, this.last = ''});

  final int notes;
  final int open;
  final String last;

  /// [notes] the newest change first; [folders] says which are checklists.
  static NotesOverview of(
    List<NoteRow> notes,
    Map<String, NoteFolderRow> folders,
  ) {
    var open = 0;
    for (final n in notes) {
      final kind = NoteKind.of(folders[n.folderId]?.kind);
      open += openInNote(n, checklist: kind == NoteKind.checklist);
    }
    return NotesOverview(
      notes: notes.length,
      open: open,
      last: notes.isEmpty ? '' : noteName(notes.first),
    );
  }

  @override
  bool operator ==(Object other) =>
      other is NotesOverview &&
      other.notes == notes &&
      other.open == open &&
      other.last == last;

  @override
  int get hashCode => Object.hash(notes, open, last);
}
