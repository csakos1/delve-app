import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../api/models/models.dart';
import '../api/protocol.dart' show kNotesRevision, kPowerRevision;
import '../api/wake_client.dart';
import '../sync/connection_status.dart';
import '../sync/sync_providers.dart';
import '../theme/delve_power.dart';
import 'actions.dart';
import 'platform.dart';
import 'session.dart';
import 'system.dart';
import 'wake.dart';

/// The server can power the computer off (API 34, [kPowerRevision]); false
/// until it has answered once. Without it the strip's Off stays off and the
/// Actions page has no Power off.
final powerOffSupportedProvider = Provider<bool>((ref) {
  final revision = ref.watch(
    sessionProvider.select(
      (s) => s is SessionPaired ? s.meta?.apiRevision : null,
    ),
  );
  return revision != null && revision >= kPowerRevision;
});

/// The server says when the computer booted (`/system` `host.booted_at`,
/// API 35, [kNotesRevision]): the strip's “On · 3 h 12 min” (N1115).
final bootedAtSupportedProvider = Provider<bool>((ref) {
  final revision = ref.watch(
    sessionProvider.select(
      (s) => s is SessionPaired ? s.meta?.apiRevision : null,
    ),
  );
  return revision != null && revision >= kNotesRevision;
});

/// The clock the power state counts with (tests set their own).
final powerClockProvider = Provider<DateTime Function()>((ref) => DateTime.now);

/// Told every new view: the home-screen widget draws it (W2d; main.dart sets
/// it on Android, tests and the other builds keep this no-op).
final powerWidgetSinkProvider = Provider<void Function(PowerView view)>(
  (ref) => (_) {},
);

/// How long after the server accepted a power-off or a reboot it is taken
/// as on its way – the backend's own give-up (`REBOOT_GIVE_UP_S`).
const Duration kGoingDownWindow = Duration(minutes: 3);

/// Still answering this long after a power-off was asked: it did not go
/// down (or came back) – On again.
const Duration kStillUpAfter = Duration(seconds: 30);

/// How long "On · just now" stays after the computer answers again.
const Duration kJustNow = Duration(minutes: 1);

/// How often the waking device is asked while the computer does not answer:
/// [kProbeFast] while it starts or shuts down (or the first answer is still
/// to come), [kProbeSlow] otherwise, [kProbeNone] when the device has no
/// probe (to notice one set up later).
const Duration kProbeFast = Duration(seconds: 3);
const Duration kProbeSlow = Duration(seconds: 15);
const Duration kProbeNone = Duration(minutes: 5);

/// A probe's own timeouts: shorter than a wake's, it is asked again soon.
const Duration kProbeTimeout = Duration(seconds: 5);

/// What the power state is worked out from (W2) – pure, so the strip, the
/// widget (W2d) and the tests share it.
@immutable
class PowerInputs {
  const PowerInputs({
    required this.now,
    this.live = false,
    this.failing = false,
    this.hasWaker = false,
    this.probe,
    this.probeAt,
    this.liveLostAt,
    this.quietSince,
    this.wakeAt,
    this.rebootAt,
    this.offAt,
  });

  final DateTime now;

  /// The socket is live (or the server refused the token: it answered).
  final bool live;

  /// The connection has failed at least once since it was live.
  final bool failing;

  /// A waking device is known (W1).
  final bool hasWaker;

  /// Its probe's last answer, and when it came ([probeAt], this clock).
  final PowerProbe? probe;
  final DateTime? probeAt;

  /// When the socket stopped being live (this run of the app).
  final DateTime? liveLostAt;

  /// When the probe first said "up" while the connection kept failing, the
  /// socket not having been live in this run (the computer came up from
  /// elsewhere, or Delve does not answer).
  final DateTime? quietSince;

  /// The last wake: asked here, or sent by the waking device for anyone.
  final DateTime? wakeAt;

  /// A reboot and a power-off the server accepted (from any device).
  final DateTime? rebootAt;
  final DateTime? offAt;
}

/// The state, and the moment it counts from.
@immutable
class PowerReading {
  const PowerReading(
    this.state, {
    this.since,
    this.checking = false,
    this.noProbe = false,
  });

  final DelvePowerState state;

  /// starting: when it began (the wake, the reboot, the first silence);
  /// shuttingDown: when the power-off was asked; off: since when (null:
  /// not known in this run of the app).
  final DateTime? since;

  /// unknown: the first answer is still to come.
  final bool checking;

  /// No probe to ask (no waking device, or one without a probe): the state
  /// is the connection's alone.
  final bool noProbe;

  @override
  bool operator ==(Object other) =>
      other is PowerReading &&
      other.state == state &&
      other.since == since &&
      other.checking == checking &&
      other.noProbe == noProbe;

  @override
  int get hashCode => Object.hash(state, since, checking, noProbe);

  @override
  String toString() =>
      'PowerReading(${state.name}, $since${checking ? ', checking' : ''}'
      '${noProbe ? ', no probe' : ''})';
}

bool _within(DateTime now, DateTime? at, Duration window) {
  if (at == null) return false;
  final age = now.difference(at);
  // the server's clock may be a little ahead of the phone's
  return age < window && age > const Duration(minutes: -1);
}

/// The computer's state (Components → Power components (39), “The computer's
/// state”):
///
/// - a power-off accepted in the last [kGoingDownWindow] – no wake since,
///   and not still answering [kStillUpAfter] later: Shutting down until the
///   probe no longer sees the computer (without a probe: until the
///   connection fails), then Off;
/// - the socket live: On;
/// - a wake or a reboot of the last 4 minutes: Starting;
/// - the probe: down → Off; up → Starting for 4 minutes of silence, then
///   Not answering; no answer from the Pi → Unknown;
/// - no probe: Unknown until the connection has failed, then Off (Wake
///   offered) – or, with no waking device at all, Unknown.
PowerReading derivePower(PowerInputs i) {
  final p = i.probe?.status;
  final noProbe = !i.hasWaker || p == ProbeStatus.notConfigured;

  final asked = i.offAt;
  final wokenSince =
      asked != null && i.wakeAt != null && i.wakeAt!.isAfter(asked);
  final stillUp =
      asked != null && i.live && i.now.difference(asked) > kStillUpAfter;
  if (_within(i.now, asked, kGoingDownWindow) && !wokenSince && !stillUp) {
    final offAt = asked!;
    final probeAt = i.probeAt;
    final gone =
        !i.live &&
        (noProbe
            ? i.failing
            : p == ProbeStatus.down &&
                  probeAt != null &&
                  probeAt.isAfter(offAt));
    if (gone) {
      return PowerReading(
        DelvePowerState.off,
        since: i.liveLostAt ?? offAt.add(DelvePower.powerOffDelay),
        noProbe: noProbe,
      );
    }
    return PowerReading(DelvePowerState.shuttingDown, since: offAt);
  }
  if (i.live) return const PowerReading(DelvePowerState.on);

  DateTime? starting;
  for (final at in [i.wakeAt, i.rebootAt]) {
    if (!_within(i.now, at, DelvePower.notAnsweringAfter)) continue;
    if (starting == null || at!.isAfter(starting)) starting = at;
  }
  if (starting != null) {
    return PowerReading(
      DelvePowerState.starting,
      since: starting,
      noProbe: noProbe,
    );
  }
  if (!i.hasWaker) {
    return PowerReading(
      DelvePowerState.unknown,
      checking: !i.failing,
      noProbe: true,
    );
  }
  switch (p) {
    case null:
      return const PowerReading(DelvePowerState.unknown, checking: true);
    case ProbeStatus.notConfigured:
      if (!i.failing) {
        return const PowerReading(
          DelvePowerState.unknown,
          checking: true,
          noProbe: true,
        );
      }
      return PowerReading(
        DelvePowerState.off,
        since: i.liveLostAt,
        noProbe: true,
      );
    case ProbeStatus.unreachable || ProbeStatus.refused || ProbeStatus.failed:
      return const PowerReading(DelvePowerState.unknown);
    case ProbeStatus.up:
      // the first attempt is still on its way: it answers in a moment
      if (!i.failing) {
        return const PowerReading(DelvePowerState.unknown, checking: true);
      }
      final quiet = i.liveLostAt ?? i.quietSince ?? i.now;
      return i.now.difference(quiet) < DelvePower.notAnsweringAfter
          ? PowerReading(DelvePowerState.starting, since: quiet)
          : PowerReading(DelvePowerState.notAnswering, since: quiet);
    case ProbeStatus.down:
      return PowerReading(DelvePowerState.off, since: i.liveLostAt);
  }
}

/// The next moment [derivePower] may answer differently with nothing else
/// changing (a window ending); null when there is none.
DateTime? nextPowerChange(PowerInputs i) {
  final candidates = <DateTime>[
    if (i.offAt case final at?) at.add(kGoingDownWindow),
    if (i.offAt case final at?) at.add(kStillUpAfter),
    if (i.wakeAt case final at?) at.add(DelvePower.notAnsweringAfter),
    if (i.rebootAt case final at?) at.add(DelvePower.notAnsweringAfter),
    if ((i.liveLostAt ?? i.quietSince) case final at?)
      at.add(DelvePower.notAnsweringAfter),
  ];
  DateTime? next;
  for (final at in candidates) {
    if (!at.isAfter(i.now)) continue;
    if (next == null || at.isBefore(next)) next = at;
  }
  return next;
}

/// What the power strip shows (W2): the state and what the two pills may
/// do, and the note under them.
@immutable
class PowerView {
  const PowerView({
    this.shown = false,
    this.reading = const PowerReading(DelvePowerState.unknown, checking: true),
    this.hasWaker = false,
    this.canWake = false,
    this.canOff = false,
    this.waking = false,
    this.wakeFailure,
    this.piWarning = false,
    this.justNow = false,
    this.bootedAt,
  });

  /// The strip is there: the phone, the iPhone, paired. Not on Linux (the
  /// app runs on the computer itself).
  final bool shown;
  final PowerReading reading;
  final bool hasWaker;

  /// On may be tapped: a waking device is known and the computer is off.
  final bool canWake;

  /// Off may be held: the computer is on and the server can power it off
  /// (API 34).
  final bool canOff;

  /// A wake asked here is on its way to the waking device.
  final bool waking;

  /// The last Wake from here did not go out (until the next one, or the
  /// computer answering).
  final WakeFailure? wakeFailure;

  /// A power-off the waking device did not confirm (its follow-ups may
  /// still send a wake): for [DelvePower.piWarning], while shutting down or
  /// off.
  final bool piWarning;

  /// The computer answered again within [kJustNow].
  final bool justNow;

  /// When the computer booted, while it is on (API 35; null: not known).
  final DateTime? bootedAt;

  DelvePowerState get state => reading.state;

  @override
  bool operator ==(Object other) =>
      other is PowerView &&
      other.shown == shown &&
      other.reading == reading &&
      other.hasWaker == hasWaker &&
      other.canWake == canWake &&
      other.canOff == canOff &&
      other.waking == waking &&
      other.wakeFailure == wakeFailure &&
      other.piWarning == piWarning &&
      other.justNow == justNow &&
      other.bootedAt == bootedAt;

  @override
  int get hashCode => Object.hash(
    shown,
    reading,
    hasWaker,
    canWake,
    canOff,
    waking,
    wakeFailure,
    piWarning,
    justNow,
    bootedAt,
  );
}

/// Turning the computer on and off from the phone (W2). The state comes from
/// the app's own connection, the waking device's probe (its
/// `GET /api/v1/power`, delve-infra D-70) and what the server accepted
/// (a reboot or a power-off, from any device: the Actions list). The probe is
/// asked only while the computer does not answer and the app is in front
/// (not [ConnectionPhase.offline]); [check] asks it now.
class PowerController extends Notifier<PowerView> {
  PowerProbe? _probe;
  DateTime? _probeAt;
  bool _probing = false;
  ConnectionStatus? _status;
  DateTime? _liveLostAt;
  DateTime? _quietSince;
  DateTime? _backAt;
  bool _wasLive = false;
  bool _wasFailing = false;
  Timer? _poll;
  Duration? _pollEvery;
  Timer? _deadline;

  DateTime _now() => ref.read(powerClockProvider)();

  @override
  PowerView build() {
    if (!ref.watch(platformCapsProvider).wake) return const PowerView();
    final paired = ref.watch(
      sessionProvider.select((s) => s.credentials != null),
    );
    if (!paired) return const PowerView();
    ref
      ..listen(connectionStatusProvider, (_, next) => _onStatus(next.value))
      ..listen(wakeProvider, (_, _) => _update())
      ..listen(
        actionsProvider.select(
          (v) => (
            v.list?.of(ActionName.poweroff)?.last,
            v.list?.of(ActionName.reboot)?.last,
          ),
        ),
        (_, _) => _update(),
      )
      ..listen(powerOffSupportedProvider, (_, _) => _update())
      ..listen(
        systemProvider.select((v) => v.info?.host?.bootedAt),
        (_, _) => _update(),
      )
      ..listen(bootedAtSupportedProvider, (_, next) {
        _update();
        if (next && _live(_status)) _askBoot();
      })
      ..onDispose(() {
        _poll?.cancel();
        _poll = null;
        _deadline?.cancel();
        _deadline = null;
      });
    _status = ref.read(connectionStatusProvider).value;
    _wasLive = _live(_status);
    unawaited(Future<void>.microtask(_update));
    if (_wasLive) unawaited(Future<void>.microtask(_askBoot));
    return _view();
  }

  static bool _live(ConnectionStatus? s) =>
      s != null && (s.isLive || s.phase == ConnectionPhase.authFailed);

  static bool _failing(ConnectionStatus? s) =>
      s != null &&
      !_live(s) &&
      (s.phase == ConnectionPhase.backoff || s.attempt > 0);

  void _onStatus(ConnectionStatus? s) {
    if (!ref.mounted) return;
    final now = _now();
    final live = _live(s);
    if (_wasLive && !live) {
      _liveLostAt = now;
    } else if (!_wasLive && live) {
      if (_wasFailing || _liveLostAt != null) _backAt = now;
      _liveLostAt = null;
      _quietSince = null;
      _askBoot(); // it may have booted since: “On · …” from the new time
    }
    _wasLive = live;
    _wasFailing = _failing(s);
    _status = s;
    _update(); // the computer stopped answering: the probe starts at once
  }

  /// When the computer booted (`/system`, API 35): asked once it answers.
  void _askBoot() {
    if (!ref.mounted || !ref.read(bootedAtSupportedProvider)) return;
    unawaited(
      ref
          .read(systemProvider.notifier)
          .refresh()
          .then<void>(
            (_) {},
            onError:
                (Object _) {}, // kept in the system view; the strip says “On”
          ),
    );
  }

  PowerInputs _inputs(DateTime now) {
    final wake = ref.read(wakeProvider);
    final list = ref.read(actionsProvider).list;
    DateTime? accepted(ActionName name) {
      final last = list?.of(name)?.last;
      return last != null && last.result == ActionResult.ok
          ? last.at.toLocal()
          : null;
    }

    final local = wake.step == WakeStep.sent ? wake.sentAt : null;
    final remote = _probe?.lastWakeAt?.toLocal();
    final wakeAt = switch ((local, remote)) {
      (final a?, final b?) => a.isAfter(b) ? a : b,
      (final a?, null) => a,
      (null, final b?) => b,
      (null, null) => null,
    };
    return PowerInputs(
      now: now,
      live: _live(_status),
      failing: _failing(_status),
      hasWaker: wake.target != null,
      probe: _probe,
      probeAt: _probeAt,
      liveLostAt: _liveLostAt,
      quietSince: _quietSince,
      wakeAt: wakeAt,
      rebootAt: accepted(ActionName.reboot),
      offAt: accepted(ActionName.poweroff),
    );
  }

  PowerView _view() {
    final now = _now();
    final inputs = _inputs(now);
    final reading = derivePower(inputs);
    final wake = ref.read(wakeProvider);
    final off = ref.read(actionsProvider).list?.of(ActionName.poweroff)?.last;
    final state = reading.state;
    final piWarning =
        off != null &&
        off.result == ActionResult.ok &&
        off.wakeCancel == 'failed' &&
        _within(now, off.at.toLocal(), DelvePower.piWarning) &&
        (state == DelvePowerState.shuttingDown || state == DelvePowerState.off);
    final back = _backAt;
    return PowerView(
      shown: true,
      reading: reading,
      hasWaker: wake.target != null,
      canWake:
          wake.target != null &&
          wake.step != WakeStep.sending &&
          DelvePower.canTurnOn(state),
      canOff:
          ref.read(powerOffSupportedProvider) && DelvePower.canTurnOff(state),
      waking: wake.step == WakeStep.sending,
      wakeFailure: wake.step == WakeStep.failed ? wake.failure : null,
      piWarning: piWarning,
      justNow:
          state == DelvePowerState.on &&
          back != null &&
          now.difference(back) < kJustNow,
      bootedAt:
          state == DelvePowerState.on && ref.read(bootedAtSupportedProvider)
          ? ref.read(systemProvider).info?.host?.bootedAt?.toLocal()
          : null,
    );
  }

  void _update() {
    if (!ref.mounted) return;
    final view = _view();
    if (view != state) {
      state = view;
      ref.read(powerWidgetSinkProvider)(view);
    }
    _schedule(view);
  }

  /// The probe's rhythm, and a wake-up for the next window that ends.
  void _schedule(PowerView view) {
    final now = _now();
    final s = _status;
    final want =
        view.hasWaker &&
        s != null &&
        !_live(s) &&
        s.phase != ConnectionPhase.offline;
    final Duration? every = !want
        ? null
        : _probe?.status == ProbeStatus.notConfigured
        ? kProbeNone
        : (view.reading.checking ||
              view.state == DelvePowerState.starting ||
              view.state == DelvePowerState.shuttingDown)
        ? kProbeFast
        : kProbeSlow;
    if (every != _pollEvery) {
      final started = _poll == null && every != null;
      _poll?.cancel();
      _poll = every == null
          ? null
          : Timer.periodic(every, (_) => unawaited(check()));
      _pollEvery = every;
      // the computer stopped answering, or the app came to the front
      if (started) unawaited(Future<void>.microtask(check));
    }

    _deadline?.cancel();
    _deadline = null;
    final inputs = _inputs(now);
    final candidates = <DateTime>[
      ?nextPowerChange(inputs),
      if (_backAt case final back? when now.difference(back) < kJustNow)
        back.add(kJustNow),
      if (view.piWarning)
        if (ref.read(actionsProvider).list?.of(ActionName.poweroff)?.last
            case final off?)
          off.at.toLocal().add(DelvePower.piWarning),
    ];
    DateTime? next;
    for (final at in candidates) {
      if (!at.isAfter(now)) continue;
      if (next == null || at.isBefore(next)) next = at;
    }
    if (next != null) {
      _deadline = Timer(
        next.difference(now) + const Duration(milliseconds: 50),
        _update,
      );
    }
  }

  /// Asks the waking device whether the computer answers on the LAN. Not
  /// while the socket is live unless [force]; one at a time.
  Future<void> check({bool force = false}) async {
    if (!ref.mounted || _probing) return;
    final target = ref.read(wakeProvider).target;
    if (target == null || (!force && _live(_status))) return;
    _probing = true;
    final client = WakeClient(
      target,
      adapter: ref.read(httpAdapterProvider),
      connectTimeout: kProbeTimeout,
      receiveTimeout: kProbeTimeout,
    );
    try {
      final probe = await client.power();
      if (!ref.mounted) return;
      _probe = probe;
      _probeAt = _now();
      if (probe.status == ProbeStatus.up) {
        if (_failing(_status) && _liveLostAt == null) {
          _quietSince ??= _probeAt;
        }
      } else if (probe.status.reached) {
        _quietSince = null;
      }
    } finally {
      client.close();
      _probing = false;
      _update();
    }
  }
}

final powerProvider = NotifierProvider<PowerController, PowerView>(
  PowerController.new,
);
