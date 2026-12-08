import 'dart:io';

import 'package:delve/app/layout.dart';
import 'package:delve/app/platform.dart';
import 'package:delve/files/ios_device_files.dart';
import 'package:delve/haptics/haptics.dart';
import 'package:delve/terminal/secrets.dart';
import 'package:delve/terminal/terminal_providers.dart';
import 'package:delve/ui/screens/settings_screen.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/haptics_fakes.dart';
import 'support/harness.dart';

final _iphone = PlatformCaps.ios(tablet: false);
final _ipad = PlatformCaps.ios(tablet: true);

void main() {
  group('caps (I0)', () {
    test('the iPhone: the phone layout, without the Android services', () {
      expect(_iphone.kind, DeviceKind.phone);
      expect(_iphone.phone, isTrue);
      expect(desktopLayoutFor(_iphone, 1000), isFalse);
      expect(_iphone.push || _iphone.notifications, isFalse);
      expect(_iphone.assistant || _iphone.haptics, isFalse);
      expect(_iphone.notificationMirror || _iphone.shareTarget, isFalse);
      expect(_iphone.shareSheet || _iphone.backgroundService, isFalse);
      expect(_iphone.pdfPreview, isFalse);
      expect(_iphone.wake && _iphone.terminalLock, isTrue);
      expect(_iphone.desktopToolsByDefault && _iphone.camera, isTrue);
      expect(_iphone.nativeImages, isTrue);
      expect(_iphone.deviceFiles, DeviceFilesKind.appDocuments);
      expect(_iphone.deviceName, 'iphone');
    });

    test('the iPad: the desktop layout from 720 dp', () {
      expect(_ipad.kind, DeviceKind.tablet);
      expect(_ipad.phone, isFalse);
      expect(desktopLayoutFor(_ipad, 820), isTrue);
      expect(desktopLayoutFor(_ipad, 700), isFalse);
      expect(_ipad.wake && _ipad.desktopToolsByDefault, isTrue);
      expect(_ipad.haptics, isFalse);
      expect(_ipad.deviceName, 'ipad');
    });

    test('a tablet: the shorter side of the screen is 600 dp or more', () {
      // iPhone 17 Pro Max, both ways round
      expect(PlatformCaps.tabletScreen(const Size(440, 956)), isFalse);
      expect(PlatformCaps.tabletScreen(const Size(956, 440)), isFalse);
      // iPad mini, iPad Air
      expect(PlatformCaps.tabletScreen(const Size(744, 1133)), isTrue);
      expect(PlatformCaps.tabletScreen(const Size(1180, 820)), isTrue);
    });

    test('iOS is no longer taken for Android', () {
      debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
      addTearDown(() => debugDefaultTargetPlatformOverride = null);
      final caps = PlatformCaps.current();
      expect(caps.kind, isNot(DeviceKind.computer));
      expect(caps.deviceFiles, DeviceFilesKind.appDocuments);
      expect(caps.assistant || caps.notificationMirror, isFalse);
    });

    test('Android and Linux keep what they had', () {
      const a = PlatformCaps.android;
      expect(a.kind, DeviceKind.phone);
      expect(a.assistant && a.haptics && a.wake, isTrue);
      expect(a.deviceFiles, DeviceFilesKind.mediaStore);
      final linux = PlatformCaps.linux(host: 'archlinux');
      expect(linux.kind, DeviceKind.computer);
      expect(linux.phone, isFalse);
      expect(linux.assistant || linux.haptics || linux.wake, isFalse);
      expect(linux.deviceFiles, DeviceFilesKind.folder);
    });

    test('Settings: no Assistant, Haptics or Notifications yet', () {
      final sections = settingsSections(
        caps: _iphone,
        tools: true,
        desktop: false,
      );
      expect(sections, isNot(contains(SettingsSection.assistant)));
      expect(sections, isNot(contains(SettingsSection.haptics)));
      expect(sections, isNot(contains(SettingsSection.notifications)));
      expect(sections, isNot(contains(SettingsSection.desktopTools)));
      expect(sections, contains(SettingsSection.terminal));
    });

    test('nothing plays: the haptics come with I2', () async {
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
      expect(await h.play(HapticRecipe.confirm, lab: true), isNull);
      expect(fake.played, isEmpty);
    });
  });

  group('pairing (I0)', () {
    testWidgets('the iPhone says "this phone"', (t) async {
      await pumpDelve(t, paired: false, caps: _iphone);
      expect(find.text('Pair this phone'), findsOneWidget);
    });

    testWidgets('the iPad says "this iPad"', (t) async {
      await pumpDelve(t, paired: false, caps: _ipad);
      expect(find.text('Pair this iPad'), findsOneWidget);
      expect(find.text('Pair this computer'), findsNothing);
    });
  });

  group('iOS downloads (I0)', () {
    late Directory base;
    late IosDeviceFiles files;

    setUp(() {
      base = Directory.systemTemp.createTempSync('delve-ios');
      final documents = Directory('${base.path}/Documents')..createSync();
      final temporary = Directory('${base.path}/tmp')..createSync();
      files = IosDeviceFiles(
        documents: () async => documents,
        temporary: () async => temporary,
      );
    });
    tearDown(() => base.deleteSync(recursive: true));

    Future<String> scratch(String name, String text) async {
      final f = File('${await files.scratchDir()}/$name');
      await f.writeAsString(text);
      return f.path;
    }

    test(
      'the scratch folder is in tmp, downloads go to Documents/Delve',
      () async {
        expect(await files.scratchDir(), '${base.path}/tmp/delve/scratch');
        final a = await files.publish(
          await scratch('a.txt', 'one'),
          'notes.txt',
          'text/plain',
        );
        final b = await files.publish(
          await scratch('b.txt', 'two'),
          'notes.txt',
          'text/plain',
        );
        final root = '${base.path}/Documents/Delve';
        expect(Uri.parse(a).toFilePath(), '$root/notes.txt');
        expect(Uri.parse(b).toFilePath(), '$root/notes (2).txt');
        expect(File('$root/notes (2).txt').readAsStringSync(), 'two');
        expect(
          File('${base.path}/tmp/delve/scratch/a.txt').existsSync(),
          isFalse,
        );

        final c = await files.publish(
          await scratch('c.log', 'three'),
          'c.log',
          'text/plain',
          folder: 'proj/sub',
        );
        expect(Uri.parse(c).toFilePath(), '$root/proj/sub/c.log');
        expect(await files.freeFolder('proj'), 'proj (2)');
        expect(await files.freeFolder('other'), 'other');
      },
    );

    test('no other app opens a file yet (I2)', () async {
      expect(await files.open('file:///x.pdf', 'application/pdf'), isFalse);
      await files.share('file:///x.pdf', 'application/pdf');
    });
  });
}
