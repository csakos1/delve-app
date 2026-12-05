import 'dart:async';

import 'package:flutter/material.dart';

import '../../app/layout.dart';
import '../../data/db/database.dart';
import '../../l10n/app_localizations.dart';
import '../../theme/delve_theme.dart';
import '../desktop/desktop_row.dart';
import '../format.dart';
import 'page_scaffolds.dart';

/// One conversation (List row · chat): title, time, context bar and the
/// run / approval marker – no message preview. Used by Chats and Archived
/// chats.
class ChatRow extends StatelessWidget {
  const ChatRow({
    super.key,
    required this.item,
    required this.onTap,
    this.background,
    this.selected = false,
    this.onArchive,
    this.onUnarchive,
    this.archived = false,
  });

  final ChatListItem item;

  /// In the archive: no running and no approval marker (H2).
  final bool archived;
  final VoidCallback onTap;

  /// The desktop list column (L2b): the open chat's row.
  final bool selected;

  /// The desktop's hover action and menu entry; null: none.
  final VoidCallback? onArchive;

  /// The desktop's archive filter (L2b2): Unarchive on hover and in the
  /// menu.
  final VoidCallback? onUnarchive;

  /// The row's surface (the desktop's list column and its selected row);
  /// null: the page colour.
  final Color? background;

  /// Title shown for a conversation: the agent's title, else the first user
  /// message, else [fallback].
  static String titleOf(ChatListItem item, String fallback) {
    final title = item.conversation.title?.trim();
    if (title != null && title.isNotEmpty) return title;
    final first = previewText(item.firstUserText ?? '');
    return first.isNotEmpty ? first : fallback;
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final cs = context.colors;
    final d = context.delve;
    final c = item.conversation;

    final marker = archived ? null : _marker(context, l);
    final pct = c.contextPct;

    if (DesktopLayout.of(context)) {
      return _desktop(context, l, marker, pct);
    }

    return Material(
      color: background ?? cs.surface,
      child: InkWell(
        onTap: onTap,
        highlightColor: cs.surfaceContainerLow,
        child: Container(
          constraints: const BoxConstraints(minHeight: DelveTokens.listRow),
          margin: const EdgeInsets.only(left: DelveTokens.space4),
          padding: const EdgeInsets.fromLTRB(
            0,
            DelveTokens.space3,
            DelveTokens.space4,
            DelveTokens.space3,
          ),
          decoration: BoxDecoration(
            border: Border(
              bottom: BorderSide(
                color: cs.outlineVariant,
                width: DelveTokens.hairline,
              ),
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  // The title block takes all the room left of the time, so
                  // the time always sits on the right edge.
                  Expanded(
                    child: Row(
                      children: [
                        Flexible(
                          child: Text(
                            titleOf(item, l.newChat),
                            key: const Key('chats.title'),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            // The title is the whole row now (no preview),
                            // so it is a step above titleSmall.
                            style: context.text.titleSmall!.copyWith(
                              fontSize: 16,
                              height: 22 / 16,
                            ),
                          ),
                        ),
                        if (c.thinking) ...[
                          const SizedBox(width: 6),
                          SymbolIcon(
                            DelveIcons.thinking,
                            key: const Key('chats.thinking'),
                            size: DelveTokens.iconSm,
                            color: d.textMuted,
                          ),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(width: DelveTokens.space3),
                  Text(
                    listTime(c.updatedAt, DateTime.now()),
                    key: const Key('chats.time'),
                    style: context.text.labelMedium!.copyWith(
                      color: d.textMuted,
                    ),
                  ),
                ],
              ),
              if (pct != null || marker != null) ...[
                const SizedBox(height: DelveTokens.space2),
                Wrap(
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: DelveTokens.space4,
                  runSpacing: DelveTokens.space1,
                  children: [
                    if (pct != null) ContextFill(pct: pct, warn: c.contextWarn),
                    ?marker,
                  ],
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  /// The desktop list column's row (design 27): two lines in 52 px – the
  /// title (13 / 18) and the time, then the context fill and the marker;
  /// hover: Archive and the menu.
  Widget _desktop(
    BuildContext context,
    AppLocalizations l,
    Widget? marker,
    double? pct,
  ) {
    final d = context.delve;
    final c = item.conversation;
    final archive = onArchive;
    final unarchive = onUnarchive;
    return DesktopRowFrame(
      key: const Key('chats.row'),
      selected: selected,
      onTap: onTap,
      moreTooltip: l.desktopRowMore,
      actions: [
        if (archive != null)
          DesktopRowAction(
            key: const Key('chats.row.archive'),
            icon: DelveIcons.archive,
            tooltip: l.chatsArchive,
            onPressed: archive,
          ),
        if (unarchive != null)
          DesktopRowAction(
            key: const Key('chats.row.unarchive'),
            icon: DelveIcons.unarchive,
            tooltip: l.archivedRestore,
            onPressed: unarchive,
          ),
      ],
      menu: [
        DesktopMenuItem(
          icon: DelveIcons.openLink,
          label: l.desktopRowOpen,
          onSelected: onTap,
        ),
        if (archive != null)
          DesktopMenuItem(
            key: const Key('chats.menu.archive'),
            icon: DelveIcons.archive,
            label: l.chatsArchive,
            onSelected: archive,
          ),
        if (unarchive != null)
          DesktopMenuItem(
            key: const Key('chats.menu.unarchive'),
            icon: DelveIcons.unarchive,
            label: l.archivedRestore,
            onSelected: unarchive,
          ),
      ],
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Row(
                  children: [
                    Flexible(
                      child: Text(
                        titleOf(item, l.newChat),
                        key: const Key('chats.title'),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: DelveDesktopText.rowTitle.copyWith(
                          color: context.colors.onSurface,
                        ),
                      ),
                    ),
                    if (c.thinking) ...[
                      const SizedBox(width: DelveTokens.space1),
                      SymbolIcon(
                        DelveIcons.thinking,
                        key: const Key('chats.thinking'),
                        size: 14,
                        color: d.textMuted,
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(width: DelveTokens.space2),
              Text(
                listTime(c.updatedAt, DateTime.now()),
                key: const Key('chats.time'),
                style: DelveDesktopText.meta.copyWith(color: d.textMuted),
              ),
            ],
          ),
          if (pct != null || marker != null) ...[
            const SizedBox(height: 6),
            Wrap(
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: DelveTokens.space3,
              runSpacing: DelveTokens.space1,
              children: [
                if (pct != null) ContextFill(pct: pct, warn: c.contextWarn),
                ?marker,
              ],
            ),
          ],
        ],
      ),
    );
  }

  Widget? _marker(BuildContext context, AppLocalizations l) {
    final d = context.delve;
    if (item.approvalCommand != null) {
      return Row(
        key: const Key('chats.marker.approval'),
        mainAxisSize: MainAxisSize.min,
        children: [
          SymbolIcon(
            DelveIcons.approvals,
            size: 14,
            filled: true,
            color: d.warnFg,
          ),
          const SizedBox(width: DelveTokens.space1),
          Text(
            l.chatsMarkerApproval,
            style: context.text.labelSmall!.copyWith(color: d.warnFg),
          ),
        ],
      );
    }
    if (item.activeRuns == 0 && item.queuedRuns == 0) return null;
    final running = item.activeRuns > 0;
    final color = running ? context.delve.signal : d.textMuted;
    final label = !running
        ? l.chatsMarkerWaiting
        : item.queuedRuns > 0
        ? l.chatsMarkerRunningQueued(item.queuedRuns)
        : l.chatsMarkerRunning;
    return Row(
      key: const Key('chats.marker.run'),
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 6,
          height: 6,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 6),
        Text(label, style: context.text.labelSmall!.copyWith(color: color)),
      ],
    );
  }
}

/// Context fill: 96 × 2 dp bar and the percentage (warn above 75 %).
class ContextFill extends StatelessWidget {
  const ContextFill({super.key, required this.pct, required this.warn});

  final double pct;
  final bool warn;

  @override
  Widget build(BuildContext context) {
    final cs = context.colors;
    final color = warn ? context.delve.warnFg : context.delve.signal;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 96,
          height: 2,
          alignment: Alignment.centerLeft,
          color: cs.surfaceContainerHighest,
          child: FractionallySizedBox(
            widthFactor: (pct / 100).clamp(0.0, 1.0),
            child: Container(color: color),
          ),
        ),
        const SizedBox(width: DelveTokens.space3),
        Text(
          '${pct.round()}%',
          style: DelveText.monoSmall.copyWith(
            color: warn ? color : cs.onSurfaceVariant,
          ),
        ),
      ],
    );
  }
}

/// What a swiped row reveals (02b): accent container, icon and a word – on
/// the right for a swipe to the left (archive), on the left with [start]
/// for a swipe to the right (restore, in the archive).
class SwipeBackground extends StatelessWidget {
  const SwipeBackground({
    super.key,
    required this.icon,
    required this.label,
    this.start = false,
  });

  final IconData icon;
  final String label;
  final bool start;

  @override
  Widget build(BuildContext context) {
    final cs = context.colors;
    return Container(
      color: cs.primaryContainer,
      alignment: start ? Alignment.centerLeft : Alignment.centerRight,
      padding: EdgeInsets.only(
        left: start ? DelveTokens.space6 : 0,
        right: start ? 0 : DelveTokens.space6,
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          SymbolIcon(icon, color: cs.onPrimaryContainer),
          const SizedBox(width: DelveTokens.space3),
          Text(
            label,
            style: context.text.labelLarge!.copyWith(
              color: cs.onPrimaryContainer,
            ),
          ),
        ],
      ),
    );
  }
}

/// List footer: asks for the next page once it scrolls into view.
class LoadMoreFooter extends StatefulWidget {
  const LoadMoreFooter({
    super.key,
    required this.loading,
    required this.onVisible,
  });

  final bool loading;
  final Future<void> Function() onVisible;

  @override
  State<LoadMoreFooter> createState() => _LoadMoreFooterState();
}

class _LoadMoreFooterState extends State<LoadMoreFooter> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) unawaited(widget.onVisible());
    });
  }

  @override
  Widget build(BuildContext context) => SizedBox(
    height: 56,
    child: Center(
      child: widget.loading
          ? const SizedBox.square(
              dimension: 20,
              child: CircularProgressIndicator(strokeWidth: 2),
            )
          : null,
    ),
  );
}
