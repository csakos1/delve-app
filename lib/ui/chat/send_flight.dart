import 'package:flutter/material.dart';
import 'package:flutter/physics.dart';
import 'package:flutter/scheduler.dart';

import '../../app/layout.dart';
import '../../theme/delve_theme.dart';

/// M3 · A "Text rises" (H2b): what is sent leaves the field and travels to
/// its bubble on the gentle spring; the bubble's fill comes up under it
/// (whole by 60 % of the way), and the real bubble shows once it has
/// landed. The phone only; with reduced motion the bubble just appears.
///
/// The composer takes off ([takeOff]); the first bubble with the same text
/// that appears takes the landing ([SendLanding]) – the agent's outbox
/// bubble and the General chat's own, alike. A bubble that replaces it
/// mid-flight (the server's message for the outbox entry) stays hidden
/// until the flight is over. Nothing claims it in [wait]: it goes. The
/// flight runs on the composer's ticker and ends with it ([cancel]).
abstract final class SendFlight {
  static _Flight? _current;

  /// How long a flight waits for its bubble.
  static const Duration wait = Duration(milliseconds: 600);

  /// The way, on the gentle spring (it settles in about this).
  static const Duration length = Duration(milliseconds: 320);

  /// The composer sent [text]: it leaves [field] (the message field's box)
  /// in [style], on [vsync]'s ticker.
  static void takeOff({
    required BuildContext field,
    required String text,
    required TextStyle style,
    required TickerProvider vsync,
  }) {
    _current?._end();
    _current = null;
    final words = text.trim();
    if (words.isEmpty ||
        DesktopLayout.of(field) ||
        MediaQuery.disableAnimationsOf(field)) {
      return;
    }
    final box = field.findRenderObject();
    final overlay = Overlay.maybeOf(field, rootOverlay: true);
    if (box is! RenderBox || !box.attached || !box.hasSize || overlay == null) {
      return;
    }
    final origin = box.localToGlobal(Offset.zero);
    // the bubble's text sits 14 / 10 in from its edge, the field's 14 / 6
    _current = _Flight(
      text: words,
      from: Rect.fromLTWH(
        origin.dx,
        origin.dy - 4,
        box.size.width,
        box.size.height,
      ),
      style: style,
      overlay: overlay,
      vsync: vsync,
    );
  }

  /// The composer of [vsync] goes: so does its flight.
  static void cancel(TickerProvider vsync) {
    final f = _current;
    if (f != null && identical(f.vsync, vsync)) f._end();
  }

  /// A flight is on its way to a bubble of [text] (it stays hidden).
  static bool flies(String text) {
    final f = _current;
    return f != null && !f.done && f.text == text.trim();
  }
}

class _Flight extends ChangeNotifier {
  _Flight({
    required this.text,
    required this.from,
    required this.style,
    required this.overlay,
    required this.vsync,
  }) {
    _entry = OverlayEntry(builder: _build);
    overlay.insert(_entry!);
    // one ticker: the wait for the bubble, then the way
    _ticker = vsync.createTicker(_tick)..start();
  }

  final String text;
  final Rect from;
  final TextStyle style;
  final OverlayState overlay;
  final TickerProvider vsync;
  Rect? to;
  bool claimed = false;
  bool done = false;

  OverlayEntry? _entry;
  Ticker? _ticker;

  /// When the way started (on the ticker's clock).
  Duration? _start;
  final _t = ValueNotifier<double>(0);
  static final _spring = SpringSimulation(DelveMotion.gentle, 0, 1, 0);

  /// The bubble is laid out at [target]: the way starts.
  void land(Rect target) {
    if (!done) to = target;
  }

  void _tick(Duration elapsed) {
    if (to == null) {
      if (elapsed >= SendFlight.wait) _end();
      return;
    }
    final start = _start ??= elapsed;
    final s = (elapsed - start).inMicroseconds / 1e6;
    final seconds = SendFlight.length.inMicroseconds / 1e6;
    if (s >= seconds || _spring.isDone(s)) {
      _t.value = 1;
      _end();
      return;
    }
    _t.value = _spring.x(s).clamp(0.0, 1.0);
  }

  void _end() {
    if (done) return;
    done = true;
    _ticker?.dispose();
    _ticker = null;
    _entry?.remove();
    _entry?.dispose();
    _entry = null;
    if (identical(SendFlight._current, this)) SendFlight._current = null;
    notifyListeners();
    _t.dispose();
  }

  Widget _build(BuildContext context) {
    final cs = context.colors;
    final bubble = context.text.bodyLarge!;
    return ValueListenableBuilder<double>(
      valueListenable: _t,
      builder: (context, t, _) {
        final target = to ?? from;
        final r = Rect.lerp(from, target, t)!;
        return Positioned(
          left: r.left,
          top: r.top,
          width: r.width,
          child: IgnorePointer(
            child: Container(
              key: const Key('send.flight'),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              decoration: BoxDecoration(
                color: cs.surfaceContainer.withValues(
                  alpha: (t / 0.6).clamp(0.0, 1.0),
                ),
                borderRadius: const BorderRadius.only(
                  topLeft: Radius.circular(DelveTokens.rlg),
                  topRight: Radius.circular(DelveTokens.rlg),
                  bottomLeft: Radius.circular(DelveTokens.rlg),
                  bottomRight: Radius.circular(4),
                ),
              ),
              child: Text(
                text,
                style: TextStyle.lerp(
                  style,
                  bubble,
                  t,
                )!.copyWith(color: cs.onSurface),
              ),
            ),
          ),
        );
      },
    );
  }
}

/// Where a sent message lands (the bubble's body): hidden while its flight
/// is on the way; the first one to appear tells the flight where it is.
class SendLanding extends StatefulWidget {
  const SendLanding({super.key, required this.text, required this.child});

  final String text;
  final Widget child;

  @override
  State<SendLanding> createState() => _SendLandingState();
}

class _SendLandingState extends State<SendLanding> {
  _Flight? _flight;

  @override
  void initState() {
    super.initState();
    if (!SendFlight.flies(widget.text)) return;
    final f = SendFlight._current!;
    _flight = f..addListener(_landed);
    if (f.claimed) return;
    f.claimed = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final box = context.findRenderObject();
      if (!mounted || box is! RenderBox || !box.hasSize) {
        f._end();
        return;
      }
      f.land(box.localToGlobal(Offset.zero) & box.size);
    });
  }

  /// The flight is over: the bubble shows. It can end as the composer goes
  /// (the tree is locked then): the bubble shows after that frame.
  void _landed() {
    if (!mounted) return;
    final binding = SchedulerBinding.instance;
    if (binding.schedulerPhase == SchedulerPhase.persistentCallbacks) {
      binding.addPostFrameCallback((_) {
        if (mounted) setState(() {});
      });
      return;
    }
    setState(() {});
  }

  @override
  void dispose() {
    _flight?.removeListener(_landed);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final f = _flight;
    final hidden = f != null && !f.done;
    return Opacity(opacity: hidden ? 0 : 1, child: widget.child);
  }
}
