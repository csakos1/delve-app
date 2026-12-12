import 'package:delve/app/platform.dart';
import 'package:delve/assist/assistant_settings.dart';
import 'package:delve/ui/screens/settings_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/assistant_fakes.dart';
import 'support/harness.dart';

void main() {
  Finder settingsList() => find
      .descendant(
        of: find.byType(SettingsScreen),
        matching: find.byType(Scrollable),
      )
      .first;

  Future<void> openSettings(WidgetTester t) async {
    await t.tap(find.text('More'));
    await t.pumpAndSettle();
    await t.tap(find.text('Settings'));
    await t.pumpAndSettle();
  }

  /// A Settings row on screen: built is not enough – the list builds ahead
  /// of its edge, and a row there is not tapped.
  Future<void> showRow(WidgetTester t, Finder row) async {
    await t.scrollUntilVisible(row, 200, scrollable: settingsList());
    await t.ensureVisible(row);
    await t.pumpAndSettle();
  }

  Future<void> tapShown(WidgetTester t, Finder f) async {
    await t.ensureVisible(f);
    await t.pumpAndSettle();
    await t.tap(f);
    await t.pumpAndSettle();
  }

  group('Settings → Assistant (V1b)', () {
    testWidgets('the row says whether Delve is the default; the page opens '
        'the system setting and keeps the screen and voice switches', (
      t,
    ) async {
      final assistant = FakeAssistant();
      await pumpDelve(t, assistant: assistant);
      await openSettings(t);
      final row = find.byKey(const Key('settings.assistant'));
      await showRow(t, row);
      expect(
        find.descendant(
          of: row,
          matching: find.text('Not the default assistant'),
        ),
        findsOneWidget,
      );

      await t.tap(row);
      await t.pumpAndSettle();
      expect(find.byKey(const Key('assistant.status')), findsOneWidget);
      expect(find.text('Not the default assistant'), findsOneWidget);
      await tapShown(t, find.byKey(const Key('assistant.openSystem')));
      expect(assistant.systemOpened, 1);

      // the design's defaults
      bool on(String key) =>
          t.widget<SwitchListTile>(find.byKey(Key('assistant.$key'))).value;
      expect(on('seeScreen'), isTrue);
      expect(on('listenWhenOpened'), isFalse);
      expect(on('sendWhatISaid'), isTrue);
      expect(on('readAloud'), isTrue);

      await tapShown(t, find.byKey(const Key('assistant.attach.text')));
      expect(assistant.current.screenshot, isFalse);
      await tapShown(t, find.byKey(const Key('assistant.readAloud')));
      expect(assistant.current.readAloud, isFalse);
      expect(on('readAloud'), isFalse);

      // off: the screen is not read, the choice waits
      await tapShown(t, find.byKey(const Key('assistant.seeScreen')));
      expect(assistant.current.seeScreen, isFalse);
      expect(
        t
            .widget<ListTile>(
              find.descendant(
                of: find.byKey(const Key('assistant.attach.shot')),
                matching: find.byType(ListTile),
              ),
            )
            .enabled,
        isFalse,
      );
      expect(t.takeException(), isNull);
    });

    testWidgets('the default assistant: the row and the card say so', (
      t,
    ) async {
      await pumpDelve(
        t,
        assistant: FakeAssistant(
          current: const AssistantSettings(isDefault: true),
        ),
      );
      await openSettings(t);
      final row = find.byKey(const Key('settings.assistant'));
      await showRow(t, row);
      expect(
        find.descendant(of: row, matching: find.text('Default assistant')),
        findsOneWidget,
      );
      await t.tap(row);
      await t.pumpAndSettle();
      expect(
        find.textContaining('Holding the power button opens Delve'),
        findsOneWidget,
      );
    });

    testWidgets('the last opening\'s times show at the end of the page, '
        'only once there are some; a switch keeps them', (t) async {
      const times =
          '14:58:02 · type 6 · key→show 612 ms · show→frame 94 ms · '
          'hold 500 ms · rise 150 ms · tick 12 ms · args a,b';
      final assistant = FakeAssistant(
        current: const AssistantSettings(isDefault: true, lastOpening: times),
      );
      await pumpDelve(t, assistant: assistant);
      await openSettings(t);
      final row = find.byKey(const Key('settings.assistant'));
      await showRow(t, row);
      await t.tap(row);
      await t.pumpAndSettle();
      final line = find.byKey(const Key('assistant.lastOpening'));
      await t.scrollUntilVisible(
        line,
        200,
        scrollable: find
            .descendant(
              of: find.byKey(const Key('assistant.list')),
              matching: find.byType(Scrollable),
            )
            .first,
      );
      expect(find.text('LAST OPENING (TIMES)'), findsOneWidget);
      expect(t.widget<SelectableText>(line).data, times);
      await tapShown(t, find.byKey(const Key('assistant.readAloud')));
      expect(assistant.current.lastOpening, times);
      expect(
        AssistantSettings.fromMap(const {'lastOpening': 'x'}).lastOpening,
        'x',
      );
      expect(AssistantSettings.fromMap(const {}).lastOpening, isNull);
    });

    testWidgets('a setting the phone does not save comes back, with a note', (
      t,
    ) async {
      final assistant = FakeAssistant()..failSet = true;
      await pumpDelve(t, assistant: assistant);
      await openSettings(t);
      final row = find.byKey(const Key('settings.assistant'));
      await showRow(t, row);
      await t.tap(row);
      await t.pumpAndSettle();
      await tapShown(t, find.byKey(const Key('assistant.listenWhenOpened')));
      expect(
        t
            .widget<SwitchListTile>(
              find.byKey(const Key('assistant.listenWhenOpened')),
            )
            .value,
        isFalse,
      );
      expect(find.text("Couldn't save the setting."), findsOneWidget);
    });

    test('the desktop has no Assistant section', () {
      final l = settingsSections(
        caps: PlatformCaps.linux(),
        tools: true,
        desktop: false,
      );
      expect(l, isNot(contains(SettingsSection.assistant)));
      expect(
        settingsSections(
          caps: PlatformCaps.android,
          tools: true,
          desktop: false,
        ),
        contains(SettingsSection.assistant),
      );
    });
  });
}
