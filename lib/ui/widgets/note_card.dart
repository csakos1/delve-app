import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../l10n/app_localizations.dart';
import '../../notes/note_text.dart';
import '../../notes/notes_database.dart';
import '../../theme/delve_notes.dart';
import '../../theme/delve_theme.dart';
import '../format.dart';
import 'note_flight.dart';
import 'page_scaffolds.dart';

/// The Notes icons (round 18).
abstract final class NoteIcons {
  static const IconData note = Symbols.sticky_note_2_rounded;
  static const IconData notesFolder = Symbols.notes_rounded;
  static const IconData checklistFolder = Symbols.checklist_rounded;
  static const IconData pin = Symbols.push_pin_rounded;
  static const IconData agent = Symbols.smart_toy_rounded;
  static const IconData searchOff = Symbols.search_off_rounded;
  static const IconData move = Symbols.drive_file_move_rounded;
  static const IconData duplicate = Symbols.content_copy_rounded;
  static const IconData select = Symbols.check_circle_rounded;
  static const IconData delete = Symbols.delete_rounded;
  static const IconData restore = Symbols.restore_from_trash_rounded;
  static const IconData deleteForever = Symbols.delete_forever_rounded;
  static const IconData folders = Symbols.folder_rounded;
  static const IconData enter = Symbols.keyboard_return_rounded;
  static const IconData expand = Symbols.expand_more_rounded;
}

/// The [ContainerSource] id of a note's card: the editor grows out of it
/// and goes back into it (into its new place when the list moved it).
String noteSource(String id) => 'notes.card.$id';

/// The [ContainerText] slots a note's card shares with its editor (J5b-4,
/// DS 38 (a)): the title, the text, and the first open items in order.
const String kNoteTitleSlot = 'note.title';
const String kNoteTextSlot = 'note.text';
String noteItemSlot(int i) => 'note.item.$i';

/// The text's blocks in order (N1150): the first is [kNoteTextSlot]; a text
/// under an item flies to its own block from its own lines of the card.
String noteTextSlot(int k) => k == 0 ? kNoteTextSlot : 'note.text.$k';

/// A task's text, when it is the note's title: it flies to the editor's
/// title (J5b-4).
Widget _titled(NoteRow note, Widget text) => note.title.trim().isEmpty
    ? text
    : ContainerText(slot: kNoteTitleSlot, child: text);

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
///
/// J4b: in Select mode [selected] is set (the check box at the top right,
/// `accent-container` when on); in the Trash the card is [dimmed] and its
/// [foot] says how long it stays.
///
/// J7a: in the desktop's list pane it is [dense] (Components → Notes →
/// “Desktop (Workbench)”): 13 / 18, at most four lines of text and four
/// open items; the note open in the content is [open] (`accent-container`).
class NoteCard extends StatelessWidget {
  const NoteCard({
    super.key,
    required this.note,
    required this.onTap,
    required this.now,
    this.words = const [],
    this.onLongPress,
    this.selected,
    this.dimmed = false,
    this.foot,
    this.source = true,
    this.dense = false,
    this.open = false,
  });

  final NoteRow note;
  final VoidCallback onTap;
  final DateTime now;

  /// It is what the editor grows out of ([NoteCardShell.source]).
  final bool source;

  /// The search's words, folded (none: no search).
  final List<String> words;

  final VoidCallback? onLongPress;

  /// Select mode: whether it is selected; null: not selecting.
  final bool? selected;

  /// In the Trash: `outline-variant`, the text `text-secondary`.
  final bool dimmed;

  /// A last line (the Trash: “27 days left”).
  final String? foot;

  /// The desktop's list pane (J7a): 13 / 18, four lines, four items.
  final bool dense;

  /// The note open in the desktop's content (J7a).
  final bool open;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final cs = context.colors;
    final d = context.delve;
    final digest = NoteDigest.of(note.body);
    final title = note.title.trim();
    final ink = dimmed ? cs.onSurfaceVariant : cs.onSurface;
    final textStyle =
        (dense ? DelveNotes.deskCardPreview : DelveNotes.cardPreview).copyWith(
          color: ink,
        );
    final maxLines = dense
        ? DelveNotes.deskPreviewLines
        : DelveNotes.previewMaxLines;
    final maxItems = dense ? DelveNotes.deskCardItems : kNoteCardItems;
    final itemGap = dense ? DelveNotes.deskItemGap : DelveNotes.cardItemGap;
    // the corner's mark (the pin, the check box) keeps the first line clear
    final corner = note.pinned || selected != null;
    final children = <Widget>[];

    if (title.isNotEmpty) {
      children.add(
        Padding(
          padding: EdgeInsets.only(
            right: corner ? DelveNotes.pinClear : 0,
            bottom: DelveNotes.cardTitleBottom,
          ),
          // J5b-4: it flies to the editor's title
          child: ContainerText(
            slot: kNoteTitleSlot,
            child: Text.rich(
              markedSpan(
                context,
                title,
                words,
                style: (dense ? DelveNotes.deskCardTitle : DelveNotes.cardTitle)
                    .copyWith(color: ink),
              ),
              key: const Key('note.title'),
            ),
          ),
        ),
      );
    }

    final from = noteHitLine(digest.text, words, shown: maxLines);
    final lines = from == null ? digest.text : digest.text.sublist(from);
    if (lines.isNotEmpty) {
      final preview = lines.join('\n');
      // N1150: the blocks after the first (a search's hit line aside) fly
      // from their own lines
      final starts = from == null ? digest.partStarts : const <int>[];
      children.add(
        Padding(
          padding: EdgeInsets.only(
            right: title.isEmpty && corner ? DelveNotes.pinClear : 0,
          ),
          // J5b-4: it flies to the editor's first text, in its lines
          child: ContainerText(
            slot: kNoteTextSlot,
            parts: [
              for (var k = 0; k < starts.length; k++)
                (noteTextSlot(k + 1), starts[k]),
            ],
            child: Text.rich(
              markedSpan(
                context,
                from == null ? preview : '… $preview',
                words,
                style: textStyle,
              ),
              key: const Key('note.preview'),
              maxLines: maxLines,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ),
      );
    }

    final items = digest.open;
    if (items.isNotEmpty) {
      final shown = items.take(maxItems).toList();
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
                  padding: EdgeInsets.only(top: i == 0 ? 0 : itemGap),
                  child: _ItemRow(
                    dense: dense,
                    slot: noteItemSlot(i),
                    text: markedSpan(
                      context,
                      shown[i],
                      words,
                      style: textStyle,
                    ),
                    pinClear: children.isEmpty && i == 0 && corner,
                  ),
                ),
            ],
          ),
        ),
      );
    }
    final hidden = items.length - maxItems;
    final more = [
      if (hidden > 0) l.notesCardMore(hidden),
      if (digest.checked > 0) l.notesCardChecked(digest.checked),
    ];
    if (more.isNotEmpty) {
      children.add(
        Padding(
          padding: EdgeInsets.only(top: itemGap + (dense ? 2 : 0)),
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
          padding: EdgeInsets.only(right: corner ? DelveNotes.pinClear : 0),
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

    if (foot case final f?) {
      children.add(
        Padding(
          padding: const EdgeInsets.only(top: DelveNotes.agentTop),
          child: Text(
            f,
            key: const Key('note.foot'),
            style: context.text.labelMedium!.copyWith(color: d.textMuted),
          ),
        ),
      );
    }

    return NoteCardShell(
      note: note,
      onTap: onTap,
      onLongPress: onLongPress,
      selected: selected,
      dimmed: dimmed,
      source: source,
      dense: dense,
      open: open,
      padding: dense ? DelveNotes.deskCardPadding : DelveNotes.cardPadding,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: children,
      ),
    );
  }
}

/// A task of a Checklist folder (J4b, 2491.): a 26 dp round check at the
/// left (2 dp `outline`), 12 from the text (14 / 20; struck and
/// `textDisabled` when done), the task's own items as “2/5”. A tap on the
/// check ticks it ([onTick]); the card opens the note. J7a: [dense] and
/// [open] in the desktop's list pane, as [NoteCard]'s (a 20 dp check).
class NoteTaskCard extends StatelessWidget {
  const NoteTaskCard({
    super.key,
    required this.note,
    required this.onTap,
    required this.now,
    this.onTick,
    this.onLongPress,
    this.done,
    this.words = const [],
    this.selected,
    this.dimmed = false,
    this.foot,
    this.source = true,
    this.dense = false,
    this.open = false,
  });

  final NoteRow note;
  final VoidCallback onTap;
  final DateTime now;

  /// It is what the editor grows out of ([NoteCardShell.source]).
  final bool source;

  /// The check (null: it cannot be ticked here – Select mode, the Trash).
  final VoidCallback? onTick;
  final VoidCallback? onLongPress;

  /// Shown as done (a tick waiting for its rest); null: as the note is.
  final bool? done;
  final List<String> words;
  final bool? selected;
  final bool dimmed;
  final String? foot;
  final bool dense;
  final bool open;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final cs = context.colors;
    final d = context.delve;
    final isDone = done ?? note.done;
    final name = noteName(note);
    final (checked, all) = noteItemCount(note.body);
    final check = dense ? DelveNotes.deskTaskCheck : DelveNotes.taskCheck;
    final line = dense ? 18.0 : 20.0;
    final style = (dense ? DelveNotes.deskCardPreview : DelveNotes.cardPreview)
        .copyWith(
          color: isDone
              ? d.textDisabled
              : (dimmed ? cs.onSurfaceVariant : cs.onSurface),
        );
    final corner = note.pinned || selected != null;
    final text = name.isEmpty ? l.notesCardEmpty : name;
    final mono = DelveText.monoSmall.copyWith(color: d.textMuted);
    return NoteCardShell(
      note: note,
      onTap: onTap,
      onLongPress: onLongPress,
      selected: selected,
      dimmed: dimmed,
      inner: onTick != null,
      source: source,
      dense: dense,
      open: open,
      padding: dense ? DelveNotes.deskCardPadding : DelveNotes.taskPadding,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          TaskCheck(done: isDone, onTap: onTick, size: check),
          SizedBox(width: dense ? DelveNotes.deskTaskGap : DelveNotes.taskGap),
          Expanded(
            child: Padding(
              padding: EdgeInsets.only(
                top: (check - line) / 2,
                right: corner ? DelveNotes.pinClear : 0,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  // the strike draws left → right (DS 38 (c))
                  StrikeReveal(
                    struck: isDone,
                    line: Text(
                      text,
                      maxLines: 4,
                      overflow: TextOverflow.ellipsis,
                      style: style.copyWith(
                        color: Colors.transparent,
                        decoration: TextDecoration.lineThrough,
                        decorationColor: d.textDisabled,
                      ),
                    ),
                    child: _titled(
                      note,
                      Text.rich(
                        markedSpan(context, text, words, style: style),
                        key: const Key('note.task'),
                        maxLines: 4,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ),
                  if (all > 0)
                    Padding(
                      padding: const EdgeInsets.only(top: 2),
                      child: Text(
                        '$checked/$all',
                        key: const Key('note.items'),
                        style: mono,
                      ),
                    ),
                  if (foot case final f?)
                    Padding(
                      padding: const EdgeInsets.only(top: DelveNotes.agentTop),
                      child: Text(
                        f,
                        key: const Key('note.foot'),
                        style: context.text.labelMedium!.copyWith(
                          color: d.textMuted,
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// A task's round check (26 dp, 2 dp `outline`; the desktop's list: 20);
/// done: filled `textDisabled` with a `check` in the page's colour, popping
/// from 0.6.
class TaskCheck extends StatelessWidget {
  const TaskCheck({
    super.key,
    required this.done,
    this.onTap,
    this.size = DelveNotes.taskCheck,
  });

  final bool done;
  final VoidCallback? onTap;
  final double size;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final cs = context.colors;
    final d = context.delve;
    final reduced = MediaQuery.disableAnimationsOf(context);
    final ring = TweenAnimationBuilder<double>(
      key: ValueKey(done),
      tween: Tween(
        begin: done && !reduced ? DelveNotes.checkPopFrom : 1,
        end: 1,
      ),
      duration: reduced ? Duration.zero : const Duration(milliseconds: 320),
      curve: Curves.easeOutBack,
      builder: (context, scale, child) =>
          Transform.scale(scale: scale, child: child),
      child: Container(
        key: Key(done ? 'note.check.done' : 'note.check'),
        width: size,
        height: size,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: done ? d.textDisabled : null,
          border: done
              ? null
              : Border.all(
                  color: cs.outline,
                  width: DelveNotes.taskCheckStroke,
                ),
        ),
        child: done
            ? Center(
                child: SymbolIcon(
                  DelveIcons.check,
                  size: size * 18 / DelveNotes.taskCheck,
                  color: cs.surface,
                ),
              )
            : null,
      ),
    );
    final tap = onTap;
    if (tap == null) return ring;
    return Semantics(
      button: true,
      checked: done,
      label: done ? l.notesUntick : l.notesTick,
      excludeSemantics: true,
      child: InkResponse(
        key: const Key('note.tick'),
        onTap: tap,
        radius: DelveTokens.touchTarget / 2,
        child: ring,
      ),
    );
  }
}

/// The card's frame (N1): a 1 dp outline, no fill (the page shows), radius
/// 12 – the [ContainerSource] its note grows out of. Selected:
/// `accent-container` fill and outline, an 18 dp check box at the top right
/// (the pin hides); dimmed (the Trash): `outline-variant`. J7a: [open] – the
/// note open in the desktop's content – `accent-container` too, without the
/// box; [dense] – the desktop's list – a step up under the pointer.
class NoteCardShell extends StatelessWidget {
  const NoteCardShell({
    super.key,
    required this.note,
    required this.onTap,
    required this.padding,
    required this.child,
    this.onLongPress,
    this.selected,
    this.dimmed = false,
    this.inner = false,
    this.source = true,
    this.dense = false,
    this.open = false,
  });

  final NoteRow note;
  final VoidCallback onTap;
  final VoidCallback? onLongPress;
  final EdgeInsets padding;
  final Widget child;
  final bool? selected;
  final bool dimmed;

  /// It is its note's [ContainerSource] (the editor grows out of it). Off
  /// on a neighbouring folder's page drawn while a swipe moves (J5b-3):
  /// the same note's card on the chosen page is the one.
  final bool source;

  /// Something inside has its own action (a task's check): it stays
  /// reachable; otherwise the card is one button.
  final bool inner;

  /// The desktop's list pane: hover is a step up (the Workbench's rows).
  final bool dense;

  /// The note open in the desktop's content.
  final bool open;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final cs = context.colors;
    final d = context.delve;
    final on = (selected ?? false) || (open && selected == null);
    final outline = on
        ? cs.primaryContainer
        : (dimmed ? cs.outlineVariant : cs.outline);
    final shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(DelveNotes.cardRadius),
      side: BorderSide(color: outline, width: DelveTokens.hairline),
    );
    final label = [
      if (note.pinned) l.notesPinned,
      noteName(note),
    ].where((s) => s.isNotEmpty).join(', ');
    final Widget? corner = selected != null
        ? _SelectBox(on: on)
        : note.pinned
        ? SymbolIcon(
            NoteIcons.pin,
            key: const Key('note.pin'),
            size: DelveNotes.pinIcon,
            filled: true,
            color: d.textMuted,
          )
        : null;
    return ContainerSource(
      id: noteSource(note.id),
      enabled: source,
      radius: DelveNotes.cardRadius,
      color: on ? cs.primaryContainer : cs.surface,
      border: outline,
      child: Semantics(
        button: true,
        selected: selected,
        label: label.isEmpty ? l.notesCardEmpty : label,
        onTap: onTap,
        onLongPress: onLongPress,
        excludeSemantics: !inner,
        child: Material(
          type: on ? MaterialType.canvas : MaterialType.transparency,
          color: on ? cs.primaryContainer : null,
          shape: shape,
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onTap,
            onLongPress: onLongPress,
            customBorder: shape,
            splashFactory: NoSplash.splashFactory,
            overlayColor: WidgetStateProperty.resolveWith(
              (s) =>
                  s.contains(WidgetState.pressed) ||
                      (dense && !on && s.contains(WidgetState.hovered))
                  ? cs.surfaceContainer
                  : Colors.transparent,
            ),
            child: Stack(
              children: [
                Padding(padding: padding, child: child),
                if (corner != null)
                  Positioned(
                    top: DelveNotes.pinInset,
                    right: DelveNotes.pinInset,
                    child: corner,
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Select mode's check box (18 dp, radius 3): on – `signal` with a `check`
/// (16), popping as it turns on; off – a 2 dp `outline`.
class _SelectBox extends StatelessWidget {
  const _SelectBox({required this.on});

  final bool on;

  @override
  Widget build(BuildContext context) {
    final cs = context.colors;
    final d = context.delve;
    final reduced = MediaQuery.disableAnimationsOf(context);
    return TweenAnimationBuilder<double>(
      key: ValueKey(on),
      tween: Tween(begin: on && !reduced ? DelveNotes.checkPopFrom : 1, end: 1),
      duration: reduced ? Duration.zero : const Duration(milliseconds: 260),
      curve: Curves.easeOutBack,
      builder: (context, scale, child) =>
          Transform.scale(scale: scale, child: child),
      child: Container(
        key: Key(on ? 'note.select.on' : 'note.select.off'),
        width: DelveNotes.selectBox,
        height: DelveNotes.selectBox,
        decoration: BoxDecoration(
          color: on ? d.signal : null,
          borderRadius: BorderRadius.circular(DelveNotes.selectBoxRadius),
          border: on ? null : Border.all(color: cs.outline, width: 2),
        ),
        child: on
            ? Center(
                child: SymbolIcon(
                  DelveIcons.check,
                  size: 16,
                  color: d.onSignal,
                ),
              )
            : null,
      ),
    );
  }
}

/// An open item on a card: a 16 dp square box (radius 4, 1.5 dp
/// `text-secondary`) and the text at 14 / 20. J5b-4: it flies to the
/// editor's item ([slot]), its box too.
class _ItemRow extends StatelessWidget {
  const _ItemRow({
    required this.slot,
    required this.text,
    this.pinClear = false,
    this.dense = false,
  });

  final String slot;
  final TextSpan text;
  final bool pinClear;

  /// The desktop's list (J7a): a 14 dp box in the 18 dp line, two lines.
  final bool dense;

  @override
  Widget build(BuildContext context) {
    final cs = context.colors;
    return Padding(
      padding: EdgeInsets.only(right: pinClear ? DelveNotes.pinClear : 0),
      child: ContainerText(
        slot: slot,
        boxed: true,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              // the box in the middle of the first 20 dp line (18 dense)
              padding: const EdgeInsets.only(top: 2),
              child: Container(
                key: const Key('note.box'),
                width: dense ? DelveNotes.deskCardBox : DelveNotes.cardBox,
                height: dense ? DelveNotes.deskCardBox : DelveNotes.cardBox,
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
                maxLines: dense ? 2 : 3,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
