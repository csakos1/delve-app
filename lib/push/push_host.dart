import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../api/models/models.dart' show AlertTarget;
import '../app/router.dart';
import '../l10n/app_localizations.dart';
import '../terminal/terminal_providers.dart';
import '../ui/format.dart';
import '../ui/links.dart';
import 'push_controller.dart';
import 'push_message.dart';
import 'push_providers.dart';

/// Keeps push alive while the app runs and acts on notification taps: opens
/// the chat, and reports the answer given with Allow once.
class PushHost extends ConsumerStatefulWidget {
  const PushHost({super.key, required this.child});

  final Widget child;

  @override
  ConsumerState<PushHost> createState() => _PushHostState();
}

class _PushHostState extends ConsumerState<PushHost> {
  late final AppLifecycleListener _lifecycle;
  StreamSubscription<PushEvent>? _sub;
  PushController? _controller;

  @override
  void initState() {
    super.initState();
    // back from the system settings: the permission may have changed
    _lifecycle = AppLifecycleListener(
      onResume: () => unawaited(_controller?.refreshPermission()),
    );
  }

  void _attach(PushController? controller) {
    if (identical(controller, _controller)) return;
    unawaited(_sub?.cancel());
    _controller = controller;
    _sub = controller?.events.listen(_onEvent);
  }

  void _onEvent(PushEvent event) {
    if (!mounted) return;
    final l = AppLocalizations.of(context);
    final router = ref.read(routerProvider);
    final messenger = ScaffoldMessenger.maybeOf(context);
    // a watch's notification opens the watch, a story's its reading view, a
    // chat's the chat, a card's the dashboard, a failed model switch System,
    // an alert where it says (C3)
    String place(PushTarget t) => switch ((t.slug, t.conversationId)) {
      _ when t.kind == 'system' => Routes.system,
      // C4: the boot report is a row of the Timeline
      _ when t.kind == 'boot' => Routes.timeline,
      _ when t.kind == 'alert' => alertRoute(AlertTarget.of(t.place)),
      _ when t.kind == 'terminal' => Routes.terminal,
      _ when t.kind == 'news' => switch (t.item) {
        final item? => Routes.newsStory(item),
        null => Routes.news,
      },
      (final slug?, _) when t.kind == 'watch' => Routes.watch(slug),
      (_, final id?) => Routes.chat(id),
      _ => Routes.dashboard,
    };
    switch (event) {
      case PushOpen(:final target):
        if (target.kind == 'terminal') _frontTab(target.session);
        router.go(place(target));
      case PushOpenLink(:final target):
        final uri = Uri.tryParse(target.url ?? '');
        final open = ref.read(linkOpenerProvider);
        unawaited(() async {
          final opened = uri != null && await open(uri);
          // the browser did not take it: the watch instead
          if (!opened && mounted) router.go(place(target));
        }());
      case PushAnswered(:final target, :final approval):
        router.go(place(target));
        final late =
            approval.status == 'late_approved' ||
            approval.status == 'followup_started';
        messenger?.showSnackBar(
          SnackBar(
            content: Text(
              late
                  ? l.approvalsLateStarted
                  : approval.status == 'denied'
                  ? l.approvalDenied
                  : l.approvalApproved,
            ),
          ),
        );
      case PushAnswerFailed(:final error):
        router.go(Routes.approvals);
        messenger?.showSnackBar(
          SnackBar(content: Text(l.approvalFailed(apiErrorText(l, error)))),
        );
    }
  }

  /// A finished command's notification: its session's tab comes to the
  /// front when the Terminal has one open for it (a command of another
  /// terminal opens the Terminal as it was).
  void _frontTab(String? session) {
    if (session == null) return;
    final service = ref.read(terminalServiceProvider);
    unawaited(() async {
      try {
        await service.load();
      } on Object {
        return; // the Terminal says what is wrong
      }
      final i = service.tabs.indexWhere((t) => t.session == session);
      if (i >= 0) service.select(i);
    }());
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    unawaited(_sub?.cancel());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    _attach(ref.watch(pushControllerProvider));
    return widget.child;
  }
}
