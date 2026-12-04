import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Settings → Assistant (V1b): whether Delve is the phone's default digital
/// assistant, and the assistant's switches. They live on the Android side
/// (`AssistPrefs.kt`): the assistant's surface runs an engine of its own,
/// and the call reads "Let Delve see the screen" before any Flutter runs.
class AssistantSettings {
  const AssistantSettings({
    this.isDefault,
    this.seeScreen = true,
    this.screenshot = true,
    this.listenWhenOpened = false,
    this.sendWhatISaid = true,
    this.readAloud = true,
    this.lastOpening,
  });

  /// null: the phone does not say.
  final bool? isDefault;

  /// Let Delve see the screen – sent only when attached.
  final bool seeScreen;

  /// When attached, send: Text and screenshot (false: Text only).
  final bool screenshot;

  /// The voice (V3): listen when opened, send what I said (after 1 s, with
  /// Undo), read answers aloud (only spoken questions).
  final bool listenWhenOpened;
  final bool sendWhatISaid;
  final bool readAloud;

  /// The last opening's times (`OpeningTimes.kt`): the system's call, the
  /// first frame, the parts of the phone's buzz; null: none yet.
  final String? lastOpening;

  static AssistantSettings fromMap(Map<Object?, Object?> m) {
    bool flag(String key, bool fallback) => m[key] as bool? ?? fallback;
    return AssistantSettings(
      isDefault: m['isDefault'] as bool?,
      seeScreen: flag(AssistantSwitch.seeScreen.key, true),
      screenshot: flag(AssistantSwitch.screenshot.key, true),
      listenWhenOpened: flag(AssistantSwitch.listenWhenOpened.key, false),
      sendWhatISaid: flag(AssistantSwitch.sendWhatISaid.key, true),
      readAloud: flag(AssistantSwitch.readAloud.key, true),
      lastOpening: m['lastOpening'] as String?,
    );
  }

  bool of(AssistantSwitch s) => switch (s) {
    AssistantSwitch.seeScreen => seeScreen,
    AssistantSwitch.screenshot => screenshot,
    AssistantSwitch.listenWhenOpened => listenWhenOpened,
    AssistantSwitch.sendWhatISaid => sendWhatISaid,
    AssistantSwitch.readAloud => readAloud,
  };

  AssistantSettings copyWith(AssistantSwitch s, {required bool on}) =>
      AssistantSettings(
        isDefault: isDefault,
        seeScreen: s == AssistantSwitch.seeScreen ? on : seeScreen,
        screenshot: s == AssistantSwitch.screenshot ? on : screenshot,
        listenWhenOpened: s == AssistantSwitch.listenWhenOpened
            ? on
            : listenWhenOpened,
        sendWhatISaid: s == AssistantSwitch.sendWhatISaid ? on : sendWhatISaid,
        readAloud: s == AssistantSwitch.readAloud ? on : readAloud,
        lastOpening: lastOpening,
      );
}

/// The switches, by their key on the Android side.
enum AssistantSwitch {
  seeScreen('seeScreen'),
  screenshot('screenshot'),
  listenWhenOpened('listenWhenOpened'),
  sendWhatISaid('sendWhatISaid'),
  readAloud('readAloud');

  const AssistantSwitch(this.key);
  final String key;
}

/// The Android side of Settings → Assistant. Tests: a fake.
abstract class AssistantPlatform {
  /// null: this platform has no assistant.
  Future<AssistantSettings?> state();

  Future<AssistantSettings?> set(AssistantSwitch s, {required bool on});

  /// Opens the system's digital assistant page (else Default apps); false:
  /// neither could be shown.
  Future<bool> openSystem();
}

/// MainActivity's `hu.csakos.delve/assistant` channel.
class ChannelAssistant implements AssistantPlatform {
  const ChannelAssistant();

  static const _channel = MethodChannel('hu.csakos.delve/assistant');

  static Future<AssistantSettings?> _settings(
    String method, [
    Object? arguments,
  ]) async {
    try {
      final map = await _channel.invokeMapMethod<Object?, Object?>(
        method,
        arguments,
      );
      return map == null ? null : AssistantSettings.fromMap(map);
    } on MissingPluginException {
      return null;
    } on PlatformException {
      return null;
    }
  }

  @override
  Future<AssistantSettings?> state() => _settings('state');

  @override
  Future<AssistantSettings?> set(AssistantSwitch s, {required bool on}) =>
      _settings('set', {'key': s.key, 'on': on});

  @override
  Future<bool> openSystem() async {
    try {
      return await _channel.invokeMethod<bool>('openSystem') ?? false;
    } on MissingPluginException {
      return false;
    } on PlatformException {
      return false;
    }
  }
}

final assistantPlatformProvider = Provider<AssistantPlatform>(
  (ref) => const ChannelAssistant(),
);

/// What Settings shows (its row, the page); invalidated after a change and
/// when the app comes back from the system's page.
final assistantSettingsProvider =
    FutureProvider.autoDispose<AssistantSettings?>(
      (ref) => ref.watch(assistantPlatformProvider).state(),
    );
