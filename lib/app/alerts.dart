import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../api/models/models.dart';
import '../api/protocol.dart' show kAlertsRevision;
import '../sync/sync_providers.dart';
import 'session.dart';

/// How often the alerts are read again without an event (the server
/// evaluates them every minute and says when the list changed).
const Duration kAlertsPoll = Duration(minutes: 5);

/// The server has alerts (API 28, [kAlertsRevision]); false until it has
/// answered once. Without it the app shows nothing of them.
final alertsSupportedProvider = Provider<bool>((ref) {
  final revision = ref.watch(
    sessionProvider.select(
      (s) => s is SessionPaired ? s.meta?.apiRevision : null,
    ),
  );
  return revision != null && revision >= kAlertsRevision;
});

/// What the Alerts card shows (C3): the firing alerts as the server last
/// gave them. Kept in memory only – the server has the list.
@immutable
class AlertsView {
  const AlertsView({this.list, this.error, this.acking = const {}});

  /// The server's last answer (null before the first one).
  final AlertList? list;

  /// The last reload failed (the older [list] may still be shown).
  final Object? error;

  /// Alerts whose acknowledgement is on its way.
  final Set<int> acking;

  /// The firing alerts nobody acknowledged yet.
  List<Alert> get open => list?.open ?? const [];

  AlertsView copyWith({
    AlertList? list,
    Object? error,
    bool clearError = false,
    Set<int>? acking,
  }) => AlertsView(
    list: list ?? this.list,
    error: clearError ? null : (error ?? this.error),
    acking: acking ?? this.acking,
  );
}

/// The list with alert [id] marked acknowledged by [by] (what the server
/// will say too), so the row leaves at once.
AlertList markAcked(AlertList list, int id, String? by, DateTime at) {
  Alert acked(Alert a) => Alert(
    id: a.id,
    rule: a.rule,
    key: a.key,
    severity: a.severity,
    firing: a.firing,
    target: a.target,
    title: a.title,
    subtitle: a.subtitle,
    startedAt: a.startedAt,
    resolvedAt: a.resolvedAt,
    ackedAt: at,
    ackedBy: by,
    detail: a.detail,
  );
  final hit = list.alerts.any((a) => a.id == id && !a.acked);
  return AlertList(
    alerts: [
      for (final a in list.alerts) a.id == id && !a.acked ? acked(a) : a,
    ],
    firing: list.firing,
    unacked: hit ? list.unacked - 1 : list.unacked,
    severity: list.severity,
    updatedAt: list.updatedAt,
  );
}

/// Loads the alerts over REST and reads them again on `alerts.updated`
/// and every [kAlertsPoll]; acknowledges one.
class AlertsController extends Notifier<AlertsView> {
  Timer? _soon;

  /// Answers of requests older than the last one are dropped.
  int _seq = 0;

  @override
  AlertsView build() {
    final supported = ref.watch(alertsSupportedProvider);
    ref.watch(apiProvider); // another server starts empty
    if (!supported) return const AlertsView();

    final engine = ref.watch(syncEngineProvider);
    if (engine != null) {
      final sub = engine.alertsUpdates.listen((_) => reloadSoon());
      ref.onDispose(() => unawaited(sub.cancel()));
    }
    final poll = Timer.periodic(kAlertsPoll, (_) => unawaited(_quiet()));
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
    return const AlertsView();
  }

  Future<void> _quiet() async {
    try {
      await refresh();
    } on Object {
      // kept in AlertsView.error
    }
  }

  /// Reads the list again shortly (an event says only that it changed).
  void reloadSoon() {
    _soon?.cancel();
    _soon = Timer(const Duration(milliseconds: 250), () {
      _soon = null;
      unawaited(_quiet());
    });
  }

  /// Reloads the list; a failure is kept in [AlertsView.error] and
  /// rethrown.
  Future<void> refresh() async {
    final api = ref.read(apiProvider);
    if (api == null || !ref.read(alertsSupportedProvider)) return;
    final n = ++_seq;
    try {
      final list = await api.alerts();
      if (ref.mounted && n == _seq) {
        state = state.copyWith(list: list, clearError: true);
      }
    } on Object catch (e) {
      if (ref.mounted && n == _seq) state = state.copyWith(error: e);
      rethrow;
    }
  }

  /// Acknowledges alert [id]: it leaves the list at once (the server
  /// removes its notification on every device); a failure brings it back
  /// and is rethrown.
  Future<void> ack(int id) async {
    final api = ref.read(apiProvider);
    if (api == null || state.acking.contains(id)) return;
    final before = state.list;
    final by = ref.read(sessionProvider).credentials?.deviceName;
    ++_seq; // a reload on its way may still list it unacknowledged
    state = state.copyWith(
      acking: {...state.acking, id},
      list: before == null ? null : markAcked(before, id, by, DateTime.now()),
    );
    try {
      await api.ackAlert(id);
    } on Object {
      if (ref.mounted) {
        state = AlertsView(
          list: before,
          error: state.error,
          acking: {...state.acking}..remove(id),
        );
      }
      rethrow;
    }
    if (!ref.mounted) return;
    state = state.copyWith(acking: {...state.acking}..remove(id));
    reloadSoon();
  }
}

final alertsProvider = NotifierProvider<AlertsController, AlertsView>(
  AlertsController.new,
);
