import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../api/api_error.dart';
import '../api/models/wake.dart';
import '../api/protocol.dart' show kWakeRevision;
import '../api/wake_client.dart';
import '../data/wake_store.dart';
import '../sync/connection_status.dart';
import '../sync/sync_providers.dart';
import 'platform.dart';
import 'session.dart';

/// The server hands out the waking device (API 33, [kWakeRevision]); false
/// until it has answered once.
final wakeSupportedProvider = Provider<bool>((ref) {
  final revision = ref.watch(
    sessionProvider.select(
      (s) => s is SessionPaired ? s.meta?.apiRevision : null,
    ),
  );
  return revision != null && revision >= kWakeRevision;
});

/// The socket is live.
final _liveProvider = Provider<bool>(
  (ref) => ref.watch(connectionStatusProvider).value?.isLive ?? false,
);

/// Live, with a server that has the waking device: the moment to ask it.
final _askProvider = Provider<bool>(
  (ref) => ref.watch(_liveProvider) && ref.watch(wakeSupportedProvider),
);

enum WakeStep { idle, sending, sent, failed }

/// The waking device as the app knows it, and the last Wake asked from here
/// (until the computer answers again).
@immutable
class WakeView {
  const WakeView({
    this.target,
    this.step = WakeStep.idle,
    this.sentAt,
    this.failure,
  });

  /// null: no waking device (none set up, an older server, not the phone).
  final WakeTarget? target;
  final WakeStep step;

  /// When the device sent the packets ([WakeStep.sent]), local time.
  final DateTime? sentAt;

  /// Why it did not go out ([WakeStep.failed]).
  final WakeFailure? failure;
}

/// Waking the computer from the phone (W1). The server tells which device
/// wakes the computer – a Raspberry Pi on the same network, delve-infra
/// D-69 – each time the socket goes live; the app keeps its address and key
/// (secure storage), because when the computer is off the server is too.
/// The app's root listens to this provider, so the device is learnt even
/// when no page that shows Wake was opened. On the phone, the iPhone and
/// the iPad (`PlatformCaps.wake`): the Linux app runs on the computer itself.
class WakeController extends Notifier<WakeView> {
  @override
  WakeView build() {
    if (!ref.watch(platformCapsProvider).wake) return const WakeView();
    final paired = ref.watch(
      sessionProvider.select((s) => s.credentials != null),
    );
    if (!paired) return const WakeView();
    unawaited(Future<void>.microtask(_load));
    ref.listen<bool>(_askProvider, (was, ask) {
      if (ask && was != true) unawaited(Future<void>.microtask(refresh));
    }, fireImmediately: true);
    ref.listen<bool>(_liveProvider, (_, live) {
      // the computer answers again: what was asked from here is done
      if (live && state.step != WakeStep.idle) {
        state = WakeView(target: state.target);
      }
    });
    return const WakeView();
  }

  WakeStore get _store => ref.read(wakeStoreProvider);

  Future<void> _load() async {
    if (!ref.mounted) return;
    final kept = await _store.read();
    // the server's answer, if it came first, is newer
    if (ref.mounted && kept != null && state.target == null) {
      state = WakeView(target: kept);
    }
  }

  /// Asks the server which device wakes the computer and keeps the answer;
  /// a server without one makes the app forget what it kept.
  Future<void> refresh() async {
    if (!ref.mounted) return;
    final api = ref.read(apiProvider);
    if (api == null || !ref.read(wakeSupportedProvider)) return;
    try {
      final target = await api.wake();
      if (!ref.mounted || target == state.target) return;
      await _store.write(target);
      if (ref.mounted) {
        state = WakeView(
          target: target,
          step: state.step,
          sentAt: state.sentAt,
          failure: state.failure,
        );
      }
    } on ApiRequestError catch (e) {
      if (e.status != 404 || e.code != 'not_configured') return;
      await _store.clear();
      if (ref.mounted) state = const WakeView();
    } on ApiError {
      // kept as it was; asked again the next time the socket goes live
    }
  }

  /// Asks the waking device to send the magic packets. Returns the step it
  /// ended in ([WakeStep.sent] or [WakeStep.failed]).
  Future<WakeStep> wake() async {
    final target = state.target;
    if (target == null) return WakeStep.idle;
    if (state.step == WakeStep.sending) return WakeStep.sending;
    state = WakeView(target: target, step: WakeStep.sending);
    final client = WakeClient(target, adapter: ref.read(httpAdapterProvider));
    try {
      final sent = await client.wake();
      if (ref.mounted) {
        state = WakeView(
          target: target,
          step: WakeStep.sent,
          sentAt: (sent.sentAt ?? DateTime.now()).toLocal(),
        );
      }
      return WakeStep.sent;
    } on WakeError catch (e) {
      if (ref.mounted) {
        state = WakeView(
          target: target,
          step: WakeStep.failed,
          failure: e.failure,
        );
      }
      return WakeStep.failed;
    } finally {
      client.close();
    }
  }
}

final wakeProvider = NotifierProvider<WakeController, WakeView>(
  WakeController.new,
);

/// What the Wake banner shows (Connection log, More): null while it is
/// hidden – no waking device, the computer answers, or the connection has
/// not failed yet. Once Wake was asked it stays until the computer answers.
final wakeBannerProvider = Provider<WakeView?>((ref) {
  final view = ref.watch(wakeProvider);
  if (view.target == null) return null;
  final s = ref.watch(connectionStatusProvider).value;
  if (s == null || s.isLive || s.phase == ConnectionPhase.authFailed) {
    return null;
  }
  final failing = s.phase == ConnectionPhase.backoff || s.attempt > 0;
  return failing || view.step != WakeStep.idle ? view : null;
});
