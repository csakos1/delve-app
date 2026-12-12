import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'notes_providers.dart';

/// Keeps the notes' sync alive in the main app and tells it when the app
/// comes back (J3). Not in the assistant or Quick ask: they never open the
/// notes database.
class NotesHost extends ConsumerStatefulWidget {
  const NotesHost({super.key, required this.child});

  final Widget child;

  @override
  ConsumerState<NotesHost> createState() => _NotesHostState();
}

class _NotesHostState extends ConsumerState<NotesHost> {
  late final AppLifecycleListener _listener;

  @override
  void initState() {
    super.initState();
    _listener = AppLifecycleListener(
      onResume: () => ref.read(notesSyncProvider.notifier).resumed(),
    );
  }

  @override
  void dispose() {
    _listener.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    ref.watch(notesSyncProvider);
    return widget.child;
  }
}
