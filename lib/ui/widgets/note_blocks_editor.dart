import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/physics.dart';

import '../../haptics/haptics.dart';
import '../../l10n/app_localizations.dart';
import '../../notes/note_blocks.dart';
import '../../theme/delve_notes.dart';
import '../../theme/delve_theme.dart';
import 'note_card.dart';
import 'note_flight.dart';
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

  /// Its row wherever it is (a flight starts from it), and its place at the
  /// top of the checked ones while it flies there (J5b, N1133).
  final GlobalKey place = GlobalKey();
  final GlobalKey landing = GlobalKey();

  /// On its way: down under “N checked” ([leaving]) or back up among the
  /// open ones ([arriving]); [flight] once it flies; [height] its row's.
  bool leaving = false;
  bool arriving = false;
  NoteFlight? flight;
  double height = 0;

  String get text => controller.text.replaceAll(kBlockMark, '');

  NoteBlock get block =>
      item ? NoteBlock.item(text, checked: checked) : NoteBlock.text(text);

  void dispose() {
    flight?.end();
    controller.dispose();
    focus.dispose();
  }
}

/// The room a checked item left under “N checked” while it flies back up:
/// it closes as the flight goes (N1133).
class _Ghost {
  _Ghost(this.index, this.height);

  final int index;
  final double height;
  NoteFlight? flight;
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
/// - a tap on a box checks the item (`segment`; the box pops, the strike
///   draws): it rests 400 ms, then travels under “N checked” – its row
///   closes up, it flies to the top of the checked ones (open) or into the
///   row (closed; the newest first); a tap on a checked box flies it back,
///   to the end of the open part (J5b, N1133);
/// - a long press on a box picks the item up (`pickUp`, `segment 0.4` per
///   place, `drop`); the handles show on the open items meanwhile; when the
///   drop leaves two texts side by side, the room between them closes, then
///   they are one (N1142);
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

class NoteBlocksEditorState extends State<NoteBlocksEditor>
    with TickerProviderStateMixin {
  final _open = <_Block>[];
  final _checked = <_Block>[];

  /// The “N checked” row and the editor's box (a flight stays inside it).
  final _checkedRow = GlobalKey(debugLabel: 'noteEditor.checkedRow');
  final _area = GlobalKey(debugLabel: 'noteEditor.area');
  final _ghosts = <_Ghost>[];
  var _ids = 0;

  /// Our own change of a field's value: not an edit to react to.
  bool _quiet = false;

  bool _checkedOpen = false;

  /// A drag: where it began, the place it is over.
  int? _dragFrom;
  int _slot = 0;
  double _downY = 0;

  final _rests = <int, Timer>{};

  /// N1142: two text blocks a drag left side by side, the upper one first –
  /// the room between them closes as [_joining] goes from 1 to 0, then they
  /// are one ([_normalize]).
  (_Block, _Block)? _join;
  late final AnimationController _joining;

  @override
  void initState() {
    super.initState();
    _joining = AnimationController.unbounded(vsync: this, value: 1);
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
    for (final g in _ghosts) {
      g.flight?.end();
    }
    _joining.dispose();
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
    _endJoin();
    final old = [..._open, ..._checked];
    for (final b in old) {
      b.flight?.end();
    }
    for (final g in _ghosts) {
      g.flight?.end();
    }
    _ghosts.clear();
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
    _endJoin();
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

  bool get _reduced => MediaQuery.maybeDisableAnimationsOf(context) ?? false;

  void _check(_Block b) {
    if (b.leaving || b.arriving) return;
    context.haptic(HapticRecipe.segment);
    if (_checked.contains(b)) {
      // back to the open part, at its end – it flies there
      final from = globalRectOf(b.place);
      final at = _checked.indexOf(b);
      b.checked = false;
      _checked.remove(b);
      _open.add(b);
      _normalize();
      _edited();
      _travelUp(b, from, at);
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
      _travelDown(b);
    });
  }

  /// After its rest a checked item goes under “N checked” (DS 38 (d),
  /// N1133): its row closes up where it was and it flies, on the `snappy`
  /// spring – to the top of the checked ones when they are open (they make
  /// room), into the row when they are closed. With reduced motion, or off
  /// screen: there at once.
  void _travelDown(_Block b) {
    final from = globalRectOf(b.place);
    if (from == null || _reduced) {
      _settleDown(b);
      return;
    }
    setState(() {
      b
        ..leaving = true
        ..height = from.height;
    });
    _afterFrame(() {
      if (!mounted || !b.leaving || b.flight != null) return;
      final into = !_checkedOpen;
      Rect? to() {
        if (into) return globalRectOf(_checkedRow);
        final r = globalRectOf(b.landing);
        return r == null ? null : r.topLeft & from.size;
      }

      final area = globalRectOf(_area);
      final overlay = Overlay.maybeOf(context);
      final first = to();
      if (area == null ||
          overlay == null ||
          first == null ||
          !area.overlaps(from) ||
          !area.overlaps(first)) {
        _settleDown(b);
        return;
      }
      final face = _ItemFace(text: b.text, checked: true);
      setState(() {
        b.flight = NoteFlight(
          vsync: this,
          overlay: overlay,
          clip: area,
          from: from,
          target: to,
          into: into,
          builder: (_, _) => face,
          onLanded: () {
            if (mounted && b.leaving) _settleDown(b);
          },
        );
      });
    });
  }

  /// The checked item is under “N checked” (the newest first).
  void _settleDown(_Block b) {
    b
      ..flight = null
      ..leaving = false;
    if (!_open.remove(b)) return;
    _checked.insert(0, b);
    _normalize();
    _edited();
  }

  /// An item taken back from under “N checked” (already at the end of the
  /// open part) flies there from [from], where its room closes ([at]).
  void _travelUp(_Block b, Rect? from, int at) {
    if (from == null || _reduced) return;
    final ghost = _Ghost(at, from.height);
    setState(() {
      _ghosts.add(ghost);
      b.arriving = true;
    });
    _afterFrame(() {
      if (!mounted) return;
      Rect? to() => globalRectOf(b.place);
      final area = globalRectOf(_area);
      final overlay = Overlay.maybeOf(context);
      final first = to();
      if (!b.arriving ||
          area == null ||
          overlay == null ||
          first == null ||
          !area.overlaps(from) ||
          !area.overlaps(first)) {
        _settleUp(b, ghost);
        return;
      }
      final face = _ItemFace(text: b.text, checked: false);
      final flight = NoteFlight(
        vsync: this,
        overlay: overlay,
        clip: area,
        from: from,
        target: to,
        builder: (_, _) => face,
        onLanded: () => _settleUp(b, ghost),
      );
      setState(() {
        b.flight = flight;
        ghost.flight = flight;
      });
    });
  }

  /// The item taken back is in its place.
  void _settleUp(_Block b, _Ghost ghost) {
    if (!mounted) return;
    setState(() {
      b
        ..arriving = false
        ..flight = null;
      _ghosts.remove(ghost);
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
      // the body is the same whether the two texts are one yet or not
      if (!_closeUp()) _normalize();
      _edited();
    } else {
      setState(() {});
    }
  }

  /// A drop as a drag's (tests: `onReorder`'s indices).
  @visibleForTesting
  void debugReorder(int from, int to) => _reorder(from, to);

  /// N1142: the drop left two texts side by side – the room between them
  /// (their blocks' 10 dp) closes on the `snappy` spring, the lower one's
  /// lines coming up to where they are in the upper one, then the two are
  /// one. False – no such two, one of them empty, or reduced motion: they
  /// are one at once ([_normalize]).
  bool _closeUp() {
    if (_reduced) return false;
    for (var i = 0; i < _open.length - 1; i++) {
      final a = _open[i];
      final c = _open[i + 1];
      if (a.item || c.item) continue;
      if (a.text.isEmpty || c.text.isEmpty) return false;
      final pair = (a, c);
      setState(() => _join = pair);
      _joining.value = 1;
      unawaited(
        _joining
            .animateWith(SpringSimulation(DelveMotion.snappy, 1, 0, 0))
            .then((_) {
              if (mounted && _join == pair) _joined();
            }),
      );
      return true;
    }
    return false;
  }

  /// The room has closed: the two texts become one; a caret in either stays
  /// where it is in the text.
  void _joined() {
    final f = _open.where((b) => b.focus.hasFocus).firstOrNull;
    final at = f == null
        ? 0
        : (f.controller.selection.baseOffset - 1).clamp(0, f.text.length);
    _normalize(focus: f, at: at);
  }

  /// The room closing between two texts stops (they are made one now, or
  /// the blocks start again).
  void _endJoin() {
    if (_join == null) return;
    _join = null;
    _joining
      ..stop()
      ..value = 1;
  }

  // ---- drawing

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final cs = context.colors;
    final d = context.delve;
    final dragging = _dragFrom != null;
    final only = _open.length == 1 && !_open.first.item;
    // on their way down: counted already, their places at the top
    final leaving = [
      for (final b in _open)
        if (b.leaving) b,
    ];
    // J5b-4: what this note's card shares with the page (DS 38 (a)) – its
    // text (the first text that is not blank; N1150: and each one after it
    // that is not, in order) and its first open items, in order; every other
    // block has a slot of its own (nothing flies to it)
    final slots = <int, String>{};
    var texts = 0;
    for (final b in _open) {
      if (b.item || b.text.trim().isEmpty) continue;
      slots[b.id] = noteTextSlot(texts++);
    }
    var k = 0;
    for (final b in _open) {
      if (!b.item || b.leaving || k >= kNoteCardItems) continue;
      slots[b.id] = noteItemSlot(k++);
    }
    String slotOf(_Block b) => slots[b.id] ?? 'note.block.${b.id}';
    // N1142: the two texts a drop left side by side close up
    final join = _join;
    Animation<double>? closing(_Block b) =>
        join != null && (join.$1 == b || join.$2 == b) ? _joining : null;
    final checked = <Widget>[
      for (final b in leaving.reversed)
        _Landing(key: ValueKey('noteEditor.landing.${b.id}'), block: b),
      for (final (i, b) in _checked.indexed) ...[
        for (final g in _ghosts)
          if (g.index == i) _GhostRoom(ghost: g),
        _ItemRow(
          key: ValueKey('noteEditor.block.${b.id}'),
          block: b,
          slot: slotOf(b),
          hint: '',
          onCheck: () => _check(b),
        ),
      ],
      for (final g in _ghosts)
        if (g.index >= _checked.length) _GhostRoom(ghost: g),
    ];
    final footer = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        if (_checked.isNotEmpty || leaving.isNotEmpty) ...[
          Semantics(
            key: _checkedRow,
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
                      l.notesCardChecked(_checked.length + leaving.length),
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
          if (_checkedOpen) ...checked,
        ],
        ?widget.footer,
      ],
    );
    return Listener(
      key: _area,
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
                ? _Travel(
                    key: ValueKey('noteEditor.block.${b.id}'),
                    block: b,
                    child: _ItemRow(
                      block: b,
                      slot: slotOf(b),
                      index: i,
                      handle: dragging,
                      hint: l.notesItemHint,
                      onCheck: () => _check(b),
                    ),
                  )
                : _TextBlock(
                    key: ValueKey('noteEditor.block.${b.id}'),
                    block: b,
                    slot: slotOf(b),
                    hint: only ? l.notesBodyHint : '',
                    autofocus: widget.autofocus && i == 0,
                    closing: closing(b),
                    upper: join?.$1 == b,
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
    required this.slot,
    required this.hint,
    this.autofocus = false,
    this.closing,
    this.upper = false,
  });

  final _Block block;

  /// Its [ContainerText] slot (J5b-4): the card's text flies to it.
  final String slot;
  final String hint;
  final bool autofocus;

  /// N1142: it closes up with its neighbour (1 → 0): the room under it
  /// ([upper]) or over it goes with the value.
  final Animation<double>? closing;
  final bool upper;

  @override
  Widget build(BuildContext context) {
    final cs = context.colors;
    final d = context.delve;
    final closing = this.closing;
    const half = DelveNotes.paragraphGap / 2;
    return AnimatedBuilder(
      animation: closing ?? kAlwaysCompleteAnimation,
      builder: (context, child) {
        final g = closing == null ? 1.0 : closing.value.clamp(0.0, 1.0);
        return Padding(
          padding: EdgeInsets.only(
            top: closing != null && !upper ? half * g : half,
            bottom: closing != null && upper ? half * g : half,
          ),
          child: child,
        );
      },
      child: KeyedSubtree(
        key: Key('noteEditor.text.${block.id}'),
        child: ContainerText(
          slot: slot,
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
    required this.slot,
    required this.hint,
    required this.onCheck,
    this.index,
    this.handle = false,
  });

  final _Block block;

  /// Its [ContainerText] slot (J5b-4): a card's item flies to it, its box
  /// too.
  final String slot;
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
        child: _Box(on: on, pops: true),
      ),
    );
    final i = index;
    if (i != null) {
      box = ReorderableDelayedDragStartListener(index: i, child: box);
    }
    return KeyedSubtree(
      key: block.place,
      child: Padding(
        padding: const EdgeInsets.symmetric(
          vertical: DelveNotes.paragraphGap / 2,
        ),
        child: ContainerText(
          slot: slot,
          boxed: true,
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
                  // the strike draws over the field's text (DS 38 (d))
                  child: StrikeReveal(
                    struck: on,
                    line: ValueListenableBuilder<TextEditingValue>(
                      valueListenable: block.controller,
                      builder: (context, v, _) => Padding(
                        // the field keeps the caret's room at the end of a line
                        padding: const EdgeInsets.only(right: _caretRoom),
                        child: Text(
                          v.text,
                          style: style.copyWith(
                            color: Colors.transparent,
                            decoration: TextDecoration.lineThrough,
                            decorationColor: d.textDisabled,
                          ),
                        ),
                      ),
                    ),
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
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// A field keeps this much room at the end of a line for the caret (its
/// width, 2, and the gap before it, 1): the strike's text wraps as it does.
const double _caretRoom = 3;

/// An item's box (20 dp, radius 4): open – 1.5 dp `text-secondary`; checked
/// – filled `textDisabled` with a `check`, popping from 0.6 when it turns
/// so ([pops]).
class _Box extends StatelessWidget {
  const _Box({required this.on, this.pops = false});

  final bool on;
  final bool pops;

  @override
  Widget build(BuildContext context) {
    final cs = context.colors;
    final d = context.delve;
    final reduced = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    final box = Container(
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
              child: SymbolIcon(DelveIcons.check, size: 16, color: cs.surface),
            )
          : null,
    );
    return SizedBox(
      width: DelveNotes.itemBox,
      height: 24,
      child: Center(
        child: pops
            ? TweenAnimationBuilder<double>(
                key: ValueKey(on),
                tween: Tween(
                  begin: on && !reduced ? DelveNotes.checkPopFrom : 1.0,
                  end: 1.0,
                ),
                duration: reduced
                    ? Duration.zero
                    : const Duration(milliseconds: 320),
                curve: Curves.easeOutBack,
                builder: (context, scale, child) =>
                    Transform.scale(scale: scale, child: child),
                child: box,
              )
            : box,
      ),
    );
  }
}

/// An item on its way, as the flight draws it: its box and its text (struck
/// when [checked]), in the row's padding.
class _ItemFace extends StatelessWidget {
  const _ItemFace({required this.text, required this.checked});

  final String text;
  final bool checked;

  @override
  Widget build(BuildContext context) {
    final cs = context.colors;
    final d = context.delve;
    return Padding(
      padding: const EdgeInsets.symmetric(
        vertical: DelveNotes.paragraphGap / 2,
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _Box(on: checked),
          const SizedBox(width: DelveNotes.itemGap),
          Expanded(
            child: Text(
              text,
              style: DelveNotes.editorBody.copyWith(
                color: checked ? d.textDisabled : cs.onSurface,
                decoration: checked ? TextDecoration.lineThrough : null,
                decorationColor: d.textDisabled,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// An open item's row while it travels: on its way down it closes up where
/// it was, on its way up it opens where it goes – not shown, not touched
/// until it is back (the flight draws it). The same widgets either way, so
/// its field keeps its state.
class _Travel extends StatelessWidget {
  const _Travel({super.key, required this.block, required this.child});

  final _Block block;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final f = block.flight;
    final way = f?.progress ?? kAlwaysCompleteAnimation;
    return AnimatedBuilder(
      animation: way,
      builder: (context, child) {
        final t = f == null ? 0.0 : way.value.clamp(0.0, 1.0);
        final away = block.leaving || block.arriving;
        final double share = block.leaving ? 1 - t : (block.arriving ? t : 1);
        return ClipRect(
          child: Align(
            alignment: Alignment.topCenter,
            heightFactor: share,
            child: IgnorePointer(
              ignoring: away,
              child: Opacity(opacity: away ? 0 : 1, child: child),
            ),
          ),
        );
      },
      child: child,
    );
  }
}

/// Where an item flying down lands at the top of the open checked ones:
/// it opens as the flight goes.
class _Landing extends StatelessWidget {
  const _Landing({super.key, required this.block});

  final _Block block;

  @override
  Widget build(BuildContext context) {
    final f = block.flight;
    final way = f?.progress ?? kAlwaysDismissedAnimation;
    return AnimatedBuilder(
      animation: way,
      builder: (context, _) => SizedBox(
        key: block.landing,
        height: block.height * (f == null ? 0 : way.value.clamp(0.0, 1.0)),
      ),
    );
  }
}

/// The room a checked item left while it flies back up: it closes.
class _GhostRoom extends StatelessWidget {
  const _GhostRoom({required this.ghost});

  final _Ghost ghost;

  @override
  Widget build(BuildContext context) {
    final f = ghost.flight;
    final way = f?.progress ?? kAlwaysDismissedAnimation;
    return AnimatedBuilder(
      animation: way,
      builder: (context, _) =>
          SizedBox(height: ghost.height * (1 - way.value.clamp(0.0, 1.0))),
    );
  }
}
