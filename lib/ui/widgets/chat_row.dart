import 'dart:async';

import 'package:flutter/material.dart';

import '../../app/layout.dart';
import '../../data/db/database.dart';
import '../../l10n/app_localizations.dart';
import '../../theme/delve_theme.dart';
import '../desktop/desktop_row.dart';
import '../format.dart';
import 'page_scaffolds.dart';
import 'pressable.dart';

/// The [ContainerSource] id of the chat [id] in the phone's lists (H5a-8,
/// H5b-1): a chat opened from its Now card or its row grows out of it, and
/// goes back into it – or into where it is then, if it moved between Now
/// and Recent meanwhile (2313, 2334).
String chatSource(String id) => 'chat:$id';

/// The [ContainerSource] id of the General chat [id] (H5b-1).
String generalSource(String id) => 'general:$id';

/// One conversation: on the phone a [ChatTile] (R6, round 14) – a quiet
/// row, or a card under Now ([card]); on the desktop the list column's
/// row (design 27). No message preview.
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
    this.card = false,
    this.source = false,
    this.label,
  });

  final ChatListItem item;

  /// The phone: what else the meta line says, after the level and the state
  /// – its project in the list of all chats, its kind on the project's own
  /// page ([ChatMetaLabel], PR2a-2).
  final Widget? label;

  /// The phone: a card under Now (it runs, waits or needs an approval).
  final bool card;

  /// The phone's lists (H5a-8, H5b-1): the card or row is the chat's
  /// [ContainerSource] ([chatSource]).
  final bool source;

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
    final c = item.conversation;

    final marker = archived ? null : _marker(context, l);
    final pct = c.contextPct;

    if (DesktopLayout.of(context)) {
      return _desktop(context, l, marker, pct);
    }

    return ChatTile(
      title: titleOf(item, l.newChat),
      time: listTime(c.updatedAt, DateTime.now()),
      thinking: c.thinking,
      pct: pct,
      warn: c.contextWarn,
      meta: marker,
      label: label,
      card: card,
      source: source ? chatSource(c.id) : null,
      onTap: onTap,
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

/// R6 · Live first (round 14, Ákos 12-05): one chat in the phone's Chats
/// list – a quiet row (Recent, the archive, search) or, with [card], a
/// card under Now. At the left the context [ContextLevel]; 12 after it the
/// title (Inter 16 / 22, 600), the Thinking mark and the time; 4 below, the
/// context number (mono, `warn-fg` from 75 % – no icon) and [meta] (the
/// marker, or the General label). The quiet row and the card both start
/// their content 16 from the screen's edges, as the rows before R6 (Ákos,
/// 12-05; the design had 28).
///
/// With a [source] (H5a-8, H5b-1): the card – or the quiet row's pressed
/// shape – is the [ContainerSource] its chat grows out of and goes back
/// into, its title the one that flies to the chat's bar.
class ChatTile extends StatelessWidget {
  const ChatTile({
    super.key,
    required this.title,
    required this.time,
    required this.onTap,
    this.thinking = false,
    this.pct,
    this.warn = false,
    this.meta,
    this.label,
    this.card = false,
    this.source,
  });

  final String title;
  final String time;
  final VoidCallback onTap;
  final bool thinking;

  /// The context in percent; null: not known (the level is the track).
  final double? pct;
  final bool warn;
  final Widget? meta;

  /// The last of the meta line (a project, a kind).
  final Widget? label;
  final bool card;

  /// The [ContainerSource] id it is (H5a-8); null: none.
  final String? source;

  /// The card: 8 from the screen's edges, 8 between, min 68, radius 16,
  /// `surface-1` and the 1 dp `outline`, padding 12 / 8.
  static const double cardMargin = 8;
  static const double cardGap = 8;
  static const double cardRadius = 16;
  static const double cardMinHeight = 68;

  /// The quiet row: min 64, its content 16 from the edges; pressed, a
  /// `surface-1` shape of radius 16, 4 / 2 inside the row.
  static const double rowMinHeight = 64;
  static const double rowInset = 16;
  static const double rowPressInset = 4;

  @override
  Widget build(BuildContext context) {
    final cs = context.colors;
    final d = context.delve;
    final pct = this.pct;
    final warning = pct != null && warn;
    final line2 = [
      if (pct != null)
        Text(
          contextPctText(pct),
          key: const Key('chats.pct'),
          style: DelveText.monoSmall.copyWith(
            color: warning ? d.warnFg : cs.onSurfaceVariant,
          ),
        ),
      ?meta,
      ?label,
    ];
    final content = Stack(
      children: [
        Positioned(
          left: 0,
          top: 0,
          bottom: 0,
          width: ContextLevel.width,
          child: ContextLevel(pct: pct, warn: warning),
        ),
        Padding(
          padding: const EdgeInsets.only(
            left: ContextLevel.width + DelveTokens.space3,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  // the title takes the room left of the time, so the time
                  // always ends on the right
                  Expanded(
                    child: Row(
                      children: [
                        Flexible(
                          child: _titled(
                            Text(
                              title,
                              key: const Key('chats.title'),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: context.text.titleSmall!.copyWith(
                                fontSize: 16,
                                height: 22 / 16,
                              ),
                            ),
                          ),
                        ),
                        if (thinking) ...[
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
                    time,
                    key: const Key('chats.time'),
                    style: context.text.labelMedium!.copyWith(
                      color: d.textMuted,
                    ),
                  ),
                ],
              ),
              if (line2.isNotEmpty) ...[
                const SizedBox(height: DelveTokens.space1),
                Wrap(
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: 14,
                  runSpacing: DelveTokens.space1,
                  children: line2,
                ),
              ],
            ],
          ),
        ),
      ],
    );
    if (card) {
      final shape = RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(cardRadius),
        side: BorderSide(color: cs.outline, width: DelveTokens.hairline),
      );
      // H1b: the card gives under the finger
      return Pressable(
        child: _source(
          radius: cardRadius,
          color: cs.surfaceContainerLow,
          border: cs.outline,
          child: Material(
            key: const Key('chats.card'),
            color: cs.surfaceContainerLow,
            shape: shape,
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: onTap,
              customBorder: shape,
              splashFactory: NoSplash.splashFactory,
              overlayColor: WidgetStateProperty.resolveWith(
                (s) => s.contains(WidgetState.pressed)
                    ? cs.surfaceContainer
                    : Colors.transparent,
              ),
              child: ConstrainedBox(
                constraints: const BoxConstraints(minHeight: cardMinHeight),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: rowInset - cardMargin,
                    vertical: DelveTokens.space3,
                  ),
                  child: Center(widthFactor: 1, child: content),
                ),
              ),
            ),
          ),
        ),
      );
    }
    const pressInset = EdgeInsets.symmetric(
      horizontal: rowPressInset,
      vertical: 2,
    );
    final radius = BorderRadius.circular(cardRadius);
    return Material(
      key: const Key('chats.quiet'),
      color: cs.surface,
      child: Padding(
        padding: pressInset,
        // H5b-1 (Ákos 12-08: as the Now card): the chat grows out of the
        // row's pressed shape – the one under the finger, radius 16 on
        // `surface-1` – and goes back into it (H5a-8, 2334: a chat that
        // moved here from Now while open too)
        child: _source(
          radius: cardRadius,
          color: cs.surfaceContainerLow,
          child: InkWell(
            onTap: onTap,
            borderRadius: radius,
            splashFactory: NoSplash.splashFactory,
            overlayColor: WidgetStateProperty.resolveWith(
              (s) => s.contains(WidgetState.pressed)
                  ? cs.surfaceContainerLow
                  : Colors.transparent,
            ),
            child: ConstrainedBox(
              constraints: BoxConstraints(
                minHeight: rowMinHeight - pressInset.vertical,
              ),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: rowInset - rowPressInset,
                  vertical: 11 - 2,
                ),
                child: Center(widthFactor: 1, child: content),
              ),
            ),
          ),
        ),
      ),
    );
  }

  /// [child] as the [ContainerSource] [source] (H5a-8), if it is one.
  Widget _source({
    required double radius,
    required Color color,
    Color? border,
    required Widget child,
  }) {
    final id = source;
    if (id == null) return child;
    return ContainerSource(
      id: id,
      radius: radius,
      color: color,
      border: border,
      child: child,
    );
  }

  /// The title as the one that flies to the chat's bar (H5a-8), when it is
  /// a source – only there: a title outside a source would take its page's
  /// frame for its own.
  Widget _titled(Widget title) =>
      source == null ? title : ContainerTitle(child: title);
}

/// A word on a chat's meta line with its glyph (13, `text-muted`): the
/// chat's project (`folder`) or its kind (`computer`).
class ChatMetaLabel extends StatelessWidget {
  const ChatMetaLabel({super.key, required this.icon, required this.text});

  static const double glyph = 13;

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    final color = context.delve.textMuted;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        SymbolIcon(icon, size: glyph, color: color),
        const SizedBox(width: DelveTokens.space1),
        Flexible(
          child: Text(
            text,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: context.text.labelSmall!.copyWith(color: color),
          ),
        ),
      ],
    );
  }
}

/// “Now · 3” (8 above, 6 below) and “Recent” (12 under the last card's
/// 8, 6 below): labelMedium `text-muted`, 16 from the edge, as the rows
/// (R6; the design had 18). [now]: how many are live; null: Recent.
class ChatSectionHead extends StatelessWidget {
  const ChatSectionHead({super.key, this.now});

  final int? now;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final count = now;
    return Padding(
      padding: EdgeInsets.fromLTRB(
        ChatTile.rowInset,
        count != null ? 8 : 12,
        ChatTile.rowInset,
        6,
      ),
      child: Text(
        count != null ? l.chatsSectionNow(count) : l.chatsSectionRecent,
        key: Key(count != null ? 'chats.now' : 'chats.recent'),
        style: context.text.labelMedium!.copyWith(
          color: context.delve.textMuted,
        ),
      ),
    );
  }
}

/// A context percentage: `64%`, one decimal below 1 % (`0.4%`).
String contextPctText(double pct) =>
    '${pct > 0 && pct < 1 ? pct.toStringAsFixed(1) : pct.round()}%';

/// The context as a level (R6): 4 dp wide, as high as the text beside it,
/// radius 2, a `surface-4` track filling upwards in `signal` – `warn-fg`
/// from 75 %; not known: the track alone.
class ContextLevel extends StatelessWidget {
  const ContextLevel({super.key, required this.pct, required this.warn});

  static const double width = 4;

  final double? pct;
  final bool warn;

  @override
  Widget build(BuildContext context) {
    final cs = context.colors;
    final d = context.delve;
    final radius = BorderRadius.circular(width / 2);
    return DecoratedBox(
      key: const Key('chats.level'),
      decoration: BoxDecoration(
        color: cs.surfaceContainerHighest,
        borderRadius: radius,
      ),
      child: Align(
        alignment: Alignment.bottomCenter,
        child: FractionallySizedBox(
          widthFactor: 1,
          heightFactor: ((pct ?? 0) / 100).clamp(0.0, 1.0),
          child: DecoratedBox(
            key: const Key('chats.level.fill'),
            decoration: BoxDecoration(
              color: warn ? d.warnFg : d.signal,
              borderRadius: radius,
            ),
          ),
        ),
      ),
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
/// for a swipe to the right (restore, in the archive). A card's reveal
/// takes its shape ([radius], R6).
class SwipeBackground extends StatelessWidget {
  const SwipeBackground({
    super.key,
    required this.icon,
    required this.label,
    this.start = false,
    this.radius = 0,
  });

  final IconData icon;
  final String label;
  final bool start;
  final double radius;

  @override
  Widget build(BuildContext context) {
    final cs = context.colors;
    return Container(
      decoration: BoxDecoration(
        color: cs.primaryContainer,
        borderRadius: radius == 0 ? null : BorderRadius.circular(radius),
      ),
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
