import 'dart:math' as math;

import 'package:flutter/widgets.dart';

/// A number that rolls (H1b, round 16 Part 1, S2): when [text] changes, only
/// the changed characters move – the old one out, the new one in, 180 ms
/// each, 24 ms apart, upward when the number grew and downward when it
/// fell. Tabular figures, so the width does not jump.
///
/// At rest it is one plain [Text] (with [textKey]): finders, semantics and
/// layout see the text as before. A change of length, or reduced motion,
/// swaps it at once. While it rolls, the characters stand where the plain
/// text stands – [textAlign] end keeps them on the end edge (H4: the GPU
/// figures, right-aligned in a row).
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
    final align = switch (widget.textAlign) {
      TextAlign.end => AlignmentDirectional.centerEnd,
      TextAlign.right => Alignment.centerRight,
      TextAlign.center => Alignment.center,
      _ => AlignmentDirectional.centerStart,
    };
    return Stack(
      alignment: align,
      children: [
        // the size and the semantics: the new text, unseen
        Opacity(opacity: 0, child: plain),
        // the characters a hair wider than the text in one: their own
        // width, not the stack's (no overflow), on the text's edge
        Positioned.fill(
          child: OverflowBox(
            alignment: align,
            minWidth: 0,
            maxWidth: double.infinity,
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

/// A line of text that rolls as a whole when it changes (H4, M5 · A: the
/// model's name): the old one leaves upward, the new one comes from below,
/// [roll] on the ease-out curve, clipped to the line. A name changes length
/// and may wrap, so the line moves as one ([RollingText] rolls the digits of
/// a number of the same length).
///
/// At rest it is one plain [Text] (with [textKey]); while it rolls the old
/// text stands beside it without key or semantics, so finders see one.
/// Reduced motion: it changes at once.
///
/// With a [rollKey] it rolls only when the key changes; a new text under the
/// same key takes the old one's place at once (W2: the power strip's
/// running time ticks in place, the line rolls on a change of state).
class RollingLine extends StatefulWidget {
  const RollingLine(
    this.text, {
    super.key,
    this.textKey,
    this.style,
    this.textAlign,
    this.rollKey,
  });

  final String text;

  /// What a roll follows; null: the text itself.
  final Object? rollKey;

  /// The key of the [Text] (the widget keeps its own [key]).
  final Key? textKey;
  final TextStyle? style;
  final TextAlign? textAlign;

  /// The roll (M5 · A: 260 ms).
  static const Duration roll = Duration(milliseconds: 260);

  @override
  State<RollingLine> createState() => _RollingLineState();
}

class _RollingLineState extends State<RollingLine>
    with SingleTickerProviderStateMixin {
  // made in initState: a lazy one would be made (a ticker!) in dispose
  late final AnimationController _c;

  /// The text it rolls from; null at rest.
  String? _from;

  @override
  void initState() {
    super.initState();
    _c = AnimationController(vsync: this, duration: RollingLine.roll)
      ..addStatusListener((s) {
        if (s == AnimationStatus.completed) setState(() => _from = null);
      });
  }

  @override
  void didUpdateWidget(RollingLine old) {
    super.didUpdateWidget(old);
    if (old.text == widget.text) return;
    if (widget.rollKey != null && widget.rollKey == old.rollKey) return;
    if (MediaQuery.disableAnimationsOf(context)) {
      _c.stop();
      _from = null;
      return;
    }
    _from = old.text;
    _c.forward(from: 0);
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final plain = Text(
      widget.text,
      key: widget.textKey,
      style: widget.style,
      textAlign: widget.textAlign,
    );
    final from = _from;
    if (from == null) return plain;
    final align = switch (widget.textAlign) {
      TextAlign.end => AlignmentDirectional.centerEnd,
      TextAlign.right => Alignment.centerRight,
      TextAlign.center => Alignment.center,
      _ => AlignmentDirectional.centerStart,
    };
    return ClipRect(
      child: AnimatedBuilder(
        animation: _c,
        builder: (context, _) {
          final t = Curves.easeOut.transform(_c.value);
          return Stack(
            alignment: align,
            children: [
              FractionalTranslation(
                translation: Offset(0, -t),
                child: ExcludeSemantics(
                  child: Text(
                    from,
                    style: widget.style,
                    textAlign: widget.textAlign,
                  ),
                ),
              ),
              FractionalTranslation(
                translation: Offset(0, 1 - t),
                child: plain,
              ),
            ],
          );
        },
      ),
    );
  }
}
