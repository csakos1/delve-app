import 'dart:async';

import 'package:flutter/material.dart';

import '../../haptics/haptics.dart';
import '../../l10n/app_localizations.dart';
import '../../notes/note_blocks.dart';
import '../../theme/delve_notes.dart';
import '../../theme/delve_theme.dart';
import 'note_card.dart';
import 'page_scaffolds.dart';

/// Every block's field starts with this (zero width): a Backspace at the
/// start of a block deletes it – that is how the editor sees it on every
/// keyboard (an empty field reports no Backspace of its own).
const String kBlockMark = '​';

/// One block as the editor holds it.
class _Block {
  _Block(this.id, this.item, String text, {this.checked = false})
    : controller = TextEditingController(text: '$kBlockMark$text'),
      focus = FocusNode(debugLabel: 'note.block.$id');

  final int id;
  bool item;
  bool checked;

  /// Ticked a moment ago: it rests before it goes under “N checked”.
  bool resting = false;
  final TextEditingController controller;
  final FocusNode focus;

  /// Its field, wherever the block goes: a block that turns from an item
  /// into text (or back) keeps the same field – the keyboard, the caret and
  /// the input connection stay with it (#110: Enter, then Backspace hid the
  /// caret and the keyboard, as a new field took the focus it never got).
  final GlobalKey field = GlobalKey();

  /// The text as last seen (a selection-only change is not an edit).
  String seen = '';

  String get text => controller.text.replaceAll(kBlockMark, '');

  NoteBlock get block =>
      item ? NoteBlock.item(text, checked: checked) : NoteBlock.text(text);

  void dispose() {
    controller.dispose();
    focus.dispose();
  }
}

/// The block editor (J5a, 2489.; DS 38-15 … 38-18): text blocks (bodyLarge
/// 16 / 24) and checklist items (a 20 dp square box, 12 to the text), 10 dp
/// between blocks.
///
/// - Enter in an item makes the next item (the text after the caret goes
///   with it); Enter in an empty item turns it into text;
/// - Backspace at the start of an item turns it into text (joined to the
///   text above); at the start of a text block under an item, its first
///   line joins the item;
/// - a tap on a box checks the item (`segment`): it rests 400 ms, then goes
///   under “N checked” (collapsed by default; the newest first; a tap on a
///   checked box brings it back, at the end of the open part);
/// - a long press on a box picks the item up (`pickUp`, `segment 0.4` per
///   place, `drop`); the handles show on the open items meanwhile;
/// - [toggleItem] (the keyboard bar's ☐) turns the caret's line into an item
///   or the item back into text.
///
/// [header] and [footer] stand above and under the blocks in the same
/// scroll (the title, the foot). [onChanged] gets the body after each edit.
class NoteBlocksEditor extends StatefulWidget {
  const NoteBlocksEditor({
    super.key,
    required this.body,
    required this.onChanged,
    this.header,
    this.footer,
    this.autofocus = false,
    this.padding = EdgeInsets.zero,
  });

  /// The body it starts from ([NoteBlocksEditorState.reset] for a new one).
  final String body;
  final ValueChanged<String> onChanged;
  final Widget? header;
  final Widget? footer;

  /// A new note: the first block takes the focus.
  final bool autofocus;
  final EdgeInsets padding;

  @override
  State<NoteBlocksEditor> createState() => NoteBlocksEditorState();
}

class NoteBlocksEditorState extends State<NoteBlocksEditor> {
  final _open = <_Block>[];
  final _checked = <_Block>[];
  var _ids = 0;

  /// Our own change of a field's value: not an edit to react to.
  bool _quiet = false;

  bool _checkedOpen = false;

  /// A drag: where it began, the place it is over.
  int? _dragFrom;
  int _slot = 0;
  double _downY = 0;

  final _rests = <int, Timer>{};

  @override
  void initState() {
    super.initState();
    _load(widget.body);
  }

  @override
  void dispose() {
    for (final t in _rests.values) {
      t.cancel();
    }
    for (final b in [..._open, ..._checked]) {
      b.dispose();
    }
    super.dispose();
  }

  // ---- what the screen asks

  /// The body now.
  String get body => serializeNoteBlocks(
    [for (final b in _open) b.block],
    [for (final b in _checked) b.block],
  );

  /// A block has the focus.
  bool get hasFocus => [..._open, ..._checked].any((b) => b.focus.hasFocus);

  /// Starts again from [body] (the note changed elsewhere and nothing is
  /// being typed here).
  void reset(String body) {
    final old = [..._open, ..._checked];
    _open.clear();
    _checked.clear();
    _load(body);
    _disposeLater(old);
    setState(() {});
  }

  /// The first block takes the focus, the caret at its end.
  void focusFirst() {
    final b = _open.first;
    b.focus.requestFocus();
    _caret(b, b.controller.text.length);
  }

  /// The keyboard bar's ☐: the focused block's caret line becomes an item,
  /// or the focused item becomes text.
  void toggleItem() {
    final b = _open.where((b) => b.focus.hasFocus).firstOrNull;
    if (b == null) return;
    final i = _open.indexOf(b);
    final at = (b.controller.selection.baseOffset - 1).clamp(0, b.text.length);
    if (b.item) {
      b.item = false;
      _normalize(focus: b, at: at);
    } else {
      final text = b.text;
      final start = at == 0 ? 0 : text.lastIndexOf('\n', at - 1) + 1;
      var end = text.indexOf('\n', at);
      if (end < 0) end = text.length;
      final before = start == 0 ? '' : text.substring(0, start - 1);
      final line = text.substring(start, end);
      final after = end >= text.length ? '' : text.substring(end + 1);
      final item = _make(true, line);
      _open
        ..removeAt(i)
        ..insertAll(i, [
          if (before.isNotEmpty) _make(false, before),
          item,
          if (after.isNotEmpty) _make(false, after),
        ]);
      _disposeLater([b]);
      _normalize(focus: item, at: at - start);
    }
    _edited();
  }

  // ---- the blocks

  void _load(String body) {
    final blocks = parseNoteBlocks(body);
    for (final b in blocks.open) {
      _open.add(_make(b.item, b.text));
    }
    for (final b in blocks.checked) {
      _checked.add(_make(true, b.text, checked: true));
    }
  }

  _Block _make(bool item, String text, {bool checked = false}) {
    final b = _Block(_ids++, item, text, checked: checked);
    b.seen = b.text;
    b.controller.addListener(() => _changed(b));
    return b;
  }

  /// Runs [f] after this frame (a field may still be laid out in it).
  void _afterFrame(VoidCallback f) =>
      WidgetsBinding.instance.addPostFrameCallback((_) => f());

  /// Blocks that left: their fields go after the frame that drops them.
  void _disposeLater(List<_Block> blocks) => _afterFrame(() {
    for (final b in blocks) {
      b.dispose();
    }
  });

  void _set(_Block b, String text, int caret) {
    _quiet = true;
    b.controller.value = TextEditingValue(
      text: '$kBlockMark$text',
      selection: TextSelection.collapsed(
        offset: (caret + 1).clamp(1, text.length + 1),
      ),
    );
    b.seen = text;
    _quiet = false;
  }

  void _caret(_Block b, int offset) {
    _quiet = true;
    b.controller.selection = TextSelection.collapsed(
      offset: offset.clamp(1, b.controller.text.length),
    );
    _quiet = false;
  }

  void _focus(_Block b, int at) {
    b.focus.requestFocus();
    // after the frame that builds it
    _afterFrame(() {
      if (!mounted || !b.focus.hasFocus) return;
      _caret(b, at + 1);
    });
  }

  /// A field's value changed.
  void _changed(_Block b) {
    if (_quiet) return;
    final v = b.controller.value;
    if (!v.text.startsWith(kBlockMark)) {
      final now = v.text.replaceAll(kBlockMark, '');
      if (now == b.seen) {
        // only the mark went: a Backspace at the start
        _backspaceAtStart(b, now);
        return;
      }
      // the mark went with more (select all, type): put it back
      _set(b, now, v.selection.isValid ? v.selection.baseOffset : now.length);
      if (b.item && now.contains('\n')) {
        _enter(b);
        return;
      }
      _edited();
      return;
    }
    if (b.item && v.text.contains('\n')) {
      _enter(b);
      return;
    }
    final sel = v.selection;
    if (sel.isValid && sel.isCollapsed && sel.baseOffset == 0) {
      _caret(b, 1);
    }
    if (b.text != b.seen) {
      b.seen = b.text;
      _edited();
    }
  }

  void _edited() => widget.onChanged(body);

  /// Enter in an item: the next item(s); in an empty open item: text.
  void _enter(_Block b) {
    final parts = b.controller.text.replaceAll(kBlockMark, '').split('\n');
    if (b.checked) {
      // a checked item stays one line
      _set(b, parts.join(' '), parts.join(' ').length);
      _edited();
      return;
    }
    if (parts.length == 2 && parts[0].isEmpty && parts[1].isEmpty) {
      b.item = false;
      _set(b, '', 0);
      _normalize(focus: b, at: 0);
      _edited();
      return;
    }
    _set(b, parts.first, parts.first.length);
    final i = _open.indexOf(b);
    final made = [for (final p in parts.skip(1)) _make(true, p)];
    _open.insertAll(i + 1, made);
    setState(() {});
    _focus(made.last, 0);
    _edited();
  }

  /// The block's mark went: a Backspace at its start.
  void _backspaceAtStart(_Block b, String text) {
    if (b.checked) {
      _set(b, text, 0);
      _edited();
      return;
    }
    final i = _open.indexOf(b);
    final prev = i > 0 ? _open[i - 1] : null;
    if (b.item) {
      // the item turns into text, joined to the text above
      b.item = false;
      _set(b, text, 0);
      _normalize(focus: b, at: 0);
    } else if (prev != null && prev.item) {
      // the text's first line joins the item above
      final cut = text.indexOf('\n');
      final line = cut < 0 ? text : text.substring(0, cut);
      final rest = cut < 0 ? '' : text.substring(cut + 1);
      final join = prev.text.length;
      _set(prev, prev.text + line, join);
      if (rest.isEmpty && _open.length > 1) {
        _open.removeAt(i);
        _disposeLater([b]);
      } else {
        _set(b, rest, 0);
      }
      setState(() {});
      _focus(prev, join);
    } else {
      _set(b, text, 0);
    }
    _edited();
  }

  /// Neighbouring text blocks become one; there is always a block. [focus]
  /// keeps the caret at [at] (in its text) wherever it ends up.
  void _normalize({_Block? focus, int at = 0}) {
    var target = focus;
    var caret = at;
    for (var i = 0; i < _open.length - 1;) {
      final a = _open[i];
      final c = _open[i + 1];
      if (a.item || c.item) {
        i++;
        continue;
      }
      final joined = a.text.isEmpty
          ? c.text
          : (c.text.isEmpty ? a.text : '${a.text}\n${c.text}');
      if (target == c) {
        target = a;
        caret = (a.text.isEmpty ? 0 : a.text.length + 1) + caret;
      }
      _set(a, joined, 0);
      _open.removeAt(i + 1);
      _disposeLater([c]);
    }
    if (_open.isEmpty) _open.add(_make(false, ''));
    setState(() {});
    if (target != null && _open.contains(target)) _focus(target, caret);
  }

  // ---- checking

  void _check(_Block b) {
    context.haptic(HapticRecipe.segment);
    if (_checked.contains(b)) {
      // back to the open part, at its end
      b.checked = false;
      _checked.remove(b);
      _open.add(b);
      _normalize();
      _edited();
      return;
    }
    if (b.resting) {
      // unticked while it rests: it stays
      _rests.remove(b.id)?.cancel();
      b
        ..resting = false
        ..checked = false;
      setState(() {});
      _edited();
      return;
    }
    b
      ..checked = true
      ..resting = true;
    setState(() {});
    _edited();
    _rests[b.id] = Timer(DelveNotes.checkedRest, () {
      _rests.remove(b.id);
      if (!mounted || !b.resting) return;
      b.resting = false;
      _open.remove(b);
      _checked.insert(0, b);
      _normalize();
      _edited();
    });
  }

  // ---- dragging

  void _started(int index) {
    _dragFrom = index;
    _slot = index;
    context.haptic(HapticRecipe.pickUp);
    setState(() {});
  }

  void _dragged(PointerMoveEvent e) {
    final from = _dragFrom;
    if (from == null) return;
    final slot = (from + ((e.position.dy - _downY) / 34)).round().clamp(
      0,
      _open.length - 1,
    );
    if (slot == _slot) return;
    _slot = slot;
    context.haptic(HapticRecipe.segment, strength: 0.4);
  }

  void _reorder(int from, int to) {
    final at = to > from ? to - 1 : to;
    _dragFrom = null;
    if (at != from) {
      context.haptic(HapticRecipe.drop);
      final b = _open.removeAt(from);
      _open.insert(at, b);
      _normalize();
      _edited();
    } else {
      setState(() {});
    }
  }

  // ---- drawing

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final cs = context.colors;
    final d = context.delve;
    final dragging = _dragFrom != null;
    final only = _open.length == 1 && !_open.first.item;
    final footer = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        if (_checked.isNotEmpty) ...[
          Semantics(
            button: true,
            expanded: _checkedOpen,
            child: InkWell(
              key: const Key('noteEditor.checked'),
              onTap: () => setState(() => _checkedOpen = !_checkedOpen),
              child: SizedBox(
                height: DelveNotes.checkedRow,
                child: Row(
                  children: [
                    SymbolIcon(
                      _checkedOpen ? NoteIcons.expand : DelveIcons.chevronRight,
                      size: DelveTokens.iconMd,
                      color: d.textMuted,
                    ),
                    const SizedBox(width: DelveTokens.space2),
                    Text(
                      l.notesCardChecked(_checked.length),
                      key: const Key('noteEditor.checkedCount'),
                      style: context.text.labelLarge!.copyWith(
                        fontSize: 13,
                        height: 18 / 13,
                        color: d.textMuted,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          if (_checkedOpen)
            for (final b in _checked)
              _ItemRow(
                key: ValueKey('noteEditor.block.${b.id}'),
                block: b,
                hint: '',
                onCheck: () => _check(b),
              ),
        ],
        ?widget.footer,
      ],
    );
    return Listener(
      onPointerDown: (e) => _downY = e.position.dy,
      onPointerMove: _dragged,
      child: ReorderableListView(
        key: const Key('noteEditor.blocks'),
        padding: widget.padding,
        buildDefaultDragHandles: false,
        header: widget.header,
        footer: footer,
        onReorderStart: _started,
        onReorderEnd: (_) => setState(() => _dragFrom = null),
        onReorder: _reorder,
        proxyDecorator: (child, _, animation) => Transform.scale(
          scale: DelveNotes.liftedScale,
          child: Material(
            color: cs.surfaceContainer,
            elevation: DelveTokens.materialElevation1,
            borderRadius: BorderRadius.circular(10),
            child: child,
          ),
        ),
        children: [
          for (final (i, b) in _open.indexed)
            b.item
                ? _ItemRow(
                    key: ValueKey('noteEditor.block.${b.id}'),
                    block: b,
                    index: i,
                    handle: dragging,
                    hint: l.notesItemHint,
                    onCheck: () => _check(b),
                  )
                : _TextBlock(
                    key: ValueKey('noteEditor.block.${b.id}'),
                    block: b,
                    hint: only ? l.notesBodyHint : '',
                    autofocus: widget.autofocus && i == 0,
                  ),
        ],
      ),
    );
  }
}

InputDecoration _plain(String hint, TextStyle style) => InputDecoration(
  hintText: hint.isEmpty ? null : hint,
  hintStyle: style,
  border: InputBorder.none,
  enabledBorder: InputBorder.none,
  focusedBorder: InputBorder.none,
  filled: false,
  isDense: true,
  contentPadding: EdgeInsets.zero,
);

/// A text block: bodyLarge 16 / 24 in `text`, 5 above and under.
class _TextBlock extends StatelessWidget {
  const _TextBlock({
    super.key,
    required this.block,
    required this.hint,
    this.autofocus = false,
  });

  final _Block block;
  final String hint;
  final bool autofocus;

  @override
  Widget build(BuildContext context) {
    final cs = context.colors;
    final d = context.delve;
    return Padding(
      padding: const EdgeInsets.symmetric(
        vertical: DelveNotes.paragraphGap / 2,
      ),
      child: KeyedSubtree(
        key: Key('noteEditor.text.${block.id}'),
        child: TextField(
          key: block.field,
          controller: block.controller,
          focusNode: block.focus,
          autofocus: autofocus,
          maxLines: null,
          keyboardType: TextInputType.multiline,
          textCapitalization: TextCapitalization.sentences,
          style: DelveNotes.editorBody.copyWith(color: cs.onSurface),
          decoration: _plain(
            hint,
            DelveNotes.editorBody.copyWith(color: d.textDisabled),
          ),
        ),
      ),
    );
  }
}

/// An item: the box (a tap checks it; on an open item a long press picks it
/// up) and its text; checked – the box filled `textDisabled` with a `check`,
/// the text struck and `textDisabled`.
class _ItemRow extends StatelessWidget {
  const _ItemRow({
    super.key,
    required this.block,
    required this.hint,
    required this.onCheck,
    this.index,
    this.handle = false,
  });

  final _Block block;
  final String hint;
  final VoidCallback onCheck;

  /// Its place among the open blocks (null: under “N checked” – no drag).
  final int? index;

  /// A drag is under way: the handle shows.
  final bool handle;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final cs = context.colors;
    final d = context.delve;
    final on = block.checked;
    final style = DelveNotes.editorBody.copyWith(
      color: on ? d.textDisabled : cs.onSurface,
      decoration: on ? TextDecoration.lineThrough : null,
      decorationColor: d.textDisabled,
    );
    Widget box = Semantics(
      button: true,
      checked: on,
      label: on ? l.notesUntick : l.notesTick,
      excludeSemantics: true,
      child: InkResponse(
        key: Key('noteEditor.box.${block.id}'),
        onTap: onCheck,
        radius: DelveTokens.touchTarget / 2,
        child: SizedBox(
          width: DelveNotes.itemBox,
          height: 24,
          child: Center(
            child: Container(
              width: DelveNotes.itemBox,
              height: DelveNotes.itemBox,
              decoration: BoxDecoration(
                color: on ? d.textDisabled : null,
                borderRadius: BorderRadius.circular(DelveNotes.cardBoxRadius),
                border: on
                    ? null
                    : Border.all(
                        color: cs.onSurfaceVariant,
                        width: DelveNotes.cardBoxStroke,
                      ),
              ),
              child: on
                  ? Center(
                      child: SymbolIcon(
                        DelveIcons.check,
                        size: 16,
                        color: cs.surface,
                      ),
                    )
                  : null,
            ),
          ),
        ),
      ),
    );
    final i = index;
    if (i != null) {
      box = ReorderableDelayedDragStartListener(index: i, child: box);
    }
    return Padding(
      padding: const EdgeInsets.symmetric(
        vertical: DelveNotes.paragraphGap / 2,
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (handle && i != null) ...[
            SymbolIcon(
              DelveIcons.dragIndicator,
              size: 18,
              color: d.textDisabled,
            ),
            const SizedBox(width: DelveTokens.space1),
          ],
          box,
          const SizedBox(width: DelveNotes.itemGap),
          Expanded(
            child: KeyedSubtree(
              key: Key('noteEditor.item.${block.id}'),
              child: TextField(
                key: block.field,
                controller: block.controller,
                focusNode: block.focus,
                maxLines: null,
                keyboardType: TextInputType.multiline,
                textCapitalization: TextCapitalization.sentences,
                style: style,
                decoration: _plain(
                  hint,
                  DelveNotes.editorBody.copyWith(color: d.textDisabled),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
