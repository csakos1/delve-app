import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../api/models/models.dart';
import '../api/protocol.dart' show kActionsRevision;
import '../sync/sync_providers.dart';
import 'session.dart';

/// The server has the quick actions (API 32, [kActionsRevision]); false
/// until it has answered once. Without it More shows no Actions.
final actionsSupportedProvider = Provider<bool>((ref) {
  final revision = ref.watch(
    sessionProvider.select(
      (s) => s is SessionPaired ? s.meta?.apiRevision : null,
    ),
  );
  return revision != null && revision >= kActionsRevision;
});

/// What the Actions page shows (C4): the actions as the server last gave
/// them. Kept in memory only – the server has what each did last.
@immutable
class ActionsView {
  const ActionsView({this.list, this.error, this.asking = const {}});

  /// The server's last answer (null before the first one).
  final ActionList? list;

  /// The last reload failed (the older [list] may still be shown).
  final Object? error;

  /// Actions this app asked for whose answer has not come yet.
  final Set<ActionName> asking;

  /// [name] runs: asked from here, or under way on the computer.
  bool running(ActionName name) =>
      asking.contains(name) || (list?.of(name)?.running ?? false);

  ActionsView copyWith({
    ActionList? list,
    Object? error,
    bool clearError = false,
    Set<ActionName>? asking,
  }) => ActionsView(
    list: list ?? this.list,
    error: clearError ? null : (error ?? this.error),
    asking: asking ?? this.asking,
  );
}

/// Loads the actions over REST and reads them again on `actions.updated`;
/// does one.
class ActionsController extends Notifier<ActionsView> {
  Timer? _soon;

  /// Answers of requests older than the last one are dropped.
  int _seq = 0;

  @override
  ActionsView build() {
    final supported = ref.watch(actionsSupportedProvider);
    ref.watch(apiProvider); // another server starts empty
    if (!supported) return const ActionsView();

    final engine = ref.watch(syncEngineProvider);
    if (engine != null) {
      final sub = engine.actionsUpdates.listen((_) => reloadSoon());
      ref.onDispose(() => unawaited(sub.cancel()));
    }
    ref.onDispose(() {
      _soon?.cancel();
      _soon = null;
    });
    unawaited(
      Future<void>.microtask(() async {
        if (ref.mounted) await _quiet();
      }),
    );
    return const ActionsView();
  }

  Future<void> _quiet() async {
    try {
      await refresh();
    } on Object {
      // kept in ActionsView.error
    }
  }

  /// Reads the list again shortly (an event says only which one changed).
  void reloadSoon() {
    _soon?.cancel();
    _soon = Timer(const Duration(milliseconds: 250), () {
      _soon = null;
      unawaited(_quiet());
    });
  }

  /// Reloads the list; a failure is kept in [ActionsView.error] and
  /// rethrown.
  Future<void> refresh() async {
    final api = ref.read(apiProvider);
    if (api == null || !ref.read(actionsSupportedProvider)) return;
    final n = ++_seq;
    try {
      final list = await api.actions();
      if (ref.mounted && n == _seq) {
        state = state.copyWith(list: list, clearError: true);
      }
    } on Object catch (e) {
      if (ref.mounted && n == _seq) state = state.copyWith(error: e);
      rethrow;
    }
  }

  /// One action with its preview (the cache cleanup's dry run); throws the
  /// server's error.
  Future<ActionDetail?> detail(ActionName name) async {
    final api = ref.read(apiProvider);
    if (api == null) return null;
    return api.action(name);
  }

  /// Does [name] ([force]: although a run is active); its row comes back
  /// with what it did. The server's error (409 `run_active`, `busy`, …) is
  /// rethrown unchanged.
  Future<ActionRow?> run(ActionName name, {bool force = false}) async {
    final api = ref.read(apiProvider);
    if (api == null || state.asking.contains(name)) return null;
    ++_seq; // a reload on its way may not know of it yet
    state = state.copyWith(asking: {...state.asking, name});
    try {
      final row = await api.runAction(name, force: force);
      if (ref.mounted) {
        final list = state.list;
        state = state.copyWith(
          list: list?.withRow(row),
          asking: {...state.asking}..remove(name),
        );
        reloadSoon(); // the runs and the jobs may have changed too
      }
      return row;
    } on Object {
      if (ref.mounted) {
        state = state.copyWith(asking: {...state.asking}..remove(name));
        reloadSoon();
      }
      rethrow;
    }
  }
}

final actionsProvider = NotifierProvider<ActionsController, ActionsView>(
  ActionsController.new,
);
