import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/physics.dart';

import '../../haptics/haptics.dart';
import '../../l10n/app_localizations.dart';
import '../../theme/delve_theme.dart';
import '../widgets/delve_sheet.dart' show SpringCurve;
import '../widgets/page_scaffolds.dart';

/// "↓ N new" (H2b, M3): when a chat (a reversed list, newest at the bottom)
/// is scrolled away from its newest end and new items arrive below, a pill
/// comes up over the composer (10 dp and a fade, bouncy). A tap brings the
/// list down on the gentle spring; it lands with a `snap` as strong as the
/// way was long. Nothing on the pill itself. Back at the bottom by hand,
/// the pill goes. Reduced motion: the pill fades, the list jumps.
///
/// An approval that begins to wait while away (M4, H2b) says so at once:
/// `attention`, and the pill reads "Approval needed" (warn) until it is
/// answered or the list is back down; near the newest end the card says
/// it as it lands ([ApprovalSlot]).
class NewBelow extends StatefulWidget {
  const NewBelow({
    super.key,
    required this.controller,
    required this.count,
    required this.child,
    this.waiting = const {},
    this.arrivedWaiting = const {},
  });

  /// The list's controller (reversed: offset 0 is the newest end).
  final ScrollController controller;

  /// How many items the list has: a growth while away is what is new.
  final int count;
  final Widget child;

  /// The approvals (request ids) waiting in this chat.
  final Set<String> waiting;

  /// Those that began to wait with this build ([ApprovalWatch]).
  final Set<String> arrivedWaiting;

  /// Further from the newest end than this: away.
  static const double away = 48;

  /// The way down.
  static const Duration way = Duration(milliseconds: 420);

  /// A way this long (dp) lands with a full `snap`.
  static const double fullSnap = 1600;

  @override
  State<NewBelow> createState() => _NewBelowState();
}

class _NewBelowState extends State<NewBelow>
    with SingleTickerProviderStateMixin {
  // made in initState: a lazy one would be made (a ticker!) in dispose
  late final AnimationController _shown;
  bool _away = false;
  int _below = 0;
  bool _going = false;

  /// What the pill says (kept while it goes).
  int _said = 1;
  bool _saidApproval = false;

  /// Approvals that began to wait while away, still waiting.
  final Set<String> _approvals = {};

  @override
  void initState() {
    super.initState();
    _shown = AnimationController.unbounded(vsync: this, value: 0);
    widget.controller.addListener(_scrolled);
  }

  @override
  void didUpdateWidget(NewBelow oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller) {
      oldWidget.controller.removeListener(_scrolled);
      widget.controller.addListener(_scrolled);
    }
    var changed = false;
    final more = widget.count - oldWidget.count;
    if (more > 0 && _away && !_going) {
      _below += more;
      changed = true;
    }
    final arrived = widget.arrivedWaiting;
    if (arrived.isNotEmpty && _away && !_going) {
      _approvals.addAll(arrived);
      changed = true;
      if (_inSight) context.haptic(HapticRecipe.attention);
    }
    // answered (here or elsewhere): the pill no longer asks
    final before = _approvals.length;
    _approvals.retainAll(widget.waiting);
    if (_approvals.length != before) changed = true;
    if (changed) _sync();
  }

  /// The chat on top and the app in front.
  bool get _inSight {
    final life = WidgetsBinding.instance.lifecycleState;
    return TickerMode.valuesOf(context).enabled &&
        (life == null || life == AppLifecycleState.resumed);
  }

  @override
  void dispose() {
    widget.controller.removeListener(_scrolled);
    _shown.dispose();
    super.dispose();
  }

  void _scrolled() {
    final c = widget.controller;
    if (!c.hasClients) return;
    final away = c.offset > NewBelow.away;
    if (away == _away) return;
    _away = away;
    if (!away) {
      _below = 0;
      _approvals.clear();
    }
    _sync();
  }

  /// The pill comes up or goes.
  void _sync() {
    final asks = _approvals.isNotEmpty;
    final target = _away && (_below > 0 || asks) ? 1.0 : 0.0;
    if (_below > 0) _said = _below;
    if (target > 0) _saidApproval = asks;
    if (mounted) setState(() {});
    if (_shown.value == target && !_shown.isAnimating) return;
    if (MediaQuery.disableAnimationsOf(context)) {
      _shown.value = target;
      return;
    }
    unawaited(
      _shown.animateWith(
        SpringSimulation(
          target > 0 ? DelveMotion.bouncy : DelveMotion.snappy,
          _shown.value,
          target,
          _shown.velocity,
          snapToEnd: true,
        ),
      ),
    );
  }

  Future<void> _go() async {
    final c = widget.controller;
    if (!c.hasClients || _going) return;
    final distance = c.offset;
    _going = true;
    _below = 0;
    _approvals.clear();
    _sync();
    if (MediaQuery.disableAnimationsOf(context)) {
      c.jumpTo(0);
    } else {
      final seconds = NewBelow.way.inMicroseconds / 1e6;
      await c.animateTo(
        0,
        duration: NewBelow.way,
        curve: SpringCurve(DelveMotion.gentle, seconds),
      );
    }
    _going = false;
    if (!mounted) return;
    context.haptic(
      HapticRecipe.snap,
      strength: (distance / NewBelow.fullSnap).clamp(0.0, 1.0),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final cs = context.colors;
    final d = context.delve;
    final approval = _saidApproval;
    return Stack(
      children: [
        widget.child,
        Positioned(
          left: 0,
          right: 0,
          bottom: DelveTokens.space2,
          child: AnimatedBuilder(
            animation: _shown,
            builder: (context, pill) {
              final v = _shown.value;
              if (v <= 0.001) return const SizedBox.shrink();
              return IgnorePointer(
                ignoring: v < 0.5,
                child: Opacity(
                  opacity: v.clamp(0.0, 1.0),
                  child: Transform.translate(
                    offset: Offset(0, 10 * (1 - v)),
                    child: pill,
                  ),
                ),
              );
            },
            child: Center(
              child: Material(
                color: cs.surfaceContainerHigh,
                shape: StadiumBorder(
                  side: BorderSide(
                    color: approval ? d.warnBorder : cs.outline,
                    width: DelveTokens.hairline,
                  ),
                ),
                elevation: 0,
                clipBehavior: Clip.antiAlias,
                child: InkWell(
                  key: Key(approval ? 'chat.approvalBelow' : 'chat.newBelow'),
                  onTap: () => unawaited(_go()),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: DelveTokens.space4,
                      vertical: DelveTokens.space2,
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        SymbolIcon(
                          DelveIcons.arrowDown,
                          size: DelveTokens.iconSm,
                          color: approval ? d.warnFg : cs.onSurface,
                        ),
                        const SizedBox(width: DelveTokens.space1),
                        Text(
                          approval ? l.approvalNeeded : l.chatNewBelow(_said),
                          style: context.text.labelLarge!.copyWith(
                            color: approval ? d.warnFg : null,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}
