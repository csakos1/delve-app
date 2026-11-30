import 'package:delve/app/platform.dart';
import 'package:delve/l10n/app_localizations.dart';
import 'package:delve/ui/format.dart';
import 'package:delve/ui/screens/machine_screen.dart';
import 'package:delve/ui/widgets/machine_ui.dart';
import 'package:delve/ui/widgets/status_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/fake_server.dart';
import 'support/harness.dart';

/// A server with the machine's state (API 26): the view, the day's errors
/// and the log of the backend's unit, as in `samples.json`.
void serveMachine(FakeServer server, {Map<String, Object?>? machine}) {
  server
    ..json('GET', '/api/v1/meta', {...FakeServer.meta, 'api_revision': 26})
    ..json('GET', '/api/v1/inbox', FakeServer.sample('inbox'))
    ..json('GET', '/api/v1/jobs', {'data': <Object?>[], 'updated_at': null})
    ..json('GET', '/api/v1/machine', machine ?? FakeServer.sample('machine'))
    ..json('GET', '/api/v1/machine/errors', FakeServer.sample('machine_errors'))
    ..on('GET', '/api/v1/machine/logs', (r) {
      if (r.queryParameters['unit'] == 'delve-backend.service') {
        return FakeReply(200, FakeServer.sample('machine_log'));
      }
      return FakeReply(404, FakeServer.detail('unit_not_found', 'not watched'));
    });
}

void main() {
  final l = lookupAppLocalizations(const Locale('en'));

  test('sizes and fills as the screen writes them', () {
    expect(diskSize(252887040), '253 MB');
    expect(diskSize(1071624192), '1.1 GB');
    expect(diskSize(62900000000), '63 GB');
    expect(diskSize(999130075136), '999 GB');
    expect(diskSize(1000204886016), '1.00 TB');
    expect(diskSize(4000787030016), '4.00 TB');
    expect((pctText(93.7), pctText(24), pctText(99.96)), ('93.7', '24', '100'));
  });

  test('reasons and verdicts in words; an unknown reason as it came', () {
    expect(machineReason(l, 'dead'), 'The kernel gave up on it');
    expect(machineReason(l, 'space_low'), 'Nearly full');
    expect(machineReason(l, 'something_new'), 'something_new');
    expect(
      machinePartError(l, 'helper_unavailable'),
      "The desktop's helper does not answer",
    );
    expect(machinePartError(l, 'boom'), 'boom');
  });

  group('the Machine card on the Dashboard', () {
    testWidgets('services, disks, errors and the unused disks; a tap opens '
        'the Machine screen', (t) async {
      final env = await pumpDelve(
        t,
        before: (env) async => serveMachine(env.server),
      );
      await t.tap(find.text('Dashboard').last);
      await t.pumpAndSettle();
      final card = find.byKey(const Key('dashboard.machine'));
      await t.scrollUntilVisible(card, 200);
      await t.pumpAndSettle();
      Finder inCard(Finder f) => find.descendant(of: card, matching: f);
      StatusText status(String name) =>
          t.widget<StatusText>(find.byKey(Key('dashboard.machine.$name')));

      expect(inCard(find.text('Machine')), findsOneWidget);
      expect(
        (status('state').label, status('state').kind),
        ('warning', StatusKind.warn),
      );
      expect(inCard(find.text('6 of 6 running · 1 failed')), findsOneWidget);
      expect(status('units').label, 'warning');
      expect(inCard(find.text('/ 93.7 % used')), findsOneWidget);
      expect(status('disks').label, 'warning');
      expect(
        inCard(
          find.descendant(
            of: find.byKey(const Key('dashboard.machine.errors')),
            matching: find.text('8'),
          ),
        ),
        findsOneWidget,
      );
      // a line like the others, with its own verdict
      final unused = find.byKey(const Key('dashboard.machine.unused'));
      expect(
        find.descendant(of: unused, matching: find.text('Unused disks')),
        findsOneWidget,
      );
      expect(
        find.descendant(of: unused, matching: find.text('2 need attention')),
        findsOneWidget,
      );
      expect(status('unused.state').kind, StatusKind.warn);
      expect(
        t.getTopLeft(unused).dy,
        lessThan(
          t.getTopLeft(find.byKey(const Key('dashboard.machine.errors'))).dy,
        ),
      );
      // no Timeline row with a server that has no timeline
      expect(find.byKey(const Key('dashboard.machine.timeline')), findsNothing);
      // what the server has now, not a fresh reading
      final asked = env.server.requests.lastWhere(
        (r) => r.uri.path == '/api/v1/machine',
      );
      expect(asked.uri.queryParameters, isEmpty);

      await t.tap(card);
      await t.pumpAndSettle();
      expect(find.byType(MachineScreen), findsOneWidget);
      expect(find.byKey(const Key('machine.services')), findsOneWidget);
    });

    testWidgets('an older server: no card, nothing asked, not in More', (
      t,
    ) async {
      final env = await pumpDelve(t);
      await t.tap(find.text('Dashboard').last);
      await t.pumpAndSettle();
      await t.scrollUntilVisible(
        find.byKey(const Key('dashboard.system')),
        200,
      );
      expect(find.byKey(const Key('dashboard.machine')), findsNothing);
      expect(env.server.calls, isNot(contains('GET /api/v1/machine')));
      await t.tap(find.text('More'));
      await t.pumpAndSettle();
      expect(find.text('System'), findsWidgets);
      expect(find.text('Machine'), findsNothing);
    });

    testWidgets('a failed load says why', (t) async {
      await pumpDelve(
        t,
        before: (env) async {
          serveMachine(env.server);
          env.server.json(
            'GET',
            '/api/v1/machine',
            FakeServer.detail('boom', 'boom'),
            status: 500,
          );
        },
      );
      await t.tap(find.text('Dashboard').last);
      await t.pumpAndSettle();
      final card = find.byKey(const Key('dashboard.machine'));
      await t.scrollUntilVisible(card, 200);
      expect(
        find.descendant(
          of: card,
          matching: find.textContaining("Couldn't load the machine's state"),
        ),
        findsOneWidget,
      );
    });

    testWidgets('without the helper: not available, unknown', (t) async {
      final sample = FakeServer.sample('machine');
      await pumpDelve(
        t,
        before: (env) async => serveMachine(
          env.server,
          machine: {
            ...sample,
            'state': 'unknown',
            'units': {
              ...sample['units']! as Map<String, Object?>,
              'state': 'unknown',
              'error': 'helper_unavailable',
              'failed': 0,
              'down': 0,
              'scopes': <Object?>[],
            },
            'disks': {
              ...sample['disks']! as Map<String, Object?>,
              'state': 'unknown',
              'error': 'helper_unavailable',
              'unused_attention': 0,
              'filesystems': <Object?>[],
              'disks': <Object?>[],
            },
            'errors': {
              ...sample['errors']! as Map<String, Object?>,
              'error': 'helper_unavailable',
              'entries': null,
              'sources': null,
              'top': <Object?>[],
            },
          },
        ),
      );
      await t.tap(find.text('Dashboard').last);
      await t.pumpAndSettle();
      final card = find.byKey(const Key('dashboard.machine'));
      await t.scrollUntilVisible(card, 200);
      Finder inCard(Finder f) => find.descendant(of: card, matching: f);
      expect(inCard(find.text('not available')), findsNWidgets(2));
      expect(inCard(find.text('unknown')), findsNWidgets(3));
      expect(inCard(find.text('—')), findsOneWidget);
      expect(find.byKey(const Key('dashboard.machine.unused')), findsNothing);
    });
  });

  group('the Machine screen', () {
    Future<TestEnv> open(WidgetTester t) async {
      final env = await pumpDelve(
        t,
        before: (env) async => serveMachine(env.server),
      );
      await t.tap(find.text('More'));
      await t.pumpAndSettle();
      await t.tap(find.text('Machine'));
      await t.pumpAndSettle();
      expect(find.byType(MachineScreen), findsOneWidget);
      return env;
    }

    final list = find.descendant(
      of: find.byKey(const Key('machine.list')),
      matching: find.byType(Scrollable),
    );

    Future<void> show(WidgetTester t, Finder what) async {
      await t.scrollUntilVisible(what, 150, scrollable: list.first);
      await t.pumpAndSettle();
    }

    testWidgets('services by manager; a unit opens its log', (t) async {
      final env = await open(t);
      expect(
        t.widget<StatusText>(find.byKey(const Key('machine.state'))).label,
        'warning',
      );
      expect(find.text('2 unused disks need attention'), findsOneWidget);
      final services = find.byKey(const Key('machine.services'));
      Finder inServices(Finder f) => find.descendant(of: services, matching: f);
      expect(inServices(find.text('System')), findsOneWidget);
      expect(inServices(find.text('Desktop user')), findsOneWidget);
      expect(inServices(find.text('Agent')), findsOneWidget);
      // the failed unit nobody watches, then the watched ones
      final failed = find.byKey(
        const Key('machine.unit.system.delve-failtest.service'),
      );
      expect(
        find.descendant(of: failed, matching: find.text('failed')),
        findsOneWidget,
      );
      expect(
        find.descendant(of: failed, matching: find.text('/usr/bin/false')),
        findsOneWidget,
      );
      final backend = find.byKey(
        const Key('machine.unit.system.delve-backend.service'),
      );
      expect(
        find.descendant(of: backend, matching: find.text('running')),
        findsOneWidget,
      );
      expect(
        find.descendant(of: backend, matching: find.textContaining('since ')),
        findsOneWidget,
      );
      expect(inServices(find.text('listening')), findsOneWidget);

      await show(t, backend);
      await t.tap(backend);
      await t.pumpAndSettle();
      expect(find.byType(MachineLogSheet), findsOneWidget);
      final asked = env.server.requests
          .lastWhere((r) => r.uri.path == '/api/v1/machine/logs')
          .uri;
      expect(asked.queryParameters, {
        'scope': 'system',
        'unit': 'delve-backend.service',
      });
      expect(find.textContaining('second line'), findsOneWidget);
      expect(find.textContaining('"msg": "startup"'), findsOneWidget);
      await t.tap(find.byKey(const Key('machine.sheet.close')));
      await t.pumpAndSettle();
      expect(find.byType(MachineLogSheet), findsNothing);
    });

    testWidgets('file systems and every drive, with why', (t) async {
      await open(t);
      final root = find.byKey(const Key('machine.fs./'));
      await show(t, root);
      Finder inRoot(Finder f) => find.descendant(of: root, matching: f);
      expect(
        inRoot(find.text('btrfs · 933 GB of 999 GB · 63 GB free')),
        findsOneWidget,
      );
      expect(inRoot(find.text('93.7 %')), findsOneWidget);
      expect(inRoot(find.text('Nearly full')), findsOneWidget);
      expect(inRoot(find.text('also /home, /var/log')), findsOneWidget);
      expect(
        t.widget<Text>(find.byKey(const Key('machine.fs./.btrfs'))).data,
        'Data 725 GB of 786 GB · Metadata 4.0 GB of 5.4 GB · '
        'Unallocated 202 GB',
      );
      expect(
        t
            .widget<LinearProgressIndicator>(
              inRoot(find.byType(LinearProgressIndicator)),
            )
            .value,
        closeTo(0.937, 0.0001),
      );
      final boot = find.byKey(const Key('machine.fs./boot'));
      await show(t, boot);
      expect(
        find.descendant(
          of: boot,
          matching: find.text('vfat · 253 MB of 1.1 GB · 819 MB free'),
        ),
        findsOneWidget,
      );

      // the dead drive and the one with bad sectors are listed, unused
      final dead = find.byKey(const Key('machine.disk.nvme1n1'));
      await show(t, dead);
      Finder inDead(Finder f) => find.descendant(of: dead, matching: f);
      expect(
        inDead(find.text('nvme1n1 · KINGSTON SNV3S1000G')),
        findsOneWidget,
      );
      expect(inDead(find.text('NVMe · not mounted')), findsOneWidget);
      expect(inDead(find.text('alert')), findsOneWidget);
      expect(inDead(find.text('The kernel gave up on it')), findsOneWidget);
      final running = find.byKey(const Key('machine.disk.nvme2n1'));
      await show(t, running);
      expect(
        find.descendant(
          of: running,
          matching: find.text('1.00 TB · NVMe · 46 °C · in use'),
        ),
        findsOneWidget,
      );
      final sda = find.byKey(const Key('machine.disk.sda'));
      await show(t, sda);
      Finder inSda(Finder f) => find.descendant(of: sda, matching: f);
      expect(
        inSda(find.text('4.00 TB · SATA HDD · 36 °C · not mounted')),
        findsOneWidget,
      );
      expect(
        inSda(
          find.text(
            'Pending sectors · Uncorrectable sectors · Reallocated sectors · '
            'Read errors',
          ),
        ),
        findsOneWidget,
      );

      // its SMART summary
      await t.tap(sda);
      await t.pumpAndSettle();
      final sheet = find.byKey(const Key('machine.disk.sheet'));
      Finder inSheet(Finder f) => find.descendant(of: sheet, matching: f);
      expect(inSheet(find.text('ST4000VN006-3CW104')), findsOneWidget);
      expect(inSheet(find.text('passed')), findsOneWidget);
      expect(inSheet(find.text('1208')), findsOneWidget);
      expect(inSheet(find.text('376')), findsNWidgets(2));
      expect(inSheet(find.text('Wear')), findsNothing); // NVMe only
      expect(find.textContaining('5400 rpm'), findsOneWidget);
    });

    testWidgets('errors by source; the log only where there is one', (t) async {
      await open(t);
      final errors = find.byKey(const Key('machine.errors'));
      await show(t, find.byKey(const Key('machine.errors.summary')));
      expect(find.text('8 entries in the last 24 hours'), findsOneWidget);
      final first = find.byKey(const Key('machine.error.0'));
      await show(t, first);
      expect(
        find.descendant(of: first, matching: find.text('bluetooth.service')),
        findsOneWidget,
      );
      expect(
        find.descendant(of: first, matching: find.textContaining('5 ×')),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: errors,
          matching: find.textContaining('Hands-Free'),
        ),
        findsOneWidget,
      );
      // bluetooth.service is neither watched nor failed: its message, no log
      await t.tap(first);
      await t.pumpAndSettle();
      expect(
        t
            .widget<SelectableText>(
              find.byKey(const Key('machine.error.message')),
            )
            .data,
        endsWith('Transport endpoint is not connected (107)'),
      );
      expect(find.byKey(const Key('machine.error.log')), findsNothing);
      expect(find.byKey(const Key('machine.error.nolog')), findsOneWidget);
      await t.tap(find.byKey(const Key('machine.sheet.close')));
      await t.pumpAndSettle();

      // hermes-gateway.service is watched in the agent's manager
      final third = find.byKey(const Key('machine.error.2'));
      await show(t, third);
      expect(
        find.descendant(of: third, matching: find.textContaining('Agent')),
        findsOneWidget,
      );
      await t.tap(third);
      await t.pumpAndSettle();
      final toLog = find.byKey(const Key('machine.error.log'));
      expect(toLog, findsOneWidget);
      await t.tap(toLog);
      await t.pumpAndSettle();
      // the fake has no log for it: the server's 404 in words
      expect(find.byType(MachineLogSheet), findsOneWidget);
      expect(
        t.widget<Text>(find.byKey(const Key('machine.log.failed'))).data,
        'The log opens for watched and failed units only.',
      );
    });

    testWidgets('the refresh button asks for a fresh reading', (t) async {
      final env = await open(t);
      bool fresh(String path) => env.server.requests.any(
        (r) => r.uri.path == path && r.uri.queryParameters['fresh'] == 'true',
      );
      expect(fresh('/api/v1/machine'), isFalse);
      await show(t, find.byKey(const Key('machine.errors.summary')));
      final before = env.server.calls
          .where((c) => c == 'GET /api/v1/machine/errors')
          .length;
      await t.tap(find.byKey(const Key('machine.refresh')));
      await t.pumpAndSettle();
      expect(fresh('/api/v1/machine'), isTrue);
      // the errors' list is read again after it
      expect(
        env.server.calls.where((c) => c == 'GET /api/v1/machine/errors').length,
        before + 1,
      );
    });

    testWidgets('a big text size does not overflow', (t) async {
      t.platformDispatcher.textScaleFactorTestValue = 1.3;
      addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
      await open(t);
      await show(t, find.byKey(const Key('machine.disk.sda')));
      await show(t, find.byKey(const Key('machine.error.2')));
      expect(t.takeException(), isNull);
    });
  });

  testWidgets('the desktop: the card in the brief\'s column, the page in the '
      'content', (t) async {
    Future<void> frames() async {
      for (var i = 0; i < 10; i++) {
        await t.pump(const Duration(milliseconds: 50));
      }
    }

    await pumpDelve(
      t,
      caps: PlatformCaps.linux(host: 'archlinux'),
      window: const Size(1440, 900),
      settle: false,
      before: (env) async => serveMachine(env.server),
    );
    await frames();
    await t.tap(find.byKey(const Key('rail.dashboard')));
    await frames();
    final card = find.byKey(const Key('dashboard.machine'));
    expect(card, findsOneWidget);
    // three columns: Water and System | the brief, Machine, what runs |
    // News, the Inbox block, the Watches
    final system = find.byKey(const Key('dashboard.system'));
    final inbox = find.byKey(const Key('dashboard.inbox'));
    expect(t.getTopLeft(card).dx, greaterThan(t.getTopLeft(system).dx));
    expect(t.getTopLeft(card).dx, lessThan(t.getTopLeft(inbox).dx));
    await t.ensureVisible(card);
    await frames();
    await t.tap(card);
    await frames();
    expect(find.byType(MachineScreen), findsOneWidget);
    // Services and Errors beside Disks
    final services = find.byKey(const Key('machine.services'));
    final disks = find.byKey(const Key('machine.disks'));
    expect(t.getTopLeft(disks).dx, greaterThan(t.getTopRight(services).dx));
    expect(find.byKey(const Key('machine.disk.sda')), findsOneWidget);
    expect(find.byKey(const Key('machine.refresh')), findsOneWidget);

    // the rail has it, selected here; a unit's log is a dialog
    final rail = find.byKey(const Key('rail.machine'));
    expect(rail, findsOneWidget);
    await t.tap(find.byKey(const Key('rail.dashboard')));
    await frames();
    expect(find.byType(MachineScreen), findsNothing);
    await t.tap(rail);
    await frames();
    expect(find.byType(MachineScreen), findsOneWidget);
    await t.tap(
      find.byKey(const Key('machine.unit.system.delve-backend.service')),
    );
    await frames();
    expect(find.byKey(const Key('desktop.dialog')), findsOneWidget);
    expect(find.byType(MachineLogSheet), findsOneWidget);
    expect(find.textContaining('second line'), findsOneWidget);
    await t.tap(find.byKey(const Key('machine.sheet.close')));
    await frames();
    expect(find.byType(MachineLogSheet), findsNothing);
  });

  testWidgets('the desktop with an older server: no Machine in the rail', (
    t,
  ) async {
    await pumpDelve(
      t,
      caps: PlatformCaps.linux(host: 'archlinux'),
      window: const Size(1440, 900),
      settle: false,
    );
    for (var i = 0; i < 10; i++) {
      await t.pump(const Duration(milliseconds: 50));
    }
    expect(find.byKey(const Key('rail.system')), findsOneWidget);
    expect(find.byKey(const Key('rail.machine')), findsNothing);
  });
}
