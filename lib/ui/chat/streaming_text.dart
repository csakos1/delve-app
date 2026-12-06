import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/scheduler.dart';

import '../../theme/delve_theme.dart';
import 'markdown.dart';

/// An answer while it streams (H2b, M3; Ákos 12-06: a smooth reveal and a
/// caret, not word by word – the text is Markdown). What arrived is shown
/// at an even pace instead of in bursts: the reveal catches up with the
/// stream in about [catchUp], never slower than [minRate]; a 2 × 18 `signal`
/// caret stands after the last character. What was there when it appeared
/// shows at once (a chat opened mid-stream does not replay). Reduced
/// motion: the text as it comes, the caret stays.
class StreamingText extends StatefulWidget {
  const StreamingText({super.key, required this.data});

  final String data;

  /// The reveal catches up with the stream in about this long…
  static const Duration catchUp = Duration(milliseconds: 300);

  /// …and is never slower than this (characters a second).
  static const double minRate = 80;

  /// The caret.
  static const double caretWidth = 2;
  static const double caretHeight = 18;

  /// Where a reveal of [shown] characters cuts [text]: never inside a
  /// surrogate pair (an emoji would show broken for a frame).
  static int cut(String text, double shown) {
    var n = shown.floor().clamp(0, text.length);
    if (n > 0 && n < text.length) {
      final unit = text.codeUnitAt(n);
      if (unit >= 0xDC00 && unit <= 0xDFFF) n--;
    }
    return n;
  }

  @override
  State<StreamingText> createState() => _StreamingTextState();
}

class _StreamingTextState extends State<StreamingText>
    with SingleTickerProviderStateMixin {
  // made in initState: a lazy one would be made (a ticker!) in dispose
  late final Ticker _ticker;
  final _text = GlobalKey();

  /// Characters shown (fractional: the pace).
  late double _shown;
  Duration _last = Duration.zero;

  /// Where the caret stands, from the last layout.
  Offset? _caret;

  @override
  void initState() {
    super.initState();
    _ticker = createTicker(_tick);
    _shown = widget.data.length.toDouble();
  }

  @override
  void didUpdateWidget(StreamingText oldWidget) {
    super.didUpdateWidget(oldWidget);
    final data = widget.data;
    final shown = StreamingText.cut(oldWidget.data, _shown);
    if (MediaQuery.disableAnimationsOf(context) ||
        !data.startsWith(oldWidget.data.substring(0, shown))) {
      // not a continuation (the start arrived late): all of it at once
      _shown = data.length.toDouble();
      _ticker.stop();
      return;
    }
    if (_shown < data.length && !_ticker.isActive) {
      _last = Duration.zero;
      _ticker.start();
    }
  }

  @override
  void dispose() {
    _ticker.dispose();
    super.dispose();
  }

  void _tick(Duration elapsed) {
    final dt = (elapsed - _last).inMicroseconds / 1e6;
    _last = elapsed;
    final target = widget.data.length;
    final left = target - _shown;
    if (left <= 0) {
      _ticker.stop();
      return;
    }
    final seconds = StreamingText.catchUp.inMicroseconds / 1e6;
    final rate = math.max(StreamingText.minRate, left / seconds);
    setState(() => _shown = math.min(target.toDouble(), _shown + rate * dt));
  }

  /// After a layout: the end of the last line of text (a paragraph, or the
  /// selectable text the phone uses).
  void _measure(Duration _) {
    if (!mounted) return;
    final stack = context.findRenderObject();
    final root = _text.currentContext?.findRenderObject();
    if (stack is! RenderBox || root == null) return;
    RenderObject? last;
    void visit(RenderObject o) {
      if (o is RenderParagraph || o is RenderEditable) last = o;
      o.visitChildren(visit);
    }

    visit(root);
    Offset? at;
    final r = last;
    if (r is RenderParagraph && r.attached) {
      // after the last character, on its line
      final length = r.text.toPlainText().length;
      final boxes = length == 0
          ? const <TextBox>[]
          : r.getBoxesForSelection(
              TextSelection(baseOffset: length - 1, extentOffset: length),
            );
      if (boxes.isNotEmpty) {
        final b = boxes.last;
        at = r.localToGlobal(
          Offset(b.right, (b.top + b.bottom - StreamingText.caretHeight) / 2),
          ancestor: stack,
        );
      }
    } else if (r is RenderEditable && r.attached) {
      final rect = r.getLocalRectForCaret(
        TextPosition(offset: r.plainText.length),
      );
      at = r.localToGlobal(
        Offset(rect.left, rect.center.dy - StreamingText.caretHeight / 2),
        ancestor: stack,
      );
    }
    if (at != _caret) setState(() => _caret = at);
  }

  @override
  Widget build(BuildContext context) {
    final n = StreamingText.cut(widget.data, _shown);
    WidgetsBinding.instance.addPostFrameCallback(_measure);
    final caret = _caret;
    return Stack(
      clipBehavior: Clip.none,
      children: [
        DelveMarkdown(key: _text, data: widget.data.substring(0, n)),
        if (caret != null)
          Positioned(
            left: caret.dx + 1,
            top: caret.dy,
            width: StreamingText.caretWidth,
            height: StreamingText.caretHeight,
            child: ColoredBox(
              key: const Key('stream.caret'),
              color: context.delve.signal,
            ),
          ),
      ],
    );
  }
}
