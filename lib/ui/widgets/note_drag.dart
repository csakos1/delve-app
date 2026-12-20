import 'dart:math' as math;
import 'dart:ui' show lerpDouble;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/physics.dart';

import '../../l10n/app_localizations.dart';
import '../../notes/note_text.dart';
import '../../notes/notes_database.dart';
import '../../theme/delve_notes.dart';
import '../../theme/delve_theme.dart';
import '../chat/message_press.dart' show MessagePress;
import '../general/general_widgets.dart' show DelveFilterChip;
import 'note_card.dart' show NoteIcons;
import 'page_scaffolds.dart' show SymbolIcon;

/// J8b-1b: the order a drag on the Notes page shows – the ids of the page's
/// two grids (Pinned, Others; a Checklist folder's open tasks), the dragged
/// card where it stands now. Kept after the drop until the notes stand so.
class NoteHandOrder {
  NoteHandOrder({
    required this.folder,
    required List<String> pinned,
    required List<String> others,
  }) : pinned = [...pinned],
       others = [...others];

  /// The grids' names (the `notes.grid.<name>` keys).
  static const String pinnedGrid = 'pinned';
  static const String othersGrid = 'others';

  /// The chip's folder the order is for (null: All).
  final String? folder;
  final List<String> pinned;
  final List<String> others;

  List<String> of(String grid) => grid == pinnedGrid ? pinned : others;

  String gridOf(String id) => pinned.contains(id) ? pinnedGrid : othersGrid;

  /// [id] onto [over] in [grid] (over null: the empty grid's zone, N1170): in
  /// its own grid it takes [over]'s place, from the other grid it goes in
  /// before it. Returns whether anything moved.
  bool move(String id, String grid, String? over) {
    final list = of(gridOf(id));
    final into = of(grid);
    if (over == null) {
      if (into.isNotEmpty) return false;
      list.remove(id);
      into.add(id);
      return true;
    }
    if (over == id || !into.contains(over)) return false;
    if (identical(list, into)) {
      final to = into.indexOf(over);
      list
        ..remove(id)
        ..insert(to, id);
    } else {
      list.remove(id);
      into.insert(into.indexOf(over), id);
    }
    return true;
  }

  /// Where [id] stands: the cards on either side in its grid (null: none),
  /// and whether that grid is the pinned one.
  ({String? after, String? before, bool pinned}) placeOf(String id) {
    final grid = gridOf(id);
    final list = of(grid);
    final i = list.indexOf(id);
    return (
      after: i > 0 ? list[i - 1] : null,
      before: i >= 0 && i + 1 < list.length ? list[i + 1] : null,
      pinned: grid == pinnedGrid,
    );
  }

  /// [s] in this order: its notes by the ids here (the dragged one in the
  /// grid it stands in now), a note the order does not know where [s] has
  /// it, after them.
  NotesSections arrange(NotesSections s) {
    final rows = {
      for (final n in [...s.pinned, ...s.others]) n.id: n,
    };
    final seen = <String>{};
    List<NoteRow> pick(List<String> ids) {
      final picked = <NoteRow>[];
      for (final id in ids) {
        final n = rows[id];
        if (n != null && seen.add(id)) picked.add(n);
      }
      return picked;
    }

    final p = pick(pinned);
    final o = pick(others);
    return NotesSections(
      pinned: [
        ...p,
        for (final n in s.pinned)
          if (!seen.contains(n.id)) n,
      ],
      others: [
        ...o,
        for (final n in s.others)
          if (!seen.contains(n.id)) n,
      ],
    );
  }

  /// J8b-2-fix2: [id] in its own [grid] right after [after] (null: first; a
  /// card the order does not know: last).
  void putAfter(String id, String grid, String? after) {
    final list = of(grid)..remove(id);
    final i = after == null ? 0 : list.indexOf(after) + 1;
    list.insert(after != null && i == 0 ? list.length : i, id);
  }

  /// The same order as [o].
  bool sameAs(NoteHandOrder o) =>
      listEquals(pinned, o.pinned) && listEquals(others, o.others);

  /// [s] stands in this order already (the notes caught up with a drop).
  bool standsIn(NotesSections s) {
    final a = arrange(s);
    return listEquals(_ids(a.pinned), _ids(s.pinned)) &&
        listEquals(_ids(a.others), _ids(s.others));
  }

  static List<String> _ids(List<NoteRow> notes) => [
    for (final n in notes) n.id,
  ];
}

/// J8b-1b: a card on its way – held by [pointer] since it was picked up.
class NoteDrag {
  NoteDrag({
    required this.id,
    required this.pointer,
    required this.grab,
    required this.size,
    required this.from,
    required this.was,
    required Offset finger,
  }) : finger = ValueNotifier(finger),
       start = finger;

  final String id;
  final int pointer;

  /// The finger from the card's top left, when it was picked up.
  final Offset grab;
  final Size size;

  /// Its grid when it was picked up.
  final String from;

  /// The order before the drag (a drop where it began writes nothing).
  final NoteHandOrder was;

  /// Where the finger is (global).
  final ValueNotifier<Offset> finger;

  /// J8b-2: where the finger was when the drag began (global).
  final Offset start;

  /// J8b-2: the list's top / bottom edge scrolls only once the finger came
  /// into it – a card lifted there does not scroll the list by itself.
  bool topArmed = false;
  bool bottomArmed = false;

  /// The card (or zone: '') it last went onto – it moves once a card.
  String? over;

  /// The zones that take the card (N1170): one opened under the finger
  /// takes it only once the finger has left it and comes back.
  final Set<String> armed = {};

  /// Dropped: where it lands (global top left).
  Offset? to;

  /// J8b-2: the folder chip under the finger – the folder it goes into if
  /// let go (null: none).
  String? chip;

  /// J8b-2: dropped on a chip – the chip's middle (global), where it flies.
  Offset? into;

  /// Let go: landing in its place or flying into a chip.
  bool get dropped => to != null || into != null;

  /// The card's top left now (global): under the finger as it was held.
  Offset get held => finger.value - grab;

  void dispose() => finger.dispose();
}

/// J8b-1b: the dragged card over the page – under the finger, lifted (1.02,
/// `surface-2` under it, `elevation-1`), and on the drop gliding into its
/// place as [landing] goes 0 → 1 (the lift goes). A direct child of the
/// page's stack; [origin] is that stack's top left (global).
///
/// J8b-2 (2698.): over a folder chip it goes down to [overChip] round the
/// finger's point of it as [shrink] goes 0 → 1; dropped on the chip
/// ([NoteDrag.into]) that point flies to the chip's middle as [landing] goes
/// 0 → 1, the card down to [intoChip], fading over the last 60 %.
class NoteDragLayer extends StatelessWidget {
  const NoteDragLayer({
    super.key,
    required this.drag,
    required this.landing,
    required this.shrink,
    required this.origin,
    required this.child,
  });

  final NoteDrag drag;
  final Animation<double> landing;
  final Animation<double> shrink;
  final Offset Function() origin;
  final Widget child;

  /// Over a folder chip.
  static const double overChip = 0.6;

  /// At the end of its flight into the chip.
  static const double intoChip = 0.1;

  /// The flight into the chip (as the assistant's text into its pill).
  static const Duration flight = Duration(milliseconds: 180);

  @override
  Widget build(BuildContext context) {
    final color = context.colors.surfaceContainer;
    return AnimatedBuilder(
      animation: Listenable.merge([drag.finger, landing, shrink]),
      builder: (context, child) {
        final to = drag.to;
        final into = drag.into;
        final q = to == null && into == null ? 0.0 : landing.value;
        var scale = lerpDouble(1, overChip, shrink.value)!;
        var fade = 1.0;
        final Offset at;
        var lift = (1 - q).clamp(0.0, 1.0);
        if (into != null) {
          final t = Curves.easeInCubic.transform(q.clamp(0.0, 1.0));
          at = Offset.lerp(drag.finger.value, into, t)! - drag.grab;
          scale = lerpDouble(scale, intoChip, t)!;
          fade = 1 - const Interval(0.4, 1).transform(q.clamp(0.0, 1.0));
          lift = 1;
        } else {
          at = to == null ? drag.held : Offset.lerp(drag.held, to, q)!;
        }
        final local = at - origin();
        return Positioned(
          left: local.dx,
          top: local.dy,
          width: drag.size.width,
          child: IgnorePointer(
            child: Opacity(
              opacity: fade,
              // round the finger's point of the card
              child: Transform.scale(
                scale: scale,
                alignment: Alignment.topLeft,
                origin: drag.grab,
                child: Transform.scale(
                  scale: 1 + MessagePress.lift * lift,
                  child: DecoratedBox(
                    key: const Key('notes.dragCard'),
                    decoration: BoxDecoration(
                      color: color.withValues(alpha: color.a * lift),
                      borderRadius: BorderRadius.circular(
                        DelveNotes.cardRadius,
                      ),
                      boxShadow: _faded(DelveTokens.elevation1, lift),
                    ),
                    child: child,
                  ),
                ),
              ),
            ),
          ),
        );
      },
      child: child,
    );
  }
}

/// [shadows] at [k] of their strength.
List<BoxShadow> _faded(List<BoxShadow> shadows, double k) => [
  for (final s in shadows)
    BoxShadow(
      color: s.color.withValues(alpha: s.color.a * k),
      offset: s.offset,
      blurRadius: s.blurRadius,
      spreadRadius: s.spreadRadius,
    ),
];

/// J8b-2 (2698.): the folder chip a dragged card would go into – over the
/// chip ([rect], in the page's stack): [grow]×, filled, lifted [rise] dp
/// (`elevation-1`); above it a pill “→ Lola” (`surface-3`, 28 high, the
/// chip's middle, inside the page). Both come with [lift] (0 → 1). Takes no
/// touch; for the eye only.
class NoteChipTarget extends StatelessWidget {
  const NoteChipTarget({
    super.key,
    required this.rect,
    required this.lift,
    required this.name,
    required this.icon,
  });

  final Rect rect;
  final double lift;
  final String name;
  final IconData? icon;

  static const double grow = 1.2;
  static const double rise = 2;
  static const double labelHeight = 28;

  /// Between the pill and the chip.
  static const double labelGap = DelveTokens.space2;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final cs = context.colors;
    final k = lift.clamp(0.0, 1.0);
    final scale = lerpDouble(1, grow, lift)!;
    final chipTop = rect.center.dy - rect.height * scale / 2 - rise * lift;
    return Positioned.fill(
      child: IgnorePointer(
        child: ExcludeSemantics(
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              Positioned.fromRect(
                rect: rect,
                child: Opacity(
                  opacity: k,
                  child: Transform.translate(
                    offset: Offset(0, -rise * lift),
                    child: Transform.scale(
                      scale: scale,
                      child: DecoratedBox(
                        key: const Key('notes.chipTarget'),
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(DelveTokens.rsm),
                          boxShadow: _faded(DelveTokens.elevation1, k),
                        ),
                        child: DelveFilterChip(
                          selected: true,
                          icon: icon,
                          label: name,
                          semantics: name,
                          onTap: () {},
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              Positioned(
                left: 0,
                right: 0,
                top: chipTop - labelGap - labelHeight,
                height: labelHeight,
                child: Opacity(
                  opacity: k,
                  child: CustomSingleChildLayout(
                    delegate: _PillAt(rect.center.dx),
                    child: Container(
                      key: const Key('notes.chipLabel'),
                      height: labelHeight,
                      padding: const EdgeInsets.symmetric(
                        horizontal: DelveTokens.space3,
                      ),
                      decoration: BoxDecoration(
                        color: cs.surfaceContainerHigh,
                        borderRadius: BorderRadius.circular(labelHeight / 2),
                        boxShadow: _faded(DelveTokens.elevation1, k),
                      ),
                      child: Center(
                        widthFactor: 1,
                        child: Text(
                          l.notesDragToFolder(name),
                          maxLines: 1,
                          style: context.text.labelLarge!.copyWith(
                            color: cs.onSurface,
                          ),
                        ),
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

/// The pill's middle at [x], kept [DelveTokens.space2] inside the page.
class _PillAt extends SingleChildLayoutDelegate {
  const _PillAt(this.x);

  final double x;

  @override
  BoxConstraints getConstraintsForChild(BoxConstraints constraints) =>
      constraints.loosen();

  @override
  Offset getPositionForChild(Size size, Size childSize) {
    const margin = DelveTokens.space2;
    final most = math.max(margin, size.width - margin - childSize.width);
    final left = (x - childSize.width / 2).clamp(margin, most);
    return Offset(left, (size.height - childSize.height) / 2);
  }

  @override
  bool shouldRelayout(_PillAt old) => old.x != x;
}

/// J8b-1b (N1170): where a dragged card goes when the page has no pinned
/// card ([pin]: “Drop here to pin”) or no other one (“Drop here to
/// unpin”) – over the top of the list (nothing under the finger moves),
/// there while a card is dragged: it comes in ([shown]) sliding 8 dp down
/// and fading on the snappy spring, and goes the same way. [zone]: the key
/// of the box to drop on.
///
/// J8b-1b-fix4: the search field's box – as high, where it stands on a list
/// scrolled to the top: clear of the chips under it.
class NoteDropZone extends StatefulWidget {
  const NoteDropZone({
    super.key,
    required this.shown,
    required this.pin,
    required this.zone,
  });

  final bool shown;
  final bool pin;
  final GlobalKey zone;

  /// The zone's height: the search field's.
  static const double height = DelveNotes.searchHeight;

  @override
  State<NoteDropZone> createState() => _NoteDropZoneState();
}

class _NoteDropZoneState extends State<NoteDropZone>
    with SingleTickerProviderStateMixin {
  late final AnimationController _in;
  bool _started = false;

  @override
  void initState() {
    super.initState();
    _in = AnimationController.unbounded(vsync: this);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // it comes in as it is first built (reduced motion: there)
    if (!_started) {
      _started = true;
      _go();
    }
  }

  @override
  void didUpdateWidget(NoteDropZone old) {
    super.didUpdateWidget(old);
    if (old.shown != widget.shown) _go();
  }

  @override
  void dispose() {
    _in.dispose();
    super.dispose();
  }

  void _go() {
    final to = widget.shown ? 1.0 : 0.0;
    if (MediaQuery.maybeDisableAnimationsOf(context) ?? false) {
      _in.value = to;
    } else {
      _in.animateWith(
        SpringSimulation(DelveMotion.snappy, _in.value, to, _in.velocity),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final d = context.delve;
    final cs = context.colors;
    final box = DecoratedBox(
      decoration: BoxDecoration(
        color: cs.surfaceContainer,
        borderRadius: BorderRadius.circular(DelveNotes.cardRadius),
        boxShadow: DelveTokens.elevation1,
      ),
      child: CustomPaint(
        key: widget.zone,
        painter: _DashedOutline(color: cs.outline),
        child: SizedBox(
          height: NoteDropZone.height,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              SymbolIcon(
                NoteIcons.pin,
                size: DelveTokens.iconMd,
                color: d.textMuted,
              ),
              const SizedBox(width: DelveTokens.space2),
              Text(
                widget.pin ? l.notesDropToPin : l.notesDropToUnpin,
                style: context.text.labelLarge!.copyWith(color: d.textMuted),
              ),
            ],
          ),
        ),
      ),
    );
    return IgnorePointer(
      child: ExcludeSemantics(
        excluding: !widget.shown,
        child: AnimatedBuilder(
          animation: _in,
          builder: (context, child) {
            final q = _in.value;
            return Transform.translate(
              offset: Offset(0, -DelveTokens.space2 * (1 - q)),
              child: Opacity(
                key: const Key('notes.zone'),
                opacity: q.clamp(0.0, 1.0),
                child: child,
              ),
            );
          },
          child: box,
        ),
      ),
    );
  }
}

/// A dashed 1 dp outline in the card's shape (6 on, 4 off).
class _DashedOutline extends CustomPainter {
  const _DashedOutline({required this.color});

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final shape = RRect.fromRectAndRadius(
      (Offset.zero & size).deflate(0.5),
      const Radius.circular(DelveNotes.cardRadius),
    );
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1;
    for (final metric in (Path()..addRRect(shape)).computeMetrics()) {
      var at = 0.0;
      while (at < metric.length) {
        canvas.drawPath(metric.extractPath(at, at + 6), paint);
        at += 10;
      }
    }
  }

  @override
  bool shouldRepaint(_DashedOutline old) => old.color != color;
}
