import 'package:flutter/material.dart';

import '../../haptics/haptics.dart';
import '../../l10n/app_localizations.dart';
import '../../theme/delve_projects.dart';
import '../../theme/delve_theme.dart';
import '../general/general_widgets.dart' show ChatsFilter;
import 'page_scaffolds.dart';

/// The Chats header's H2 controls (round 13e, Components → Chats header —
/// H2 · Segments): the phone's kind switch, the Archived button, the
/// Archived strip and the search field. The desktop keeps its list column
/// (chips All · Agent · General, the Archived row at the foot).
abstract final class ChatsHeaderTokens {
  static const double row = 52;
  static const double rowTop = 4;
  static const double control = 40;
  static const double controlRadius = 12;
  static const double switchWidth = 236;
  static const double switchInset = 3;
  static const double segmentRadius = 9;
  static const double segmentIcon = 18;
  static const double segmentGap = 7;
  static const double strip = 36;
  static const double search = 48;
}

/// The kind switch: Agent · General · Projects (round 20, C1), at most one
/// on; a tap on the active one turns it off (none = all chats). No “All”.
class ChatsKindSwitch extends StatelessWidget {
  const ChatsKindSwitch({
    super.key,
    required this.value,
    required this.onChanged,
    this.general = true,
    this.projects = false,
  });

  final ChatsFilter value;
  final ValueChanged<ChatsFilter> onChanged;

  /// A General key is saved.
  final bool general;

  /// The server has projects.
  final bool projects;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final cs = context.colors;
    const t = ChatsHeaderTokens.switchInset;
    final segments = [
      (
        ChatsFilter.agent,
        DelveIcons.computer,
        l.chatsFilterAgent,
        l.chatsFilterLabel(l.chatsFilterAgent),
      ),
      if (general)
        (
          ChatsFilter.general,
          DelveIcons.cloud,
          l.chatsFilterGeneral,
          l.chatsFilterLabel(l.chatsFilterGeneral),
        ),
      if (projects)
        (
          ChatsFilter.projects,
          DelveIcons.files,
          l.chatsFilterProjects,
          l.chatsFilterProjectsLabel,
        ),
    ];
    return Container(
      key: const Key('chats.filters'),
      width: segments.length > 2
          ? DelveProjects.kindSwitchWidth
          : ChatsHeaderTokens.switchWidth,
      height: ChatsHeaderTokens.control,
      padding: const EdgeInsets.all(t),
      decoration: BoxDecoration(
        color: cs.surfaceContainerLow,
        borderRadius: BorderRadius.circular(ChatsHeaderTokens.controlRadius),
      ),
      child: Row(
        children: [
          for (final (i, (kind, icon, label, semantics))
              in segments.indexed) ...[
            if (i > 0) const SizedBox(width: t),
            Expanded(
              child: _Segment(
                key: Key('chats.filter.${kind.name}'),
                on: value == kind,
                icon: icon,
                label: label,
                semantics: semantics,
                onTap: () {
                  context.haptic(HapticRecipe.segment);
                  onChanged(value == kind ? ChatsFilter.all : kind);
                },
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _Segment extends StatelessWidget {
  const _Segment({
    super.key,
    required this.on,
    required this.icon,
    required this.label,
    required this.semantics,
    required this.onTap,
  });

  final bool on;
  final IconData icon;
  final String label;
  final String semantics;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final cs = context.colors;
    final fg = on ? cs.onPrimaryContainer : cs.onSurfaceVariant;
    final shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(ChatsHeaderTokens.segmentRadius),
    );
    return Semantics(
      button: true,
      selected: on,
      label: semantics,
      excludeSemantics: true,
      child: Material(
        color: on ? cs.primaryContainer : Colors.transparent,
        shape: shape,
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          customBorder: shape,
          splashFactory: NoSplash.splashFactory,
          highlightColor: cs.onSurface.withValues(
            alpha: DelveTokens.statePressed,
          ),
          child: Center(
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                SymbolIcon(
                  icon,
                  size: ChatsHeaderTokens.segmentIcon,
                  filled: on,
                  color: fg,
                ),
                const SizedBox(width: ChatsHeaderTokens.segmentGap),
                Flexible(
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: context.text.labelLarge!.copyWith(color: fg),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// The Archived button: the list's archive mode. Neutral when on (a mode
/// of the list, not a filter value); icon only, no count.
class ChatsArchivedButton extends StatelessWidget {
  const ChatsArchivedButton({
    super.key,
    required this.on,
    required this.onPressed,
  });

  final bool on;

  /// Null: nothing is archived (it stays in place, disabled).
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final cs = context.colors;
    final enabled = onPressed != null;
    final shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(ChatsHeaderTokens.controlRadius),
    );
    return Semantics(
      button: true,
      toggled: on,
      enabled: enabled,
      label: l.moreArchived,
      excludeSemantics: true,
      child: SizedBox.square(
        // the 48 dp target around the 40 dp button
        dimension: DelveTokens.touchTarget,
        child: Center(
          child: Material(
            color: on ? cs.surfaceContainerHighest : cs.surfaceContainerLow,
            shape: shape,
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: onPressed,
              customBorder: shape,
              splashFactory: NoSplash.splashFactory,
              highlightColor: cs.surfaceContainerHigh,
              child: SizedBox.square(
                dimension: ChatsHeaderTokens.control,
                child: Center(
                  child: SymbolIcon(
                    DelveIcons.archived,
                    size: DelveTokens.iconMd,
                    filled: on,
                    color: !enabled
                        ? context.delve.textDisabled
                        : on
                        ? cs.onSurface
                        : cs.onSurfaceVariant,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The control row under the Chats title: the kind switch (with a General
/// key or a server that has projects) and the Archived button at the right
/// end. On a phone narrower than the switch needs (393 dp) its segments give
/// way.
class ChatsControlRow extends StatelessWidget {
  const ChatsControlRow({
    super.key,
    required this.kind,
    required this.archived,
  });

  /// Null: General is not set up and there are no projects (no switch).
  final Widget? kind;
  final Widget archived;

  @override
  Widget build(BuildContext context) => SizedBox(
    height: ChatsHeaderTokens.row,
    child: Padding(
      // the 40 dp controls: 4 under the title row, 8 above the list; the
      // button's 48 dp target reaches to the row's right edge
      padding: const EdgeInsets.fromLTRB(
        DelveTokens.space4,
        0,
        DelveTokens.space4 - (DelveTokens.touchTarget - 40) / 2,
        0,
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Padding(
              padding: const EdgeInsets.only(top: ChatsHeaderTokens.rowTop),
              child: Align(alignment: Alignment.topLeft, child: kind),
            ),
          ),
          archived,
        ],
      ),
    ),
  );
}

/// The Archived mode's strip under the header: “Archived · 14 chats” and,
/// while there is room, “Swipe right to restore”. With [projects] it counts
/// projects, which are restored from their page's menu (2824): no hint.
class ChatsArchivedStrip extends StatelessWidget {
  const ChatsArchivedStrip({
    super.key,
    required this.count,
    this.projects = false,
  });

  final int count;
  final bool projects;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final cs = context.colors;
    return Container(
      key: const Key('chats.archivedStrip'),
      height: ChatsHeaderTokens.strip,
      color: cs.surfaceContainer,
      padding: const EdgeInsets.symmetric(horizontal: DelveTokens.space4),
      child: Row(
        children: [
          SymbolIcon(
            DelveIcons.archived,
            size: DelveTokens.iconSm,
            filled: true,
            color: cs.onSurfaceVariant,
          ),
          const SizedBox(width: DelveTokens.space2),
          Text(
            projects
                ? l.projectsArchivedStrip(count)
                : l.chatsArchivedStrip(count),
            style: context.text.labelMedium!.copyWith(color: cs.onSurface),
          ),
          if (!projects) ...[
            const SizedBox(width: DelveTokens.space3),
            // it drops first when the strip runs out of room
            Expanded(
              child: Text(
                l.chatsArchivedHint,
                maxLines: 1,
                softWrap: false,
                overflow: TextOverflow.fade,
                textAlign: TextAlign.end,
                style: context.text.bodySmall!.copyWith(
                  color: context.delve.textMuted,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// The empty archive: “No archived chats” (of the kind that is on).
class ChatsArchiveEmpty extends StatelessWidget {
  const ChatsArchiveEmpty({super.key, required this.kind});

  final ChatsFilter kind;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    return Center(
      key: const Key('chats.archiveEmpty'),
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(32, 36, 32, 40),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            SymbolIcon(
              DelveIcons.archived,
              size: 40,
              color: context.delve.textMuted,
            ),
            const SizedBox(height: DelveTokens.space4),
            Text(
              switch (kind) {
                ChatsFilter.agent => l.chatsArchivedEmptyAgent,
                ChatsFilter.general => l.chatsArchivedEmptyGeneral,
                // the projects' archive has its own page (ProjectsEmpty)
                ChatsFilter.all || ChatsFilter.projects => l.chatsArchivedEmpty,
              },
              textAlign: TextAlign.center,
              style: context.text.titleLarge,
            ),
            const SizedBox(height: DelveTokens.space2),
            Text(
              l.chatsArchivedEmptyBody,
              textAlign: TextAlign.center,
              style: context.text.bodyMedium!.copyWith(
                color: context.colors.onSurfaceVariant,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Search open (phone): the title row becomes a 48 dp field – back, the
/// query, clear; Approvals stays beside it.
class ChatsSearchField extends StatelessWidget {
  const ChatsSearchField({
    super.key,
    required this.controller,
    required this.onChanged,
    required this.onClose,
    this.hint,
  });

  final TextEditingController controller;
  final VoidCallback onChanged;
  final VoidCallback onClose;

  /// What it searches; null: titles and messages.
  final String? hint;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final cs = context.colors;
    // I1c (iOS): back and clear are the field's – a touch on them keeps the
    // keyboard (Android: no change, a touch never unfocuses there)
    return TextFieldTapRegion(
      child: Container(
        height: ChatsHeaderTokens.search,
        decoration: BoxDecoration(
          color: cs.surfaceContainer,
          borderRadius: BorderRadius.circular(ChatsHeaderTokens.search / 2),
        ),
        child: Row(
          children: [
            IconButton(
              key: const Key('chats.search'),
              tooltip: l.chatsSearchClose,
              onPressed: onClose,
              icon: const SymbolIcon(DelveIcons.arrowBack),
            ),
            Expanded(
              child: TextField(
                key: const Key('chats.searchField'),
                controller: controller,
                autofocus: true,
                textInputAction: TextInputAction.search,
                style: context.text.bodyLarge,
                decoration: InputDecoration(
                  hintText: hint ?? l.chatsSearchHint,
                  border: InputBorder.none,
                  enabledBorder: InputBorder.none,
                  focusedBorder: InputBorder.none,
                  isDense: true,
                  contentPadding: EdgeInsets.zero,
                ),
                onChanged: (_) => onChanged(),
              ),
            ),
            ListenableBuilder(
              listenable: controller,
              builder: (context, _) => controller.text.isEmpty
                  ? const SizedBox(width: DelveTokens.space3)
                  : IconButton(
                      key: const Key('chats.searchClear'),
                      tooltip: l.chatsSearchClear,
                      onPressed: () {
                        controller.clear();
                        onChanged();
                      },
                      icon: const SymbolIcon(
                        DelveIcons.close,
                        size: DelveTokens.iconMd,
                      ),
                    ),
            ),
          ],
        ),
      ),
    );
  }
}
