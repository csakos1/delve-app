import 'package:delve/api/models/models.dart';
import 'package:delve/l10n/app_localizations.dart';
import 'package:delve/mirror/mirror_controller.dart';
import 'package:delve/mirror/mirror_platform.dart';
import 'package:delve/sync/connection_status.dart';
import 'package:delve/terminal/desktop_clipboard.dart';
import 'package:delve/theme/delve_theme.dart';
import 'package:delve/ui/format.dart';
import 'package:delve/ui/screens/more_screen.dart';
import 'package:delve/ui/widgets/more_tiles.dart';
import 'package:delve/ui/widgets/page_scaffolds.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/fake_server.dart';
import 'support/harness.dart';

/// More as B2a (round 13e): sections of outlined tiles with a live line.
void main() {
  final l = lookupAppLocalizations(const Locale('en'));
  Map<String, Object?> sample(String shape, [Map<String, Object?>? with_]) => {
    ...FakeServer.sample(shape),
    ...?with_,
  };
  const plain = MoreLineKind.plain;
  final now = DateTime(2026, 12, 5, 18);

  group('the lines', () {
    test('compact counts', () {
      expect(
        [
          0,
          842,
          999,
          1000,
          4210,
          9960,
          12345,
          300600,
          999499,
          999500,
          1.26e6,
        ].map(compactCount),
        [
          '0',
          '842',
          '999',
          '1k',
          '4.2k',
          '10k',
          '12k',
          '301k',
          '999k',
          '1M',
          '1.3M',
        ],
      );
    });

    test('System: ok and the CPU (else the hottest GPU); Hermes degraded; '
        'services down', () {
      final hermes = sample('system')['hermes']! as Map<String, Object?>;
      final ok = SystemInfo.fromJson(
        sample('system', {
          'hermes': {...hermes, 'status': 'ok'},
        }),
      );
      expect(systemLine(l, ok), const MoreLine('ok · 55 °C', plain));
      // an older server (API < 32) has no CPU: the hottest GPU
      final noCpu = SystemInfo.fromJson(
        sample('system', {
          'hermes': {...hermes, 'status': 'ok'},
          'cpu': null,
        }),
      );
      expect(systemLine(l, noCpu), const MoreLine('ok · 51 °C', plain));
      expect(
        systemLine(l, SystemInfo.fromJson(sample('system'))),
        const MoreLine('Hermes degraded', MoreLineKind.warn),
      );
      final llama = sample('system')['llama']! as Map<String, Object?>;
      final down = SystemInfo.fromJson(
        sample('system', {
          'hermes': {...hermes, 'status': 'down'},
          'llama': {...llama, 'status': 'failed'},
        }),
      );
      expect(
        systemLine(l, down),
        const MoreLine('2 services down', MoreLineKind.alert),
      );
      // a stopped llama-server: the CPU still says how warm it is; with no
      // CPU and no GPU, the word alone
      Map<String, Object?> stopped(Map<String, Object?> more) =>
          sample('system', {
            'hermes': {...hermes, 'status': 'ok'},
            'llama': {...llama, 'status': 'stopped'},
            'gpus': null,
            ...more,
          });
      expect(
        systemLine(l, SystemInfo.fromJson(stopped({}))),
        const MoreLine('stopped · 55 °C', plain),
      );
      expect(
        systemLine(l, SystemInfo.fromJson(stopped({'cpu': null}))),
        const MoreLine('stopped', plain),
      );
      expect(systemLine(l, null), isNull);
    });

    test('Machine: a failed unit wins; a filling disk; all units ok', () {
      final m = sample('machine');
      expect(
        machineLine(l, Machine.fromJson(m)),
        const MoreLine('1 failed unit', MoreLineKind.alert),
      );
      final units = m['units']! as Map<String, Object?>;
      final noFailed = {
        ...m,
        'units': {...units, 'failed': 0, 'state': 'ok'},
      };
      expect(
        machineLine(l, Machine.fromJson(noFailed)),
        const MoreLine('disk 93.7 % · Nearly full', MoreLineKind.warn),
      );
      final disks = m['disks']! as Map<String, Object?>;
      final allOk = {
        ...noFailed,
        'disks': {...disks, 'state': 'ok'},
      };
      expect(
        machineLine(l, Machine.fromJson(allOk)),
        const MoreLine('All units ok', plain),
      );
      expect(machineLine(l, null), isNull);
    });

    test('Timeline: the newest row', () {
      final e = TimelineEvent.fromJson({
        'id': 1,
        'at': DateTime(2026, 12, 5, 0, 14).toUtc().toIso8601String(),
        'kind': 'packages',
        'category': 'packages',
        'severity': 'info',
        'title': 'reflector',
      });
      expect(
        timelineLine(l, e, now),
        const MoreLine('last 00:14 · reflector', plain),
      );
      expect(timelineLine(l, null, now), isNull);
    });

    test('Observability: speed now and the tokens of today', () {
      expect(
        observabilityLine(l, 21.43, 312345),
        const MoreLine('21.4 tok/s · 312k tok', plain),
      );
      expect(observabilityLine(l, null, 900), const MoreLine('900 tok', plain));
      expect(observabilityLine(l, null, null), isNull);
    });

    test('Schedules: active and the next; a failed one', () {
      Schedule s(Map<String, Object?> with_) =>
          Schedule.fromJson(sample('schedule', with_));
      final items = [
        s({
          'enabled': true,
          'next_run_at': DateTime(
            2026,
            12,
            5,
            19,
            30,
          ).toUtc().toIso8601String(),
        }),
        s({
          'enabled': true,
          'next_run_at': DateTime(2026, 12, 5, 21).toUtc().toIso8601String(),
        }),
        s({'enabled': false, 'next_run_at': null, 'last_status': 'failed'}),
      ];
      expect(
        schedulesLine(l, items, now),
        const MoreLine('2 active · next 19:30', plain),
      );
      expect(
        schedulesLine(l, [
          ...items,
          s({'last_status': 'failed'}),
        ], now),
        const MoreLine('1 failed', MoreLineKind.alert),
      );
      expect(schedulesLine(l, const [], now), isNull);
    });

    test('Watches: errors win over new hits, new hits over active', () {
      Watch w(Map<String, Object?> with_) =>
          Watch.fromJson(sample('watch', with_));
      final quiet = [
        w({'hits_24h': 0}),
        w({'hits_24h': 0, 'state': 'paused'}),
      ];
      expect(watchesLine(l, quiet), const MoreLine('1 active', plain));
      expect(
        watchesLine(l, [
          ...quiet,
          w({'hits_24h': 2}),
        ]),
        const MoreLine('2 new hits', MoreLineKind.fresh),
      );
      expect(
        watchesLine(l, [
          w({'hits_24h': 2}),
          w({'last_status': 'error'}),
        ]),
        const MoreLine('1 error', MoreLineKind.alert),
      );
      expect(watchesLine(l, const []), isNull);
    });

    test('News, About me, Clipboard, Mirroring, Settings', () {
      final section = NewsSection.fromJson(sample('news_section'));
      expect(
        newsLine(l, [section, section]),
        const MoreLine('2 must-read · 4 unread', plain),
      );
      // no must-read today (or an older server): how many came
      final plainDay = NewsSection.fromJson(
        sample('news_section', {'must': 0}),
      );
      expect(
        newsLine(l, [plainDay, plainDay]),
        const MoreLine('8 today · 4 unread', plain),
      );
      expect(newsLine(l, null), isNull);
      expect(
        personaLine(l, Persona.fromJson(sample('persona'))),
        const MoreLine('3 sections · 2 topics', plain),
      );
      expect(
        clipboardLine(
          l,
          ClipboardTransfer(
            ClipboardDirection.toPhone,
            'x',
            DateTime(2026, 12, 5, 17, 2),
          ),
          now,
        ),
        const MoreLine('from the desktop · 17:02', plain),
      );
      expect(clipboardLine(l, null, now), isNull);
      const apps = [
        MirrorApp(package: 'a', label: 'A', selected: true),
        MirrorApp(package: 'b', label: 'B', selected: false),
      ];
      expect(
        mirrorLine(
          l,
          const MirrorView(
            loaded: true,
            state: MirrorState(granted: true, enabled: true, apps: apps),
          ),
        ),
        const MoreLine('On · 1 app', plain),
      );
      expect(
        mirrorLine(
          l,
          const MirrorView(loaded: true, state: MirrorState(granted: true)),
        ),
        const MoreLine('Off', plain),
      );
      expect(mirrorLine(l, const MirrorView()), isNull);
      expect(
        settingsLine(l, device: 'Pixel 9 Pro XL', version: '0.9.2'),
        const MoreLine('Pixel 9 Pro XL · server 0.9.2', plain),
      );
      expect(
        settingsLine(
          l,
          device: 'pixel',
          status: const ConnectionStatus(
            phase: ConnectionPhase.backoff,
            problem: ConnectionProblem.unreachable,
          ),
        ),
        const MoreLine('Server unreachable', MoreLineKind.alert),
      );
    });
  });

  group('the page', () {
    Future<TestEnv> openMore(WidgetTester t) async {
      final env = await pumpDelve(t);
      await t.tap(find.text('More'));
      await t.pumpAndSettle();
      return env;
    }

    Finder tile(String name) => find.byKey(Key('more.tile.$name'));
    String line(WidgetTester t, String name) => t
        .widget<Text>(
          find.descendant(
            of: find.byKey(Key('more.line.$name')),
            matching: find.byType(Text),
          ),
        )
        .data!;

    testWidgets('sections of tiles in two columns, live lines, the odd tile '
        'full width', (t) async {
      final env = await openMore(t);
      // the views were asked again when More showed
      expect(env.server.calls, contains('GET /api/v1/stats'));
      expect(env.server.calls, contains('GET /api/v1/persona'));
      // an older server (API 22): no Machine, no Timeline
      expect(tile('machine'), findsNothing);
      expect(tile('timeline'), findsNothing);
      expect(find.text('Desktop'), findsOneWidget);
      expect(find.text('Agent'), findsOneWidget);
      expect(find.text('App'), findsOneWidget);
      expect(find.text('Archived chats'), findsNothing);

      // System and Observability side by side: 14 margin, 10 gap, 205 wide
      final system = t.getRect(tile('system'));
      final obs = t.getRect(tile('observability'));
      expect(system.left, 14);
      expect(system.width, 205);
      expect(obs.left, 14 + 205 + 10);
      expect(obs.top, system.top);
      expect(system.height, greaterThanOrEqualTo(76));
      expect(obs.height, system.height);

      // the samples: Hermes degraded, 21.4 tok/s, 300,600 tokens today
      expect(line(t, 'system'), 'Hermes degraded');
      expect(line(t, 'observability'), '21.4 tok/s · 301k tok');
      expect(line(t, 'about'), '3 sections · 2 topics');
      // no watches: the description
      expect(
        line(t, 'watches'),
        'Listings and tickets the agent checks for you',
      );
      expect(line(t, 'settings'), 'pixel · server 0.1.0');

      // Settings is alone in its section: full width, with a chevron
      final settings = t.getRect(tile('settings'));
      expect(settings.left, 14);
      expect(settings.width, 448 - 28);
      expect(settings.height, greaterThanOrEqualTo(64));
      expect(
        find.descendant(
          of: tile('settings'),
          matching: find.byIcon(DelveIcons.chevronRight),
        ),
        findsOneWidget,
      );
    });

    testWidgets('the tile: outline around surface-1, radius 16; a tap opens '
        'its page', (t) async {
      await openMore(t);
      final material = t.widget<Material>(
        find
            .descendant(of: tile('system'), matching: find.byType(Material))
            .first,
      );
      expect(material.color, const Color(0xFF18191B));
      final shape = material.shape! as RoundedRectangleBorder;
      expect(shape.side.color, const Color(0xFF7A7D83));
      expect(shape.side.width, 1);
      expect(shape.borderRadius, BorderRadius.circular(16));
      await t.tap(tile('schedules'));
      await t.pumpAndSettle();
      expect(find.byKey(const Key('subPage.bar')), findsOneWidget);
      expect(find.text('Schedules'), findsWidgets);
    });

    testWidgets('a problem: the icon and the words in the status colour', (
      t,
    ) async {
      final env = await pumpDelve(
        t,
        before: (env) async {
          final hermes =
              FakeServer.sample('system')['hermes']! as Map<String, Object?>;
          env.server.json('GET', '/api/v1/system', {
            ...FakeServer.sample('system'),
            'hermes': {...hermes, 'status': 'down'},
          });
        },
      );
      expect(env, isNotNull);
      await t.tap(find.text('More'));
      await t.pumpAndSettle();
      expect(line(t, 'system'), '1 service down');
      final words = t.widget<Text>(find.text('1 service down'));
      expect(words.style!.color, DelveColors.dark.alertFg);
      expect(words.style!.fontWeight, FontWeight.w500);
      expect(
        find.descendant(
          of: find.byKey(const Key('more.line.system')),
          matching: find.byIcon(DelveIcons.error),
        ),
        findsOneWidget,
      );
    });

    testWidgets('it asks again when it shows after a while, not on every '
        'return', (t) async {
      final env = await openMore(t);
      int stats() =>
          env.server.calls.where((c) => c == 'GET /api/v1/stats').length;
      final first = stats();
      await t.tap(find.text('Chats').last);
      await t.pumpAndSettle();
      await t.tap(find.text('More'));
      await t.pumpAndSettle();
      // within kMoreRefreshAfter: nothing new
      expect(stats(), first);
      expect(kMoreRefreshAfter, const Duration(seconds: 30));
    });
  });
}
