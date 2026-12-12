import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../l10n/app_localizations.dart';
import '../../notes/note_text.dart';
import '../../notes/notes_database.dart';
import '../../theme/delve_notes.dart';
import '../../theme/delve_theme.dart';
import '../format.dart';
import 'page_scaffolds.dart';

/// The Notes icons (round 18).
abstract final class NoteIcons {
  static const IconData note = Symbols.sticky_note_2_rounded;
  static const IconData notesFolder = Symbols.notes_rounded;
  static const IconData checklistFolder = Symbols.checklist_rounded;
  static const IconData pin = Symbols.push_pin_rounded;
  static const IconData agent = Symbols.smart_toy_rounded;
  static const IconData searchOff = Symbols.search_off_rounded;
}

/// The [ContainerSource] id of a note's card: the editor grows out of it
/// and goes back into it (into its new place when the list moved it).
String noteSource(String id) => 'notes.card.$id';

/// Who changed a note last when the agent did (J1: `last_by`).
const String kNoteAgent = 'agent';

/// A card shows at most this many open items; the rest are counted.
const int kNoteCardItems = 9;

/// [text] with the places in [marks] on `accent-container`
/// (`on-accent-container` letters) – a search hit.
TextSpan markedSpan(
  BuildContext context,
  String text,
  List<String> words, {
  TextStyle? style,
}) {
  final marks = noteMarks(text, words);
  if (marks.isEmpty) return TextSpan(text: text, style: style);
  final cs = context.colors;
  final hit = TextStyle(
    backgroundColor: cs.primaryContainer,
    color: cs.onPrimaryContainer,
  );
  final spans = <TextSpan>[];
  var at = 0;
  for (final (start, end) in marks) {
    if (start > at) spans.add(TextSpan(text: text.substring(at, start)));
    spans.add(TextSpan(text: text.substring(start, end), style: hit));
    at = end;
  }
  if (at < text.length) spans.add(TextSpan(text: text.substring(at)));
  return TextSpan(style: style, children: spans);
}

/// A note in the grid (N1, “as the screenshot”): a 1 dp outline, no fill
/// (the page shows), radius 12, padding 14 / 16 · the title (Inter 600,
/// 14 / 20; none on an untitled note) · the text in `text`, at most nine
/// lines · the open items, each with a 16 dp square box, then “+ 2 checked”
/// · a pinned card's pin at the top right · the agent's mark at the foot
/// when it changed the note last. No folder and no time. While searching,
/// the hits are marked and the text starts at the first hit when that lies
/// beyond the ninth line.
class NoteCard extends StatelessWidget {
  const NoteCard({
    super.key,
    required this.note,
    required this.onTap,
    required this.now,
    this.words = const [],
  });

  final NoteRow note;
  final VoidCallback onTap;
  final DateTime now;

  /// The search's words, folded (none: no search).
  final List<String> words;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final cs = context.colors;
    final d = context.delve;
    final digest = NoteDigest.of(note.body);
    final title = note.title.trim();
    final textStyle = DelveNotes.cardPreview.copyWith(color: cs.onSurface);
    final children = <Widget>[];

    if (title.isNotEmpty) {
      children.add(
        Padding(
          padding: EdgeInsets.only(
            right: note.pinned ? DelveNotes.pinClear : 0,
            bottom: DelveNotes.cardTitleBottom,
          ),
          child: Text.rich(
            markedSpan(
              context,
              title,
              words,
              style: DelveNotes.cardTitle.copyWith(color: cs.onSurface),
            ),
            key: const Key('note.title'),
          ),
        ),
      );
    }

    final from = noteHitLine(
      digest.text,
      words,
      shown: DelveNotes.previewMaxLines,
    );
    final lines = from == null ? digest.text : digest.text.sublist(from);
    if (lines.isNotEmpty) {
      final preview = lines.join('\n');
      children.add(
        Padding(
          padding: EdgeInsets.only(
            right: title.isEmpty && note.pinned ? DelveNotes.pinClear : 0,
          ),
          child: Text.rich(
            markedSpan(
              context,
              from == null ? preview : '… $preview',
              words,
              style: textStyle,
            ),
            key: const Key('note.preview'),
            maxLines: DelveNotes.previewMaxLines,
            overflow: TextOverflow.ellipsis,
          ),
        ),
      );
    }

    final open = digest.open;
    if (open.isNotEmpty) {
      final shown = open.take(kNoteCardItems).toList();
      children.add(
        Padding(
          padding: EdgeInsets.only(
            top: children.isEmpty ? 0 : DelveNotes.cardItemsTop,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (var i = 0; i < shown.length; i++)
                Padding(
                  padding: EdgeInsets.only(
                    top: i == 0 ? 0 : DelveNotes.cardItemGap,
                  ),
                  child: _ItemRow(
                    text: markedSpan(
                      context,
                      shown[i],
                      words,
                      style: textStyle,
                    ),
                    pinClear: children.isEmpty && i == 0 && note.pinned,
                  ),
                ),
            ],
          ),
        ),
      );
    }
    final hidden = open.length - kNoteCardItems;
    final more = [
      if (hidden > 0) l.notesCardMore(hidden),
      if (digest.checked > 0) l.notesCardChecked(digest.checked),
    ];
    if (more.isNotEmpty) {
      children.add(
        Padding(
          padding: const EdgeInsets.only(top: DelveNotes.cardItemGap),
          child: Text(
            '+ ${more.join(' · ')}',
            key: const Key('note.more'),
            style: DelveNotes.cardMore.copyWith(color: d.textMuted),
          ),
        ),
      );
    }
    if (children.isEmpty) {
      children.add(
        Padding(
          padding: EdgeInsets.only(
            right: note.pinned ? DelveNotes.pinClear : 0,
          ),
          child: Text(
            l.notesCardEmpty,
            style: textStyle.copyWith(color: d.textMuted),
          ),
        ),
      );
    }

    if (note.updatedBy == kNoteAgent) {
      final mark = DelveText.monoSmall.copyWith(fontSize: 11, color: d.signal);
      children.add(
        Padding(
          key: const Key('note.agent'),
          padding: const EdgeInsets.only(top: DelveNotes.agentTop),
          child: Row(
            children: [
              SymbolIcon(
                NoteIcons.agent,
                size: DelveNotes.agentIcon,
                color: d.signal,
              ),
              const SizedBox(width: DelveTokens.space1),
              Flexible(
                child: Text(
                  l.notesAgentMark(clockTime(note.updatedAt, now)),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: mark,
                ),
              ),
            ],
          ),
        ),
      );
    }

    final shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(DelveNotes.cardRadius),
      side: BorderSide(color: cs.outline, width: DelveTokens.hairline),
    );
    final label = [
      if (note.pinned) l.notesPinned,
      noteName(note),
    ].where((s) => s.isNotEmpty).join(', ');
    return ContainerSource(
      id: noteSource(note.id),
      radius: DelveNotes.cardRadius,
      color: cs.surface,
      border: cs.outline,
      child: Semantics(
        button: true,
        label: label.isEmpty ? l.notesCardEmpty : label,
        onTap: onTap,
        excludeSemantics: true,
        child: Material(
          type: MaterialType.transparency,
          shape: shape,
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onTap,
            customBorder: shape,
            splashFactory: NoSplash.splashFactory,
            overlayColor: WidgetStateProperty.resolveWith(
              (s) => s.contains(WidgetState.pressed)
                  ? cs.surfaceContainer
                  : Colors.transparent,
            ),
            child: Stack(
              children: [
                Padding(
                  padding: DelveNotes.cardPadding,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    mainAxisSize: MainAxisSize.min,
                    children: children,
                  ),
                ),
                if (note.pinned)
                  Positioned(
                    top: DelveNotes.pinInset,
                    right: DelveNotes.pinInset,
                    child: SymbolIcon(
                      NoteIcons.pin,
                      key: const Key('note.pin'),
                      size: DelveNotes.pinIcon,
                      filled: true,
                      color: d.textMuted,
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

/// An open item on a card: a 16 dp square box (radius 4, 1.5 dp
/// `text-secondary`) and the text at 14 / 20.
class _ItemRow extends StatelessWidget {
  const _ItemRow({required this.text, this.pinClear = false});

  final TextSpan text;
  final bool pinClear;

  @override
  Widget build(BuildContext context) {
    final cs = context.colors;
    return Padding(
      padding: EdgeInsets.only(right: pinClear ? DelveNotes.pinClear : 0),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            // the box in the middle of the first 20 dp line
            padding: const EdgeInsets.only(top: 2),
            child: Container(
              key: const Key('note.box'),
              width: DelveNotes.cardBox,
              height: DelveNotes.cardBox,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(DelveNotes.cardBoxRadius),
                border: Border.all(
                  color: cs.onSurfaceVariant,
                  width: DelveNotes.cardBoxStroke,
                ),
              ),
            ),
          ),
          const SizedBox(width: DelveTokens.space2),
          Expanded(
            child: Text.rich(
              text,
              maxLines: 3,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      ),
    );
  }
}
