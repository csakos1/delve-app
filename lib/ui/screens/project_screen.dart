import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../api/models/models.dart';
import '../../app/chat_list.dart';
import '../../app/layout.dart';
import '../../app/platform.dart';
import '../../app/project_page.dart';
import '../../app/projects.dart';
import '../../app/router.dart';
import '../../data/db/database.dart';
import '../../haptics/haptics.dart';
import '../../l10n/app_localizations.dart';
import '../../theme/delve_projects.dart';
import '../../theme/delve_theme.dart';
import '../format.dart';
import '../widgets/chat_row.dart';
import '../widgets/delve_refresh.dart';
import '../widgets/more_tiles.dart';
import '../widgets/page_scaffolds.dart';
import '../widgets/projects_sheets.dart';
import '../widgets/projects_ui.dart';
import '../widgets/status_ui.dart';
import 'chat_screen.dart' show NewChatDraft;

/// The [ContainerSource] id of a project page's New chat button: the new
/// chat grows out of it.
const projectNewChatSource = 'project.newChat';

/// A project's page (PR2a-2; round 20, PP3; the phone): its line and the
/// size of its context, four tiles – Memory, Files, Timeline, Settings, dim
/// until their pages are there (2817) – and its chats as in Chats (R6 · Live
/// first), each with its kind. ⋮: Edit, Archive or Restore, Delete. The ink
/// button starts an Agent chat in the project (2819).
class ProjectScreen extends ConsumerStatefulWidget {
  const ProjectScreen({super.key, required this.projectId});

  final String projectId;

  @override
  ConsumerState<ProjectScreen> createState() => _ProjectScreenState();
}

class _ProjectScreenState extends ConsumerState<ProjectScreen> {
  String get _id => widget.projectId;

  void _snack(String text) => ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(text)));

  void _reload() =>
      unawaited(ref.read(projectPageProvider(_id).notifier).refreshQuietly());

  /// False when it failed (the pull says so too).
  Future<bool> _pull() async {
    final l = AppLocalizations.of(context);
    try {
      await ref.read(projectPageProvider(_id).notifier).refresh();
    } on Exception catch (e) {
      // a project that is gone: the page says so itself
      if (mounted && !ref.read(projectPageProvider(_id)).gone) {
        _snack(l.chatsRefreshFailed(apiErrorText(l, e)));
      }
      return false;
    }
    return true;
  }

  Future<void> _edit(Project project) async {
    final changed = await showEditProject(context, project);
    if (changed != null && mounted) {
      ref.read(projectPageProvider(_id).notifier).put(changed);
    }
  }

  /// Hides the project and leaves its page; its chats stay where they are.
  Future<void> _archive() async {
    final l = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final projects = ref.read(projectsProvider.notifier);
    final id = _id;
    try {
      await projects.patch(id, const ProjectIn(archived: true));
    } on Exception catch (e) {
      if (mounted) _snack(l.projectArchiveFailed(apiErrorText(l, e)));
      return;
    }
    if (!mounted) return;
    leavePage(context, fallback: Routes.chats);
    Future<void> undo() async {
      try {
        await projects.patch(id, const ProjectIn(archived: false));
      } on Exception catch (e) {
        messenger.showSnackBar(
          SnackBar(content: Text(l.projectRestoreFailed(apiErrorText(l, e)))),
        );
      }
    }

    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(l.projectArchived),
          persist: false,
          duration: DelveTokens.undoSnack,
          action: SnackBarAction(
            label: l.chatsUndo,
            onPressed: () => unawaited(undo()),
          ),
        ),
      );
  }

  Future<void> _restore() async {
    final l = AppLocalizations.of(context);
    try {
      final project = await ref
          .read(projectsProvider.notifier)
          .patch(_id, const ProjectIn(archived: false));
      if (!mounted) return;
      if (project != null) {
        ref.read(projectPageProvider(_id).notifier).put(project);
      }
      _snack(l.projectRestored);
    } on Exception catch (e) {
      if (mounted) _snack(l.projectRestoreFailed(apiErrorText(l, e)));
    }
  }

  Future<void> _delete(Project project) async {
    final l = AppLocalizations.of(context);
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(l.projectDeleteTitle(project.name)),
        content: Text(l.projectDeleteBody(project.chats)),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: Text(l.cancel),
          ),
          TextButton(
            key: const Key('project.delete.confirm'),
            style: TextButton.styleFrom(foregroundColor: context.delve.alertFg),
            onPressed: () => Navigator.of(context).pop(true),
            child: Text(l.projectDelete),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    final messenger = ScaffoldMessenger.of(context);
    try {
      await ref.read(projectsProvider.notifier).delete(_id);
    } on Exception catch (e) {
      if (mounted) _snack(l.projectDeleteFailed(apiErrorText(l, e)));
      return;
    }
    if (!mounted) return;
    leavePage(context, fallback: Routes.chats);
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(l.projectDeleted)));
  }

  /// The project's chats as the Chats list has them, live first.
  List<Widget> _chats(AppLocalizations l, List<ChatListItem> chats) {
    final now = [
      for (final c in chats)
        if (liveRankOf(c) != null) c,
    ];
    now.sort((a, b) {
      final rank = liveRankOf(a)!.compareTo(liveRankOf(b)!);
      return rank != 0
          ? rank
          : b.conversation.updatedAt.compareTo(a.conversation.updatedAt);
    });
    Widget row(ChatListItem item, {bool card = false}) {
      final id = item.conversation.id;
      return ChatRow(
        key: ValueKey('project.chat.$id'),
        item: item,
        card: card,
        source: true,
        // General chats come with PR2c, Code with K1
        label: ChatMetaLabel(
          icon: DelveIcons.computer,
          text: l.chatsFilterAgent,
        ),
        onTap: () => context.open(Routes.chat(id), from: chatSource(id)),
      );
    }

    return [
      if (now.isNotEmpty) ...[
        ChatSectionHead(now: now.length),
        for (final c in now)
          Padding(
            padding: const EdgeInsets.fromLTRB(
              ChatTile.cardMargin,
              0,
              ChatTile.cardMargin,
              ChatTile.cardGap,
            ),
            child: row(c, card: true),
          ),
        const ChatSectionHead(),
      ],
      for (final c in chats)
        if (liveRankOf(c) == null) row(c),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final view = ref.watch(projectPageProvider(_id));
    // known from the list before its own answer: the page opens whole
    final listed = ref.watch(projectsProvider.select((v) => v.find(_id)));
    final project = view.gone ? null : view.detail?.project ?? listed;
    return Scaffold(
      appBar: SubPageBar(
        title: project?.name ?? '',
        actions: [
          // the search comes with PR2c
          IconButton(
            key: const Key('project.search'),
            tooltip: l.projectSearch,
            onPressed: null,
            icon: const SymbolIcon(DelveIcons.search),
          ),
          if (project != null) _menu(l, project),
        ],
      ),
      body: _body(l, view, project),
    );
  }

  Widget _menu(AppLocalizations l, Project project) => PopupMenuButton<String>(
    key: const Key('project.menu'),
    tooltip: l.projectMenu,
    icon: const SymbolIcon(DelveIcons.moreVert),
    onSelected: (v) {
      switch (v) {
        case 'edit':
          unawaited(_edit(project));
        case 'archive':
          unawaited(_archive());
        case 'restore':
          unawaited(_restore());
        case 'delete':
          unawaited(_delete(project));
      }
    },
    itemBuilder: (context) => [
      PopupMenuItem(
        key: const Key('project.menu.edit'),
        value: 'edit',
        child: Text(l.projectMenuEdit),
      ),
      if (project.archived)
        PopupMenuItem(
          key: const Key('project.menu.restore'),
          value: 'restore',
          child: Text(l.archivedRestore),
        )
      else
        PopupMenuItem(
          key: const Key('project.menu.archive'),
          value: 'archive',
          child: Text(l.chatsArchive),
        ),
      PopupMenuItem(
        key: const Key('project.menu.delete'),
        value: 'delete',
        child: Text(
          l.projectDelete,
          style: TextStyle(color: context.delve.alertFg),
        ),
      ),
    ],
  );

  Widget _body(AppLocalizations l, ProjectPageView view, Project? project) {
    if (view.gone) {
      return Center(
        key: const Key('project.gone'),
        child: SingleChildScrollView(
          child: ProjectMessage(
            icon: DelveIcons.files,
            title: l.projectGone,
            body: l.projectGoneBody,
          ),
        ),
      );
    }
    final error = view.error;
    if (project == null) {
      if (error == null) {
        return const Align(
          alignment: Alignment.topCenter,
          child: LinearProgressIndicator(key: Key('project.progress')),
        );
      }
      return Padding(
        padding: const EdgeInsets.all(DelveTokens.space4),
        child: Align(
          alignment: Alignment.topCenter,
          child: StatusBanner(
            key: const Key('project.failed'),
            kind: StatusKind.alert,
            icon: DelveIcons.error,
            text: l.projectsLoadFailed(apiErrorText(l, error)),
            actionLabel: l.retry,
            onAction: _reload,
          ),
        ),
      );
    }

    final chats = [
      for (final c
          in ref.watch(chatListProvider(false)).value ?? const <ChatListItem>[])
        if (c.conversation.projectId == _id) c,
    ];
    // the button stands where the bar's does on the tabs
    final bottom = DelveNavBar.bottomFor(
      MediaQuery.viewPaddingOf(context).bottom,
      homeIndicator: ref.watch(platformCapsProvider).homeIndicator,
    );
    // no chat can start in an archived project
    final starts = !project.archived;
    final items = [
      _ProjectHead(project: project, block: view.detail?.block),
      const SizedBox(height: DelveTokens.space3),
      if (chats.isNotEmpty)
        ..._chats(l, chats)
      // said once it is known
      else if (project.chats == 0 || view.detail != null)
        ProjectMessage(
          key: const Key('project.noChats'),
          icon: DelveIcons.chats,
          title: l.projectNoChats,
          body: starts ? l.projectNoChatsBody : null,
        ),
    ];
    return Stack(
      children: [
        Positioned.fill(
          child: DelveRefresh(
            onRefresh: _pull,
            child: ListView.builder(
              key: const Key('project.list'),
              physics: const AlwaysScrollableScrollPhysics(),
              padding: EdgeInsets.only(
                bottom: bottom + DelveNavBar.button + DelveNavBar.gap,
              ),
              itemCount: items.length,
              itemBuilder: (_, i) => items[i],
            ),
          ),
        ),
        if (starts)
          Positioned(
            right: DelveNavBar.bottom,
            bottom: bottom,
            child: _NewChatButton(
              label: l.projectNewChat(project.name),
              onPressed: () => context.open(
                Routes.newChat,
                extra: NewChatDraft(
                  projectId: project.id,
                  projectName: project.name,
                ),
                from: projectNewChatSource,
              ),
            ),
          ),
      ],
    );
  }
}

/// The top of the page: the project's line, “Project context · 6.2k tokens”
/// (the number once the server has said it; `warn-fg` over the budget) and
/// the four tiles.
class _ProjectHead extends StatelessWidget {
  const _ProjectHead({required this.project, required this.block});

  final Project project;

  /// Null: not known yet.
  final ProjectBlockSize? block;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final about = [
      if (project.description.isNotEmpty) project.description,
      if (project.localOnly) l.projectLocalOnly,
    ].join(' · ');
    MoreTile tile(String key, IconData icon, String title, MoreLine line) =>
        MoreTile(
          key: Key('project.tile.$key'),
          icon: icon,
          title: title,
          description: '',
          line: line,
          // PR2b and after
          onTap: null,
        );
    Widget pair(Widget a, Widget b) => Row(
      children: [
        Expanded(child: a),
        const SizedBox(width: DelveProjects.tileGap),
        Expanded(child: b),
      ],
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (about.isNotEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: DelveTokens.space4),
            child: Text(
              about,
              key: const Key('project.about'),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: context.text.bodySmall!.copyWith(
                fontSize: 13,
                height: 18 / 13,
                color: context.colors.onSurfaceVariant,
              ),
            ),
          ),
        Padding(
          padding: const EdgeInsets.fromLTRB(
            DelveTokens.space4,
            DelveProjects.contextTop,
            DelveTokens.space4,
            DelveProjects.contextBottom,
          ),
          child: _ContextLine(block: block),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: DelveProjects.tileMargin,
          ),
          child: Column(
            children: [
              pair(
                tile(
                  'memory',
                  DelveIcons.projectMemory,
                  l.projectMemory,
                  projectMemoryLine(l, project),
                ),
                tile(
                  'files',
                  DelveIcons.projectFiles,
                  l.navFiles,
                  projectFilesLine(l, project),
                ),
              ),
              const SizedBox(height: DelveProjects.tileGap),
              pair(
                tile(
                  'timeline',
                  DelveIcons.projectTimeline,
                  l.projectTimeline,
                  MoreLine(l.projectTimelineLine),
                ),
                tile(
                  'settings',
                  DelveIcons.projectSettings,
                  l.projectSettings,
                  projectSettingsLine(l, project),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// “Project context · 6.2k tokens”: what every chat of the project starts
/// with.
class _ContextLine extends StatelessWidget {
  const _ContextLine({required this.block});

  final ProjectBlockSize? block;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final d = context.delve;
    final size = block;
    final color = size != null && size.warn ? d.warnFg : d.textMuted;
    return Row(
      key: const Key('project.context'),
      children: [
        SymbolIcon(
          DelveIcons.projectContext,
          size: DelveProjects.contextIcon,
          color: color,
        ),
        const SizedBox(width: 6),
        Flexible(
          child: Text.rich(
            TextSpan(
              text: l.projectContext,
              children: [
                if (size != null) ...[
                  const TextSpan(text: ' · '),
                  TextSpan(
                    text: compactCount(size.tokens),
                    style: DelveText.monoSmall.copyWith(color: color),
                  ),
                  TextSpan(text: ' ${l.projectContextUnit}'),
                ],
              ],
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: context.text.labelMedium!.copyWith(color: color),
          ),
        ),
      ],
    );
  }
}

/// The page's ink button: New chat in the project – the disc of the bottom
/// bar's button, at its place, which the new chat grows out of.
class _NewChatButton extends StatelessWidget {
  const _NewChatButton({required this.label, required this.onPressed});

  final String label;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final cs = context.colors;
    return Tooltip(
      message: label,
      child: Semantics(
        button: true,
        label: label,
        excludeSemantics: true,
        child: ContainerSource(
          id: projectNewChatSource,
          radius: DelveNavBar.button / 2,
          // the window is the page's colour at once (as New watch's, 2335)
          color: cs.surface,
          child: Material(
            color: cs.primary,
            shape: const CircleBorder(),
            elevation: DelveTokens.materialElevation1,
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              key: const Key('project.newChat'),
              onTap: () {
                // #111 (N1147): the round ink buttons click
                context.haptic(HapticRecipe.press);
                onPressed();
              },
              child: SizedBox.square(
                dimension: DelveNavBar.button,
                child: Center(
                  child: SymbolIcon(
                    DelveIcons.edit,
                    size: DelveNavBar.buttonIcon,
                    color: cs.onPrimary,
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
