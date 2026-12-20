import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/physics.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../api/models/notes.dart';
import '../../app/layout.dart';
import '../../app/router.dart';
import '../../haptics/haptics.dart';
import '../../l10n/app_localizations.dart';
import '../../notes/note_text.dart';
import '../../notes/notes_database.dart';
import '../../notes/notes_list.dart';
import '../../notes/notes_providers.dart';
import '../../notes/notes_repository.dart';
import '../../theme/delve_notes.dart';
import '../../theme/delve_theme.dart';
import '../desktop/desktop_page.dart'
    show PageCommandSlot, PageCommands, pageCommandSlotProvider;
import '../desktop/desktop_row.dart' show DesktopMenuItem, DesktopMenuRegion;
import '../desktop/intake.dart'
    show ListCommandSlot, ListCommands, listCommandSlotProvider;
import '../desktop/shortcut_sheet.dart' show DesktopKeys;
import '../general/general_widgets.dart' show DelveFilterChip;
import '../widgets/delve_refresh.dart';
import '../widgets/folder_pages.dart';
import '../widgets/note_card.dart';
import '../widgets/note_drag.dart';
import '../widgets/note_flight.dart';
import '../widgets/note_press.dart';
import '../widgets/notes_masonry.dart';
import '../widgets/notes_sheets.dart';
import '../widgets/page_scaffolds.dart';
import '../widgets/rolling_text.dart';

/// The [ContainerSource] id of the Notes page's new-note button: a new
/// note grows out of it (as New watch's chat, H5b).
const notesNewSource = 'notes.new';

/// A task ticked or unticked in a Checklist folder's view (2491.; #110,
/// N1138): ticked, it rests in its place, then travels [down] – to the top
/// of Done when Done is open, into the “Done · N” row when it is closed;
/// unticked in Done it travels [up] to its place among the open ones.
enum _Tick { rest, down, up }

/// The Notes bar's ⋮.
enum _NotesMenu { folders, trash, select }

/// 38 Notes (N1, round 18; J4a, J4b): a sub-page of More. Under the bar the
/// search (local, accent-insensitive: “halo” finds “háló”) and the folder
/// chips (All · the folders · `+`: New folder); then the notes in a
/// two-column staggered grid – “Pinned” first when there is a pinned one,
/// then “Others”, the newest change first. The new-note button (the ink
/// FAB) is at the bottom right; a new note grows out of it, a card opens
/// its note. A pull syncs with the computer.
///
/// J4b: ⋮ → Folders (the manager), Trash, Select. Select mode: the bar
/// becomes × · “3 selected” · Pin · Move · Delete · ⋮ (Select all,
/// Duplicate); Back ends it.
///
/// J5b-3: a long press on a card lifts it and docks its menu over it (M2 ·
/// B, [NotePress]: Move to… · Pin · Duplicate · Select · Delete; N1130). A
/// sideways swipe on the notes goes to the next or the previous chip: the
/// pages follow the finger, the neighbour coming in beside, and let go
/// past a third of the width (or flung) the page goes over on the snappy
/// spring, else it springs back; past the first or the last chip a rubber
/// band (N1139). The chips' fill swims to the chosen chip on the bouncy
/// spring, following the finger while it swipes – for a tap too (N1140). A Checklist folder shows its notes as tasks – a tick rests 400 ms,
/// then the task travels to “Done · N” under the open ones in one motion
/// (N1138); its new-note button opens the quick-add row (Enter adds a task
/// and stays open).
///
/// The notes are the phone's (J3): everything here works with the computer
/// off.
///
/// J7a: in the desktop layout the list pane of the Notes area (Components →
/// Notes → “Desktop (Workbench)”, 38-27): the 48 dp header “Notes” with
/// `add` and ⋯ (Folders, Trash), the 36 dp search (Ctrl+F; Esc clears it),
/// the folder chips (28, wrapping) – these stay put –, then Pinned / Others
/// with the cards in one column, 12 from the sides, at most four lines of
/// text at 13 / 18; [openNote]'s card is `accent-container`. A card opens
/// its note in the content; J / K step through the notes, Ctrl+R syncs. No
/// button, no swipe, no pull, no long press.
///
/// J7b: Ctrl+N is a new note (in a Checklist folder the quick-add row); a
/// right click on a card is its menu (Move to… · Pin · Duplicate · Select ·
/// Delete; on a selected card the selection's); Ctrl+click picks a card,
/// Shift+click the cards from the last one picked – Select mode, its bar
/// over the header: Esc ends it, Ctrl+A picks every note shown; Del sends
/// the picked notes, or the open one, to the Trash (Undo).
class NotesScreen extends ConsumerStatefulWidget {
  const NotesScreen({super.key, this.openNote});

  /// The desktop: the note open in the content (its card is marked).
  final String? openNote;

  @override
  ConsumerState<NotesScreen> createState() => _NotesScreenState();
}

/// A new note's page in the desktop layout (J7a), in [folder] (null: the
/// default one): a fresh page for each call – one already open, typed into
/// or not, gives way to it.
String desktopNewNoteLocation(String? folder) => Uri(
  path: '${Routes.notes}/new',
  queryParameters: {
    'folder': ?folder,
    'n': '${DateTime.now().microsecondsSinceEpoch}',
  },
).toString();

class _NotesScreenState extends ConsumerState<NotesScreen>
    with TickerProviderStateMixin {
  /// The chip: a folder's id, null for All.
  String? _folder;

  /// The search's scope chip: every folder instead of the chip's.
  bool _allFolders = false;

  final _query = TextEditingController();
  final _focus = FocusNode(debugLabel: 'notes.search');

  /// Select mode and what is selected.
  bool _selecting = false;
  final _selected = <String>{};

  /// A Checklist folder: Done open; the tasks ticked a moment ago.
  bool _doneOpen = false;
  final _ticking = <String, _Tick>{};
  final _tickTimers = <String, Timer>{};

  /// Where a task's card is in a Checklist folder's view: one key per grid
  /// and task (a key never moves between grids); the Done row; the list.
  final _slots = <String, GlobalKey>{};
  final _doneRow = GlobalKey(debugLabel: 'notes.doneRow');
  final _listArea = GlobalKey(debugLabel: 'notes.listArea');

  /// The tasks on their way (N1138).
  final _flights = <String, NoteFlight>{};

  /// Tasks ticked or unticked on this page: the time of their change
  /// before – a tick changes the note, but its card keeps its place while
  /// the page is open (All, search; a Checklist folder goes by when its
  /// tasks were made – #110). Opening the note lets go.
  final _held = <String, DateTime>{};

  /// The quick-add row (a Checklist folder's new-note button): it grows out
  /// of the button ([_quickOpening], the container, J5b); the tasks it adds
  /// drop in under it (those made since [_dropSince]).
  bool _quickAdd = false;
  NoteFlight? _quickOpening;
  bool _quickPending = false;
  DateTime? _dropSince;
  final _fab = GlobalKey(debugLabel: 'notes.fab');
  final _quickRow = GlobalKey(debugLabel: 'notes.quickRow');
  final _quick = TextEditingController();
  final _quickFocus = FocusNode(debugLabel: 'notes.quickAdd');

  /// The cards' menus, by note (a screen reader's long press opens it).
  final _handles = <String, NotePressHandle>{};

  /// Notes on their way to the Trash (N1144, DS 38: “the cards leave as
  /// rows do”): their cards slide out to the left and fade, then the notes
  /// go and the grid closes up. [_gone]: the runs of those over, until the
  /// frame ends.
  final _leaves = <_Leave>[];
  final _gone = <AnimationController>[];

  /// A sideways swipe (N1139): where the pages are, in pages from the
  /// chosen chip's (0 at rest; + toward the next) – and where the chips'
  /// fill is, in chips from the chosen one (N1140).
  late final AnimationController _shift;
  late final AnimationController _fillShift;

  /// A swipe is on – a finger, or the pages settling: the neighbours'
  /// pages are drawn.
  bool _swiping = false;
  bool _dragging = false;

  /// The finger's way so far (dp, + to the right), the page's width, and
  /// whether the rubber band's edge has buzzed in this swipe.
  double _drag = 0;
  double _pageWidth = 0;
  bool _edged = false;

  /// The page can swipe now (no search, no Select mode, no quick-add row,
  /// more than one chip) – as last built.
  bool _canSwipe = false;

  /// J8b: the notes without a place are being given theirs; [_placeAgain]:
  /// more came meanwhile.
  bool _placing = false;
  bool _placeAgain = false;

  /// J8b-1b: the card being dragged; the order the page shows for it (kept
  /// after the drop until the notes stand so, at most [_orderHeld]); the
  /// drop's glide into the place.
  NoteDrag? _carry;
  NoteHandOrder? _hand;
  Timer? _orderTimer;
  static const Duration _orderHeld = Duration(seconds: 3);
  late final AnimationController _landing;

  /// The drag's finger is routed here ([_dragPointer]).
  bool _routed = false;

  /// The live page's grids (where a dragged card goes), the ids each was
  /// last built with, and the empty grids' zones (N1170).
  final _grids = {
    NoteHandOrder.pinnedGrid: NotesMasonryHandle(),
    NoteHandOrder.othersGrid: NotesMasonryHandle(),
  };
  final _builtIds = <String, List<String>>{};

  /// J8b-1b-fix4: the moves of the drag's order so far, and how many of them
  /// the grids were last built with – a move looks again only at grids laid
  /// out as the order stands.
  int _handMoves = 0;
  int _builtMoves = 0;

  /// J8b-1b-fix4: a move in a card's own grid only when its place comes so
  /// much nearer the card's middle.
  static const double _nearerBy = DelveTokens.space3;

  /// J8b-2: while a card is dragged the list's top (search, chips) stands
  /// over the list – the same widgets ([_listTop]), moved; [_topPin] 0 → 1
  /// brings it from where the list has it to the top of the list's box;
  /// [_topOver]: it is there (until it has gone back).
  final _listTop = GlobalKey(debugLabel: 'notes.listTop');
  late final AnimationController _topPin;
  bool _topOver = false;
  static const double _topHeight =
      DelveNotes.searchTop +
      DelveNotes.searchHeight +
      DelveNotes.chipsTop +
      DelveNotes.chipHeight;

  /// Its fade over the cards under it (a list scrolled away).
  static const double _topFade = DelveTokens.space4;

  /// J8b-2: the chip shown lifted (the one under the finger, or the last one
  /// while it settles), its lift; the dragged card's shrink over a chip; the
  /// chip row's scroll at its ends; the band over and under the chips where
  /// the finger is on them.
  String? _liftChip;
  late final AnimationController _chipLift;
  late final AnimationController _shrink;
  double _chipSpeed = 0;
  static const double _chipBand = DelveTokens.space3;

  /// J8b-2: how far on towards an edge the finger goes before a card lifted
  /// at the edge scrolls the list.
  static const double _edgeArm = DelveTokens.space4;

  /// N1170: the zone over the top of the list – the grid it drops into (the
  /// empty one while a card is dragged; null: none), what it said last.
  final _zone = GlobalKey(debugLabel: 'notes.zone');
  String? _zoneGrid;
  bool _zonePin = true;

  /// Near the list's edges a drag scrolls it ([_edgeScroll]).
  Ticker? _scroller;
  Duration _scrolled = Duration.zero;
  double _scrollSpeed = 0;

  /// J8a: a chip's tap runs the pages over as a swipe does, every folder's
  /// page between the chip left and the chosen one passing on the way
  /// ([FolderPages] builds only those in view): they are drawn from
  /// [_runFrom] (pages from the chosen one; -3: three before) to it. 0:
  /// only the neighbours.
  int _runFrom = 0;

  /// The chip row: its scroll, its row (the fill's frame), its chips.
  final _chipScroll = ScrollController();
  final _chipRow = GlobalKey(debugLabel: 'notes.chipRow');
  final _chipsBox = GlobalKey(debugLabel: 'notes.chipsBox');
  final _chipKeys = <String, GlobalKey>{};

  /// The desktop (J7a): the window's keys for the list (J / K) and the
  /// page (Ctrl+R), and the notes in the order shown.
  late final ListCommandSlot _keys;
  late final PageCommandSlot _pageKeys;
  List<String> _order = const [];

  /// The desktop's Select mode (J7b): the list pane holds the focus (Esc,
  /// Ctrl+A); Shift+click picks from [_anchor], the card picked last.
  final _listFocus = FocusNode(
    debugLabel: 'notes.listPane',
    skipTraversal: true,
  );
  String? _anchor;

  @override
  void initState() {
    super.initState();
    _query.addListener(_changed);
    _focus.addListener(_changed);
    _shift = AnimationController.unbounded(vsync: this);
    _fillShift = AnimationController.unbounded(vsync: this);
    _landing = AnimationController.unbounded(vsync: this);
    _topPin = AnimationController.unbounded(vsync: this);
    _chipLift = AnimationController.unbounded(vsync: this);
    _shrink = AnimationController.unbounded(vsync: this);
    _keys = ref.read(listCommandSlotProvider);
    _pageKeys = ref.read(pageCommandSlotProvider);
    // J8b: a note without a place in the hand-made order (the agent's, an
    // older app's; before J8b all of them) gets one as the page shows it
    ref.listenManual(liveNotesProvider, (_, next) {
      if (next.value?.any((n) => n.position == 0) ?? false) {
        unawaited(_placeNotes());
      }
    }, fireImmediately: true);
  }

  /// J8b: gives the notes without a place theirs, one run at a time.
  Future<void> _placeNotes() async {
    if (_placing) {
      _placeAgain = true;
      return;
    }
    _placing = true;
    final repo = ref.read(notesRepositoryProvider);
    try {
      do {
        _placeAgain = false;
        await repo.placeNotes();
      } while (_placeAgain && mounted);
    } on Object {
      // the next change of the notes tries again
    } finally {
      _placing = false;
    }
  }

  // ---- J8b-1b: a card dragged on the grid

  /// [n] lifted and moved (NotePress): the drag begins – the page's order
  /// as it stands, the finger routed here.
  void _dragStart(NoteRow n, int pointer, Offset finger, Rect card) {
    if (_carry != null || !mounted) return;
    final pinned = _builtIds[NoteHandOrder.pinnedGrid] ?? const <String>[];
    final others = _builtIds[NoteHandOrder.othersGrid] ?? const <String>[];
    if (!pinned.contains(n.id) && !others.contains(n.id)) return;
    NoteHandOrder order() =>
        NoteHandOrder(folder: _folder, pinned: pinned, others: others);
    final now = order();
    _orderTimer?.cancel();
    _landing.value = 0;
    final drag = NoteDrag(
      id: n.id,
      pointer: pointer,
      grab: finger - card.topLeft,
      size: card.size,
      from: now.gridOf(n.id),
      was: order(),
      finger: finger,
    );
    WidgetsBinding.instance.pointerRouter.addRoute(pointer, _dragPointer);
    _routed = true;
    context.haptic(HapticRecipe.pickUp);
    // J8b-2: no chip yet; the list's top stands over the list
    _liftChip = null;
    _chipLift.value = 0;
    _shrink.value = 0;
    _pinTop();
    setState(() {
      _carry = drag;
      _hand = now;
    });
  }

  void _dragPointer(PointerEvent e) {
    final drag = _carry;
    if (drag == null || e.pointer != drag.pointer || drag.dropped) return;
    if (e is PointerMoveEvent) {
      drag.finger.value = e.position;
      _hover();
      _edgeScroll();
    } else if (e is PointerUpEvent || e is PointerCancelEvent) {
      unawaited(_letCardGo());
    }
  }

  void _unroute() {
    final drag = _carry;
    if (!_routed || drag == null) return;
    _routed = false;
    WidgetsBinding.instance.pointerRouter.removeRoute(
      drag.pointer,
      _dragPointer,
    );
  }

  /// The dragged card's middle: in its own grid the card goes to the place
  /// nearest it (fix2); onto a card of the other grid it goes in before it
  /// (Pinned ↔ Others), onto an empty grid's zone into that grid (N1170) –
  /// once a card (`segment`). J8b-2: the finger on a folder's chip first.
  void _hover() {
    final drag = _carry;
    final order = _hand;
    if (drag == null || order == null || drag.dropped) return;
    // a move not laid out yet: the cards' places are the old ones
    if (_builtMoves != _handMoves) return;
    final chip = _chipUnder(drag);
    if (chip != drag.chip) _liftTo(drag, chip);
    if (chip != null) return;
    final middle = drag.held + drag.size.center(Offset.zero);
    String? grid;
    String? over;
    final zoneGrid = _zoneGrid;
    final zone = zoneGrid == null ? null : globalRectOf(_zone);
    if (zoneGrid != null && zone != null) {
      if (!zone.contains(middle)) {
        // a zone that came under the finger takes the card only once the
        // finger has left it (a card that just went in stays)
        drag.armed.add(zoneGrid);
      } else if (drag.armed.contains(zoneGrid)) {
        grid = zoneGrid;
        over = '';
      }
    }
    // J8b-2: the cards under the list's top standing over them are hidden;
    // the finger in the chips' band (between two chips, on All) moves none
    final topEdge = _topBottom();
    final underTop =
        (topEdge != null && middle.dy < topEdge) ||
        _inChipBand(drag.finger.value);
    final own = order.gridOf(drag.id);
    if (over == null && !underTop) {
      // the other grid: onto one of its cards it goes in before it
      for (final name in const [
        NoteHandOrder.pinnedGrid,
        NoteHandOrder.othersGrid,
      ]) {
        if (name == own || over != null) continue;
        final box = _grids[name]!.box;
        if (box == null) continue;
        final ids = _builtIds[name] ?? const <String>[];
        final origin = box.localToGlobal(Offset.zero);
        var child = box.firstChild;
        for (var k = 0; child != null && k < ids.length; k++) {
          final pd = child.parentData! as NotesMasonryParentData;
          final rect = (origin + (pd.to ?? pd.offset)) & child.size;
          if (rect.contains(middle)) {
            grid = name;
            over = ids[k];
            break;
          }
          child = box.childAfter(child);
        }
      }
      // its own grid: the place nearest the middle
      if (over == null) {
        drag.over = null;
        if (_overGrid(own, middle) && _moveNearest(drag, order, own, middle)) {
          _handMoved();
        }
        return;
      }
    }
    if (grid == null || over == null) {
      drag.over = null;
      return;
    }
    if (over == drag.over) return;
    drag.over = over;
    if (!order.move(drag.id, grid, over.isEmpty ? null : over)) return;
    _handMoved();
  }

  /// The drag's order changed: the grids show it (`segment` 0.4).
  void _handMoved() {
    _handMoves++;
    context.haptic(HapticRecipe.segment, strength: 0.4);
    setState(() {});
  }

  /// J8b-2-fix2: [middle] over [grid]'s box – a gap's breadth over and under
  /// it; the page's last grid: anything under it too (the list's end).
  bool _overGrid(String grid, Offset middle) {
    final box = _grids[grid]!.box;
    if (box == null) return false;
    final top = box.localToGlobal(Offset.zero).dy;
    const gap = DelveNotes.gridGap;
    if (middle.dy < top - gap) return false;
    final last =
        grid == NoteHandOrder.othersGrid ||
        (_builtIds[NoteHandOrder.othersGrid]?.isEmpty ?? true);
    return last || middle.dy <= top + box.size.height + gap;
  }

  /// J8b-2-fix2 (fix4's successor): [drag] in its own [grid] goes to the
  /// place there nearest [middle] – of every place it can have, the other
  /// cards keeping their order (the masonry puts each in the shortest
  /// column, so a card may land in the other column, and one moved past a
  /// tall one sends the cards after it over) – once that place is
  /// [_nearerBy] nearer than where it stands. The places it can have do not
  /// change as it moves, only the middle does: nothing goes back and forth.
  /// Before, only the place of the card under the middle was tried – a
  /// place in the finger's own column could be out of reach. Returns
  /// whether it moved.
  bool _moveNearest(
    NoteDrag drag,
    NoteHandOrder order,
    String grid,
    Offset middle,
  ) {
    final box = _grids[grid]!.box;
    final ids = _builtIds[grid] ?? const <String>[];
    final at = ids.indexOf(drag.id);
    if (box == null || at < 0) return false;
    final sizes = <Size>[];
    var child = box.firstChild;
    for (var k = 0; child != null && k < ids.length; k++) {
      sizes.add(child.size);
      child = box.childAfter(child);
    }
    if (sizes.length != ids.length) return false;
    final half = sizes[at].center(Offset.zero);
    final mine = sizes[at].height;
    final heights = [
      for (var k = 0; k < sizes.length; k++)
        if (k != at) sizes[k].height,
    ];
    final others = [...ids]..removeAt(at);
    double away(int k) {
      final places = box.placesFor([
        ...heights.sublist(0, k),
        mine,
        ...heights.sublist(k),
      ]);
      return (box.localToGlobal(places[k]) + half - middle).distance;
    }

    var best = at;
    var bestAway = away(at) - _nearerBy;
    for (var k = 0; k <= others.length; k++) {
      if (k == at) continue;
      final d = away(k);
      if (d < bestAway) {
        best = k;
        bestAway = d;
      }
    }
    if (best == at) return false;
    order.putAfter(drag.id, grid, best == 0 ? null : others[best - 1]);
    return true;
  }

  /// J8b-2: the folder chip the finger is on – in the chip row's band
  /// ([_chipBand] over and under it), half a gap either side of a chip; not
  /// All, not the page's folder, not the note's own.
  String? _chipUnder(NoteDrag drag) {
    final finger = drag.finger.value;
    final area = globalRectOf(_listArea);
    if (!_inChipBand(finger) ||
        area == null ||
        finger.dx < area.left ||
        finger.dx > area.right) {
      return null;
    }
    final own = ref
        .read(liveNotesProvider)
        .value
        ?.where((n) => n.id == drag.id)
        .firstOrNull
        ?.folderId;
    const half = DelveNotes.chipGap / 2;
    for (final f
        in ref.read(noteFoldersProvider).value ?? const <NoteFolderRow>[]) {
      if (f.id == _folder || f.id == own) continue;
      final r = globalRectOf(_chipKey(f.id));
      if (r != null &&
          finger.dx >= r.left - half &&
          finger.dx < r.right + half) {
        return f.id;
      }
    }
    return null;
  }

  /// J8b-2: [finger] in the chip row's band – [_chipBand] over and under it.
  bool _inChipBand(Offset finger) {
    final row = globalRectOf(_chipRow);
    return row != null &&
        finger.dy >= row.top - _chipBand &&
        finger.dy <= row.bottom + _chipBand;
  }

  /// J8b-2: [chip] (null: none) is the one under the finger now – it lifts
  /// (`segment`), the card goes down to 0.6; off it, both go back.
  void _liftTo(NoteDrag drag, String? chip) {
    drag.chip = chip;
    if (chip != null) {
      context.haptic(HapticRecipe.segment);
      _liftChip = chip;
      _springTo(_chipLift, 1, from: 0);
    } else {
      _springTo(_chipLift, 0);
    }
    _springTo(_shrink, chip == null ? 0 : 1);
    setState(() {});
  }

  /// [c] to [to] on the snappy spring (reduced motion: there).
  void _springTo(AnimationController c, double to, {double? from}) {
    if (_reduced) {
      c.value = to;
      return;
    }
    c.animateWith(
      SpringSimulation(
        DelveMotion.snappy,
        from ?? c.value,
        to,
        from == null ? _velocityOf(c) : 0,
        snapToEnd: true,
      ),
    );
  }

  /// J8b-2: how far the list is scrolled past its top (search, chips) – at
  /// most its height and fade.
  double _topAway() {
    final list = PrimaryScrollController.maybeOf(context);
    if (list == null || list.positions.length != 1) return 0;
    return list.position.pixels.clamp(0.0, _topHeight + _topFade);
  }

  /// Where the list's top standing over it is now (from its box's top).
  double _topOffset() => -_topAway() * (1 - _topPin.value);

  /// Its bottom edge (global); null: it is in the list.
  double? _topBottom() {
    final area = globalRectOf(_listArea);
    if (!_topOver || area == null) return null;
    return area.top + _topOffset() + _topHeight;
  }

  /// J8b-2: a drag begins – the list's top stands over the list, coming
  /// down from where the list has it.
  void _pinTop() {
    final away = _topAway();
    final was = _topOver;
    _topOver = true;
    if (_reduced || away <= 0) {
      _topPin.value = 1;
      return;
    }
    if (!was) _topPin.value = 0;
    _springTo(_topPin, 1);
  }

  /// J8b-2: the drag over – the list's top goes back into the list (on a
  /// list scrolled away it slides up first).
  void _unpinTop() {
    if (!_topOver || _carry != null) return;
    if (_reduced || _topAway() <= 0) {
      _topPin.value = 0;
      setState(() => _topOver = false);
      return;
    }
    unawaited(() async {
      try {
        await _topPin
            .animateWith(
              SpringSimulation(
                DelveMotion.snappy,
                _topPin.value,
                0,
                0,
                snapToEnd: true,
              ),
            )
            .orCancel;
      } on TickerCanceled {
        // a new drag took it, or the page went
        return;
      }
      if (mounted && _carry == null) setState(() => _topOver = false);
    }());
  }

  /// Near the list's top or bottom edge the list scrolls on its own, the
  /// faster the closer. J8b-2: the top edge is under the list's top standing
  /// over it; with the finger in the chips' band the chip row scrolls at its
  /// ends.
  void _edgeScroll() {
    final drag = _carry;
    final area = globalRectOf(_listArea);
    if (drag == null || area == null || drag.dropped) {
      _stopScroll();
      return;
    }
    const edge = 64.0;
    const fastest = 900.0;
    final finger = drag.finger.value;
    final y = finger.dy;
    final bottom = area.bottom - MediaQuery.paddingOf(context).bottom;
    // under the list's top standing over the list – where it comes to, not
    // where it is on its way down
    final top = _topOver ? area.top + _topHeight : area.top;
    // an edge scrolls once the finger came into it: from the other side,
    // or 16 dp on towards it (a card lifted there does not scroll the list)
    if (y >= top + edge || drag.start.dy - y >= _edgeArm) drag.topArmed = true;
    if (y <= bottom - edge || y - drag.start.dy >= _edgeArm) {
      drag.bottomArmed = true;
    }
    // over the zone (at the top): it does not scroll
    final zone = _zoneGrid == null ? null : globalRectOf(_zone);
    final middle = drag.held + drag.size.center(Offset.zero);
    var speed = 0.0;
    if (zone != null && zone.contains(middle)) {
      speed = 0;
    } else if (drag.topArmed &&
        !_inChipBand(finger) &&
        y >= top &&
        y < top + edge) {
      speed = -fastest * ((top + edge - y) / edge).clamp(0.0, 1.0);
    } else if (drag.bottomArmed && y > bottom - edge) {
      speed = fastest * ((y - bottom + edge) / edge).clamp(0.0, 1.0);
    }
    const chipEdge = 40.0;
    const chipFastest = 600.0;
    var chipSpeed = 0.0;
    if (_inChipBand(finger)) {
      if (finger.dx < area.left + chipEdge) {
        chipSpeed =
            -chipFastest *
            ((area.left + chipEdge - finger.dx) / chipEdge).clamp(0.0, 1.0);
      } else if (finger.dx > area.right - chipEdge) {
        chipSpeed =
            chipFastest *
            ((finger.dx - area.right + chipEdge) / chipEdge).clamp(0.0, 1.0);
      }
    }
    _scrollSpeed = speed;
    _chipSpeed = chipSpeed;
    if (speed == 0 && chipSpeed == 0) {
      _stopScroll();
      return;
    }
    final scroller = _scroller ??= createTicker(_scrollTick);
    if (!scroller.isActive) {
      _scrolled = Duration.zero;
      unawaited(scroller.start());
    }
  }

  void _scrollTick(Duration elapsed) {
    final dt = (elapsed - _scrolled).inMicroseconds / 1e6;
    _scrolled = elapsed;
    if (_carry == null || !mounted) {
      _stopScroll();
      return;
    }
    if (dt <= 0) return;
    var moved = false;
    // the list scrolls with the page's primary controller (the phone's)
    final list = PrimaryScrollController.maybeOf(context);
    if (_scrollSpeed != 0 && list != null && list.positions.length == 1) {
      final p = list.position;
      final to = (p.pixels + _scrollSpeed * dt).clamp(
        p.minScrollExtent,
        p.maxScrollExtent,
      );
      // at the end: nothing more to scroll (the next move looks again)
      if (to == p.pixels) {
        _scrollSpeed = 0;
      } else {
        list.jumpTo(to);
        moved = true;
      }
    }
    if (_chipSpeed != 0 && _chipScroll.hasClients) {
      final p = _chipScroll.position;
      final to = (p.pixels + _chipSpeed * dt).clamp(
        p.minScrollExtent,
        p.maxScrollExtent,
      );
      if (to == p.pixels) {
        _chipSpeed = 0;
      } else {
        _chipScroll.jumpTo(to);
        moved = true;
      }
    }
    if (!moved) {
      _stopScroll();
      return;
    }
    _hover();
  }

  void _stopScroll() {
    _scrollSpeed = 0;
    _chipSpeed = 0;
    final s = _scroller;
    if (s != null && s.isActive) s.stop();
  }

  /// Where card [id]'s place in [grid] is (global top left), as the grid
  /// last laid out – where a drop lands.
  Offset? _slotOf(String id, String grid) {
    final box = _grids[grid]!.box;
    if (box == null) return null;
    final ids = _builtIds[grid] ?? const <String>[];
    var child = box.firstChild;
    for (var k = 0; child != null && k < ids.length; k++) {
      if (ids[k] == id) {
        final pd = child.parentData! as NotesMasonryParentData;
        return box.localToGlobal(pd.to ?? pd.offset);
      }
      child = box.childAfter(child);
    }
    return null;
  }

  /// Where [id] stands in [order] goes to the notes.
  Future<void> _writePlace(String id, NoteHandOrder order) async {
    final place = order.placeOf(id);
    try {
      await _repo.reorderNote(
        id,
        after: place.after,
        before: place.before,
        pinned: place.pinned,
      );
    } on Object {
      // not written: the order held goes, the cards stand as the notes do
    }
  }

  /// Let go (`drop`): the card glides into its place; where it stands goes
  /// to the notes if it moved (the order held until they stand so).
  Future<void> _letCardGo() async {
    final drag = _carry;
    final order = _hand;
    if (drag == null || order == null || drag.dropped) return;
    _stopScroll();
    _unroute();
    context.haptic(HapticRecipe.drop);
    if (drag.chip case final folder?) {
      await _dropOnChip(drag, folder);
      return;
    }
    final moved = !order.sameAs(drag.was);
    drag.to = _slotOf(drag.id, order.gridOf(drag.id)) ?? drag.held;
    if (moved) {
      unawaited(_writePlace(drag.id, order));
      _orderTimer = Timer(_orderHeld, () {
        if (mounted && _carry == null && identical(_hand, order)) {
          setState(() => _hand = null);
        }
      });
    }
    if (!_reduced) {
      setState(() {});
      try {
        await _landing
            .animateWith(
              SpringSimulation(DelveMotion.snappy, 0, 1, 0, snapToEnd: true),
            )
            .orCancel;
      } on TickerCanceled {
        // the page went
      }
    }
    if (!mounted || !identical(_carry, drag)) return;
    setState(() {
      _carry = null;
      if (!moved) _hand = null;
    });
    // its layer leaves with this frame
    WidgetsBinding.instance.addPostFrameCallback((_) => drag.dispose());
    _unpinTop();
  }

  /// J8b-2: let go on a folder's chip – the card flies into it (down to a
  /// point, fading), the note goes on top of that folder in one write (the
  /// page stays where it is; the order the drag made on it goes), then
  /// “Moved to Lola · Undo” – the Undo gives it its folder and place back.
  Future<void> _dropOnChip(NoteDrag drag, String folderId) async {
    final l = AppLocalizations.of(context);
    final note = ref
        .read(liveNotesProvider)
        .value
        ?.where((n) => n.id == drag.id)
        .firstOrNull;
    final name = ref.read(noteFolderMapProvider)[folderId]?.name ?? '';
    drag.into = globalRectOf(_chipKey(folderId))?.center ?? drag.finger.value;
    _orderTimer?.cancel();
    setState(() => _hand = null);
    final repo = _repo;
    if (note != null) {
      final wasFolder = note.folderId;
      final wasPlace = note.position;
      unawaited(() async {
        try {
          await repo.moveNoteTo(note.id, folderId);
        } on Object {
          // not written: the note stays where it was
          return;
        }
        if (!mounted) return;
        _snack(
          l.notesMovedTo(name),
          undo: () => unawaited(
            repo.moveNoteTo(note.id, wasFolder, position: wasPlace),
          ),
        );
      }());
    }
    if (!_reduced) {
      _landing.value = 0;
      try {
        await _landing.animateTo(1, duration: NoteDragLayer.flight).orCancel;
      } on TickerCanceled {
        // the page went
      }
    }
    if (!mounted || !identical(_carry, drag)) return;
    // the chip takes it and settles back
    _springTo(_chipLift, 0);
    _shrink.value = 0;
    setState(() => _carry = null);
    WidgetsBinding.instance.addPostFrameCallback((_) => drag.dispose());
    _unpinTop();
  }

  @override
  void dispose() {
    for (final t in _tickTimers.values) {
      t.cancel();
    }
    for (final f in _flights.values) {
      f.end();
    }
    // a leave still going: its notes go all the same (_deleteNotes)
    for (final leave in _leaves) {
      leave.run.dispose();
    }
    for (final run in _gone) {
      run.dispose();
    }
    _quickOpening?.end();
    _query.dispose();
    _focus.dispose();
    _quick.dispose();
    _quickFocus.dispose();
    _shift.dispose();
    _fillShift.dispose();
    _unroute();
    _carry?.dispose();
    _orderTimer?.cancel();
    _landing.dispose();
    _topPin.dispose();
    _chipLift.dispose();
    _shrink.dispose();
    _scroller?.dispose();
    _chipScroll.dispose();
    _keys.unregister(this);
    _pageKeys.unregister(this);
    _listFocus.dispose();
    super.dispose();
  }

  void _changed() {
    if (mounted) setState(() {});
  }

  NotesRepository get _repo => ref.read(notesRepositoryProvider);

  /// A pull: one sync now; false when it cannot (the computer is off, an
  /// older server) or failed.
  Future<bool> _pull() async {
    final sync = ref.read(notesSyncProvider.notifier);
    if (!sync.canSync) return false;
    await sync.syncNow();
    return ref.read(notesSyncProvider).failedAt == null;
  }

  void _snack(String text, {VoidCallback? undo}) {
    final l = AppLocalizations.of(context);
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        undo == null
            ? SnackBar(content: Text(text))
            // an action would keep the bar up until tapped: Undo goes by
            // itself too
            : SnackBar(
                content: Text(text),
                action: SnackBarAction(
                  key: const Key('notes.undo'),
                  label: l.notesUndo,
                  onPressed: () {
                    context.haptic(HapticRecipe.snap, strength: 0.5);
                    undo();
                  },
                ),
                persist: false,
                duration: DelveTokens.undoSnack,
              ),
      );
  }

  void _open(NoteRow note) {
    _held.remove(note.id);
    context.open(Routes.note(note.id), from: noteSource(note.id));
  }

  /// The chip [folder] (null: All) is chosen. By a tap the pages run over
  /// to it as a swipe's do, every folder's page between passing on the way,
  /// in the time one page takes (J8a; where [_canRun] says no, the page is
  /// there at once), and the fill swims over (N1140); [swiped] – the pages
  /// are on their way already (N1139).
  void _select(String? folder, {bool swiped = false}) {
    final ids = _chipIds();
    final from = _chipIndex(ids);
    final to = ids.indexOf(folder);
    final moved = to >= 0 && to != from;
    final run = !swiped && moved && _canRun;
    // the pages stay where they stand, now counted from the new chip
    final shift = moved ? _shift.value + from - to : 0.0;
    final speed = _velocityOf(_shift);
    _landAll();
    setState(() {
      _stopQuickOpening();
      _dropSince = null;
      _folder = folder;
      _quickAdd = false;
      _doneOpen = false;
      if (swiped || run) {
        _swiping = true;
        // every page from where they stand now to the chosen one
        _runFrom = shift < 0 ? shift.floor() : shift.ceil();
      } else {
        _shift.stop();
        _shift.value = 0;
        _swiping = false;
        _runFrom = 0;
      }
    });
    if (run) _runPages(shift, speed);
    if (!swiped && moved) {
      _swim(_fillShift.value + from - to, velocity: _velocityOf(_fillShift));
    }
    _revealChip(folder);
  }

  bool get _reduced => MediaQuery.disableAnimationsOf(context);

  /// A tap may run the pages over (J8a): not while searching, in Select
  /// mode, on the desktop (the Workbench's chips change at once) or with
  /// reduced motion. The quick-add row closes and they run; a focused
  /// empty search keeps its focus.
  bool get _canRun =>
      !_reduced &&
      !DesktopLayout.of(context) &&
      !_selecting &&
      noteSearchWords(_query.text).isEmpty &&
      ref.read(liveNotesProvider).value != null;

  /// J8a: the pages run from [shift] (pages from the chosen one) to it on
  /// the snappy spring, in the time one page takes ([_PagesRun]); then the
  /// others go.
  void _runPages(double shift, double speed) {
    _shift.value = shift;
    if (shift.abs() < 1e-6) {
      _settled();
      return;
    }
    _shift.animateWith(_PagesRun(shift, speed)).whenCompleteOrCancel(_settled);
  }

  /// The chips in order: All (null), then the folders.
  List<String?> _chipIds() => [
    null,
    for (final f
        in ref.read(noteFoldersProvider).value ?? const <NoteFolderRow>[])
      f.id,
  ];

  /// The chosen chip's place in [ids] (a folder that went: All).
  int _chipIndex(List<String?> ids) => math.max(0, ids.indexOf(_folder));

  static double _velocityOf(AnimationController c) =>
      c.isAnimating ? c.velocity : 0;

  GlobalKey _chipKey(String? id) => _chipKeys.putIfAbsent(
    id ?? '',
    () => GlobalKey(debugLabel: 'notes.chipBox.${id ?? 'all'}'),
  );

  /// The chips' fill swims from [from] (chips from the chosen one) to the
  /// chosen chip on the bouncy spring (N1140).
  void _swim(double from, {double velocity = 0}) {
    if (_reduced) {
      _fillShift.value = 0;
      return;
    }
    _fillShift.value = from;
    _fillShift.animateWith(
      SpringSimulation(DelveMotion.bouncy, from, 0, velocity, snapToEnd: true),
    );
  }

  /// The chip row scrolls so the chip [id] shows whole, [DelveNotes.
  /// chipReveal] from the edges (a new folder's chip may come a frame or
  /// two later).
  void _revealChip(String? id, [int tries = 4]) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_chipScroll.hasClients) return;
      final chip = _chipKey(id).currentContext?.findRenderObject();
      final row = _chipRow.currentContext?.findRenderObject();
      if (chip is! RenderBox ||
          row is! RenderBox ||
          !chip.hasSize ||
          !row.hasSize) {
        if (tries > 0) _revealChip(id, tries - 1);
        return;
      }
      final p = _chipScroll.position;
      final left =
          DelveNotes.searchMargin +
          chip.localToGlobal(Offset.zero, ancestor: row).dx;
      final right = left + chip.size.width;
      var to = p.pixels;
      if (left - DelveNotes.chipReveal < to) {
        to = left - DelveNotes.chipReveal;
      } else if (right + DelveNotes.chipReveal > to + p.viewportDimension) {
        to = right + DelveNotes.chipReveal - p.viewportDimension;
      }
      to = to.clamp(p.minScrollExtent, p.maxScrollExtent);
      if ((to - p.pixels).abs() < 0.5) return;
      if (_reduced) {
        p.jumpTo(to);
      } else {
        unawaited(
          p.animateTo(
            to,
            duration: DelveTokens.medium,
            curve: DelveTokens.enter,
          ),
        );
      }
    });
  }

  // ---- a sideways swipe (N1139)

  /// A swipe may start here: under the chips, away from the screen's
  /// system-gesture edges (the back gesture), while the page can swipe.
  bool _swipeAllowedAt(Offset at) {
    if (!_canSwipe || !mounted) return false;
    // J8a: not while a tap's run is more than a page away
    if (_shift.value.abs() >= 1) return false;
    final chips = globalRectOf(_chipsBox);
    if (chips != null && at.dy < chips.bottom) return false;
    final edges = MediaQuery.systemGestureInsetsOf(context);
    final width = MediaQuery.sizeOf(context).width;
    return at.dx >= edges.left && at.dx <= width - edges.right;
  }

  double get _pitch => _pageWidth + DelveNotes.swipeGap;

  void _swipeStart(DragStartDetails details) {
    _dragging = true;
    _edged = false;
    _pageWidth =
        globalRectOf(_listArea)?.width ?? MediaQuery.sizeOf(context).width;
    // a page still settling is taken where it is
    _shift.stop();
    _fillShift.stop();
    _drag = -_shift.value * _pitch;
    if (!_swiping) setState(() => _swiping = true);
  }

  void _swipeUpdate(DragUpdateDetails details) {
    if (!_dragging || _pageWidth <= 0) return;
    _drag += details.primaryDelta ?? details.delta.dx;
    final at = _shiftFor(_drag);
    // with reduced motion nothing follows the finger
    if (_reduced) return;
    _shift.value = at;
    _fillShift.value = at;
  }

  /// Where the pages stand for the finger's way [drag]: a page at most;
  /// with no chip that way, a rubber band (and `edge` once).
  double _shiftFor(double drag) {
    final ids = _chipIds();
    final to = _chipIndex(ids) + (drag < 0 ? 1 : -1);
    if (drag != 0 && (to < 0 || to >= ids.length)) {
      if (!_edged && drag.abs() > 4) {
        _edged = true;
        context.haptic(HapticRecipe.edge, strength: 0.5);
      }
      final w = _pageWidth;
      final band = (1 - 1 / (drag.abs() * DelveNotes.swipeRubber / w + 1)) * w;
      return -drag.sign * band / _pitch;
    }
    return (-drag / _pitch).clamp(-1.0, 1.0);
  }

  void _swipeEnd(DragEndDetails details) =>
      _letSwipeGo(details.primaryVelocity ?? 0);

  void _swipeCancel() => _letSwipeGo(0);

  /// The finger lets go at [velocity] (dp/s, + to the right): flung, or
  /// past [DelveNotes.swipeCommit] of the width, the page goes over to the
  /// chip that way; otherwise it springs back.
  void _letSwipeGo(double velocity) {
    if (!_dragging) return;
    _dragging = false;
    if (!mounted) return;
    final ids = _chipIds();
    final from = _chipIndex(ids);
    var way = 0;
    if (velocity.abs() >= DelveNotes.swipeFling) {
      way = velocity < 0 ? 1 : -1;
    } else if (_pageWidth > 0 &&
        _drag.abs() >= _pageWidth * DelveNotes.swipeCommit) {
      way = _drag < 0 ? 1 : -1;
    }
    final to = from + way;
    final speed = _pitch > 0 ? -velocity / _pitch : 0.0;
    if (way != 0 && to >= 0 && to < ids.length) {
      context.haptic(HapticRecipe.segment);
      // the pages stay where they are, now counted from the new chip
      final shift = _shift.value - way;
      final fill = _fillShift.value - way;
      _select(ids[to], swiped: true);
      _settle(shift, fill, speed);
    } else {
      _settle(_shift.value, _fillShift.value, speed);
    }
  }

  /// The pages settle on the chosen chip on the snappy spring, the fill on
  /// the bouncy one; then the neighbours go.
  void _settle(double shift, double fill, double speed) {
    if (_reduced) {
      _shift.value = 0;
      _fillShift.value = 0;
      setState(() {
        _swiping = false;
        _runFrom = 0;
      });
      return;
    }
    _shift.value = shift;
    _fillShift.value = fill;
    _shift
        .animateWith(
          SpringSimulation(
            DelveMotion.snappy,
            shift,
            0,
            speed,
            snapToEnd: true,
          ),
        )
        .whenCompleteOrCancel(_settled);
    _fillShift.animateWith(
      SpringSimulation(DelveMotion.bouncy, fill, 0, speed, snapToEnd: true),
    );
  }

  void _settled() {
    if (!mounted || _dragging || _shift.isAnimating || !_swiping) return;
    setState(() {
      _swiping = false;
      _runFrom = 0;
    });
  }

  /// The new-note button: a new note – in a Checklist folder the quick-add
  /// row instead. The desktop: the header's `add`, a new note's page in the
  /// content.
  void _new(NoteFolderRow? folder) {
    if (folder != null && NoteKind.of(folder.kind) == NoteKind.checklist) {
      _openQuickAdd();
      return;
    }
    if (DesktopLayout.of(context)) {
      context.open(desktopNewNoteLocation(folder?.id));
      return;
    }
    context.open(Routes.newNote(folder: folder?.id), from: notesNewSource);
  }

  /// J / K on the desktop: the next / previous note (the first when none
  /// is open).
  void _step(int by) {
    final order = _order;
    if (order.isEmpty) return;
    final open = widget.openNote;
    final at = open == null ? -1 : order.indexOf(open);
    final next = at < 0 ? 0 : (at + by).clamp(0, order.length - 1);
    if (next == at) return;
    context.open(Routes.note(order[next]));
  }

  Future<String?> _newFolder({bool choose = true}) async {
    final made = await showNewNoteFolder(context);
    if (made == null || !mounted) return null;
    try {
      final id = await _repo.createFolder(made.name, kind: made.kind);
      if (mounted && choose) _select(id);
      return id;
    } on NoteFolderNameEmpty {
      return null; // the sheet does not let an empty name through
    }
  }

  /// Close: the search empty, the scope back to the chip.
  void _closeSearch() {
    _allFolders = false;
    _query.clear();
    _focus.unfocus();
  }

  void _menu(_NotesMenu item) {
    switch (item) {
      case _NotesMenu.folders:
        context.open(Routes.notesFolders);
      case _NotesMenu.trash:
        context.open(Routes.notesTrash);
      case _NotesMenu.select:
        _startSelect();
    }
  }

  // ---- Select mode

  void _startSelect([String? id]) {
    context.haptic(HapticRecipe.segment);
    _focus.unfocus();
    setState(() {
      _selecting = true;
      _stopQuickOpening();
      _quickAdd = false;
      if (id != null) _selected.add(id);
      _anchor = id;
    });
    // the desktop: Esc and Ctrl+A are the list pane's now
    if (DesktopLayout.of(context)) _listFocus.requestFocus();
  }

  void _endSelect() => setState(() {
    _selecting = false;
    _selected.clear();
    _anchor = null;
  });

  void _toggle(String id) {
    context.haptic(HapticRecipe.segment);
    setState(() {
      if (!_selected.remove(id)) _selected.add(id);
      _anchor = id;
    });
  }

  /// A tap on a card: in Select mode it picks; otherwise it opens. The
  /// desktop (J7b): Ctrl+click picks one (Select mode starts), Shift+click
  /// the cards from the last one picked.
  void _tap(NoteRow note) {
    if (DesktopLayout.of(context)) {
      final keys = HardwareKeyboard.instance;
      if (keys.isShiftPressed) return _range(note.id);
      if (keys.isControlPressed) {
        if (_selecting) {
          _toggle(note.id);
          _listFocus.requestFocus();
        } else {
          _startSelect(note.id);
        }
        return;
      }
    }
    _selecting ? _toggle(note.id) : _open(note);
  }

  /// Shift+click (J7b): every note shown from the last one picked (or the
  /// open one) to [id] joins the selection.
  void _range(String id) {
    final from = _anchor ?? widget.openNote;
    final a = from == null ? -1 : _order.indexOf(from);
    final b = _order.indexOf(id);
    if (a < 0 || b < 0) {
      _selecting ? _toggle(id) : _startSelect(id);
      return;
    }
    context.haptic(HapticRecipe.segment);
    final lo = math.min(a, b);
    final hi = math.max(a, b);
    _focus.unfocus();
    setState(() {
      _selecting = true;
      _stopQuickOpening();
      _quickAdd = false;
      _selected.addAll(_order.sublist(lo, hi + 1));
      _anchor ??= from;
    });
    _listFocus.requestFocus();
  }

  /// The list pane's keys in Select mode (J7b): Esc ends it, Ctrl+A picks
  /// every note shown; the rest goes on (J / K, Del: the window's).
  KeyEventResult _listKey(FocusNode node, KeyEvent event) {
    if (!_selecting || event is! KeyDownEvent) return KeyEventResult.ignored;
    final key = event.logicalKey;
    if (key == LogicalKeyboardKey.escape) {
      _endSelect();
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.keyA &&
        HardwareKeyboard.instance.isControlPressed) {
      setState(() => _selected.addAll(_order));
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  /// Del (J7b): the picked notes, or – with none picked – the open one, to
  /// the Trash.
  void _deleteKey() {
    if (_selecting) {
      unawaited(_deleteNotes(_chosen()));
      return;
    }
    final open = widget.openNote;
    if (open == null) return;
    final note = (ref.read(liveNotesProvider).value ?? const <NoteRow>[])
        .where((n) => n.id == open)
        .firstOrNull;
    if (note != null) unawaited(_deleteNotes([note]));
  }

  /// A card's right-click menu on the desktop (J7b, N1146): the card's own
  /// (Move to… · Pin · Duplicate · Select · Delete) – on a picked card in
  /// Select mode the selection's.
  List<DesktopMenuItem> _menuFor(NoteRow note) {
    final l = AppLocalizations.of(context);
    if (_selecting && _selected.contains(note.id)) {
      final chosen = _chosen();
      final pinned = chosen.isNotEmpty && chosen.every((n) => n.pinned);
      return [
        DesktopMenuItem(
          key: const Key('notes.cardMenu.move'),
          icon: NoteIcons.move,
          label: l.notesMoveToMenu,
          onSelected: () => unawaited(_moveNotes(_chosen())),
        ),
        DesktopMenuItem(
          key: const Key('notes.cardMenu.pin'),
          icon: NoteIcons.pin,
          label: pinned ? l.notesUnpin : l.notesPin,
          onSelected: () => unawaited(_pinNotes(_chosen())),
        ),
        DesktopMenuItem(
          key: const Key('notes.cardMenu.duplicate'),
          icon: NoteIcons.duplicate,
          label: l.notesDuplicate,
          onSelected: () => unawaited(_duplicateNotes(_chosen())),
        ),
        DesktopMenuItem(
          key: const Key('notes.cardMenu.delete'),
          icon: NoteIcons.delete,
          label: l.notesDelete,
          destructive: true,
          onSelected: () => unawaited(_deleteNotes(_chosen())),
        ),
      ];
    }
    DesktopMenuItem item(NoteAction a, IconData icon, String label) =>
        DesktopMenuItem(
          key: Key('notes.cardMenu.${a.name}'),
          icon: icon,
          label: label,
          destructive: a == NoteAction.delete,
          onSelected: () => _pick(note, a),
        );
    return [
      item(NoteAction.move, NoteIcons.move, l.notesMoveToMenu),
      item(
        NoteAction.pin,
        NoteIcons.pin,
        note.pinned ? l.notesUnpin : l.notesPin,
      ),
      item(NoteAction.duplicate, NoteIcons.duplicate, l.notesDuplicate),
      item(NoteAction.select, NoteIcons.select, l.notesSelect),
      item(NoteAction.delete, NoteIcons.delete, l.notesDelete),
    ];
  }

  /// The card's own long press (a screen reader's, the platform's): in
  /// Select mode it toggles; otherwise its menu opens.
  void _hold(NoteRow note) =>
      _selecting ? _toggle(note.id) : _handle(note.id).open();

  NotePressHandle _handle(String id) =>
      _handles.putIfAbsent(id, NotePressHandle.new);

  /// A pick in a card's menu (J5b-3, N1130), on the note as it is now.
  void _pick(NoteRow note, NoteAction action) {
    final live = ref.read(liveNotesProvider).value ?? const <NoteRow>[];
    final now = live.where((n) => n.id == note.id).firstOrNull ?? note;
    switch (action) {
      case NoteAction.move:
        unawaited(_moveNotes([now]));
      case NoteAction.pin:
        context.haptic(HapticRecipe.segment);
        unawaited(_pinNotes([now]));
      case NoteAction.duplicate:
        unawaited(_duplicateNotes([now]));
      case NoteAction.select:
        _startSelect(now.id);
      case NoteAction.delete:
        unawaited(_deleteNotes([now]));
    }
  }

  /// The selected notes that are still here.
  List<NoteRow> _chosen() => [
    for (final n in ref.read(liveNotesProvider).value ?? const <NoteRow>[])
      if (_selected.contains(n.id)) n,
  ];

  /// Pins [chosen] – or, when they all are, unpins them.
  Future<void> _pinNotes(List<NoteRow> chosen) async {
    if (chosen.isEmpty) return;
    final pin = !chosen.every((n) => n.pinned);
    if (_selecting) _endSelect();
    for (final n in chosen) {
      await _repo.editNote(n.id, pinned: pin);
    }
  }

  Future<void> _moveNotes(List<NoteRow> chosen) async {
    final l = AppLocalizations.of(context);
    if (chosen.isEmpty) return;
    final folders =
        ref.read(noteFoldersProvider).value ?? const <NoteFolderRow>[];
    final from = {for (final n in chosen) n.folderId};
    var to = await showMoveToFolder(
      context,
      folders: folders,
      current: from.length == 1 ? from.first : null,
    );
    if (to == kMoveToNewFolder) {
      if (!mounted) return;
      to = await _newFolder(choose: false);
    }
    if (to == null || !mounted) return;
    final into = to;
    final name = ref.read(noteFolderMapProvider)[into]?.name ?? '';
    if (_selecting) _endSelect();
    final was = {for (final n in chosen) n.id: n.folderId};
    for (final n in chosen) {
      await _repo.moveNote(n.id, into);
    }
    if (!mounted) return;
    _snack(
      l.notesMovedTo(name),
      undo: () => unawaited(() async {
        for (final e in was.entries) {
          await _repo.moveNote(e.key, e.value);
        }
      }()),
    );
  }

  /// [chosen] go to the Trash – `whoosh`; their cards leave as rows do
  /// first (N1144: [_leave]), then the notes go, then the Undo.
  Future<void> _deleteNotes(List<NoteRow> chosen) async {
    final l = AppLocalizations.of(context);
    if (chosen.isEmpty) return;
    // the desktop (J7b): the open note among them – the content goes back
    // to the placeholder
    final open = widget.openNote;
    if (open != null &&
        DesktopLayout.of(context) &&
        chosen.any((n) => n.id == open)) {
      context.open(Routes.notes);
    }
    // the page may go while the cards leave: the notes go all the same
    final repo = _repo;
    context.haptic(HapticRecipe.whoosh);
    if (_selecting) _endSelect();
    final leave = _leave({for (final n in chosen) n.id});
    if (leave != null) {
      try {
        await leave.run.forward().orCancel;
      } on TickerCanceled {
        // the page went
      }
    }
    try {
      for (final n in chosen) {
        await repo.trashNote(n.id);
      }
    } catch (_) {
      // the cards come back
      if (leave != null && mounted) setState(() => _drop(leave));
      rethrow;
    }
    if (!mounted) return;
    _snack(
      l.notesTrashed(chosen.length),
      undo: () => unawaited(() async {
        for (final n in chosen) {
          await repo.restoreNote(n.id);
        }
      }()),
    );
  }

  /// N1144: the cards of [ids] slide out to the left by their width and
  /// fade (DS 23, Files: the first 45 % of the rows' 450 ms, `easeInCubic`);
  /// once their notes have left the list, the grid's glide closes their
  /// room. Null with reduced motion.
  _Leave? _leave(Set<String> ids) {
    if (_reduced || ids.isEmpty) return null;
    final leave = _Leave(
      ids,
      AnimationController(vsync: this, duration: _Leave.length),
    );
    setState(() => _leaves.add(leave));
    return leave;
  }

  /// The run of the leave that [id]'s card is in (null: it stays).
  Animation<double>? _leavingOf(String id) {
    for (final leave in _leaves) {
      if (leave.ids.contains(id)) return leave.run;
    }
    return null;
  }

  /// [leave] is over: its run goes after the frame (a card may still listen
  /// to it in this one).
  void _drop(_Leave leave) {
    if (!_leaves.remove(leave)) return;
    final run = leave.run..stop();
    _gone.add(run);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_gone.remove(run)) run.dispose();
    });
  }

  /// The leaves whose cards are out and whose notes the list no longer
  /// has ([live]): over (an Undo brings the cards back as they were).
  void _dropLeaves(List<NoteRow>? live) {
    if (_leaves.isEmpty || live == null) return;
    final there = {for (final n in live) n.id};
    for (final leave in [..._leaves]) {
      if (leave.run.isCompleted && !leave.ids.any(there.contains)) {
        _drop(leave);
      }
    }
  }

  Future<void> _duplicateNotes(List<NoteRow> chosen) async {
    final l = AppLocalizations.of(context);
    if (chosen.isEmpty) return;
    if (_selecting) _endSelect();
    var made = 0;
    for (final n in chosen) {
      if (await _repo.duplicateNote(n.id) != null) made++;
    }
    if (mounted) _snack(l.notesDuplicated(made));
  }

  // ---- a Checklist folder

  /// A task's check. Ticked, it rests; then, in its folder's view, it
  /// travels down to Done (N1138). Unticked while it rests, it stays;
  /// unticked in Done, it travels up to its place; elsewhere (All, a
  /// search) the card changes in its place.
  void _tick(NoteRow note, {required bool resting}) {
    final id = note.id;
    final tick = _ticking[id];
    final on = tick == null && !note.done;
    _held.putIfAbsent(id, () => note.updatedAt);
    _tickTimers.remove(id)?.cancel();
    if (!on) {
      context.haptic(HapticRecipe.segment);
      unawaited(_repo.editNote(id, done: false));
      if (tick == _Tick.rest) {
        setState(() => _ticking.remove(id));
      } else if (resting && note.done && tick == null) {
        // from Done, up to its place among the open tasks
        _travel(id, _Tick.up, from: globalRectOf(_slot('done', id)));
      }
      return;
    }
    context.haptic(HapticRecipe.confirm, strength: 0.5);
    unawaited(_repo.editNote(id, done: true));
    if (!resting) return;
    setState(() => _ticking[id] = _Tick.rest);
    _tickTimers[id] = Timer(DelveNotes.checkedRest, () {
      _tickTimers.remove(id);
      if (!mounted || _ticking[id] != _Tick.rest) return;
      final pinned = note.pinned ? 'pinned' : 'others';
      _travel(id, _Tick.down, from: globalRectOf(_slot(pinned, id)));
    });
  }

  /// The key of a task's card in the grid [name].
  GlobalKey _slot(String name, String id) => _slots.putIfAbsent(
    '$name.$id',
    () => GlobalKey(debugLabel: 'notes.slot.$name.$id'),
  );

  /// The task [id] goes [way]: its card leaves its grid (the others close
  /// up, N1129) and flies from [from] – to its new card (hidden until it
  /// lands), or into the closed “Done · N” row. With reduced motion, off
  /// screen or nowhere to go: there at once.
  void _travel(String id, _Tick way, {required Rect? from}) {
    _flights.remove(id)?.end();
    final reduced = MediaQuery.disableAnimationsOf(context);
    if (reduced || from == null) {
      setState(() => _ticking.remove(id));
      return;
    }
    final intoRow = way == _Tick.down && !_doneOpen;
    setState(() => _ticking[id] = way);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || _ticking[id] != way) return;
      final area = globalRectOf(_listArea);
      final overlay = Overlay.maybeOf(context);
      final note = (ref.read(liveNotesProvider).value ?? const <NoteRow>[])
          .where((n) => n.id == id)
          .firstOrNull;
      Rect? to() {
        if (intoRow) return globalRectOf(_doneRow);
        final pinned = note?.pinned ?? false;
        return globalRectOf(
          _slot(
            way == _Tick.down ? 'done' : (pinned ? 'pinned' : 'others'),
            id,
          ),
        );
      }

      final first = to();
      if (area == null ||
          overlay == null ||
          note == null ||
          first == null ||
          !area.overlaps(from) ||
          !area.overlaps(first)) {
        setState(() => _ticking.remove(id));
        return;
      }
      // a drawing of the card: not its note's source (the card it lands
      // on is – J5b-4: a copy that came and went took the card's place)
      final flown = NoteTaskCard(
        key: Key('notes.flight.$id'),
        note: note,
        now: DateTime.now(),
        done: way == _Tick.down,
        source: false,
        onTap: () {},
      );
      _flights[id] = NoteFlight(
        vsync: this,
        overlay: overlay,
        clip: area,
        from: from,
        target: to,
        into: intoRow,
        builder: (_, _) => flown,
        onLanded: () {
          _flights.remove(id);
          if (mounted && _ticking[id] == way) {
            setState(() => _ticking.remove(id));
          }
        },
      );
    });
  }

  /// Every task on its way is there at once (the view changes).
  void _landAll() {
    for (final f in _flights.values) {
      f.end();
    }
    _flights.clear();
    for (final t in _tickTimers.values) {
      t.cancel();
    }
    _tickTimers.clear();
    _ticking.clear();
  }

  /// The quick-add row opens: it grows out of the new-note button – the
  /// button's disc turning into the row's outline on the container's spring
  /// – while the cards under it make room (DS 38, quick-add).
  void _openQuickAdd() {
    final from = globalRectOf(_fab);
    final grows = from != null && !MediaQuery.disableAnimationsOf(context);
    setState(() {
      _quickAdd = true;
      _quickPending = grows;
    });
    _quickFocus.requestFocus();
    if (!grows) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_quickPending) return;
      final area = globalRectOf(_listArea);
      final overlay = Overlay.maybeOf(context);
      if (!_quickAdd || area == null || overlay == null) {
        setState(() => _quickPending = false);
        return;
      }
      _quickOpening?.end();
      late final NoteFlight flight;
      flight = NoteFlight(
        vsync: this,
        overlay: overlay,
        clip: area,
        from: from,
        target: () => globalRectOf(_quickRow),
        resize: true,
        duration: DelvePageRoute.duration,
        curve: DelvePageRoute.curve,
        builder: (context, t) => _QuickAddGrowing(t: t),
        onLanded: () {
          if (mounted && identical(_quickOpening, flight)) {
            setState(() => _quickOpening = null);
          }
        },
      );
      setState(() {
        _quickOpening = flight;
        _quickPending = false;
      });
    });
  }

  /// The quick-add row's growing stops (it closes, the view changes).
  void _stopQuickOpening() {
    _quickOpening?.end();
    _quickOpening = null;
    _quickPending = false;
  }

  Future<void> _addTask(String folder) async {
    final text = _quick.text.replaceAll(RegExp(r'\s+'), ' ').trim();
    if (text.isEmpty) {
      _closeQuickAdd();
      return;
    }
    context.haptic(HapticRecipe.segment);
    _quick.clear();
    _quickFocus.requestFocus();
    _dropSince ??= DateTime.now();
    await _repo.createNote(folderId: folder, title: text);
  }

  void _closeQuickAdd() {
    _quick.clear();
    _quickFocus.unfocus();
    setState(() {
      _stopQuickOpening();
      _quickAdd = false;
      _dropSince = null;
    });
  }

  /// What the page of [folder] (null: All) shows – the chosen one with
  /// the search's [words]; a neighbour (a swipe, [live] off) as it is.
  _PageData _pageOf(
    NoteFolderRow? folder,
    List<NoteRow>? notes,
    Map<String, NoteFolderRow> byId, {
    required List<String> words,
    required bool live,
  }) {
    final searching = words.isNotEmpty;
    final scope = searching && _allFolders ? null : folder;
    // a Checklist folder's own view: its tasks, then Done
    final taskFolder =
        folder != null &&
            !searching &&
            NoteKind.of(folder.kind) == NoteKind.checklist
        ? folder
        : null;
    final sections = notes == null || taskFolder != null
        ? const NotesSections()
        : notesSections(
            notes,
            folder: scope?.id,
            words: words,
            folders: byId,
            held: _held,
          );
    // resting and on the way up: with the open ones; on the way down: in
    // Done (its card hidden until it lands)
    final taskList = notes != null && taskFolder != null
        ? taskSections(
            notes,
            folder: taskFolder.id,
            ticking: live
                ? {
                    for (final e in _ticking.entries)
                      if (e.value != _Tick.down) e.key,
                  }
                : const <String>{},
          )
        : const TaskSections();
    return _PageData(
      folder: folder,
      scope: scope,
      taskFolder: taskFolder,
      sections: sections,
      taskList: taskList,
    );
  }

  /// The desktop's list pane (J7a): the 48 dp header – “Notes”, `add` (a
  /// new note in the chip's folder; in a Checklist folder the quick-add
  /// row) and ⋯ (Folders, Trash) –, the search and the chips standing over
  /// [list]; the window's keys go through the notes [shown].
  Widget _desktopPage(
    BuildContext context,
    AppLocalizations l, {
    required List<NoteFolderRow> folders,
    required NoteFolderRow? folder,
    required List<NoteRow> shown,
    required Widget? scopeRow,
    required List<Widget> list,
  }) {
    _order = [for (final n in shown) n.id];
    _keys.register(
      this,
      ListCommands(
        next: () => _step(1),
        previous: () => _step(-1),
        archive: () {},
        undo: () {},
        delete: _deleteKey,
      ),
    );
    _pageKeys.register(this, PageCommands(refresh: () => unawaited(_pull())));
    final background = context.colors.surfaceContainerLow;
    final chosen = _selecting ? _chosen() : const <NoteRow>[];
    // a Scaffold: the list pane's snack bars (its own messenger) show here;
    // in Select mode the pane holds the focus (Esc, Ctrl+A – J7b)
    return Scaffold(
      backgroundColor: background,
      body: Focus(
        focusNode: _listFocus,
        onKeyEvent: _listKey,
        child: TopLevelPage(
          title: l.notesTitle,
          background: background,
          // J7b: Select mode's bar over the header
          bar: _selecting
              ? _SelectionBar(
                  desktop: true,
                  count: _selected.length,
                  allPinned: chosen.isNotEmpty && chosen.every((n) => n.pinned),
                  onClose: _endSelect,
                  onPin: () => unawaited(_pinNotes(_chosen())),
                  onMove: () => unawaited(_moveNotes(_chosen())),
                  onDelete: () => unawaited(_deleteNotes(_chosen())),
                  onSelectAll: () => setState(() => _selected.addAll(_order)),
                  onDuplicate: () => unawaited(_duplicateNotes(_chosen())),
                )
              : null,
          actions: [
            IconButton(
              key: const Key('notes.new'),
              tooltip: l.notesNew,
              onPressed: () => _new(folder),
              icon: const SymbolIcon(
                DelveIcons.add,
                size: DelveDesktop.iconButtonIcon,
              ),
            ),
            PopupMenuButton<_NotesMenu>(
              key: const Key('notes.menu'),
              tooltip: MaterialLocalizations.of(context).showMenuTooltip,
              icon: const SymbolIcon(
                DelveIcons.more,
                size: DelveDesktop.iconButtonIcon,
              ),
              onSelected: _menu,
              itemBuilder: (_) => [
                PopupMenuItem(
                  key: const Key('notes.menu.folders'),
                  value: _NotesMenu.folders,
                  child: Text(l.notesFolders),
                ),
                PopupMenuItem(
                  key: const Key('notes.menu.trash'),
                  value: _NotesMenu.trash,
                  child: Text(l.notesTrash),
                ),
              ],
            ),
          ],
          // the search and the chips stay put over the cards
          below: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(
                  DelveNotes.deskMargin,
                  DelveNotes.deskSearchTop,
                  DelveNotes.deskMargin,
                  0,
                ),
                child: _DeskSearch(
                  controller: _query,
                  focus: _focus,
                  onClose: _closeSearch,
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(
                  DelveNotes.deskMargin,
                  DelveNotes.deskChipsTop,
                  DelveNotes.deskMargin,
                  0,
                ),
                child: _DeskChips(
                  folders: folders,
                  selected: folder?.id,
                  onSelect: _select,
                  onAdd: () => unawaited(_newFolder()),
                ),
              ),
              ?scopeRow,
            ],
          ),
          child: KeyedSubtree(
            // the list's box: a flying task stays inside it (N1138)
            key: _listArea,
            child: ListView(
              key: const Key('notes.list'),
              padding: const EdgeInsets.only(bottom: DelveTokens.space4),
              children: list,
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final d = context.delve;
    final desktop = DesktopLayout.of(context);
    if (desktop) {
      // Ctrl+F (J7a): the search takes the focus
      ref.listen(desktopFindProvider, (_, _) => _focus.requestFocus());
      // Ctrl+N (J7b): a new note in the chip's folder (a Checklist folder:
      // the quick-add row)
      ref.listen(desktopNewProvider, (_, _) {
        final id = _folder;
        _new(id == null ? null : ref.read(noteFolderMapProvider)[id]);
      });
    }
    final folders =
        ref.watch(noteFoldersProvider).value ?? const <NoteFolderRow>[];
    final byId = ref.watch(noteFolderMapProvider);
    final notes = ref.watch(liveNotesProvider).value;
    _dropLeaves(notes);
    // a chip whose folder went (deleted on the computer): All
    final folder = _folder == null ? null : byId[_folder];
    final words = noteSearchWords(_query.text);
    final searching = words.isNotEmpty;
    final natural = _pageOf(folder, notes, byId, words: words, live: true);
    // J8b-1b: a drag's order – after the drop until the notes stand so; a
    // chip changed or a search: it goes
    final kept = _hand;
    if (kept != null &&
        _carry == null &&
        (kept.folder != _folder || searching || kept.standsIn(natural.open))) {
      _hand = null;
      _orderTimer?.cancel();
    }
    final hand = _hand;
    final page = hand == null
        ? natural
        : natural.withOpen(hand.arrange(natural.open));
    _builtIds
      ..[NoteHandOrder.pinnedGrid] = [for (final n in page.open.pinned) n.id]
      ..[NoteHandOrder.othersGrid] = [for (final n in page.open.others) n.id];
    _builtMoves = _handMoves;
    // N1170: while a card is dragged, an empty grid's zone
    _zoneGrid = _carry == null || _carry!.dropped
        ? null
        : page.open.pinned.isEmpty
        ? NoteHandOrder.pinnedGrid
        : page.open.others.isEmpty
        ? NoteHandOrder.othersGrid
        : null;
    if (_zoneGrid case final z?) _zonePin = z == NoteHandOrder.pinnedGrid;
    final scope = page.scope;
    final taskFolder = page.taskFolder;
    final tasks = page.tasks;
    final sections = page.sections;
    final taskList = page.taskList;
    final shown = tasks
        ? [
            ...taskList.open.pinned,
            ...taskList.open.others,
            if (_doneOpen) ...taskList.done,
          ]
        : [...sections.pinned, ...sections.others];
    final keyboard = MediaQuery.viewInsetsOf(context).bottom > 0;
    final fabShown = !keyboard && !_focus.hasFocus && !_selecting && !_quickAdd;
    // J5b-4 (DS 38 (a)): a page opening over this one (a note out of its
    // card) – the new-note button is gone by 30 % of the way
    final over = ModalRoute.of(context)?.secondaryAnimation;
    final bottom = MediaQuery.paddingOf(context).bottom;
    final now = DateTime.now();
    final ids = <String?>[null, for (final f in folders) f.id];
    final index = math.max(0, ids.indexOf(folder?.id));
    _canSwipe =
        !desktop &&
        notes != null &&
        ids.length > 1 &&
        !searching &&
        !_focus.hasFocus &&
        !_selecting &&
        !_quickAdd;
    // J8b-1b: a lifted card can be dragged – the phone, no search, no Select
    // mode, the pages at rest
    final canDrag =
        !desktop &&
        notes != null &&
        !searching &&
        !_selecting &&
        !_swiping &&
        _carry == null;
    final dragging = _carry?.id;

    // [live]: the chosen page's card; off – a neighbour's, drawn while a
    // swipe moves (the same widgets, nothing of it reachable, no keys of
    // the page's own)
    Widget card(NoteRow n, String place, {required bool live}) {
      final selected = live && _selecting ? _selected.contains(n.id) : null;
      // J7a: the desktop's list – dense, the open note marked, nothing grows
      // out of a card and nothing is held (the right click: J7b)
      final open = desktop && n.id == widget.openNote;
      // N1141: the note closes into the card a little smaller, and the card
      // grows back (a neighbour's card has an id of its own: it never lands);
      // N1144: on its way to the Trash it slides out to the left and fades
      // J7b: on the desktop a right click is the card's menu
      // J8b-1b: the dragged card's place – kept, not shown
      final held = live && n.id == dragging;
      Widget pressed(Widget c) {
        final inner = _Leaving(
          run: live ? _leavingOf(n.id) : null,
          child: _TaskSlot(
            hidden: held,
            child: NotePress(
              handle: live ? _handle(n.id) : null,
              enabled:
                  live && !_selecting && !desktop && (dragging == null || held),
              pinned: n.pinned,
              onPick: (a) => _pick(n, a),
              onDrag: live && canDrag && place != 'done'
                  ? (pointer, finger, rect) =>
                        _dragStart(n, pointer, finger, rect)
                  : null,
              child: ContainerLanding(
                id: live ? noteSource(n.id) : 'notes.beside.${n.id}',
                child: c,
              ),
            ),
          ),
        );
        return desktop && live
            ? DesktopMenuRegion(items: () => _menuFor(n), child: inner)
            : inner;
      }

      if (NoteKind.of(byId[n.folderId]?.kind) == NoteKind.checklist) {
        final tick = live ? _ticking[n.id] : null;
        final c = NoteTaskCard(
          note: n,
          now: now,
          words: live ? words : const [],
          selected: selected,
          source: live && !desktop,
          dense: desktop,
          open: open,
          done: switch (tick) {
            _Tick.rest || _Tick.down => true,
            _Tick.up => false,
            null => null,
          },
          onTick: _selecting ? null : () => _tick(n, resting: tasks),
          onTap: () => _tap(n),
          onLongPress: desktop ? null : () => _hold(n),
        );
        if (place.isNotEmpty) {
          // its place while it flies: kept, not shown (N1138)
          final away =
              live &&
              ((tick == _Tick.down && place == 'done') ||
                  (tick == _Tick.up && place != 'done'));
          // added from the quick-add row: it drops in under it
          final since = _dropSince;
          final fresh =
              live &&
              since != null &&
              place != 'done' &&
              !n.createdAt.isBefore(since.subtract(const Duration(seconds: 1)));
          return KeyedSubtree(
            key: ValueKey('note.${n.id}'),
            child: _TaskSlot(
              key: live ? _slot(place, n.id) : null,
              hidden: away,
              child: _DropIn(fresh: fresh, child: pressed(c)),
            ),
          );
        }
        return KeyedSubtree(key: ValueKey('note.${n.id}'), child: pressed(c));
      }
      return KeyedSubtree(
        key: ValueKey('note.${n.id}'),
        child: pressed(
          NoteCard(
            note: n,
            now: now,
            words: live ? words : const [],
            selected: selected,
            source: live && !desktop,
            dense: desktop,
            open: open,
            onTap: () => _tap(n),
            onLongPress: desktop ? null : () => _hold(n),
          ),
        ),
      );
    }

    // [slots]: a Checklist folder's own grids ('pinned', 'others',
    // 'done') – its tasks keep their places there (N1138)
    Widget grid(
      List<NoteRow> list,
      String name, {
      required bool live,
      required bool slots,
    }) => Padding(
      padding: EdgeInsets.symmetric(
        horizontal: desktop ? DelveNotes.deskMargin : DelveNotes.gridMargin,
      ),
      child: NotesMasonry(
        key: Key('notes.grid.$name'),
        columns: desktop ? DelveNotes.deskColumns : DelveNotes.gridColumns,
        gap: desktop ? DelveNotes.deskCardGap : DelveNotes.gridGap,
        spacing: desktop ? DelveNotes.deskCardGap : DelveNotes.gridGap,
        // the cards glide as the grid changes; not while the search
        // narrows it down (N1129, N1138)
        glide: live && !searching,
        // where a dragged card goes (J8b-1b)
        handle: live && !desktop ? _grids[name] : null,
        children: [
          for (final n in list) card(n, slots ? name : '', live: live),
        ],
      ),
    );
    final sectionLeft = desktop
        ? DelveNotes.deskSectionLeft
        : DelveNotes.sectionLeft;
    Widget label(String text, String name) => Padding(
      padding: EdgeInsets.fromLTRB(
        sectionLeft,
        desktop ? DelveTokens.space3 : DelveTokens.space4,
        sectionLeft,
        DelveNotes.sectionBottom,
      ),
      child: Semantics(
        header: true,
        child: Text(
          text,
          key: Key('notes.section.$name'),
          style: context.text.labelMedium!.copyWith(color: d.textMuted),
        ),
      ),
    );
    void addSections(
      List<Widget> to,
      NotesSections s, {
      required bool live,
      required bool slots,
    }) {
      if (s.pinned.isNotEmpty) {
        to
          ..add(label(l.notesPinned, 'pinned'))
          ..add(grid(s.pinned, 'pinned', live: live, slots: slots));
        if (s.others.isNotEmpty) {
          to
            ..add(label(l.notesOthers, 'others'))
            ..add(grid(s.others, 'others', live: live, slots: slots));
        }
      } else if (s.others.isNotEmpty) {
        to
          ..add(const SizedBox(height: DelveTokens.space3))
          ..add(grid(s.others, 'others', live: live, slots: slots));
      }
    }

    // a folder's page: its notes (or its tasks and Done), or what says
    // there are none
    Widget pageView(_PageData p, {required bool live}) {
      final f = p.folder;
      final scope = p.scope;
      final query = live ? words : const <String>[];
      final children = <Widget>[];
      if (notes == null) {
        // still reading the notes: nothing yet (no empty state that flashes)
      } else if (notes.isEmpty && query.isEmpty && f == null) {
        children.add(
          _Empty(
            key: const Key('notes.empty'),
            icon: NoteIcons.note,
            title: l.notesEmptyTitle,
            body: desktop ? l.notesEmptyBodyDesktop : l.notesEmptyBody,
          ),
        );
      } else if (p.taskFolder case final tf?) {
        final list = p.taskList;
        if (list.isEmpty) {
          children.add(
            _Empty(
              key: const Key('notes.emptyFolder'),
              icon: NoteIcons.checklistFolder,
              title: l.notesEmptyFolder(tf.name),
              body: desktop
                  ? l.notesEmptyFolderTasksDesktop
                  : l.notesEmptyFolderTasks,
            ),
          );
        } else {
          addSections(children, list.open, live: live, slots: true);
          if (list.done.isNotEmpty) {
            final open = live && _doneOpen;
            children.add(
              _DoneRow(
                key: live ? _doneRow : null,
                count: list.done.length,
                open: open,
                onTap: () => setState(() => _doneOpen = !_doneOpen),
              ),
            );
            if (open) {
              children.add(grid(list.done, 'done', live: live, slots: true));
            }
          }
        }
      } else if (p.sections.isEmpty && query.isNotEmpty) {
        children.add(
          _Empty(
            key: const Key('notes.noResults'),
            icon: NoteIcons.searchOff,
            title: scope == null
                ? l.notesNoResults
                : l.notesNoResultsIn(scope.name),
            body: scope == null
                ? l.notesNoResultsBody(_query.text.trim())
                : l.notesNoResultsBodyIn(_query.text.trim()),
            action: scope == null
                ? null
                : OutlinedButton(
                    key: const Key('notes.searchAll'),
                    onPressed: () => setState(() => _allFolders = true),
                    child: Text(l.notesSearchAll),
                  ),
          ),
        );
      } else if (p.sections.isEmpty && f != null) {
        children.add(
          _Empty(
            key: const Key('notes.emptyFolder'),
            icon: NoteIcons.notesFolder,
            title: l.notesEmptyFolder(f.name),
            body: desktop
                ? l.notesEmptyFolderNotesDesktop
                : l.notesEmptyFolderNotes,
          ),
        );
      } else {
        addSections(children, p.sections, live: live, slots: false);
      }
      return _PageShell(
        live: live,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: children,
        ),
      );
    }

    // the chosen page; while a swipe is on, its neighbours beside it – and
    // while a tap's run is on, every page from the chip left (J8a)
    final pages = <FolderPage>[
      FolderPage(
        id: 'notes.page.${folder?.id ?? ''}',
        place: 0,
        child: pageView(page, live: true),
      ),
    ];
    if (_swiping && !searching) {
      final last = math.max(1, _runFrom);
      for (var way = math.min(-1, _runFrom); way <= last; way++) {
        if (way == 0) continue;
        final i = index + way;
        if (i < 0 || i >= ids.length) continue;
        final id = ids[i];
        final f = id == null ? null : byId[id];
        pages.add(
          FolderPage(
            id: 'notes.page.${id ?? ''}',
            place: way.toDouble(),
            child: pageView(
              _pageOf(f, notes, byId, words: const [], live: false),
              live: false,
            ),
          ),
        );
      }
    }

    // the search's count and its scope chip (All folders)
    final scopeRow = !searching
        ? null
        : Padding(
            padding: EdgeInsets.fromLTRB(
              sectionLeft,
              DelveTokens.space2,
              desktop ? DelveNotes.deskMargin : DelveNotes.searchMargin,
              0,
            ),
            child: SizedBox(
              height: desktop ? DelveNotes.deskChip : DelveNotes.chipHeight,
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      scope == null
                          ? l.settingsNotesCount(sections.length)
                          : l.notesFoundIn(sections.length, scope.name),
                      key: const Key('notes.searchCount'),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: context.text.labelMedium!.copyWith(
                        color: d.textMuted,
                      ),
                    ),
                  ),
                  // on All there is nothing wider to search
                  if (folder != null)
                    DelveFilterChip(
                      key: const Key('notes.allFolders'),
                      selected: _allFolders,
                      icon: null,
                      label: l.notesAllFolders,
                      semantics: l.notesAllFolders,
                      height: desktop ? DelveNotes.deskChip : null,
                      onTap: () => setState(() => _allFolders = !_allFolders),
                    ),
                ],
              ),
            ),
          );
    final quickRow = taskFolder == null || !_quickAdd
        ? null
        : _Opening(
            // while it grows out of the button: its room opens, the row waits
            flight: _quickOpening,
            waiting: _quickPending,
            child: Padding(
              padding: EdgeInsets.fromLTRB(
                desktop ? DelveNotes.deskMargin : DelveNotes.gridMargin,
                DelveNotes.quickAddTop,
                desktop ? DelveNotes.deskMargin : DelveNotes.gridMargin,
                0,
              ),
              // the desktop: Esc closes it (Back on the phone)
              child: CallbackShortcuts(
                bindings: {
                  const SingleActivator(LogicalKeyboardKey.escape):
                      _closeQuickAdd,
                },
                child: _QuickAdd(
                  key: _quickRow,
                  controller: _quick,
                  focus: _quickFocus,
                  onSubmit: () => unawaited(_addTask(taskFolder.id)),
                ),
              ),
            ),
          );
    final folderPages = FolderPages(
      key: const Key('notes.pages'),
      shift: _shift,
      gap: DelveNotes.swipeGap,
      pages: pages,
    );

    if (desktop) {
      return _desktopPage(
        context,
        l,
        folders: folders,
        folder: folder,
        shown: shown,
        scopeRow: scopeRow,
        list: [?quickRow, folderPages],
      );
    }

    // the list's top: search, chips – J8b-2: over the list while a card is
    // dragged (the same widgets, moved; in the list a gap as high)
    final listTop = Column(
      key: _listTop,
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(
            DelveNotes.searchMargin,
            DelveNotes.searchTop,
            DelveNotes.searchMargin,
            0,
          ),
          child: _SearchField(
            controller: _query,
            focus: _focus,
            onClose: _closeSearch,
          ),
        ),
        const SizedBox(height: DelveNotes.chipsTop),
        _FolderChips(
          key: _chipsBox,
          folders: folders,
          selected: folder?.id,
          onSelect: _select,
          onAdd: () => unawaited(_newFolder()),
          fill: _fillShift,
          scroll: _chipScroll,
          row: _chipRow,
          keyOf: _chipKey,
        ),
      ],
    );
    final children = <Widget>[
      if (_topOver) const SizedBox(height: _topHeight) else listTop,
      ?scopeRow,
      ?quickRow,
      folderPages,
    ];
    final scroller = PrimaryScrollController.maybeOf(context);
    final pageColor = Theme.of(context).scaffoldBackgroundColor;

    final allPinned =
        _selected.isNotEmpty &&
        (notes ?? const <NoteRow>[])
            .where((n) => _selected.contains(n.id))
            .every((n) => n.pinned);
    return PopScope(
      // Back ends Select mode, closes the quick-add row
      canPop: !_selecting && !_quickAdd,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) return;
        if (_selecting) {
          _endSelect();
        } else if (_quickAdd) {
          _closeQuickAdd();
        }
      },
      child: Scaffold(
        appBar: _selecting
            ? _SelectionBar(
                count: _selected.length,
                allPinned: allPinned,
                onClose: _endSelect,
                onPin: () => unawaited(_pinNotes(_chosen())),
                onMove: () => unawaited(_moveNotes(_chosen())),
                onDelete: () => unawaited(_deleteNotes(_chosen())),
                onSelectAll: () => setState(
                  () => _selected.addAll([for (final n in shown) n.id]),
                ),
                onDuplicate: () => unawaited(_duplicateNotes(_chosen())),
              )
            : SubPageBar(
                title: l.notesTitle,
                actions: [
                  PopupMenuButton<_NotesMenu>(
                    key: const Key('notes.menu'),
                    tooltip: MaterialLocalizations.of(context).showMenuTooltip,
                    icon: const SymbolIcon(DelveIcons.moreVert),
                    onSelected: _menu,
                    itemBuilder: (_) => [
                      PopupMenuItem(
                        key: const Key('notes.menu.folders'),
                        value: _NotesMenu.folders,
                        child: Text(l.notesFolders),
                      ),
                      PopupMenuItem(
                        key: const Key('notes.menu.trash'),
                        value: _NotesMenu.trash,
                        child: Text(l.notesTrash),
                      ),
                      PopupMenuItem(
                        key: const Key('notes.menu.select'),
                        value: _NotesMenu.select,
                        child: Text(l.notesSelect),
                      ),
                    ],
                  ),
                ],
              ),
        body: Stack(
          children: [
            Positioned.fill(
              // the list's box: a flying task stays inside it (N1138)
              child: KeyedSubtree(
                key: _listArea,
                // a sideways swipe under the chips: the next or the
                // previous chip (N1139)
                child: RawGestureDetector(
                  gestures: <Type, GestureRecognizerFactory>{
                    FolderSwipeRecognizer:
                        GestureRecognizerFactoryWithHandlers<
                          FolderSwipeRecognizer
                        >(
                          () => FolderSwipeRecognizer(debugOwner: this),
                          (r) => r
                            ..allowAt = _swipeAllowedAt
                            ..onStart = _swipeStart
                            ..onUpdate = _swipeUpdate
                            ..onEnd = _swipeEnd
                            ..onCancel = _swipeCancel,
                        ),
                  },
                  child: DelveRefresh(
                    onRefresh: _pull,
                    items: () =>
                        ref.read(liveNotesProvider).value?.map((n) => n.id) ??
                        const <String>[],
                    child: ListView(
                      key: const Key('notes.list'),
                      physics: const AlwaysScrollableScrollPhysics(),
                      // clear of the new-note button
                      padding: EdgeInsets.only(
                        bottom:
                            DelveNotes.fab +
                            DelveNotes.fabBottom +
                            DelveTokens.space4 +
                            bottom,
                      ),
                      children: children,
                    ),
                  ),
                ),
              ),
            ),
            Positioned(
              right: DelveNotes.fabRight,
              bottom: DelveNotes.fabBottom + bottom,
              // it leaves while the keyboard is up, in Select mode and while
              // the quick-add row is open
              child: _CoveredFade(
                over: over,
                child: IgnorePointer(
                  ignoring: !fabShown,
                  child: AnimatedOpacity(
                    opacity: fabShown ? 1 : 0,
                    duration: DelveTokens.short,
                    curve: DelveTokens.shortCurve,
                    child: AnimatedScale(
                      scale: fabShown ? 1 : 0.6,
                      duration: DelveTokens.short,
                      curve: DelveTokens.shortCurve,
                      child: _NewNoteButton(
                        key: _fab,
                        onPressed: () => _new(folder),
                      ),
                    ),
                  ),
                ),
              ),
            ),
            // J8b-2: while a card is dragged, the list's top stands over the
            // list (from where the list has it; on the page's colour, a
            // short fade under it over the cards)
            if (_topOver)
              AnimatedBuilder(
                animation: Listenable.merge([_topPin, ?scroller]),
                builder: (context, child) {
                  final k = (_topAway() / _topFade).clamp(0.0, 1.0);
                  return Positioned(
                    left: 0,
                    right: 0,
                    top: _topOffset(),
                    child: IgnorePointer(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          ColoredBox(
                            color: pageColor,
                            child: Padding(
                              padding: EdgeInsets.only(
                                bottom: DelveTokens.space2 * k,
                              ),
                              child: child,
                            ),
                          ),
                          Opacity(
                            opacity: k,
                            child: DecoratedBox(
                              decoration: BoxDecoration(
                                gradient: LinearGradient(
                                  begin: Alignment.topCenter,
                                  end: Alignment.bottomCenter,
                                  colors: [
                                    pageColor,
                                    pageColor.withValues(alpha: 0),
                                  ],
                                ),
                              ),
                              child: const SizedBox(height: _topFade),
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                },
                child: listTop,
              ),
            // N1170: while a card is dragged, an empty grid's zone over the
            // top of the list – the search field's box (fix4: clear of the
            // chips)
            if (_carry != null)
              Positioned(
                left: DelveNotes.searchMargin,
                right: DelveNotes.searchMargin,
                top: DelveNotes.searchTop,
                child: NoteDropZone(
                  shown: _zoneGrid != null,
                  pin: _zonePin,
                  zone: _zone,
                ),
              ),
            // J8b-1b: the dragged card over the page
            if (_carry case final drag?)
              if (notes?.where((n) => n.id == drag.id).firstOrNull
                  case final n?)
                NoteDragLayer(
                  drag: drag,
                  landing: _landing,
                  shrink: _shrink,
                  origin: () => globalRectOf(_listArea)?.topLeft ?? Offset.zero,
                  child: card(n, '', live: false),
                ),
            // J8b-2: the chip the card would go into – lifted, its label
            // (it settles back after the drop)
            if (_liftChip case final id?)
              if (byId[id] case final f?)
                AnimatedBuilder(
                  animation: Listenable.merge([
                    _chipLift,
                    _chipScroll,
                    _topPin,
                  ]),
                  builder: (context, _) {
                    final lift = _chipLift.value;
                    final chip = globalRectOf(_chipKey(id));
                    final origin = globalRectOf(_listArea)?.topLeft;
                    if (lift <= 0.001 || chip == null || origin == null) {
                      return const Positioned(
                        left: 0,
                        top: 0,
                        child: SizedBox.shrink(),
                      );
                    }
                    return NoteChipTarget(
                      rect: chip.shift(-origin),
                      lift: lift,
                      name: f.name,
                      icon: NoteKind.of(f.kind) == NoteKind.checklist
                          ? NoteIcons.checklistFolder
                          : null,
                    );
                  },
                ),
          ],
        ),
      ),
    );
  }
}

/// Select mode's bar over the title row (38-10): × · “3 selected” (Jost 500,
/// 20 / 26, tabular) · Pin · Move · Delete · ⋮ (Select all, Duplicate).
///
/// J7b: on the desktop ([desktop]) the list pane's 48 px header in its
/// place – the same buttons, the desktop's sizes.
class _SelectionBar extends StatelessWidget implements PreferredSizeWidget {
  const _SelectionBar({
    required this.count,
    required this.allPinned,
    required this.onClose,
    required this.onPin,
    required this.onMove,
    required this.onDelete,
    required this.onSelectAll,
    required this.onDuplicate,
    this.desktop = false,
  });

  final int count;
  final bool allPinned;
  final VoidCallback onClose;
  final VoidCallback onPin;
  final VoidCallback onMove;
  final VoidCallback onDelete;
  final VoidCallback onSelectAll;
  final VoidCallback onDuplicate;
  final bool desktop;

  @override
  Size get preferredSize =>
      Size.fromHeight(desktop ? DelveDesktop.paneHeader : DelveTokens.topBar);

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final cs = context.colors;
    final some = count > 0;
    if (desktop) return _desktop(context, l);
    return AppBar(
      key: const Key('notes.selectBar'),
      backgroundColor: cs.surface,
      notificationPredicate: (_) => false,
      leading: IconButton(
        key: const Key('notes.select.close'),
        tooltip: MaterialLocalizations.of(context).closeButtonTooltip,
        icon: const SymbolIcon(DelveIcons.close),
        onPressed: onClose,
      ),
      titleSpacing: 0,
      title: Text(
        l.notesSelected(count),
        key: const Key('notes.select.count'),
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: context.text.titleLarge!.copyWith(
          fontFeatures: const [FontFeature.tabularFigures()],
        ),
      ),
      actions: [
        IconButton(
          key: const Key('notes.select.pin'),
          tooltip: allPinned ? l.notesUnpin : l.notesPin,
          icon: SymbolIcon(NoteIcons.pin, filled: allPinned),
          onPressed: some ? onPin : null,
        ),
        IconButton(
          key: const Key('notes.select.move'),
          tooltip: l.notesMove,
          icon: const SymbolIcon(NoteIcons.move),
          onPressed: some ? onMove : null,
        ),
        IconButton(
          key: const Key('notes.select.delete'),
          tooltip: l.notesDelete,
          icon: const SymbolIcon(NoteIcons.delete),
          onPressed: some ? onDelete : null,
        ),
        PopupMenuButton<String>(
          key: const Key('notes.select.more'),
          tooltip: MaterialLocalizations.of(context).showMenuTooltip,
          icon: const SymbolIcon(DelveIcons.moreVert),
          onSelected: (v) => v == 'all' ? onSelectAll() : onDuplicate(),
          itemBuilder: (_) => [
            PopupMenuItem(
              key: const Key('notes.select.all'),
              value: 'all',
              child: Text(l.notesSelectAll),
            ),
            PopupMenuItem(
              key: const Key('notes.select.duplicate'),
              value: 'duplicate',
              enabled: some,
              child: Text(l.notesDuplicate),
            ),
          ],
        ),
      ],
      actionsPadding: const EdgeInsets.only(right: DelveTokens.space1),
    );
  }

  Widget _desktop(BuildContext context, AppLocalizations l) {
    final some = count > 0;
    SymbolIcon icon(IconData i, {bool filled = false, Color? color}) =>
        SymbolIcon(
          i,
          size: DelveDesktop.iconButtonIcon,
          filled: filled,
          color: color,
        );
    return SizedBox(
      key: const Key('notes.selectBar'),
      height: DelveDesktop.paneHeader,
      child: Padding(
        padding: const EdgeInsets.only(left: 8, right: 10),
        child: Row(
          children: [
            IconButton(
              key: const Key('notes.select.close'),
              tooltip: MaterialLocalizations.of(context).closeButtonTooltip,
              icon: icon(DelveIcons.close),
              onPressed: onClose,
            ),
            const SizedBox(width: 6),
            Expanded(
              child: Text(
                l.notesSelected(count),
                key: const Key('notes.select.count'),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: DelveDesktopText.paneTitle.copyWith(
                  color: context.colors.onSurface,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ),
            IconButton(
              key: const Key('notes.select.pin'),
              tooltip: allPinned ? l.notesUnpin : l.notesPin,
              icon: icon(NoteIcons.pin, filled: allPinned),
              onPressed: some ? onPin : null,
            ),
            IconButton(
              key: const Key('notes.select.move'),
              tooltip: l.notesMove,
              icon: icon(NoteIcons.move),
              onPressed: some ? onMove : null,
            ),
            IconButton(
              key: const Key('notes.select.delete'),
              tooltip: l.notesDelete,
              icon: icon(NoteIcons.delete, color: context.delve.alertFg),
              onPressed: some ? onDelete : null,
            ),
            PopupMenuButton<String>(
              key: const Key('notes.select.more'),
              tooltip: MaterialLocalizations.of(context).showMenuTooltip,
              icon: icon(DelveIcons.more),
              onSelected: (v) => v == 'all' ? onSelectAll() : onDuplicate(),
              itemBuilder: (_) => [
                PopupMenuItem(
                  key: const Key('notes.select.all'),
                  value: 'all',
                  child: Text(l.notesSelectAll),
                ),
                PopupMenuItem(
                  key: const Key('notes.select.duplicate'),
                  value: 'duplicate',
                  enabled: some,
                  child: Text(l.notesDuplicate),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// A task's card in a Checklist folder's view; [hidden] while it flies –
/// its place kept, nothing to see or touch (N1138).
class _TaskSlot extends StatelessWidget {
  const _TaskSlot({super.key, required this.hidden, required this.child});

  final bool hidden;
  final Widget child;

  @override
  Widget build(BuildContext context) => IgnorePointer(
    ignoring: hidden,
    child: Opacity(opacity: hidden ? 0 : 1, child: child),
  );
}

/// A part of the page that opens as [flight] goes: its height grows with
/// the way, its content shows when it has landed (null: there).
/// [waiting]: it is about to (closed, not shown). The same widgets either
/// way – what is inside keeps its state.
class _Opening extends StatelessWidget {
  const _Opening({
    required this.flight,
    required this.waiting,
    required this.child,
  });

  final NoteFlight? flight;
  final bool waiting;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final f = flight;
    final way = f?.progress ?? kAlwaysCompleteAnimation;
    return AnimatedBuilder(
      animation: way,
      builder: (context, child) {
        final open = f == null && !waiting;
        return ClipRect(
          child: Align(
            alignment: Alignment.topCenter,
            heightFactor: open ? 1 : (waiting ? 0 : way.value.clamp(0.0, 1.0)),
            child: Opacity(opacity: open ? 1 : 0, child: child),
          ),
        );
      },
      child: child,
    );
  }
}

/// The quick-add row on its way out of the new-note button: the ink disc
/// (radius 30) turns into the row's outline (radius 12, 1 dp `signal`, no
/// fill) – the ink gone by 40 % of the way.
class _QuickAddGrowing extends StatelessWidget {
  const _QuickAddGrowing({required this.t});

  final double t;

  @override
  Widget build(BuildContext context) {
    final cs = context.colors;
    final d = context.delve;
    final w = t.clamp(0.0, 1.0);
    final ink = (1 - w / 0.4).clamp(0.0, 1.0);
    return DecoratedBox(
      decoration: BoxDecoration(
        color: cs.primary.withValues(alpha: ink),
        borderRadius: BorderRadius.circular(
          DelveNotes.fab / 2 + (DelveNotes.cardRadius - DelveNotes.fab / 2) * w,
        ),
        border: Border.all(
          color: d.signal.withValues(alpha: w),
          width: DelveTokens.hairline,
        ),
      ),
    );
  }
}

/// A task card that drops in (a task just added from the quick-add row):
/// from 16 dp above, faded, onto its place; any other card is simply there.
class _DropIn extends StatelessWidget {
  const _DropIn({required this.fresh, required this.child});

  final bool fresh;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final reduced = MediaQuery.disableAnimationsOf(context);
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: fresh && !reduced ? 0.0 : 1.0, end: 1.0),
      duration: const Duration(milliseconds: 220),
      curve: DelveTokens.shortCurve,
      builder: (context, t, child) => Opacity(
        opacity: t,
        child: Transform.translate(
          offset: Offset(0, -16 * (1 - t)),
          child: child,
        ),
      ),
      child: child,
    );
  }
}

/// Notes on their way to the Trash (N1144): [ids]' cards slide out as [run]
/// goes; then the notes go.
class _Leave {
  _Leave(this.ids, this.run);

  final Set<String> ids;
  final AnimationController run;

  /// The rows' slide (DS 23: 0 – 45 % of 450 ms, `easeInCubic`); their
  /// room closing (40 – 100 %) is the grid's glide here.
  static const Duration length = Duration(milliseconds: 200);
  static const Curve curve = Curves.easeInCubic;
}

/// A card on its way to the Trash (N1144): it slides out to the left by
/// its width and fades as [run] goes, untouchable meanwhile; null [run]: as
/// it is (the same widgets either way – nothing of the card is rebuilt).
class _Leaving extends StatelessWidget {
  const _Leaving({required this.run, required this.child});

  final Animation<double>? run;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final run = this.run;
    return AnimatedBuilder(
      animation: run ?? kAlwaysDismissedAnimation,
      builder: (context, child) {
        final out = run == null ? 0.0 : _Leave.curve.transform(run.value);
        return IgnorePointer(
          ignoring: run != null,
          child: FractionalTranslation(
            translation: Offset(-out, 0),
            child: Opacity(opacity: 1 - out, child: child),
          ),
        );
      },
      child: child,
    );
  }
}

/// “Done · 3” under the open tasks (44 dp): `chevron_right` (closed) or
/// `expand_more` (open) 20 + the count (labelLarge 13 / 18, `text-muted`).
class _DoneRow extends StatelessWidget {
  const _DoneRow({
    super.key,
    required this.count,
    required this.open,
    required this.onTap,
  });

  final int count;
  final bool open;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final d = context.delve;
    return Padding(
      padding: const EdgeInsets.only(top: DelveTokens.space2),
      child: Semantics(
        button: true,
        expanded: open,
        child: InkWell(
          key: const Key('notes.done'),
          onTap: onTap,
          child: SizedBox(
            height: DelveNotes.doneRow,
            child: Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: DelveTokens.space4,
              ),
              child: Row(
                children: [
                  SymbolIcon(
                    open ? NoteIcons.expand : DelveIcons.chevronRight,
                    size: DelveTokens.iconMd,
                    color: d.textMuted,
                  ),
                  const SizedBox(width: DelveTokens.space2),
                  RollingLine(
                    l.notesDone(count),
                    textKey: const Key('notes.doneCount'),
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
      ),
    );
  }
}

/// The quick-add row of a Checklist folder: 52 high, radius 12, 1 dp
/// `signal`, no fill – a 26 dp ring in `textDisabled`, the field, and
/// `keyboard_return`. Enter adds the task and keeps it open; an empty Enter
/// or Back closes it.
class _QuickAdd extends StatelessWidget {
  const _QuickAdd({
    super.key,
    required this.controller,
    required this.focus,
    required this.onSubmit,
  });

  final TextEditingController controller;
  final FocusNode focus;
  final VoidCallback onSubmit;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final cs = context.colors;
    final d = context.delve;
    final style = context.text.bodyLarge!.copyWith(color: cs.onSurface);
    return Container(
      key: const Key('notes.quickAdd'),
      height: DelveNotes.quickAddHeight,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(DelveNotes.cardRadius),
        border: Border.all(color: d.signal, width: DelveTokens.hairline),
      ),
      padding: const EdgeInsets.symmetric(horizontal: 13),
      child: Row(
        children: [
          Container(
            width: DelveNotes.quickAddRing,
            height: DelveNotes.quickAddRing,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(
                color: d.textDisabled,
                width: DelveNotes.taskCheckStroke,
              ),
            ),
          ),
          const SizedBox(width: DelveNotes.taskGap),
          Expanded(
            child: TextField(
              key: const Key('notes.quickAddField'),
              controller: controller,
              focusNode: focus,
              autofocus: true,
              maxLength: kNoteTitleMax,
              textCapitalization: TextCapitalization.sentences,
              textInputAction: TextInputAction.done,
              style: style,
              decoration: InputDecoration(
                hintText: l.notesQuickAddHint,
                hintStyle: style.copyWith(color: d.textMuted),
                border: InputBorder.none,
                enabledBorder: InputBorder.none,
                focusedBorder: InputBorder.none,
                filled: false,
                isDense: true,
                contentPadding: EdgeInsets.zero,
                counterText: '',
              ),
              // the keyboard stays: the next task comes right after
              onEditingComplete: () {},
              onSubmitted: (_) => onSubmit(),
            ),
          ),
          SymbolIcon(
            NoteIcons.enter,
            size: DelveTokens.iconMd,
            color: d.textMuted,
          ),
        ],
      ),
    );
  }
}

/// The search (Delve's, not the screenshot's): 48 high, `surface-1`,
/// radius 12, `search` 20 + “Search notes”; focused, a 1 dp `signal`
/// border and `close` at its end (it clears the search and lets go).
class _SearchField extends StatelessWidget {
  const _SearchField({
    required this.controller,
    required this.focus,
    required this.onClose,
  });

  final TextEditingController controller;
  final FocusNode focus;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final cs = context.colors;
    final d = context.delve;
    final open = focus.hasFocus || controller.text.isNotEmpty;
    final style = context.text.bodyLarge!.copyWith(color: cs.onSurface);
    // I1c (iOS): a touch on close keeps it the field's
    return TextFieldTapRegion(
      child: Container(
        key: const Key('notes.searchBox'),
        height: DelveNotes.searchHeight,
        decoration: BoxDecoration(
          color: cs.surfaceContainerLow,
          borderRadius: BorderRadius.circular(DelveNotes.searchRadius),
          border: Border.all(
            color: focus.hasFocus ? d.signal : Colors.transparent,
            width: DelveTokens.hairline,
          ),
        ),
        child: Row(
          children: [
            const SizedBox(width: 14),
            SymbolIcon(
              DelveIcons.search,
              size: DelveNotes.searchIcon,
              color: d.textMuted,
            ),
            const SizedBox(width: DelveTokens.space3),
            Expanded(
              child: TextField(
                key: const Key('notes.search'),
                controller: controller,
                focusNode: focus,
                textInputAction: TextInputAction.search,
                style: style,
                decoration: InputDecoration(
                  hintText: l.notesSearchHint,
                  hintStyle: style.copyWith(color: d.textMuted),
                  border: InputBorder.none,
                  enabledBorder: InputBorder.none,
                  focusedBorder: InputBorder.none,
                  filled: false,
                  isDense: true,
                  contentPadding: EdgeInsets.zero,
                ),
              ),
            ),
            if (open)
              IconButton(
                key: const Key('notes.searchClose'),
                tooltip: l.notesSearchClose,
                onPressed: onClose,
                icon: const SymbolIcon(
                  DelveIcons.close,
                  size: DelveTokens.iconMd,
                ),
              )
            else
              const SizedBox(width: DelveTokens.space3),
          ],
        ),
      ),
    );
  }
}

/// The folder chips: one row that scrolls – All · the folders in their
/// order · `+` (New folder). The selected one is `accent-container`, no
/// check; a Checklist folder's chip has the `checklist` glyph.
///
/// J5b-3 (N1140): the selection is one fill behind the chips that swims
/// from chip to chip – it stands [fill] chips from the selected one (0 at
/// rest), its place and width between the two chips it is on; each chip's
/// outline fades and its colours turn as the fill comes onto it (as the
/// bottom bar's capsule, `a = clamp(1.5 − 2·|c − i|, 0, 1)`).
class _FolderChips extends StatelessWidget {
  const _FolderChips({
    super.key,
    required this.folders,
    required this.selected,
    required this.onSelect,
    required this.onAdd,
    required this.fill,
    required this.scroll,
    required this.row,
    required this.keyOf,
  });

  final List<NoteFolderRow> folders;
  final String? selected;
  final ValueChanged<String?> onSelect;
  final VoidCallback onAdd;
  final Animation<double> fill;
  final ScrollController scroll;

  /// The row of chips: the fill's frame.
  final GlobalKey row;

  /// Each chip's box (null: All), where the fill reads its place.
  final GlobalKey Function(String? id) keyOf;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final cs = context.colors;
    final ids = <String?>[null, for (final f in folders) f.id];
    final index = math.max(0, ids.indexOf(selected));
    final boxes = [for (final id in ids) keyOf(id)];
    return SizedBox(
      height: DelveNotes.chipHeight,
      child: SingleChildScrollView(
        key: const Key('notes.chips'),
        controller: scroll,
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(
          horizontal: DelveNotes.searchMargin,
        ),
        child: AnimatedBuilder(
          animation: fill,
          builder: (context, _) {
            final at = index + fill.value;
            double on(int i) => (1.5 - 2 * (at - i).abs()).clamp(0.0, 1.0);
            return CustomPaint(
              key: const Key('notes.chipFill'),
              painter: _ChipFill(
                at: at,
                boxes: boxes,
                row: row,
                color: cs.primaryContainer,
              ),
              child: Row(
                key: row,
                children: [
                  KeyedSubtree(
                    key: boxes[0],
                    child: DelveFilterChip(
                      key: const Key('notes.chip.all'),
                      selected: selected == null,
                      emphasis: on(0),
                      icon: null,
                      label: l.notesAll,
                      semantics: l.notesAllLabel,
                      onTap: () => onSelect(null),
                    ),
                  ),
                  for (final (i, f) in folders.indexed) ...[
                    const SizedBox(width: DelveNotes.chipGap),
                    KeyedSubtree(
                      key: boxes[i + 1],
                      child: DelveFilterChip(
                        key: Key('notes.chip.${f.id}'),
                        selected: selected == f.id,
                        emphasis: on(i + 1),
                        icon: NoteKind.of(f.kind) == NoteKind.checklist
                            ? NoteIcons.checklistFolder
                            : null,
                        label: f.name,
                        semantics: l.notesChipLabel(f.name),
                        onTap: () => onSelect(f.id),
                      ),
                    ),
                  ],
                  const SizedBox(width: DelveNotes.chipGap),
                  _AddChip(onTap: onAdd),
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}

/// The desktop's search (J7a, Components → Notes → Desktop): 36 high on
/// `surface-2`, radius 8 – `search` 16, “Search notes” and the key at its
/// end (Ctrl+F gives it the focus); focused, a 1 dp `signal` border; with
/// text, `close` instead of the key. Esc clears it and lets go.
class _DeskSearch extends StatelessWidget {
  const _DeskSearch({
    required this.controller,
    required this.focus,
    required this.onClose,
  });

  final TextEditingController controller;
  final FocusNode focus;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final cs = context.colors;
    final d = context.delve;
    final style = context.text.bodyMedium!.copyWith(color: cs.onSurface);
    return CallbackShortcuts(
      bindings: {const SingleActivator(LogicalKeyboardKey.escape): onClose},
      child: Container(
        key: const Key('notes.searchBox'),
        height: DelveNotes.deskSearch,
        decoration: BoxDecoration(
          color: cs.surfaceContainer,
          borderRadius: BorderRadius.circular(DelveDesktop.buttonRadius),
          border: Border.all(
            color: focus.hasFocus ? d.signal : Colors.transparent,
            width: DelveTokens.hairline,
          ),
        ),
        child: Row(
          children: [
            const SizedBox(width: 10),
            SymbolIcon(
              DelveIcons.search,
              size: DelveNotes.deskSearchIcon,
              color: d.textMuted,
            ),
            const SizedBox(width: DelveTokens.space2),
            Expanded(
              child: TextField(
                key: const Key('notes.search'),
                controller: controller,
                focusNode: focus,
                textInputAction: TextInputAction.search,
                style: style,
                decoration: InputDecoration(
                  hintText: l.notesSearchHint,
                  hintStyle: style.copyWith(color: d.textMuted),
                  border: InputBorder.none,
                  enabledBorder: InputBorder.none,
                  focusedBorder: InputBorder.none,
                  filled: false,
                  isDense: true,
                  contentPadding: EdgeInsets.zero,
                ),
              ),
            ),
            if (controller.text.isNotEmpty)
              IconButton(
                key: const Key('notes.searchClose'),
                tooltip: l.notesSearchClose,
                onPressed: onClose,
                icon: const SymbolIcon(DelveIcons.close, size: 16),
              )
            else
              Padding(
                padding: const EdgeInsets.only(right: 10),
                child: Text(
                  DesktopKeys.find,
                  key: const Key('notes.searchKey'),
                  style: DelveText.monoSmall.copyWith(color: d.textMuted),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// The desktop's folder chips (J7a): 28 high, wrapping – All · the folders
/// in their order · `+` (New folder); the chosen one `accent-container`, a
/// Checklist folder's with its glyph. No swimming fill: the Workbench's
/// chips change at once.
class _DeskChips extends StatelessWidget {
  const _DeskChips({
    required this.folders,
    required this.selected,
    required this.onSelect,
    required this.onAdd,
  });

  final List<NoteFolderRow> folders;
  final String? selected;
  final ValueChanged<String?> onSelect;
  final VoidCallback onAdd;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    return Wrap(
      key: const Key('notes.chips'),
      spacing: DelveNotes.deskChipGap,
      runSpacing: DelveNotes.deskChipGap,
      children: [
        DelveFilterChip(
          key: const Key('notes.chip.all'),
          selected: selected == null,
          icon: null,
          label: l.notesAll,
          semantics: l.notesAllLabel,
          height: DelveNotes.deskChip,
          onTap: () => onSelect(null),
        ),
        for (final f in folders)
          DelveFilterChip(
            key: Key('notes.chip.${f.id}'),
            selected: selected == f.id,
            icon: NoteKind.of(f.kind) == NoteKind.checklist
                ? NoteIcons.checklistFolder
                : null,
            label: f.name,
            semantics: l.notesChipLabel(f.name),
            height: DelveNotes.deskChip,
            onTap: () => onSelect(f.id),
          ),
        _AddChip(onTap: onAdd, height: DelveNotes.deskChip),
      ],
    );
  }
}

/// The chips' one fill (N1140): `accent-container`, radius 8, at [at] –
/// in chips from the first, between the two it is on (place and width);
/// past the ends it slides on by the end chip's pitch (the rubber band, a
/// bouncy overshoot).
class _ChipFill extends CustomPainter {
  _ChipFill({
    required this.at,
    required this.boxes,
    required this.row,
    required this.color,
  });

  final double at;
  final List<GlobalKey> boxes;
  final GlobalKey row;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final frame = row.currentContext?.findRenderObject();
    if (frame is! RenderBox || !frame.hasSize || boxes.isEmpty) return;
    Rect? rectOf(int i) {
      final box = boxes[i].currentContext?.findRenderObject();
      if (box is! RenderBox || !box.attached || !box.hasSize) return null;
      return box.localToGlobal(Offset.zero, ancestor: frame) & box.size;
    }

    final last = boxes.length - 1;
    Rect? place() {
      if (at <= 0 || at >= last) {
        final end = at <= 0 ? 0 : last;
        final r = rectOf(end);
        if (r == null) return null;
        return r.shift(Offset((at - end) * (r.width + DelveNotes.chipGap), 0));
      }
      final lo = at.floor();
      final a = rectOf(lo);
      final b = rectOf(lo + 1);
      return a == null || b == null ? null : Rect.lerp(a, b, at - lo);
    }

    final rect = place();
    if (rect == null) return;
    canvas.drawRRect(
      RRect.fromRectAndRadius(rect, const Radius.circular(DelveTokens.rsm)),
      Paint()..color = color,
    );
  }

  @override
  bool shouldRepaint(_ChipFill old) =>
      old.at != at ||
      old.color != color ||
      old.row != row ||
      old.boxes.length != boxes.length ||
      !Iterable<int>.generate(
        boxes.length,
      ).every((i) => identical(old.boxes[i], boxes[i]));
}

/// J8a: a chip's tap runs the pages from [from] (pages from the chosen
/// one) to it on the snappy spring in the time one page takes – the spring
/// runs from 1 to 0 as for one page and the pages go [from] times as far,
/// every page between passing on the way. Past the chosen page they go no
/// farther than one page's run would ([over], softly bound), so a far run
/// lands as a near one does.
class _PagesRun extends Simulation {
  _PagesRun(this.from, double velocity)
    : _spring = SpringSimulation(DelveMotion.snappy, 1, 0, velocity / from);

  final double from;
  final SpringSimulation _spring;

  /// How far past the chosen page the pages may go (pages); one page's run
  /// on the snappy spring goes ~1.5 % over.
  static const double over = 0.03;

  static double _tanh(double x) {
    final e = math.exp(2 * x.clamp(-20.0, 20.0));
    return (e - 1) / (e + 1);
  }

  double _at(double time) {
    final at = _spring.x(time) * from;
    // short of the chosen page as the spring goes; past it, bound
    return at * from >= 0 ? at : over * _tanh(at / over);
  }

  double _speed(double time) {
    final at = _spring.x(time) * from;
    final v = _spring.dx(time) * from;
    if (at * from >= 0) return v;
    final th = _tanh(at / over);
    return v * (1 - th * th);
  }

  bool _rest(double time) =>
      _at(time).abs() < tolerance.distance &&
      _speed(time).abs() < tolerance.velocity;

  @override
  double x(double time) => _rest(time) ? 0 : _at(time);

  @override
  double dx(double time) => _rest(time) ? 0 : _speed(time);

  @override
  bool isDone(double time) => _rest(time);
}

/// What a folder's page shows ([_NotesScreenState._pageOf]).
@immutable
class _PageData {
  const _PageData({
    required this.folder,
    required this.scope,
    required this.taskFolder,
    required this.sections,
    required this.taskList,
  });

  /// The chip's folder; null: All.
  final NoteFolderRow? folder;

  /// Where the search looks (null: every folder).
  final NoteFolderRow? scope;

  /// A Checklist folder's own view (not while searching).
  final NoteFolderRow? taskFolder;
  final NotesSections sections;
  final TaskSections taskList;

  bool get tasks => taskFolder != null;

  /// The grids a card can be dragged in (J8b-1b): Pinned and Others – a
  /// Checklist folder's open tasks.
  NotesSections get open => tasks ? taskList.open : sections;

  /// The same page, [s] for its [open] grids.
  _PageData withOpen(NotesSections s) => _PageData(
    folder: folder,
    scope: scope,
    taskFolder: taskFolder,
    sections: tasks ? sections : s,
    taskList: tasks ? TaskSections(open: s, done: taskList.done) : taskList,
  );
}

/// A folder's page in [FolderPages]: the chosen one ([live]) as it is; a
/// neighbour drawn while a swipe moves – out of reach of a touch and of a
/// screen reader. The same widgets either way, so a neighbour that becomes
/// the chosen page keeps its cards.
class _PageShell extends StatelessWidget {
  const _PageShell({required this.live, required this.child});

  final bool live;
  final Widget child;

  @override
  Widget build(BuildContext context) => IgnorePointer(
    ignoring: !live,
    child: ExcludeSemantics(excluding: !live, child: child),
  );
}

/// The chip row's `+`: straight to New folder ([height]: the desktop's 28).
class _AddChip extends StatelessWidget {
  const _AddChip({required this.onTap, this.height = DelveNotes.chipHeight});

  final VoidCallback onTap;
  final double height;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final cs = context.colors;
    return Semantics(
      button: true,
      label: l.notesNewFolder,
      excludeSemantics: true,
      child: Material(
        color: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(DelveTokens.rsm),
          side: BorderSide(color: cs.outlineVariant),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          key: const Key('notes.chip.add'),
          onTap: onTap,
          child: SizedBox(
            width: height + DelveTokens.space2,
            height: height,
            child: Center(
              child: SymbolIcon(
                DelveIcons.add,
                size: 18,
                color: cs.onSurfaceVariant,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The new-note button: the ink FAB (60, round), the [ContainerSource] a
/// new note grows out of – the window the page's colour at once (as New
/// watch's, 2335).
class _NewNoteButton extends StatelessWidget {
  const _NewNoteButton({super.key, required this.onPressed});

  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final cs = context.colors;
    return Tooltip(
      message: l.notesNew,
      child: Semantics(
        button: true,
        label: l.notesNew,
        excludeSemantics: true,
        child: ContainerSource(
          id: notesNewSource,
          radius: DelveNotes.fab / 2,
          color: cs.surface,
          child: Material(
            color: cs.primary,
            shape: const CircleBorder(),
            elevation: DelveTokens.materialElevation1,
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              key: const Key('notes.new'),
              onTap: () {
                // #111 (N1147): the round ink buttons click
                context.haptic(HapticRecipe.press);
                onPressed();
              },
              child: SizedBox.square(
                dimension: DelveNotes.fab,
                child: Center(
                  child: SymbolIcon(DelveIcons.add, color: cs.onPrimary),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// [child] gone by 30 % of the way of a page opening over this one ([over],
/// the route's secondary animation), back over the last 30 % as it leaves
/// (DS 38 (a): the new-note button as a note opens out of its card).
class _CoveredFade extends StatelessWidget {
  const _CoveredFade({required this.over, required this.child});

  final Animation<double>? over;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final a = over;
    if (a == null) return child;
    return AnimatedBuilder(
      animation: a,
      builder: (context, child) =>
          Opacity(opacity: 1 - (a.value / 0.3).clamp(0.0, 1.0), child: child),
      child: child,
    );
  }
}

/// An empty state: the glyph (48, `textDisabled`), a title (Jost 500,
/// 18 / 24), a line, and an action under it.
class _Empty extends StatelessWidget {
  const _Empty({
    super.key,
    required this.icon,
    required this.title,
    required this.body,
    this.action,
  });

  final IconData icon;
  final String title;
  final String body;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    final cs = context.colors;
    final d = context.delve;
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        DelveTokens.space8,
        DelveTokens.space8 + DelveTokens.space4,
        DelveTokens.space8,
        0,
      ),
      child: Column(
        children: [
          SymbolIcon(icon, size: 48, color: d.textDisabled),
          const SizedBox(height: DelveTokens.space4),
          Text(
            title,
            textAlign: TextAlign.center,
            style: context.text.titleLarge!.copyWith(
              fontSize: 18,
              height: 24 / 18,
            ),
          ),
          const SizedBox(height: DelveTokens.space2),
          Text(
            body,
            textAlign: TextAlign.center,
            style: context.text.bodyMedium!.copyWith(
              color: cs.onSurfaceVariant,
            ),
          ),
          if (action case final a?) ...[
            const SizedBox(height: DelveTokens.space4),
            a,
          ],
        ],
      ),
    );
  }
}
