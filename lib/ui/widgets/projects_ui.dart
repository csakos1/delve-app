import 'dart:async';

import 'package:flutter/foundation.dart' show mapEquals;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../api/models/models.dart';
import '../../app/layout.dart';
import '../../app/projects.dart';
import '../../app/router.dart';
import '../../l10n/app_localizations.dart';
import '../../theme/delve_projects.dart';
import '../../theme/delve_theme.dart';
import '../format.dart';
import 'delve_refresh.dart';
import 'more_tiles.dart';
import 'page_scaffolds.dart';
import 'status_ui.dart';

/// The line under a project's name: “12 chats · 2 live · 3 suggestions ·
/// Local only” – what there is none of is left out.
String projectLine(AppLocalizations l, Project project, {required int live}) =>
    [
      l.projectChats(project.chats),
      if (live > 0) l.projectLive(live),
      if (project.proposals > 0) l.projectSuggestions(project.proposals),
      if (project.localOnly) l.projectLocalOnly,
    ].join(' · ');

/// The Chats list with Projects on (PR2a-1b; round 20, C1): the projects,
/// the last active one first, or the archived ones. Loads them when it
/// comes and when a chat of one goes live or ends.
class ProjectsBody extends ConsumerStatefulWidget {
  const ProjectsBody({super.key, required this.archived, this.query = ''});

  /// The Archived button is on.
  final bool archived;

  /// The header's search: names and descriptions (as typed).
  final String query;

  @override
  ConsumerState<ProjectsBody> createState() => _ProjectsBodyState();
}

class _ProjectsBodyState extends ConsumerState<ProjectsBody> {
  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(ProjectsBody old) {
    super.didUpdateWidget(old);
    if (old.archived != widget.archived) _load();
  }

  void _load() => unawaited(
    ref
        .read(projectsProvider.notifier)
        .refreshQuietly(archived: widget.archived),
  );

  /// False when it failed (the pull says so too).
  Future<bool> _pull() async {
    final l = AppLocalizations.of(context);
    try {
      await ref
          .read(projectsProvider.notifier)
          .refresh(archived: widget.archived);
    } on Exception catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(
            SnackBar(content: Text(l.chatsRefreshFailed(apiErrorText(l, e)))),
          );
      }
      return false;
    }
    return true;
  }

  static bool _matches(Project p, String query) =>
      p.name.toLowerCase().contains(query) ||
      p.description.toLowerCase().contains(query);

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    // a chat that starts or ends changes its project's counts and place
    ref.listen(liveProjectChatsProvider, (was, now) {
      if (!mapEquals(was, now)) {
        ref.read(projectsProvider.notifier).reloadSoon();
      }
    });
    final view = ref.watch(projectsProvider);
    final projects = view.list(archived: widget.archived);
    final error = view.error(archived: widget.archived);
    if (projects == null) {
      // on their way: the header's line runs
      if (error == null) return const SizedBox.shrink();
      return Padding(
        padding: const EdgeInsets.all(DelveTokens.space4),
        child: Align(
          alignment: Alignment.topCenter,
          child: StatusBanner(
            key: const Key('projects.failed'),
            kind: StatusKind.alert,
            icon: DelveIcons.error,
            text: l.projectsLoadFailed(apiErrorText(l, error)),
            actionLabel: l.retry,
            onAction: _load,
          ),
        ),
      );
    }
    if (projects.isEmpty) return ProjectsEmpty(archived: widget.archived);
    final typed = widget.query.trim();
    final query = typed.toLowerCase();
    final shown = [
      for (final p in projectsByActivity(projects))
        if (query.isEmpty || _matches(p, query)) p,
    ];
    if (shown.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(DelveTokens.space6),
          child: Text(
            l.projectsNoMatch(typed),
            key: const Key('projects.noMatch'),
            textAlign: TextAlign.center,
            style: context.text.bodyMedium!.copyWith(
              color: context.colors.onSurfaceVariant,
            ),
          ),
        ),
      );
    }
    return DelveRefresh(
      onRefresh: _pull,
      items: () => [
        for (final p
            in ref.read(projectsProvider).list(archived: widget.archived) ??
                const <Project>[])
          p.id,
      ],
      child: ListView.builder(
        key: const Key('projects.list'),
        physics: const AlwaysScrollableScrollPhysics(),
        // clear of the floating bar
        padding: EdgeInsets.only(bottom: MediaQuery.paddingOf(context).bottom),
        itemCount: shown.length,
        itemBuilder: (context, i) => ProjectRow(
          key: ValueKey('project.${shown[i].id}'),
          project: shown[i],
          onTap: () => context.open(
            Routes.project(shown[i].id),
            from: projectSource(shown[i].id),
          ),
        ),
      ),
    );
  }
}

/// The [ContainerSource] id of a project's row: its page grows out of it.
String projectSource(String id) => 'project:$id';

/// A project in the list: the folder, its name – with the `signal` dot while
/// a chat of it runs or waits – and its line. Its page grows out of the
/// row's pressed shape, the name flies to the bar.
class ProjectRow extends ConsumerWidget {
  const ProjectRow({super.key, required this.project, required this.onTap});

  final Project project;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    final cs = context.colors;
    final live = ref.watch(
      liveProjectChatsProvider.select((m) => m[project.id] ?? 0),
    );
    const inset = EdgeInsets.symmetric(
      horizontal: DelveProjects.rowInsetH,
      vertical: DelveProjects.rowInsetV,
    );
    return MergeSemantics(
      child: Material(
        color: cs.surface,
        child: Padding(
          padding: inset,
          child: ContainerSource(
            id: projectSource(project.id),
            radius: DelveProjects.rowRadius,
            color: cs.surfaceContainerLow,
            child: InkWell(
              onTap: onTap,
              borderRadius: BorderRadius.circular(DelveProjects.rowRadius),
              splashFactory: NoSplash.splashFactory,
              overlayColor: WidgetStateProperty.resolveWith(
                (s) => s.contains(WidgetState.pressed)
                    ? cs.surfaceContainerLow
                    : Colors.transparent,
              ),
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  minHeight: DelveProjects.rowHeight - inset.vertical,
                ),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(
                    DelveProjects.rowPaddingLeft - DelveProjects.rowInsetH,
                    DelveTokens.space2,
                    DelveProjects.rowPaddingRight - DelveProjects.rowInsetH,
                    DelveTokens.space2,
                  ),
                  child: Row(
                    children: [
                      SymbolIcon(
                        DelveIcons.files,
                        size: DelveProjects.rowIcon,
                        color: cs.onSurfaceVariant,
                      ),
                      const SizedBox(width: DelveProjects.rowGap),
                      Expanded(child: _words(context, l, live)),
                      const SizedBox(width: DelveTokens.space2),
                      SymbolIcon(
                        DelveIcons.chevronRight,
                        size: DelveProjects.rowChevron,
                        color: cs.onSurfaceVariant,
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _words(BuildContext context, AppLocalizations l, int live) => Column(
    mainAxisSize: MainAxisSize.min,
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Row(
        children: [
          Flexible(
            child: ContainerTitle(
              child: Text(
                project.name,
                key: const Key('project.name'),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: context.text.titleSmall!.copyWith(
                  fontSize: 16,
                  height: 22 / 16,
                ),
              ),
            ),
          ),
          if (live > 0) ...[
            const SizedBox(width: DelveTokens.space2),
            Container(
              key: const Key('project.live'),
              width: DelveProjects.liveDot,
              height: DelveProjects.liveDot,
              decoration: BoxDecoration(
                color: context.delve.signal,
                shape: BoxShape.circle,
              ),
            ),
          ],
        ],
      ),
      const SizedBox(height: DelveTokens.space1),
      Text(
        projectLine(l, project, live: live),
        key: const Key('project.line'),
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: context.text.labelMedium!.copyWith(
          color: context.colors.onSurfaceVariant,
        ),
      ),
    ],
  );
}

/// The Memory tile's line: “14 entries”; with suggestions waiting something
/// new: “14 entries · 3 suggestions”.
MoreLine projectMemoryLine(AppLocalizations l, Project project) {
  final entries = l.projectEntries(project.memory);
  return project.proposals > 0
      ? MoreLine(
          '$entries · ${l.projectSuggestions(project.proposals)}',
          MoreLineKind.fresh,
        )
      : MoreLine(entries);
}

/// The Files tile's line: “8 · 3.4 MB”.
MoreLine projectFilesLine(AppLocalizations l, Project project) => MoreLine(
  project.files == 0
      ? l.projectNoFiles
      : '${project.files} · ${byteSize(project.bytes)}',
);

/// The Settings tile's line: “Instruction · 2 folders” (the bound Notes and
/// computer folders).
MoreLine projectSettingsLine(AppLocalizations l, Project project) {
  final folders = [
    project.notesFolderId,
    project.machinePath,
  ].where((f) => f != null).length;
  return MoreLine(
    [
      if (project.instructions.trim().isEmpty)
        l.projectNoInstruction
      else
        l.projectInstruction,
      if (folders > 0) l.projectFolders(folders),
    ].join(' · '),
  );
}

/// No projects yet (the bar's + makes the first one), or none archived.
class ProjectsEmpty extends StatelessWidget {
  const ProjectsEmpty({super.key, required this.archived});

  final bool archived;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    return Center(
      key: Key(archived ? 'projects.archiveEmpty' : 'projects.empty'),
      child: SingleChildScrollView(
        child: ProjectMessage(
          icon: archived ? DelveIcons.archived : DelveIcons.files,
          title: archived ? l.projectsArchivedEmpty : l.projectsEmpty,
          body: archived ? l.projectsArchivedEmptyBody : l.projectsEmptyBody,
        ),
      ),
    );
  }
}

/// An empty place in Projects: the glyph (48, `textDisabled`), a title
/// (Jost 500, 18 / 24) and a line.
class ProjectMessage extends StatelessWidget {
  const ProjectMessage({
    super.key,
    required this.icon,
    required this.title,
    this.body,
  });

  final IconData icon;
  final String title;
  final String? body;

  @override
  Widget build(BuildContext context) {
    final text = body;
    return Padding(
      padding: const EdgeInsets.fromLTRB(32, 36, 32, 40),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          SymbolIcon(
            icon,
            size: DelveProjects.emptyIcon,
            color: context.delve.textDisabled,
          ),
          const SizedBox(height: DelveTokens.space4),
          Text(
            title,
            textAlign: TextAlign.center,
            style: context.text.titleLarge!.copyWith(
              fontSize: 18,
              height: 24 / 18,
            ),
          ),
          if (text != null) ...[
            const SizedBox(height: DelveTokens.space2),
            Text(
              text,
              textAlign: TextAlign.center,
              style: context.text.bodyMedium!.copyWith(
                color: context.colors.onSurfaceVariant,
              ),
            ),
          ],
        ],
      ),
    );
  }
}
