import 'package:flutter/material.dart';

import '../../app/layout.dart';
import '../../theme/delve_theme.dart';
import '../widgets/delve_sheet.dart' show SpringCurve;

/// H2b: what appears at the foot of an open chat – the agent's run with
/// its "Pondering", a message sent, the General answer – does not push the
/// chat up in one jump: its room (the gap above it included) opens on the
/// gentle spring, the chat above glides up, and it rises into it from the
/// bottom edge, fading in. The phone only; with reduced motion, and for
/// what was there when the chat showed, it is just there.
///
/// A chat list item: keyed by [Arrival.keyOf] its item (the list finds it
/// again by it when items come below), [gap] the room above it.
class Arrival extends StatefulWidget {
  const Arrival({
    super.key,
    required this.arrive,
    required this.gap,
    required this.child,
  });

  /// It appeared while the chat was showing (see [ArrivalWatch]); read
  /// once, when it is built first.
  final bool arrive;

  /// The room above it (the list's gap): part of what opens.
  final double gap;

  final Widget child;

  /// How long the room takes to open (the gentle spring settles in this).
  static const Duration length = Duration(milliseconds: 360);

  static final Curve _rise = SpringCurve(
    DelveMotion.gentle,
    length.inMicroseconds / 1e6,
  );

  /// It fades in over the first half.
  static const Curve _fade = Interval(0, 0.5, curve: Curves.easeOut);

  /// The list key of an item keyed [item] (not the item's own: a finder of
  /// that finds the item alone).
  static Key keyOf(Key item) => ValueKey<Key>(item);

  @override
  State<Arrival> createState() => _ArrivalState();
}

class _ArrivalState extends State<Arrival> with SingleTickerProviderStateMixin {
  /// Null: it was just there (the shape of the tree never changes after).
  AnimationController? _open;
  bool _decided = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_decided) return;
    _decided = true;
    if (!widget.arrive ||
        DesktopLayout.of(context) ||
        MediaQuery.disableAnimationsOf(context)) {
      return;
    }
    _open = AnimationController(vsync: this, duration: Arrival.length)
      ..addStatusListener(_done)
      ..forward();
  }

  /// Open: nothing clips it any more (a run's settle, a card's shake).
  void _done(AnimationStatus status) {
    if (status == AnimationStatus.completed && mounted) setState(() {});
  }

  @override
  void dispose() {
    _open?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final item = Padding(
      padding: EdgeInsets.only(top: widget.gap),
      child: widget.child,
    );
    final open = _open;
    if (open == null) return item;
    return ClipRect(
      clipBehavior: open.isCompleted ? Clip.none : Clip.hardEdge,
      child: AnimatedBuilder(
        animation: open,
        // the room grows upward from the list's foot; the item, its top on
        // the room's top, rises out of the bottom edge
        builder: (context, child) => Align(
          alignment: Alignment.topCenter,
          heightFactor: Arrival._rise.transform(open.value),
          child: Opacity(
            opacity: Arrival._fade.transform(open.value),
            child: child,
          ),
        ),
        // the list's full width (Align would let it shrink)
        child: SizedBox(width: double.infinity, child: item),
      ),
    );
  }
}

/// Which items of a chat list arrived since its last build (H2b). A screen
/// keeps one per chat; what is there on its first non-empty build did not
/// arrive (an opened chat). [reset] when the screen shows another chat.
class ArrivalWatch {
  Set<Key> _seen = const {};

  /// The keys of this build, in any order; those that arrived.
  Set<Key> update(Iterable<Key?> keys) {
    final now = {...keys.nonNulls};
    final arrived = _seen.isEmpty ? const <Key>{} : now.difference(_seen);
    _seen = now;
    return arrived;
  }

  void reset() => _seen = const {};
}
