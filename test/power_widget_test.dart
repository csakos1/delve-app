import 'dart:convert';

import 'package:delve/api/models/models.dart';
import 'package:delve/app/power.dart';
import 'package:delve/app/power_widget.dart';
import 'package:delve/l10n/app_localizations.dart';
import 'package:delve/push/background.dart';
import 'package:delve/push/local_notifications.dart';
import 'package:delve/push/notification_spec.dart';
import 'package:delve/push/push_message.dart';
import 'package:delve/theme/delve_power.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

// W2d: the home-screen tile's Dart side – what it shows for each state, how
// the state is worked out away from the app, the power push, and where a tap
// opens the app. The drawing itself (PowerWidget.kt) is checked on the phone.

final DateTime t0 = DateTime(2026, 12, 12, 1, 0);

const PowerReading readingOn = PowerReading(DelvePowerState.on);
const PowerReading readingOff = PowerReading(DelvePowerState.off);

PowerProbe probe(ProbeStatus s, {DateTime? lastWakeAt}) =>
    PowerProbe(s, lastWakeAt: lastWakeAt);

ActionList actionsWith({DateTime? offAt, DateTime? rebootAt, int runs = 0}) {
  ActionRow row(ActionName name, DateTime? at) => ActionRow(
    name: name.wire,
    last: at == null ? null : ActionLast(at: at, result: ActionResult.ok),
  );
  return ActionList(
    actions: [
      row(ActionName.reboot, rebootAt),
      row(ActionName.poweroff, offAt),
    ],
    activeRuns: runs,
  );
}

class _Notes implements Notifications {
  final shown = <NotificationSpec>[];

  @override
  Future<void> show(NotificationSpec spec) async => shown.add(spec);

  @override
  Future<void> cancel(int id) async {}

  @override
  Future<void> cancelAll() async {}
}

void main() {
  final l = lookupAppLocalizations(const Locale('en'));

  group('the tile for each state (DS 39)', () {
    test('the label is the action, the tap follows it', () {
      final cases = <PowerReading, (PowerTileKind, String, Uri?)>{
        readingOff: (PowerTileKind.turnOn, 'On', PowerTileTap.wake),
        readingOn: (PowerTileKind.turnOff, 'Off', PowerTileTap.arm),
        const PowerReading(DelvePowerState.shuttingDown): (
          PowerTileKind.shuttingDown,
          'Shutting down',
          PowerTileTap.check,
        ),
        const PowerReading(DelvePowerState.notAnswering): (
          PowerTileKind.notAnswering,
          'No answer',
          PowerTileTap.connectionLog,
        ),
        const PowerReading(DelvePowerState.unknown): (
          PowerTileKind.unknown,
          'Check',
          PowerTileTap.check,
        ),
        const PowerReading(DelvePowerState.unknown, checking: true): (
          PowerTileKind.checking,
          'Checking…',
          null,
        ),
      };
      for (final MapEntry(key: reading, value: (kind, label, tap))
          in cases.entries) {
        final tile = tileFor(reading, now: t0);
        expect(tile.kind, kind, reason: '$reading');
        expect(tile.label(l), label, reason: '$reading');
        expect(tile.tap, tap, reason: '$reading');
      }
    });

    test('starting counts from its start; the label is the Chronometer', () {
      final since = t0.subtract(const Duration(seconds: 42));
      final tile = tileFor(
        PowerReading(DelvePowerState.starting, since: since),
        now: t0,
      );
      expect(tile.kind, PowerTileKind.starting);
      expect(tile.since, since);
      expect(tile.tap, PowerTileTap.check);
      final json = tile.toJson(l);
      expect(json['since'], since.millisecondsSinceEpoch);
      expect(json['label'], '');
    });

    test('armed: "Again · 4" counting down for 4 s, then "Off" again', () {
      PowerTile at(Duration after, {bool runs = false}) =>
          tileFor(readingOn, now: t0.add(after), armedAt: t0, armedRuns: runs);
      expect(at(Duration.zero).kind, PowerTileKind.armed);
      expect(at(Duration.zero).left, 4);
      expect(at(Duration.zero).label(l), 'Again · 4');
      expect(at(Duration.zero).tap, PowerTileTap.off);
      expect(at(const Duration(milliseconds: 1200)).left, 3);
      expect(at(const Duration(milliseconds: 3900)).left, 1);
      expect(at(const Duration(seconds: 4)).kind, PowerTileKind.turnOff);
      // a clock that went back does not arm it
      expect(
        tileFor(
          readingOn,
          now: t0,
          armedAt: t0.add(const Duration(seconds: 2)),
        ).kind,
        PowerTileKind.turnOff,
      );
    });

    test('armed with a run active: two lines, "Stops a run" first', () {
      final tile = tileFor(readingOn, now: t0, armedAt: t0, armedRuns: true);
      expect(tile.stopsRun, isTrue);
      expect(tile.small, isTrue);
      expect(tile.label(l), 'Stops a run\nAgain · 4');
      expect(tile.description(l), contains('a run is active'));
      expect(tileFor(readingOn, now: t0, armedAt: t0).small, isFalse);
    });

    test('an armed Off means nothing once the computer is not on', () {
      expect(
        tileFor(readingOff, now: t0, armedAt: t0).kind,
        PowerTileKind.turnOn,
      );
    });

    test('a failed wake shows for 4 s, then the state', () {
      expect(
        tileFor(readingOff, now: t0, wakeFailedAt: t0).kind,
        PowerTileKind.wakeFailed,
      );
      expect(
        tileFor(readingOff, now: t0, wakeFailedAt: t0).tap,
        PowerTileTap.more,
      );
      expect(
        tileFor(
          readingOff,
          now: t0.add(DelvePower.tileWakeFailed),
          wakeFailedAt: t0,
        ).kind,
        PowerTileKind.turnOn,
      );
    });

    test('shutting down is the two-line size; descriptions say the action', () {
      expect(const PowerTile(PowerTileKind.shuttingDown).small, isTrue);
      expect(
        const PowerTile(PowerTileKind.turnOff).description(l),
        'Computer is on. Turn off.',
      );
      expect(
        const PowerTile(PowerTileKind.turnOn).description(l),
        'Computer is off. Turn on.',
      );
      expect(
        const PowerTile(PowerTileKind.armed, left: 4).description(l),
        'Turn-off armed. Tap again to power off.',
      );
    });

    test('the native side gets one JSON value', () {
      final json = jsonDecode(
        jsonEncode(const PowerTile(PowerTileKind.turnOff).toJson(l)),
      );
      expect(json, {
        'kind': 'turnOff',
        'label': 'Off',
        'desc': 'Computer is on. Turn off.',
        'tap': 'delve://power/arm',
        'since': 0,
        'small': false,
      });
      expect(const PowerTile(PowerTileKind.checking).toJson(l)['tap'], isEmpty);
    });
  });

  group('the state away from the app', () {
    PowerReading read({
      required bool live,
      PowerProbe? p,
      ActionList? actions,
      PowerMemory memory = const PowerMemory(),
      DateTime? now,
      bool hasWaker = true,
    }) => derivePower(
      widgetInputs(
        now: now ?? t0,
        hasWaker: hasWaker,
        live: live,
        probe: p,
        actions: actions,
        memory: memory,
      ),
    );

    test('the server answers: On', () {
      expect(read(live: true, p: probe(ProbeStatus.up)).state, readingOn.state);
    });

    test('no answer, the probe says down: Off', () {
      expect(
        read(live: false, p: probe(ProbeStatus.down)).state,
        readingOff.state,
      );
    });

    test(
      'no answer, the probe says up: Starting, Not answering after 4 min',
      () {
        final quiet = t0.subtract(const Duration(minutes: 1));
        final starting = read(
          live: false,
          p: probe(ProbeStatus.up),
          memory: PowerMemory(quietSince: quiet),
        );
        expect(starting.state, DelvePowerState.starting);
        expect(starting.since, quiet);
        expect(
          read(
            live: false,
            p: probe(ProbeStatus.up),
            memory: PowerMemory(
              quietSince: t0.subtract(const Duration(minutes: 5)),
            ),
          ).state,
          DelvePowerState.notAnswering,
        );
      },
    );

    test('the waking device does not answer: Unknown', () {
      expect(
        read(live: false, p: probe(ProbeStatus.unreachable)).state,
        DelvePowerState.unknown,
      );
      expect(
        tileFor(
          read(live: false, p: probe(ProbeStatus.unreachable)),
          now: t0,
        ).kind,
        PowerTileKind.unknown,
      );
    });

    test("a wake from anywhere (the probe's last_wake_at): Starting", () {
      final woke = t0.subtract(const Duration(seconds: 50));
      final r = read(
        live: false,
        p: probe(ProbeStatus.down, lastWakeAt: woke.toUtc()),
      );
      expect(r.state, DelvePowerState.starting);
      expect(r.since, woke);
    });

    test('a wake from the tile: Starting', () {
      final r = read(
        live: false,
        p: probe(ProbeStatus.down),
        memory: PowerMemory(wakeAt: t0.subtract(const Duration(seconds: 5))),
      );
      expect(r.state, DelvePowerState.starting);
    });

    test('a power-off (a push, the tile): Shutting down until it is down', () {
      final asked = t0.subtract(const Duration(seconds: 20));
      final memory = PowerMemory(offAt: asked);
      expect(
        read(live: true, p: probe(ProbeStatus.up), memory: memory).state,
        DelvePowerState.shuttingDown,
      );
      expect(
        read(live: false, p: probe(ProbeStatus.up), memory: memory).state,
        DelvePowerState.shuttingDown,
      );
      expect(
        read(live: false, p: probe(ProbeStatus.down), memory: memory).state,
        DelvePowerState.off,
      );
    });

    test('a power-off from another device comes from the actions list', () {
      final asked = t0.subtract(const Duration(seconds: 20));
      expect(
        read(
          live: false,
          p: probe(ProbeStatus.up),
          actions: actionsWith(offAt: asked.toUtc()),
        ).state,
        DelvePowerState.shuttingDown,
      );
    });

    test('an old power-off is forgotten', () {
      expect(
        read(
          live: true,
          p: probe(ProbeStatus.up),
          memory: PowerMemory(offAt: t0.subtract(const Duration(hours: 3))),
        ).state,
        DelvePowerState.on,
      );
    });

    test('no waking device: Unknown, whatever else', () {
      expect(read(live: false, hasWaker: false).state, DelvePowerState.unknown);
    });
  });

  group('since when it has been up without answering', () {
    test('set on the first "up" without an answer, then kept', () {
      expect(
        nextQuietSince(
          null,
          now: t0,
          live: false,
          probe: probe(ProbeStatus.up),
        ),
        t0,
      );
      final was = t0.subtract(const Duration(minutes: 2));
      expect(
        nextQuietSince(was, now: t0, live: false, probe: probe(ProbeStatus.up)),
        was,
      );
    });

    test('cleared by an answer or a "down"; kept when the Pi is silent', () {
      final was = t0.subtract(const Duration(minutes: 2));
      expect(
        nextQuietSince(was, now: t0, live: true, probe: probe(ProbeStatus.up)),
        isNull,
      );
      expect(
        nextQuietSince(
          was,
          now: t0,
          live: false,
          probe: probe(ProbeStatus.down),
        ),
        isNull,
      );
      expect(
        nextQuietSince(
          was,
          now: t0,
          live: false,
          probe: probe(ProbeStatus.unreachable),
        ),
        was,
      );
      expect(nextQuietSince(was, now: t0, live: false), was);
    });
  });

  group('where a tap opens the app', () {
    test('Not answering: the Connection log; Wake failed: More', () {
      expect(
        widgetPlace(PowerTileTap.connectionLog),
        PowerWidgetPlace.connectionLog,
      );
      expect(widgetPlace(PowerTileTap.more), PowerWidgetPlace.more);
    });

    test('anything else: nowhere', () {
      expect(widgetPlace(null), isNull);
      expect(widgetPlace(PowerTileTap.wake), isNull);
      expect(widgetPlace(Uri.parse('delve://open/elsewhere')), isNull);
      expect(widgetPlace(Uri.parse('https://open/more')), isNull);
    });
  });

  group('a tap, as workmanager hands it over (W2d-fix)', () {
    test('the tap task carries the Uri and when the finger came down', () {
      final at = t0.millisecondsSinceEpoch;
      final tap = powerTapOf(kPowerTapTask, {
        'uri': 'delve://power/arm',
        'at': at,
      })!;
      expect(tap.uri, PowerTileTap.arm);
      expect(tap.at, t0);
    });

    test('the checks are not taps; a broken input still is one', () {
      expect(powerTapOf('delve.power', null), isNull);
      expect(
        powerTapOf('delve.power.soon', {'uri': 'delve://power/off'}),
        isNull,
      );
      final bare = powerTapOf(kPowerTapTask, null)!;
      expect((bare.uri, bare.at), (null, null));
      final odd = powerTapOf(kPowerTapTask, {'uri': 7, 'at': 'soon'})!;
      expect((odd.uri, odd.at), (null, null));
    });

    test('"Again" counts from the tap, not from when Dart started', () {
      expect(armedLeft(t0, t0), 4);
      expect(armedLeft(t0, t0.add(const Duration(milliseconds: 1200))), 3);
      expect(armedLeft(t0, t0.add(const Duration(milliseconds: 3999))), 1);
      expect(armedLeft(t0, t0.add(const Duration(seconds: 4))), 0);
      expect(armedLeft(t0, t0.add(const Duration(seconds: 9))), 0);
      // a clock that went back: still the whole window
      expect(armedLeft(t0, t0.subtract(const Duration(seconds: 2))), 4);
    });
  });

  group('the power push (API 34)', () {
    Map<String, Object?> data({String state = 'down', String inS = '10'}) => {
      'kind': 'system',
      'event': 'power',
      'state': state,
      'in_s': inS,
      'at': '2026-12-12T00:00:00+00:00',
    };

    test('parsed; anything but "down" is ignored', () {
      final p = PushMessage.parse(data())! as PowerPush;
      expect(p.inS, 10);
      expect(p.at, DateTime.utc(2026, 12, 12));
      expect((PushMessage.parse(data(inS: '0'))! as PowerPush).inS, 0);
      expect(PushMessage.parse(data(state: 'up')), isNull);
    });

    test('the other system pushes parse as before', () {
      expect(
        PushMessage.parse({
          'kind': 'system',
          'event': 'boot',
          'title': 'Up in 41 s',
          'at': '2026-12-12T00:00:00+00:00',
        }),
        isA<BootPush>(),
      );
      expect(
        PushMessage.parse({
          'kind': 'system',
          'event': 'switch_failed',
          'to': 'Reasoner-32B',
          'at': '2026-12-12T00:00:00+00:00',
        }),
        isA<ModelSwitchPush>(),
      );
    });

    test('no notification; the widget hears of it, in front or not', () async {
      final notes = _Notes();
      final heard = <(Type, bool)>[];
      Future<void> power(PushMessage p, {required bool foreground}) async =>
          heard.add((p.runtimeType, foreground));
      await handlePush(data(), notes, now: t0, power: power);
      await handlePush(data(), notes, now: t0, foreground: true, power: power);
      expect(notes.shown, isEmpty);
      expect(heard, [(PowerPush, false), (PowerPush, true)]);
    });

    test(
      'a boot push still shows its notification, and tells the widget',
      () async {
        final notes = _Notes();
        final heard = <Type>[];
        await handlePush(
          {
            'kind': 'system',
            'event': 'boot',
            'title': 'Up in 41 s',
            'at': '2026-12-12T00:00:00+00:00',
          },
          notes,
          now: t0,
          power: (p, {required foreground}) async => heard.add(p.runtimeType),
        );
        expect(notes.shown, hasLength(1));
        expect(heard, [BootPush]);
      },
    );
  });
}
