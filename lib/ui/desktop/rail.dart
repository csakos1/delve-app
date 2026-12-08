import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/actions.dart';
import '../../app/inbox.dart';
import '../../app/machine.dart';
import '../../app/platform.dart';
import '../../app/providers.dart';
import '../../app/timeline.dart';
import '../../l10n/app_localizations.dart';
import '../../theme/delve_theme.dart';
import '../widgets/delve_mark.dart';
import '../widgets/page_scaffolds.dart';
import 'areas.dart';
import 'palette.dart';
import 'panes.dart';
import 'shortcut_sheet.dart' show DesktopKeys;

/// The desktop's navigation (design 27): a 52 px `surface-2` column with
/// the Delve mark, the areas in their groups and, after a spacer, Search
/// (the palette), About me and Settings. Terminal and Files only with the
/// desktop tools; Approvals carries the phone's warn dot while an approval
/// can still be answered. The Inbox (with a server that has one) is first
/// and carries the count of its open items – warn while one of them is an
/// approval that can be answered.
class DesktopRail extends ConsumerWidget {
  const DesktopRail({super.key, required this.location});

  /// The router's location: its area is selected.
  final String location;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    final cs = context.colors;
    final tools = ref.watch(desktopToolsProvider);
    final pending = ref.watch(answerableApprovalCountProvider).value ?? 0;
    // the Inbox only with a server that has it (API 23)
    final inboxOn = ref.watch(inboxSupportedProvider);
    final inbox = inboxOn ? ref.watch(inboxProvider) : null;
    // Machine only with a server that has the machine's state (API 26)
    final machineOn = ref.watch(machineSupportedProvider);
    // Timeline only with a server that has the timeline (API 27)
    final timelineOn = ref.watch(timelineSupportedProvider);
    // Actions only with a server that has them (API 32)
    final actionsOn = ref.watch(actionsSupportedProvider);
    final selected = DesktopArea.of(location);
    final groups = [
      for (final g in DesktopArea.groups)
        [
          for (final a in g)
            if ((!a.tool || tools) &&
                (a != DesktopArea.inbox || inboxOn) &&
                (a != DesktopArea.machine || machineOn) &&
                (a != DesktopArea.timeline || timelineOn) &&
                (a != DesktopArea.actions || actionsOn))
              a,
        ],
    ].where((g) => g.isNotEmpty).toList();

    final places = ref.read(desktopPlacesProvider);
    Widget item(DesktopArea a) => _RailItem(
      name: a.name,
      icon: a.icon,
      title: a.title(l),
      keys: a.keys(l),
      selected: a == selected,
      dot: a == DesktopArea.approvals && pending > 0,
      pending: pending,
      badge: a == DesktopArea.inbox ? inbox?.open ?? 0 : 0,
      badgeWarn: (inbox?.approvals ?? 0) > 0,
      // the area as it was left (L2b2)
      onTap: () => context.go(places.target(a, location)),
    );

    return ColoredBox(
      key: const Key('desktop.rail'),
      color: cs.surfaceContainer,
      child: SizedBox(
        width: DelveDesktop.railWidth,
        child: Column(
          children: [
            // air above and below the mark; 1.5 px right of the box centre:
            // the D's round side carries its weight (L2b2)
            const Padding(
              padding: EdgeInsets.only(
                top: DelveDesktop.railMarkTop,
                bottom: DelveDesktop.railMarkBottom,
                left: DelveDesktop.railMarkNudge,
              ),
              child: Center(
                key: Key('rail.mark'),
                child: DelveMark(height: DelveDesktop.railMark),
              ),
            ),
            Expanded(
              child: SingleChildScrollView(
                child: Column(
                  children: [
                    for (var i = 0; i < groups.length; i++) ...[
                      if (i > 0) const _GroupDivider(),
                      for (final a in groups[i]) item(a),
                    ],
                  ],
                ),
              ),
            ),
            // Search is the palette (Ctrl+K, L2d1)
            _RailItem(
              name: 'search',
              icon: DelveIcons.search,
              title: l.railSearch,
              keys: DesktopKeys.palette,
              onTap: () =>
                  unawaited(showCommandPalette(context, location: location)),
            ),
            for (final a in DesktopArea.foot) item(a),
            const SizedBox(height: DelveDesktop.railDividerMargin),
          ],
        ),
      ),
    );
  }
}

class _GroupDivider extends StatelessWidget {
  const _GroupDivider();

  @override
  Widget build(BuildContext context) => Container(
    width: DelveDesktop.railDividerWidth,
    height: DelveTokens.hairline,
    margin: const EdgeInsets.symmetric(
      vertical: DelveDesktop.railDividerMargin,
    ),
    color: context.colors.outlineVariant,
  );
}

/// One item: 40 × 34, radius 10, icon 20; hover `surface-3`, selected
/// `accent-container` with the icon filled in `on-accent-container`; after
/// 500 ms a tooltip with the key, 8 px to the right of the rail.
class _RailItem extends StatefulWidget {
  const _RailItem({
    required this.name,
    required this.icon,
    required this.title,
    required this.onTap,
    this.keys,
    this.selected = false,
    this.dot = false,
    this.pending = 0,
    this.badge = 0,
    this.badgeWarn = false,
  });

  /// Its key is `rail.<name>`.
  final String name;
  final IconData icon;
  final String title;
  final String? keys;
  final bool selected;
  final bool dot;
  final int pending;

  /// The Inbox: its open items (0: no badge), warn while one is an approval
  /// that can be answered.
  final int badge;
  final bool badgeWarn;
  final VoidCallback onTap;

  @override
  State<_RailItem> createState() => _RailItemState();
}

class _RailItemState extends State<_RailItem> {
  bool _hover = false;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final cs = context.colors;
    final background = widget.selected
        ? cs.primaryContainer
        : _hover
        ? cs.surfaceContainerHigh
        : Colors.transparent;
    final color = widget.selected
        ? cs.onPrimaryContainer
        : _hover
        ? cs.onSurface
        : cs.onSurfaceVariant;
    Widget icon = SymbolIcon(
      widget.icon,
      size: DelveDesktop.railIcon,
      filled: widget.selected,
      color: color,
    );
    if (widget.dot) {
      icon = Badge(
        key: const Key('rail.approvals.dot'),
        smallSize: DelveDesktop.railDot,
        backgroundColor: context.delve.warnFg,
        child: icon,
      );
    }
    final semantics = widget.dot
        ? '${widget.title}, ${l.approvalsBadge(widget.pending)}'
        : widget.badge > 0
        ? '${widget.title}, ${l.inboxOpen(widget.badge)}'
        : widget.title;
    return Padding(
      padding: const EdgeInsets.symmetric(
        vertical: DelveDesktop.railItemGap / 2,
      ),
      child: RailTooltip(
        title: widget.title,
        keys: widget.keys,
        child: Semantics(
          button: true,
          selected: widget.selected,
          label: semantics,
          excludeSemantics: true,
          child: MouseRegion(
            cursor: SystemMouseCursors.click,
            onEnter: (_) => setState(() => _hover = true),
            onExit: (_) => setState(() => _hover = false),
            child: GestureDetector(
              key: Key('rail.${widget.name}'),
              behavior: HitTestBehavior.opaque,
              onTap: widget.onTap,
              child: Stack(
                clipBehavior: Clip.none,
                children: [
                  AnimatedContainer(
                    duration: DelveDesktop.hover,
                    width: DelveDesktop.railItemWidth,
                    height: DelveDesktop.railItemHeight,
                    decoration: BoxDecoration(
                      color: background,
                      borderRadius: BorderRadius.circular(
                        DelveDesktop.railItemRadius,
                      ),
                    ),
                    alignment: Alignment.center,
                    child: icon,
                  ),
                  if (widget.badge > 0)
                    Positioned(
                      top: 0,
                      right: -1,
                      child: RailBadge(
                        key: Key('rail.${widget.name}.badge'),
                        count: widget.badge,
                        warn: widget.badgeWarn,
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

/// The Inbox badge (Components “Rail”): the number of open items, 16 high
/// and at least as wide, radius 8, 10.5 / 600 with tabular figures; 99+
/// from a hundred. Warn (`warn-fg` with its dark text) while an approval
/// can be answered, else `surface-4` with `text-primary`.
class RailBadge extends StatelessWidget {
  const RailBadge({super.key, required this.count, required this.warn});

  final int count;
  final bool warn;

  @override
  Widget build(BuildContext context) {
    final cs = context.colors;
    return Container(
      height: DelveDesktop.railBadge,
      constraints: const BoxConstraints(minWidth: DelveDesktop.railBadge),
      padding: const EdgeInsets.symmetric(horizontal: 4),
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: warn ? cs.tertiary : cs.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(DelveDesktop.railBadge / 2),
      ),
      child: Text(
        count > 99 ? '99+' : '$count',
        style: context.text.labelSmall!.copyWith(
          fontSize: DelveDesktop.railBadgeFont,
          height: 1,
          fontWeight: FontWeight.w600,
          letterSpacing: 0,
          fontFeatures: const [FontFeature.tabularFigures()],
          color: warn ? cs.onTertiary : cs.onSurface,
        ),
      ),
    );
  }
}

/// The rail's tooltip (Components “Rail”, N437): after 500 ms of hover,
/// `surface-4`, radius 6, padding 5 / 8, `labelMedium` and the key in a key
/// cap, elevation-2, 8 px to the right of the rail and centred on the item
/// – a Material tooltip only opens above or below.
class RailTooltip extends StatefulWidget {
  const RailTooltip({
    super.key,
    required this.title,
    required this.child,
    this.keys,
  });

  final String title;
  final String? keys;
  final Widget child;

  @override
  State<RailTooltip> createState() => _RailTooltipState();
}

class _RailTooltipState extends State<RailTooltip> {
  final _link = LayerLink();
  final _portal = OverlayPortalController();
  Timer? _wait;

  @override
  void dispose() {
    _wait?.cancel();
    super.dispose();
  }

  void _enter() {
    _wait?.cancel();
    _wait = Timer(DelveDesktop.tooltipDelay, () {
      if (mounted) _portal.show();
    });
  }

  void _hide() {
    _wait?.cancel();
    _wait = null;
    if (_portal.isShowing) _portal.hide();
  }

  @override
  Widget build(BuildContext context) {
    final cs = context.colors;
    // from the item's right edge to the rail's, then the gap
    const dx =
        (DelveDesktop.railWidth - DelveDesktop.railItemWidth) / 2 +
        DelveDesktop.railTooltipGap;
    return CompositedTransformTarget(
      link: _link,
      child: OverlayPortal(
        controller: _portal,
        overlayChildBuilder: (context) => Align(
          alignment: Alignment.topLeft,
          child: CompositedTransformFollower(
            link: _link,
            showWhenUnlinked: false,
            targetAnchor: Alignment.centerRight,
            followerAnchor: Alignment.centerLeft,
            offset: const Offset(dx, 0),
            child: IgnorePointer(
              child: Container(
                key: const Key('rail.tooltip'),
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
                decoration: BoxDecoration(
                  color: cs.surfaceContainerHighest,
                  borderRadius: BorderRadius.circular(
                    DelveDesktop.tooltipRadius,
                  ),
                  boxShadow: DelveTokens.elevation2,
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      widget.title,
                      style: context.text.labelMedium!.copyWith(
                        color: cs.onSurface,
                      ),
                    ),
                    if (widget.keys case final keys?) ...[
                      const SizedBox(width: DelveTokens.space2),
                      KeyCap(keys),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ),
        child: MouseRegion(
          onEnter: (_) => _enter(),
          onExit: (_) => _hide(),
          child: Listener(onPointerDown: (_) => _hide(), child: widget.child),
        ),
      ),
    );
  }
}
