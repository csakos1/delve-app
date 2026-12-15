import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/physics.dart';

import '../../l10n/app_localizations.dart';
import '../../notes/note_text.dart';
import '../../notes/notes_database.dart';
import '../../theme/delve_notes.dart';
import '../../theme/delve_theme.dart';
import '../chat/message_press.dart' show MessagePress;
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

  /// A copy to try a move on.
  NoteHandOrder copy() =>
      NoteHandOrder(folder: folder, pinned: pinned, others: others);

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
  }) : finger = ValueNotifier(finger);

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

  /// The card (or zone: '') it last went onto – it moves once a card.
  String? over;

  /// The zones that take the card (N1170): one opened under the finger
  /// takes it only once the finger has left it and comes back.
  final Set<String> armed = {};

  /// Dropped: where it lands (global top left).
  Offset? to;

  /// The card's top left now (global): under the finger as it was held.
  Offset get held => finger.value - grab;

  void dispose() => finger.dispose();
}

/// J8b-1b: the dragged card over the page – under the finger, lifted (1.02,
/// `surface-2` under it, `elevation-1`), and on the drop gliding into its
/// place as [landing] goes 0 → 1 (the lift goes). A direct child of the
/// page's stack; [origin] is that stack's top left (global).
class NoteDragLayer extends StatelessWidget {
  const NoteDragLayer({
    super.key,
    required this.drag,
    required this.landing,
    required this.origin,
    required this.child,
  });

  final NoteDrag drag;
  final Animation<double> landing;
  final Offset Function() origin;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final color = context.colors.surfaceContainer;
    return AnimatedBuilder(
      animation: Listenable.merge([drag.finger, landing]),
      builder: (context, child) {
        final to = drag.to;
        final q = to == null ? 0.0 : landing.value;
        final at = to == null ? drag.held : Offset.lerp(drag.held, to, q)!;
        final local = at - origin();
        final lift = (1 - q).clamp(0.0, 1.0);
        return Positioned(
          left: local.dx,
          top: local.dy,
          width: drag.size.width,
          child: IgnorePointer(
            child: Transform.scale(
              scale: 1 + MessagePress.lift * lift,
              child: DecoratedBox(
                key: const Key('notes.dragCard'),
                decoration: BoxDecoration(
                  color: color.withValues(alpha: color.a * lift),
                  borderRadius: BorderRadius.circular(DelveNotes.cardRadius),
                  boxShadow: [
                    for (final s in DelveTokens.elevation1)
                      BoxShadow(
                        color: s.color.withValues(alpha: s.color.a * lift),
                        offset: s.offset,
                        blurRadius: s.blurRadius,
                        spreadRadius: s.spreadRadius,
                      ),
                  ],
                ),
                child: child,
              ),
            ),
          ),
        );
      },
      child: child,
    );
  }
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
