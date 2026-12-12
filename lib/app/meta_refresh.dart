import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../sync/sync_providers.dart';
import 'session.dart';

/// After a failed `/meta` – with the socket up and no answer yet – it is
/// asked again this long after; then every minute while that lasts.
const List<Duration> kMetaRetry = [
  Duration(seconds: 3),
  Duration(seconds: 10),
  Duration(seconds: 30),
  Duration(minutes: 1),
];

/// N1134: the server's `/meta` (its API revision and version) is not asked
/// at the start only. Without it every part bound to a revision stays away
/// – More's Machine, Timeline and Actions, the strip's time on, Off, the
/// server's version in Settings, the notes' sync – so an app started while
/// the computer was out of reach ran without them until it was closed.
/// Now it is asked again:
///
/// - whenever the socket comes up – with an answer already there too: a
///   restarted server may bring a new revision;
/// - when the app comes back to the front while there is no answer yet;
/// - after a failure while the socket is up and there is no answer yet
///   ([kMetaRetry]).
///
/// Kept by `SyncLifecycle` (the main app, the assistant, Quick ask). Not in
/// the session itself: the socket's state depends on the session.
final metaRefreshProvider = Provider<MetaRefresh>((ref) {
  final refresh = MetaRefresh._(ref);
  ref.listen(connectionStatusProvider, (prev, next) {
    final was = prev?.value?.isLive ?? false;
    final live = next.value?.isLive ?? false;
    if (live && !was) {
      refresh.ask();
    } else if (!live) {
      refresh._stopRetrying();
    }
  }, fireImmediately: true);
  ref.onDispose(refresh._stopRetrying);
  return refresh;
});

/// Asks the session to read `/meta` again (see [metaRefreshProvider]).
class MetaRefresh {
  MetaRefresh._(this._ref);

  final Ref _ref;
  Timer? _retry;
  int _failures = 0;

  bool get _live => _ref.read(connectionStatusProvider).value?.isLive ?? false;

  bool get _missing {
    final s = _ref.read(sessionProvider);
    return s is SessionPaired && s.meta == null;
  }

  /// Asks now.
  void ask() => unawaited(_ask());

  /// The app came back to the front: asks if there is no answer yet.
  void resumed() {
    if (_missing) ask();
  }

  Future<void> _ask() async {
    _retry?.cancel();
    _retry = null;
    final error = await _ref.read(sessionProvider.notifier).checkServer();
    if (!_ref.mounted) return;
    if (error == null) {
      _failures = 0;
      return;
    }
    // the socket is up, so the server is there: try again a little later
    if (!_live || !_missing || _retry != null) return;
    final wait = kMetaRetry[_failures.clamp(0, kMetaRetry.length - 1)];
    _failures++;
    _retry = Timer(wait, ask);
  }

  void _stopRetrying() {
    _retry?.cancel();
    _retry = null;
    _failures = 0;
  }
}
