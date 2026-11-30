import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../api/models/models.dart';
import '../api/protocol.dart' show kMachineRevision;
import '../sync/sync_providers.dart';
import 'session.dart';

/// How often the machine's state is read again without an event (the
/// server reads the units once a minute, disks and errors every five).
const Duration kMachinePoll = Duration(minutes: 5);

/// The server has the machine's state (API 26, [kMachineRevision]); false
/// until it has answered once. Without it the app shows nothing of it.
final machineSupportedProvider = Provider<bool>((ref) {
  final revision = ref.watch(
    sessionProvider.select(
      (s) => s is SessionPaired ? s.meta?.apiRevision : null,
    ),
  );
  return revision != null && revision >= kMachineRevision;
});

/// What the Machine card and screen show (C1). Kept in memory only, as on
/// the server: it is the desktop's live state.
@immutable
class MachineView {
  const MachineView({this.machine, this.error});

  /// The server's last answer (null before the first one).
  final Machine? machine;

  /// The last reload failed (the older [machine] may still be shown).
  final Object? error;
}

/// Loads the view over REST and reads it again on `machine.updated` (the
/// picture changed) and every [kMachinePoll].
class MachineController extends Notifier<MachineView> {
  Timer? _soon;

  /// Answers of requests older than the last one are dropped.
  int _seq = 0;

  @override
  MachineView build() {
    final supported = ref.watch(machineSupportedProvider);
    ref.watch(apiProvider); // another server starts empty
    if (!supported) return const MachineView();

    final engine = ref.watch(syncEngineProvider);
    if (engine != null) {
      final sub = engine.machineUpdates.listen((_) => reloadSoon());
      ref.onDispose(() => unawaited(sub.cancel()));
    }
    final poll = Timer.periodic(kMachinePoll, (_) => unawaited(_quiet()));
    ref.onDispose(() {
      poll.cancel();
      _soon?.cancel();
      _soon = null;
    });
    unawaited(
      Future<void>.microtask(() async {
        if (ref.mounted) await _quiet();
      }),
    );
    return const MachineView();
  }

  Future<void> _quiet() async {
    try {
      await refresh();
    } on Object {
      // kept in MachineView.error
    }
  }

  /// Reads the view again shortly (an event says only that it changed).
  void reloadSoon() {
    _soon?.cancel();
    _soon = Timer(const Duration(milliseconds: 250), () {
      _soon = null;
      unawaited(_quiet());
    });
  }

  /// Reloads the view – with [fresh] the server asks the desktop first; a
  /// failure is kept in [MachineView.error] and rethrown.
  Future<void> refresh({bool fresh = false}) async {
    final api = ref.read(apiProvider);
    if (api == null || !ref.read(machineSupportedProvider)) return;
    final n = ++_seq;
    try {
      final machine = await api.machine(fresh: fresh);
      if (ref.mounted && n == _seq) state = MachineView(machine: machine);
    } on Object catch (e) {
      if (ref.mounted && n == _seq) {
        state = MachineView(machine: state.machine, error: e);
      }
      rethrow;
    }
  }
}

final machineProvider = NotifierProvider<MachineController, MachineView>(
  MachineController.new,
);

/// The day's errors by source (`GET /machine/errors`), read while the
/// Machine screen shows them; invalidated to read them again.
final machineErrorsProvider = FutureProvider.autoDispose<MachineErrors>((
  ref,
) async {
  final api = ref.watch(apiProvider);
  if (api == null) throw StateError('not paired');
  return api.machineErrors();
});

/// The last lines of one unit's journal (`GET /machine/logs`), read when
/// its sheet opens. The server answers for a watched or failed unit only.
final machineLogProvider = FutureProvider.autoDispose
    .family<MachineLog, ({String scope, String unit})>((ref, key) async {
      final api = ref.watch(apiProvider);
      if (api == null) throw StateError('not paired');
      return api.machineLog(scope: key.scope, unit: key.unit);
    });
