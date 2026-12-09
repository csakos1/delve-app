import 'dart:io';

import 'package:delve/app/platform.dart';
import 'package:delve/data/db/db_location.dart';
import 'package:delve/files/files_providers.dart';
import 'package:delve/files/ios_device_files.dart';
import 'package:delve/haptics/haptics.dart';
import 'package:delve/terminal/secrets.dart';
import 'package:delve/terminal/terminal_providers.dart';
import 'package:delve/ui/screens/settings_screen.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/haptics_fakes.dart';
import 'support/harness.dart';

final _iphone = PlatformCaps.ios(tablet: false);
final _ipad = PlatformCaps.ios(tablet: true);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('caps (I2)', () {
    test('the iPhone: haptics, PDF pages and the share sheet', () {
      expect(_iphone.haptics, isTrue);
      expect(_iphone.pdfPreview && _iphone.shareSheet, isTrue);
      // still not: push (I3), the share target (I4)
      expect(_iphone.push || _iphone.shareTarget, isFalse);
    });

    test('the iPad: PDF pages and the share sheet, no Taptic Engine', () {
      expect(_ipad.haptics, isFalse);
      expect(_ipad.pdfPreview && _ipad.shareSheet, isTrue);
    });

    test('Settings → Haptics on the iPhone, not on the iPad', () {
      List<SettingsSection> sections(PlatformCaps caps) =>
          settingsSections(caps: caps, tools: true, desktop: false);
      expect(sections(_iphone), contains(SettingsSection.haptics));
      expect(sections(_ipad), isNot(contains(SettingsSection.haptics)));
    });

    test('the iPhone plays the recipes', () async {
      final fake = FakeHaptics();
      final c = ProviderContainer(
        overrides: [
          hapticsPlatformProvider.overrideWithValue(fake),
          terminalStoreProvider.overrideWithValue(MemorySecretStore()),
          platformCapsProvider.overrideWithValue(_iphone),
        ],
      );
      addTearDown(c.dispose);
      final h = c.read(hapticsProvider.notifier);
      expect(await h.play(HapticRecipe.confirm, lab: true), 120);
      expect(fake.names, ['click 0.50 + click 1.00']);
      // the steps go over as on Android: the native side keeps the delays
      expect(fake.played.single.last['d'], 60);
    });
  });

  group('the databases (I2)', () {
    late Directory base;
    late Directory documents;
    late Directory support;

    setUp(() {
      base = Directory.systemTemp.createTempSync('delve-db');
      documents = Directory('${base.path}/Documents')..createSync();
      support = Directory('${base.path}/Library/Application Support');
    });
    tearDown(() => base.deleteSync(recursive: true));

    Future<Directory> folder(String name) => iosDatabaseFolder(
      name,
      documents: () async => documents,
      support: () async => support,
    );

    test('a database the I0 / I1 builds left in Documents moves to '
        'Application Support, with its journals', () async {
      File('${documents.path}/delve.sqlite').writeAsStringSync('db');
      File('${documents.path}/delve.sqlite-wal').writeAsStringSync('wal');
      File('${documents.path}/delve_general.sqlite').writeAsStringSync('g');
      File('${documents.path}/notes.txt').writeAsStringSync('a download');

      final dir = await folder('delve');
      expect(dir.path, support.path);
      expect(File('${support.path}/delve.sqlite').readAsStringSync(), 'db');
      expect(
        File('${support.path}/delve.sqlite-wal').readAsStringSync(),
        'wal',
      );
      expect(File('${documents.path}/delve.sqlite').existsSync(), isFalse);
      expect(File('${documents.path}/delve.sqlite-wal').existsSync(), isFalse);
      // the other database moves when it opens; a download stays
      expect(
        File('${documents.path}/delve_general.sqlite').existsSync(),
        isTrue,
      );
      expect(File('${documents.path}/notes.txt').existsSync(), isTrue);

      await folder('delve_general');
      expect(
        File('${support.path}/delve_general.sqlite').readAsStringSync(),
        'g',
      );
    });

    test('one already in Application Support wins: Documents is left '
        'alone', () async {
      support.createSync(recursive: true);
      File('${support.path}/delve.sqlite').writeAsStringSync('new');
      File('${documents.path}/delve.sqlite').writeAsStringSync('old');
      await folder('delve');
      expect(File('${support.path}/delve.sqlite').readAsStringSync(), 'new');
      expect(File('${documents.path}/delve.sqlite').readAsStringSync(), 'old');
    });

    test('nothing to move: the folder is made', () async {
      final dir = await folder('delve');
      expect(dir.existsSync(), isTrue);
      expect(dir.listSync(), isEmpty);
    });

    test('only iOS: Android and Linux keep drift\'s default', () {
      expect(databaseOptions('delve'), isNull);
      debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
      addTearDown(() => debugDefaultTargetPlatformOverride = null);
      expect(databaseOptions('delve')?.databaseDirectory, isNotNull);
    });
  });

  group('Open and Share (I2)', () {
    const channel = MethodChannel('hu.csakos.delve/files');
    final calls = <MethodCall>[];
    Object? answer;

    void handler(Future<Object?>? Function(MethodCall)? h) =>
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(channel, h);

    setUp(() {
      calls.clear();
      answer = null;
      handler((call) async {
        calls.add(call);
        return call.method == 'open' ? answer : null;
      });
    });
    tearDown(() => handler(null));

    test('Open asks the native side (Quick Look) and says what it '
        'answered', () async {
      final files = IosDeviceFiles();
      answer = true;
      expect(await files.open('file:///d/x.pdf', 'application/pdf'), isTrue);
      expect(calls.single.method, 'open');
      expect(calls.single.arguments, {
        'uri': 'file:///d/x.pdf',
        'mime': 'application/pdf',
      });
      answer = false;
      expect(await files.open('file:///d/x.bin', 'x/y'), isFalse);
    });

    test('Share hands the file to the share sheet', () async {
      await IosDeviceFiles().share('file:///d/x.zip', 'application/zip');
      expect(calls.single.method, 'share');
      expect((calls.single.arguments as Map)['uri'], 'file:///d/x.zip');
    });

    test('no native side: Open says no, Share does nothing', () async {
      handler(null);
      final files = IosDeviceFiles();
      expect(await files.open('file:///x.pdf', 'application/pdf'), isFalse);
      await files.share('file:///x.pdf', 'application/pdf');
    });
  });

  group('the folder the texts name (I2)', () {
    test('Downloads/Delve, or the app\'s folder in the Files app', () {
      String folder(PlatformCaps caps) {
        final c = ProviderContainer(
          overrides: [platformCapsProvider.overrideWithValue(caps)],
        );
        addTearDown(c.dispose);
        return c.read(downloadFolderProvider);
      }

      expect(folder(PlatformCaps.android), 'Downloads/Delve');
      expect(folder(PlatformCaps.linux(host: 'archlinux')), 'Downloads/Delve');
      expect(folder(_iphone), 'On My iPhone/Delve');
      expect(folder(_ipad), 'On My iPad/Delve');
    });
  });

  group('the haptics lab (I2)', () {
    testWidgets('the iPhone: its model, iOS, Core Haptics and the lengths '
        'between the steps', (t) async {
      final env = await pumpDelve(t, caps: _iphone);
      env.haptics.caps = {
        'os': 'iOS',
        'version': '27.2.1',
        'model': 'iPhone18,2',
        'hasVibrator': true,
        'audio': true,
        'running': true,
        'primitives': {for (final p in HapticPrimitive.values) p.name: true},
        'durations': {'click': 29, 'slowRise': 500},
      };
      await t.tap(find.text('More'));
      await t.pumpAndSettle();
      await t.tap(find.text('Settings'));
      await t.pumpAndSettle();
      final row = find.byKey(const Key('settings.haptics'));
      await t.scrollUntilVisible(
        row,
        200,
        scrollable: find
            .descendant(
              of: find.byType(SettingsScreen),
              matching: find.byType(Scrollable),
            )
            .first,
      );
      await t.ensureVisible(row);
      await t.pumpAndSettle();
      await t.tap(row);
      await t.pumpAndSettle();
      expect(find.textContaining('iPhone18,2 · iOS 27.2.1'), findsOneWidget);
      expect(
        find.textContaining('Core Haptics true · engine running true'),
        findsOneWidget,
      );
      expect(find.textContaining('slowRise: yes · 500 ms'), findsOneWidget);
      expect(find.textContaining('Android API'), findsNothing);
    });
  });
}
