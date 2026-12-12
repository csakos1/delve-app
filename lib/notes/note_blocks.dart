import 'package:flutter/foundation.dart';

import 'note_text.dart';

// The editor's view of a body (J5a, 2489.): text blocks and checklist items
// – the open part in the body's order, the checked items apart (“N
// checked”, the newest first). Written back the open part comes first, then
// the checked items, so the body reads as the editor shows it.

/// One block: text (one or more lines) or an item.
@immutable
class NoteBlock {
  const NoteBlock.text(this.text) : item = false, checked = false;
  const NoteBlock.item(this.text, {this.checked = false}) : item = true;

  final String text;
  final bool item;
  final bool checked;

  @override
  bool operator ==(Object other) =>
      other is NoteBlock &&
      other.text == text &&
      other.item == item &&
      other.checked == checked;

  @override
  int get hashCode => Object.hash(text, item, checked);

  @override
  String toString() =>
      item ? 'NoteBlock.item($text, checked: $checked)' : 'NoteBlock($text)';
}

/// A body as blocks: [open] (text and open items, never empty – at least one
/// text block) and [checked].
@immutable
class NoteBlocks {
  const NoteBlocks(this.open, this.checked);

  final List<NoteBlock> open;
  final List<NoteBlock> checked;
}

/// [body] as blocks: neighbouring text lines make one text block, each item
/// line one item; the checked items go apart, in the body's order.
NoteBlocks parseNoteBlocks(String body) {
  final open = <NoteBlock>[];
  final checked = <NoteBlock>[];
  final text = <String>[];
  void flush() {
    if (text.isEmpty) return;
    open.add(NoteBlock.text(text.join('\n')));
    text.clear();
  }

  for (final l in noteLines(body)) {
    if (!l.item) {
      text.add(l.text);
    } else if (l.checked) {
      checked.add(NoteBlock.item(l.text, checked: true));
    } else {
      flush();
      open.add(NoteBlock.item(l.text));
    }
  }
  flush();
  if (open.isEmpty) open.add(const NoteBlock.text(''));
  return NoteBlocks(open, checked);
}

/// The body of [open] then [checked]: a text block as it is (an empty one is
/// left out), an item as `- [ ] …` / `- [x] …`.
String serializeNoteBlocks(List<NoteBlock> open, List<NoteBlock> checked) {
  final lines = <String>[];
  for (final b in open) {
    if (!b.item) {
      if (b.text.isNotEmpty) lines.add(b.text);
    } else {
      lines.add('- [${b.checked ? 'x' : ' '}] ${b.text}'.trimRight());
    }
  }
  for (final b in checked) {
    lines.add('- [x] ${b.text}'.trimRight());
  }
  return lines.join('\n');
}

/// A conflict copy's title (J1: “Háló (conflict · pixel 14:32)”): the other
/// note's name, who wrote this copy and when; null for any other title.
({String base, String by, String at})? noteConflict(String title) {
  final m = _conflict.firstMatch(title.trim());
  if (m == null) return null;
  return (base: m.group(1)!, by: m.group(2)!, at: m.group(3)!);
}

final RegExp _conflict = RegExp(r'^(.*) \(conflict · (.+) (\d{1,2}:\d{2})\)$');
