import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:home_widget/home_widget.dart';
import 'package:workmanager/workmanager.dart';

import '../api/api_error.dart';
import '../api/models/models.dart';
import '../api/rest_client.dart';
import '../api/wake_client.dart';
import '../data/credentials.dart';
import '../data/wake_store.dart';
import '../l10n/app_localizations.dart';
import '../push/push_message.dart';
import '../theme/delve_power.dart';
import 'power.dart';

// The home-screen widget (W2d, Android; Components → Power components (39),
// "Power tile (Android widget, 1×1)"). One tile whose label is the action.
// Dart works out what it shows and saves it as one JSON value; the native
// provider (android PowerWidget.kt) only draws it. Who draws:
//
// - the app, while it is in front: its own state (PowerController → the
//   sink set in main.dart);
// - workmanager's isolate ([powerWidgetWork]): a tap (android
//   PowerWidgetTap.kt enqueues it, [powerWidgetTap]), the 15-minute check
//   and the checks soon after a wake or a power-off, until the computer is
//   up or down. Each tap is its own isolate; what they share is the widget's
//   storage (an armed Off, its time).
// - a push ([powerWidgetOnPush]): going down, booted.
//
// Away from the app the state comes from the waking device's probe and
// whether the server answers (`GET /actions`, which also says whether a run
// would end), through the strip's own [derivePower].

/// The widget's provider, as home_widget finds it.
const String kPowerWidgetProvider = 'hu.csakos.delve.PowerWidget';

/// What the tile shows: one JSON value, written at once (two writers in one
/// isolate cannot mix their fields).
const String kPowerTileKey = 'power.tile';

const String _kWakeAt = 'power.wakeAt';
const String _kOffAt = 'power.offAt';
const String _kQuietSince = 'power.quietSince';
const String _kArmedAt = 'power.armedAt';
const String _kArmedRuns = 'power.armedRuns';
const String _kWakeFailedAt = 'power.wakeFailedAt';

const String _kTask = 'delve.power';
const String _kSoon = 'delve.power.soon';

/// A tap's task (android PowerWidgetTap.kt): its input is the tap's Uri
/// (`uri`) and when it came (`at`, epoch ms).
const String kPowerTapTask = 'delve.power.tap';

/// A tap as workmanager hands it over: the tile's Uri and when the finger
/// came down (the engine starts a moment later). Null: not a tap.
({Uri? uri, DateTime? at})? powerTapOf(
  String task,
  Map<String, dynamic>? input,
) {
  if (task != kPowerTapTask) return null;
  final uri = input?['uri'];
  final at = input?['at'];
  return (
    uri: uri is String ? Uri.tryParse(uri) : null,
    at: at is int && at > 0 ? DateTime.fromMillisecondsSinceEpoch(at) : null,
  );
}

/// The seconds an Off armed at [at] still shows at [now] ("Again · 4" … 1);
/// 0 once the 4 s are over.
int armedLeft(DateTime at, DateTime now) {
  final left = DelvePower.tileArmed - now.difference(at);
  if (left <= Duration.zero) return 0;
  return (left.inMilliseconds / 1000).ceil().clamp(1, 4);
}

/// The probe's and the server's timeouts away from the app.
const Duration kPowerWidgetTimeout = Duration(seconds: 5);

/// While the tile shows Starting or Shutting down, the next check.
const Duration kPowerWidgetSoon = Duration(seconds: 30);

/// The tile (DS 39): what the computer can be asked to do, or what it is
/// doing.
enum PowerTileKind {
  /// The computer is off: "On" on K1.
  turnOn,

  /// It is starting: a ring and the time since.
  starting,

  /// It is on: "Off", the `ok` dot.
  turnOff,

  /// Off was tapped: "Again · 4" on `alert-fg`.
  armed,

  /// It is going down.
  shuttingDown,

  /// The probe sees it, Delve does not answer: "No answer".
  notAnswering,

  /// The waking device does not answer: "Check".
  unknown,

  /// A tap's check is on its way.
  checking,

  /// A wake from the tile did not go out (4 s).
  wakeFailed,
}

/// What a tap does (the Uri the native side puts on the tile): a background
/// call (`power`) or the app opening on a page (`open`).
abstract final class PowerTileTap {
  static final Uri wake = Uri.parse('delve://power/wake');
  static final Uri check = Uri.parse('delve://power/check');
  static final Uri arm = Uri.parse('delve://power/arm');
  static final Uri off = Uri.parse('delve://power/off');
  static final Uri connectionLog = Uri.parse('delve://open/connection');
  static final Uri more = Uri.parse('delve://open/more');
}

@immutable
class PowerTile {
  const PowerTile(
    this.kind, {
    this.since,
    this.left = 0,
    this.stopsRun = false,
  });

  final PowerTileKind kind;

  /// starting: when it began (the tile's Chronometer counts from it).
  final DateTime? since;

  /// armed: the seconds left (4 … 1).
  final int left;

  /// armed: a run is active – powering off stops it.
  final bool stopsRun;

  /// The two-line size (11 / 13 sp, the icon 24, the gap 4).
  bool get small =>
      kind == PowerTileKind.shuttingDown ||
      (kind == PowerTileKind.armed && stopsRun);

  String label(AppLocalizations l) => switch (kind) {
    PowerTileKind.turnOn => l.powerTileOn,
    PowerTileKind.starting => '',
    PowerTileKind.turnOff => l.powerTileOff,
    PowerTileKind.armed =>
      stopsRun
          ? '${l.powerTileStopsRun}\n${l.powerTileAgain(left)}'
          : l.powerTileAgain(left),
    PowerTileKind.shuttingDown => l.powerTileShuttingDown,
    PowerTileKind.notAnswering => l.powerTileNoAnswer,
    PowerTileKind.unknown => l.powerTileCheck,
    PowerTileKind.checking => l.powerTileChecking,
    PowerTileKind.wakeFailed => l.powerTileWakeFailed,
  };

  /// The state and the action, for TalkBack.
  String description(AppLocalizations l) => switch (kind) {
    PowerTileKind.turnOn => l.powerTileDescOff,
    PowerTileKind.starting => l.powerTileDescStarting,
    PowerTileKind.turnOff => l.powerTileDescOn,
    PowerTileKind.armed =>
      stopsRun ? l.powerTileDescArmedRun : l.powerTileDescArmed,
    PowerTileKind.shuttingDown => l.powerTileDescShuttingDown,
    PowerTileKind.notAnswering => l.powerTileDescNoAnswer,
    PowerTileKind.unknown => l.powerTileDescUnknown,
    PowerTileKind.checking => l.powerTileDescChecking,
    PowerTileKind.wakeFailed => l.powerTileDescWakeFailed,
  };

  /// null: a tap does nothing (checking).
  Uri? get tap => switch (kind) {
    PowerTileKind.turnOn => PowerTileTap.wake,
    PowerTileKind.starting ||
    PowerTileKind.shuttingDown ||
    PowerTileKind.unknown => PowerTileTap.check,
    PowerTileKind.turnOff => PowerTileTap.arm,
    PowerTileKind.armed => PowerTileTap.off,
    PowerTileKind.notAnswering => PowerTileTap.connectionLog,
    PowerTileKind.wakeFailed => PowerTileTap.more,
    PowerTileKind.checking => null,
  };

  /// What the native side reads (PowerWidget.kt).
  Map<String, Object?> toJson(AppLocalizations l) => {
    'kind': kind.name,
    'label': label(l),
    'desc': description(l),
    'tap': tap?.toString() ?? '',
    'since': since?.millisecondsSinceEpoch ?? 0,
    'small': small,
  };

  @override
  bool operator ==(Object other) =>
      other is PowerTile &&
      other.kind == kind &&
      other.since == since &&
      other.left == left &&
      other.stopsRun == stopsRun;

  @override
  int get hashCode => Object.hash(kind, since, left, stopsRun);

  @override
  String toString() => 'PowerTile(${kind.name}, $since, $left, $stopsRun)';
}

/// What the widget keeps between its isolates (home_widget's storage).
@immutable
class PowerMemory {
  const PowerMemory({
    this.wakeAt,
    this.offAt,
    this.quietSince,
    this.armedAt,
    this.armedRuns = false,
    this.wakeFailedAt,
  });

  /// A wake from the tile (the waking device's own `last_wake_at` covers
  /// the others).
  final DateTime? wakeAt;

  /// A power-off from the tile, or a power push (any device).
  final DateTime? offAt;

  /// The probe said "up" while the server did not answer, since then.
  final DateTime? quietSince;

  /// Off tapped (4 s), and whether a run would end.
  final DateTime? armedAt;
  final bool armedRuns;

  final DateTime? wakeFailedAt;
}

bool _within(DateTime now, DateTime? at, Duration window) {
  if (at == null) return false;
  final age = now.difference(at);
  return age >= Duration.zero && age < window;
}

/// The tile for [reading] (DS 39): a tap's own checking, a failed wake and an
/// armed Off come first, for as long as each lasts.
PowerTile tileFor(
  PowerReading reading, {
  required DateTime now,
  DateTime? armedAt,
  bool armedRuns = false,
  DateTime? wakeFailedAt,
}) {
  if (_within(now, wakeFailedAt, DelvePower.tileWakeFailed)) {
    return const PowerTile(PowerTileKind.wakeFailed);
  }
  switch (reading.state) {
    case DelvePowerState.on:
      if (armedAt != null && _within(now, armedAt, DelvePower.tileArmed)) {
        final left = DelvePower.tileArmed - now.difference(armedAt);
        return PowerTile(
          PowerTileKind.armed,
          left: (left.inMilliseconds / 1000).ceil().clamp(1, 4),
          stopsRun: armedRuns,
        );
      }
      return const PowerTile(PowerTileKind.turnOff);
    case DelvePowerState.off:
      return const PowerTile(PowerTileKind.turnOn);
    case DelvePowerState.starting:
      return PowerTile(PowerTileKind.starting, since: reading.since);
    case DelvePowerState.shuttingDown:
      return const PowerTile(PowerTileKind.shuttingDown);
    case DelvePowerState.notAnswering:
      return const PowerTile(PowerTileKind.notAnswering);
    case DelvePowerState.unknown:
      return reading.checking
          ? const PowerTile(PowerTileKind.checking)
          : const PowerTile(PowerTileKind.unknown);
  }
}

DateTime? _later(DateTime? a, DateTime? b) {
  if (a == null) return b;
  if (b == null) return a;
  return a.isAfter(b) ? a : b;
}

DateTime? _accepted(ActionList? list, ActionName name) {
  final last = list?.of(name)?.last;
  return last != null && last.result == ActionResult.ok
      ? last.at.toLocal()
      : null;
}

/// The strip's inputs away from the app: [live] – the server answered now;
/// [probe] – the waking device's answer now (null: none known); [actions] –
/// the server's list (a power-off or a reboot from any device).
PowerInputs widgetInputs({
  required DateTime now,
  required bool hasWaker,
  required bool live,
  PowerProbe? probe,
  ActionList? actions,
  PowerMemory memory = const PowerMemory(),
}) => PowerInputs(
  now: now,
  live: live,
  failing: !live,
  hasWaker: hasWaker,
  probe: probe,
  probeAt: probe == null ? null : now,
  quietSince: memory.quietSince,
  wakeAt: _later(memory.wakeAt, probe?.lastWakeAt?.toLocal()),
  rebootAt: _accepted(actions, ActionName.reboot),
  offAt: _later(memory.offAt, _accepted(actions, ActionName.poweroff)),
);

/// Since when the computer has been up without Delve answering: kept while
/// the probe says "up" and the server is silent; cleared when it answers or
/// the probe says "down"; unchanged when the probe did not answer.
DateTime? nextQuietSince(
  DateTime? was, {
  required DateTime now,
  required bool live,
  PowerProbe? probe,
}) {
  if (live) return null;
  final status = probe?.status;
  if (status == ProbeStatus.up) return was ?? now;
  if (status != null && status.reached) return null;
  return was;
}

/// Where a tap on the tile opens the app (Not answering → the Connection
/// log; Wake failed → More).
enum PowerWidgetPlace { more, connectionLog }

PowerWidgetPlace? widgetPlace(Uri? uri) {
  if (uri == null || uri.scheme != 'delve' || uri.host != 'open') return null;
  return switch (uri.path) {
    '/connection' => PowerWidgetPlace.connectionLog,
    '/more' => PowerWidgetPlace.more,
    _ => null,
  };
}

// --- the storage and the drawing (home_widget) -----------------------------

AppLocalizations get _l => lookupAppLocalizations(const Locale('en'));

Future<DateTime?> _time(String key) async {
  final ms = int.tryParse(await HomeWidget.getWidgetData<String>(key) ?? '');
  return ms == null || ms <= 0 ? null : DateTime.fromMillisecondsSinceEpoch(ms);
}

Future<void> _setTime(String key, DateTime? at) =>
    HomeWidget.saveWidgetData<String>(
      key,
      '${at?.millisecondsSinceEpoch ?? 0}',
    );

Future<PowerMemory> _memory() async => PowerMemory(
  wakeAt: await _time(_kWakeAt),
  offAt: await _time(_kOffAt),
  quietSince: await _time(_kQuietSince),
  armedAt: await _time(_kArmedAt),
  armedRuns: await HomeWidget.getWidgetData<String>(_kArmedRuns) == '1',
  wakeFailedAt: await _time(_kWakeFailedAt),
);

/// The tile, drawn. The save is the first thing done: two draws in one
/// isolate land in the order they were asked.
Future<void> _draw(PowerTile tile) async {
  await HomeWidget.saveWidgetData<String>(
    kPowerTileKey,
    jsonEncode(tile.toJson(_l)),
  );
  await HomeWidget.updateWidget(qualifiedAndroidName: kPowerWidgetProvider);
}

/// A check in [after] (workmanager, one at a time: a newer one replaces it).
Future<void> _soon(Duration after) async {
  try {
    await Workmanager().registerOneOffTask(
      _kSoon,
      _kSoon,
      initialDelay: after,
      constraints: Constraints(networkType: NetworkType.connected),
      existingWorkPolicy: ExistingWorkPolicy.replace,
    );
  } on Object catch (e) {
    debugPrint('power widget: soon: $e');
  }
}

Future<PowerProbe?> _probe(WakeTarget? target) async {
  if (target == null) return null;
  final client = WakeClient(
    target,
    connectTimeout: kPowerWidgetTimeout,
    receiveTimeout: kPowerWidgetTimeout,
  );
  try {
    return await client.power();
  } finally {
    client.close();
  }
}

/// Whether the server answers, and its actions list.
Future<({bool live, ActionList? list})> _ask(Credentials? creds) async {
  if (creds == null) return (live: false, list: null);
  final api = DelveApi(
    server: creds.server,
    token: creds.token,
    connectTimeout: kPowerWidgetTimeout,
    receiveTimeout: kPowerWidgetTimeout,
  );
  try {
    return (live: true, list: await api.actions());
  } on ApiUnreachable {
    return (live: false, list: null);
  } on ApiError {
    return (live: true, list: null); // it answered, even if not this
  } on Object {
    return (live: false, list: null);
  } finally {
    api.close();
  }
}

/// Asks the waking device and the server, works the state out and draws it
/// ([checking]: "Checking…" first – a tap). While it starts or shuts down,
/// the next check comes soon.
Future<void> _refresh({bool checking = false}) async {
  if (checking) await _draw(const PowerTile(PowerTileKind.checking));
  final target = await SecureWakeStore().read();
  final creds = await SecureCredentialStore().read();
  final (probe, answer) = await (_probe(target), _ask(creds)).wait;
  final now = DateTime.now();
  final was = await _memory();
  final quiet = nextQuietSince(
    was.quietSince,
    now: now,
    live: answer.live,
    probe: probe,
  );
  if (quiet != was.quietSince) await _setTime(_kQuietSince, quiet);
  final memory = PowerMemory(
    wakeAt: was.wakeAt,
    offAt: was.offAt,
    quietSince: quiet,
    armedAt: was.armedAt,
    armedRuns: was.armedRuns,
    wakeFailedAt: was.wakeFailedAt,
  );
  final reading = derivePower(
    widgetInputs(
      now: now,
      hasWaker: target != null,
      live: answer.live,
      probe: probe,
      actions: answer.list,
      memory: memory,
    ),
  );
  await _draw(
    tileFor(
      reading,
      now: now,
      armedAt: memory.armedAt,
      armedRuns: memory.armedRuns,
      wakeFailedAt: memory.wakeFailedAt,
    ),
  );
  if (reading.state == DelvePowerState.starting ||
      reading.state == DelvePowerState.shuttingDown) {
    await _soon(kPowerWidgetSoon);
  }
}

Future<void> _wake() async {
  final target = await SecureWakeStore().read();
  if (target == null) return _refresh(checking: true);
  final at = DateTime.now();
  await _setTime(_kWakeAt, at);
  await _draw(PowerTile(PowerTileKind.starting, since: at));
  final client = WakeClient(target);
  try {
    await client.wake();
    await _soon(const Duration(minutes: 1)); // the boot push is quicker
  } on Object catch (e) {
    debugPrint('power widget: wake: $e');
    await _setTime(_kWakeAt, null);
    await _setTime(_kWakeFailedAt, DateTime.now());
    await _draw(const PowerTile(PowerTileKind.wakeFailed));
    await Future<void>.delayed(DelvePower.tileWakeFailed);
    await _refresh();
  } finally {
    client.close();
  }
}

Future<bool> _stillArmed(DateTime at) async =>
    (await _time(_kArmedAt))?.millisecondsSinceEpoch ==
    at.millisecondsSinceEpoch;

Future<void> _until(DateTime at) async {
  final wait = at.difference(DateTime.now());
  if (wait > Duration.zero) await Future<void>.delayed(wait);
}

/// Off tapped at [tapped]: "Again · 4" counting down from the tap; a second
/// tap within 4 s powers off ([_off]). Whether a run would end comes from
/// the server meanwhile.
Future<void> _arm(DateTime? tapped) async {
  final now = DateTime.now();
  final at = tapped == null || tapped.isAfter(now) ? now : tapped;
  final first = armedLeft(at, now);
  if (first == 0) return; // the engine took longer than the window
  await _setTime(_kArmedAt, at);
  await HomeWidget.saveWidgetData<String>(_kArmedRuns, '0');
  await _draw(PowerTile(PowerTileKind.armed, left: first));
  var stopsRun = false;
  final creds = await SecureCredentialStore().read();
  unawaited(
    _ask(creds).then((answer) async {
      if ((answer.list?.activeRuns ?? 0) == 0) return;
      if (!await _stillArmed(at)) return;
      stopsRun = true;
      await HomeWidget.saveWidgetData<String>(_kArmedRuns, '1');
      final left = armedLeft(at, DateTime.now());
      if (left == 0) return;
      await _draw(PowerTile(PowerTileKind.armed, left: left, stopsRun: true));
    }),
  );
  for (var left = first - 1; left >= 1; left--) {
    await _until(at.add(Duration(seconds: 4 - left)));
    if (!await _stillArmed(at)) return;
    await _draw(PowerTile(PowerTileKind.armed, left: left, stopsRun: stopsRun));
  }
  await _until(at.add(DelvePower.tileArmed));
  if (!await _stillArmed(at)) return;
  await _setTime(_kArmedAt, null);
  await _draw(const PowerTile(PowerTileKind.turnOff));
}

/// The armed tile tapped at [tapped]: powers off (`force` when a run would
/// end). Later than 4 s after the first tap it arms again.
Future<void> _off(DateTime? tapped) async {
  final memory = await _memory();
  final armed = memory.armedAt;
  final at = tapped ?? DateTime.now();
  if (!_within(at, armed, DelvePower.tileArmed)) return _arm(tapped);
  await _setTime(_kArmedAt, null); // the countdown stops
  await _draw(const PowerTile(PowerTileKind.shuttingDown));
  final creds = await SecureCredentialStore().read();
  if (creds == null) return _refresh();
  final api = DelveApi(
    server: creds.server,
    token: creds.token,
    connectTimeout: kPowerWidgetTimeout,
  );
  try {
    final row = await api.runAction(
      ActionName.poweroff,
      force: memory.armedRuns,
    );
    if (row.last?.result != ActionResult.ok) {
      await _refresh();
      return;
    }
    await _setTime(_kOffAt, DateTime.now());
    await _draw(const PowerTile(PowerTileKind.shuttingDown));
    await _soon(DelvePower.powerOffDelay + kPowerWidgetSoon);
  } on Object catch (e) {
    debugPrint('power widget: power-off: $e');
    await _refresh();
  } finally {
    api.close();
  }
}

// --- the entry points ------------------------------------------------------

/// At the start of the app (the main app only): workmanager's entry point
/// (the taps and the checks), the 15-minute check, and a fresh tile. Android only – elsewhere it does
/// nothing.
Future<void> setUpPowerWidget() async {
  if (defaultTargetPlatform != TargetPlatform.android) return;
  try {
    await Workmanager().initialize(powerWidgetWork);
    await Workmanager().registerPeriodicTask(
      _kTask,
      _kTask,
      frequency: DelvePower.tileRefresh,
      constraints: Constraints(networkType: NetworkType.connected),
      existingWorkPolicy: ExistingPeriodicWorkPolicy.keep,
    );
    await _refresh();
  } on Object catch (e) {
    debugPrint('power widget: $e');
  }
}

/// A tap on the tile ([at]: when the finger came down), in workmanager's
/// isolate.
Future<void> powerWidgetTap(Uri? uri, {DateTime? at}) async {
  try {
    switch (uri?.path) {
      case '/wake':
        await _wake();
      case '/arm':
        await _arm(at);
      case '/off':
        await _off(at);
      default: // check, and the tiles of older builds
        await _refresh(checking: true);
    }
  } on Object catch (e) {
    debugPrint('power widget: tap: $e');
  }
}

/// workmanager's isolate: a tap, the 15-minute check and the soon ones.
/// Done when Dart is done – the worker keeps the process until then.
@pragma('vm:entry-point')
void powerWidgetWork() {
  Workmanager().executeTask((task, input) async {
    if (powerTapOf(task, input) case final tap?) {
      await powerWidgetTap(tap.uri, at: tap.at);
      return true;
    }
    try {
      await _refresh();
    } on Object catch (e) {
      debugPrint('power widget: check: $e');
    }
    return true;
  });
}

/// What a power or a boot push does to the tile ([handlePush]).
typedef PowerWidgetPush =
    Future<void> Function(PushMessage push, {required bool foreground});

/// Going down: Shutting down at once, and a check once it should be off. In
/// front, the app's own state draws the tile – only the moment is kept.
/// Booted (away from the app): a check, which finds Delve answering.
Future<void> powerWidgetOnPush(
  PushMessage push, {
  required bool foreground,
}) async {
  if (defaultTargetPlatform != TargetPlatform.android) return;
  try {
    switch (push) {
      case PowerPush(:final inS):
        await _setTime(_kOffAt, DateTime.now());
        if (foreground) return;
        await _draw(const PowerTile(PowerTileKind.shuttingDown));
        await _soon(Duration(seconds: inS) + kPowerWidgetSoon);
      case BootPush():
        if (!foreground) await _refresh();
      default:
        break;
    }
  } on Object catch (e) {
    debugPrint('power widget: push: $e');
  }
}

/// The app's own state, drawn while the app is in front (PowerController,
/// through [powerWidgetSinkProvider]): it knows sooner than the widget's
/// own checks. Not while it is still checking.
Future<void> syncPowerWidget(PowerView view) async {
  if (defaultTargetPlatform != TargetPlatform.android || !view.shown) return;
  if (view.reading.checking) return;
  final life = WidgetsBinding.instance.lifecycleState;
  if (life != AppLifecycleState.resumed) return;
  try {
    final memory = await _memory();
    await _draw(
      tileFor(
        view.reading,
        now: DateTime.now(),
        armedAt: memory.armedAt,
        armedRuns: memory.armedRuns,
        wakeFailedAt: memory.wakeFailedAt,
      ),
    );
  } on Object catch (e) {
    debugPrint('power widget: sync: $e');
  }
}

/// A tap on the tile that opened the app (Not answering, Wake failed): at
/// the start, or later while it runs.
void listenForWidgetLaunches(void Function(PowerWidgetPlace place) onPlace) {
  if (defaultTargetPlatform != TargetPlatform.android) return;
  void take(Uri? uri) {
    if (widgetPlace(uri) case final place?) onPlace(place);
  }

  HomeWidget.widgetClicked.listen(take, onError: (Object _) {});
  // the activity is attached once the first frame is up
  WidgetsBinding.instance.addPostFrameCallback((_) {
    unawaited(
      HomeWidget.initiallyLaunchedFromHomeWidget().then(
        take,
        onError: (Object _) {},
      ),
    );
  });
}
