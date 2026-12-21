import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/platform.dart';
import '../../app/providers.dart';
import '../../app/router.dart';
import '../../haptics/probe.dart';
import '../../l10n/app_localizations.dart';
import '../../theme/delve_projects.dart';
import '../../theme/delve_theme.dart';
import '../widgets/files_ui.dart' show FileIcons;
import '../widgets/page_scaffolds.dart';
import 'nav_bar.dart';

/// The shell branch of the Chats tab.
const kChatsBranch = 0;

/// The shell branch of the Terminal tab.
const kTerminalBranch = 1;

/// The shell branch of the Files tab.
const kFilesBranch = 2;

/// The shell branches the bottom navigation shows, in order: all five, or
/// without Terminal and Files when the desktop tools are off (the Linux
/// app's default).
List<int> visibleBranches({required bool desktopTools}) => [
  kChatsBranch,
  if (desktopTools) ...[kTerminalBranch, kFilesBranch],
  3,
  4,
];

/// The top-level screens with the floating bottom bar (N2 · Float, round
/// 13e): Chats · Terminal · Files · Dashboard · More (Terminal and Files only
/// with the desktop tools). Chats carries a warn dot while an approval waits
/// (its count is in the Chats header). Chats and Files have their action
/// beside the bar (New chat – New project with Projects on –, Upload).
///
/// The pages fill the screen to its bottom and the bar lies over them: a
/// page sees the bar's room as its bottom padding ([MediaQuery.padding],
/// [NavBarInsets]). The keyboard covers the bar.
class AppShell extends ConsumerWidget {
  const AppShell({super.key, required this.shell});

  final StatefulNavigationShell shell;

  @override
  Widget build(BuildContext context, WidgetRef ref) =>
      // H5-0e: the lab's probe (the shell's own build, without its parts)
      Probe.timed('shell.build', () => _build(context, ref));

  Widget _build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    final pending = ref.watch(answerableApprovalCountProvider).value ?? 0;
    final branches = visibleBranches(
      desktopTools: ref.watch(desktopToolsProvider),
    );
    final actions = ref.watch(navActionsProvider);
    // a hidden branch in front (the tools were just turned off): Chats
    final selected = branches.indexOf(shell.currentIndex);

    final mq = MediaQuery.of(context);
    final barBottom = DelveNavBar.bottomFor(
      mq.viewPadding.bottom,
      homeIndicator: ref.watch(platformCapsProvider).homeIndicator,
    );
    final aboveBar = barBottom + DelveNavBar.barHeight + DelveNavBar.gap;
    final ime = mq.viewInsets.bottom > 0;
    // the pages' bottom padding: the bar's room, nothing while the keyboard
    // covers it
    final pages = mq.copyWith(
      padding: mq.padding.copyWith(bottom: ime ? 0 : aboveBar),
      viewPadding: mq.viewPadding.copyWith(bottom: aboveBar),
    );
    // a floating snackbar stands on the safe area: 8 above the bar, or 8
    // above the keyboard
    final snackBottom =
        (ime ? mq.viewInsets.bottom + DelveNavBar.gap : aboveBar) -
        mq.padding.bottom;
    final theme = Theme.of(context);

    NavItem item(int branch) => switch (branch) {
      kChatsBranch => NavItem(
        icon: DelveIcons.chats,
        label: l.navChats,
        dot: pending > 0,
        semantics: pending > 0
            ? '${l.navChats}, ${l.approvalsBadge(pending)}'
            : null,
      ),
      kTerminalBranch => NavItem(
        icon: DelveIcons.terminal,
        label: l.navTerminal,
      ),
      kFilesBranch => NavItem(icon: DelveIcons.files, label: l.navFiles),
      3 => NavItem(icon: DelveIcons.dashboard, label: l.navDashboard),
      _ => NavItem(icon: DelveIcons.more, label: l.navMore),
    };

    NavAction? action(int branch) {
      if (!actions.offers(branch)) return null;
      return switch (branch) {
        // round 20: with Projects on it adds a project; the icon rolls
        kChatsBranch when actions.newProject != null => NavAction(
          icon: DelveIcons.add,
          iconSize: DelveProjects.inkIconAdd,
          label: l.projectNew,
          key: const Key('nav.newProject'),
          onPressed: () => actions.newProject?.call(),
        ),
        kChatsBranch => NavAction(
          icon: DelveIcons.edit,
          label: l.newChat,
          key: const Key('nav.newChat'),
          source: navNewChatSource,
          onPressed: () {
            // 12-08: the new chat grows out of the button (as New watch's)
            ContainerOrigins.open(Routes.newChat, navNewChatSource);
            unawaited(context.push<void>(Routes.newChat));
          },
        ),
        kFilesBranch => NavAction(
          icon: FileIcons.upload,
          label: l.filesUpload,
          key: const Key('files.upload'),
          onPressed: () => actions.handler(kFilesBranch)?.call(),
        ),
        _ => null,
      };
    }

    // the shell's Scaffold shows the snackbars: only it gets their margin
    // (the pages keep the app's theme, so the keyboard's frames rebuild
    // nothing in them)
    return Theme(
      data: theme.copyWith(
        snackBarTheme: theme.snackBarTheme.copyWith(
          insetPadding: EdgeInsets.fromLTRB(
            DelveNavBar.bottom,
            5,
            DelveNavBar.bottom,
            snackBottom < 0 ? 0 : snackBottom,
          ),
        ),
      ),
      child: Scaffold(
        // the keyboard covers the bar; each page makes room for it itself
        resizeToAvoidBottomInset: false,
        body: Theme(
          data: theme,
          child: Stack(
            children: [
              Positioned.fill(
                child: NavBarInsets(
                  barBottom: barBottom,
                  // H5-0e: why the tabs rebuild from outside
                  child: MediaQuery(
                    data: pages,
                    child: DepProbe(label: 'shell', child: shell),
                  ),
                ),
              ),
              Positioned(
                left: 0,
                right: 0,
                bottom: 0,
                child: ListenableBuilder(
                  listenable: actions,
                  builder: (context, _) {
                    final index = selected < 0 ? 0 : selected;
                    // H5-0d: the lab's probe (the bottom bar)
                    return CostProbe(
                      label: 'nav',
                      child: FloatingNavBar(
                        key: const Key('nav'),
                        items: [for (final b in branches) item(b)],
                        index: index,
                        action: action(branches[index]),
                        barBottom: barBottom,
                        onSelect: (i) {
                          final branch = branches[i];
                          if (branch == shell.currentIndex) {
                            ref
                                .read(navReselectProvider.notifier)
                                .tapped(branch);
                          }
                          shell.goBranch(
                            branch,
                            initialLocation: branch == shell.currentIndex,
                          );
                        },
                      ),
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
