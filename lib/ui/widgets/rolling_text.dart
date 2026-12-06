import 'dart:math' as math;

import 'package:flutter/widgets.dart';

/// A number that rolls (H1b, round 16 Part 1, S2): when [text] changes, only
/// the changed characters move – the old one out, the new one in, 180 ms
/// each, 24 ms apart, upward when the number grew and downward when it
/// fell. Tabular figures, so the width does not jump.
///
/// At rest it is one plain [Text] (with [textKey]): finders, semantics and
/// layout see the text as before. A change of length, or reduced motion,
/// swaps it at once.
class RollingText extends StatefulWidget {
  const RollingText(
    this.text, {
    super.key,
    this.textKey,
    this.style,
    this.textAlign,
  });

  final String text;

  /// The key of the [Text] (the widget keeps its own [key]).
  final Key? textKey;
  final TextStyle? style;
  final TextAlign? textAlign;

  /// One character's roll, and the step between two.
  static const Duration roll = Duration(milliseconds: 180);
  static const Duration stagger = Duration(milliseconds: 24);

  /// Whether [to] is a larger number than [from] (their digits read as one
  /// number); a text without digits counts as rising.
  static bool rising(String from, String to) {
    final a = int.tryParse(from.replaceAll(RegExp('[^0-9]'), ''));
    final b = int.tryParse(to.replaceAll(RegExp('[^0-9]'), ''));
    if (a == null || b == null) return true;
    return b >= a;
  }

  /// The indices where [from] and [to] (the same length) differ.
  static List<int> changed(String from, String to) => [
    for (var i = 0; i < math.min(from.length, to.length); i++)
      if (from[i] != to[i]) i,
  ];

  @override
  State<RollingText> createState() => _RollingTextState();
}

class _RollingTextState extends State<RollingText>
    with SingleTickerProviderStateMixin {
  // made in initState: a lazy one would be made (a ticker!) in dispose
  late final AnimationController _c;

  /// The text it rolls from; null at rest.
  String? _from;
  List<int> _changed = const [];
  bool _up = true;

  @override
  void initState() {
    super.initState();
    _c = AnimationController(vsync: this)
      ..addStatusListener((s) {
        if (s == AnimationStatus.completed) setState(() => _from = null);
      });
  }

  @override
  void didUpdateWidget(RollingText old) {
    super.didUpdateWidget(old);
    // from what shows now (a roll under way ends where it was going)
    final from = old.text;
    final to = widget.text;
    if (from == to) return;
    final changed = RollingText.changed(from, to);
    if (from.length != to.length ||
        changed.isEmpty ||
        MediaQuery.disableAnimationsOf(context)) {
      _c.stop();
      _from = null;
      return;
    }
    _from = from;
    _changed = changed;
    _up = RollingText.rising(from, to);
    _c
      ..duration = RollingText.roll + RollingText.stagger * (changed.length - 1)
      ..forward(from: 0);
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  TextStyle get _style => (widget.style ?? const TextStyle()).copyWith(
    fontFeatures: const [FontFeature.tabularFigures()],
  );

  @override
  Widget build(BuildContext context) {
    final plain = Text(
      widget.text,
      key: widget.textKey,
      style: _style,
      textAlign: widget.textAlign,
    );
    final from = _from;
    if (from == null) return plain;
    final total = _c.duration!.inMicroseconds;
    final to = widget.text;
    return Stack(
      children: [
        // the size and the semantics: the new text, unseen
        Opacity(opacity: 0, child: plain),
        Positioned(
          left: 0,
          top: 0,
          bottom: 0,
          child: ExcludeSemantics(
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                for (var i = 0; i < to.length; i++)
                  if (!_changed.contains(i))
                    Text(to[i], style: _style)
                  else
                    _Roll(
                      from: from[i],
                      to: to[i],
                      up: _up,
                      style: _style,
                      animation: CurvedAnimation(
                        parent: _c,
                        curve: Interval(
                          (RollingText.stagger * _changed.indexOf(i))
                                  .inMicroseconds /
                              total,
                          ((RollingText.stagger * _changed.indexOf(i)) +
                                      RollingText.roll)
                                  .inMicroseconds /
                              total,
                          curve: Curves.easeOut,
                        ),
                      ),
                    ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

/// One character rolling from [from] to [to].
class _Roll extends AnimatedWidget {
  const _Roll({
    required this.from,
    required this.to,
    required this.up,
    required this.style,
    required Animation<double> animation,
  }) : super(listenable: animation);

  final String from;
  final String to;
  final bool up;
  final TextStyle style;

  @override
  Widget build(BuildContext context) {
    final t = (listenable as Animation<double>).value;
    final dir = up ? -1.0 : 1.0;
    return ClipRect(
      child: Stack(
        children: [
          // the new one's width holds the place
          Opacity(opacity: 0, child: Text(to, style: style)),
          FractionalTranslation(
            translation: Offset(0, dir * t),
            child: Text(from, style: style),
          ),
          FractionalTranslation(
            translation: Offset(0, -dir * (1 - t)),
            child: Text(to, style: style),
          ),
        ],
      ),
    );
  }
}
