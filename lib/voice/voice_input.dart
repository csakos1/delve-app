import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Whether Delve may use the microphone. [blocked]: denied for good – only
/// the app's page in the system settings can allow it.
enum MicPermission { granted, denied, blocked }

/// Why the microphone did not start.
enum MicTrouble {
  /// The permission went away in between.
  noPermission,

  /// Another app holds the microphone (a call, a recorder).
  busy,

  /// The phone gave no microphone.
  unavailable,
}

/// The microphone (V3): 16 kHz mono PCM16 into memory, its level every
/// 60 ms while it records. Android: `VoiceRecorder.kt` behind the
/// `hu.csakos.delve/voice` channel of the activity that listens. Tests: a
/// fake.
abstract class VoiceInput {
  /// The permission as it is, no dialog ([MicPermission.blocked] is only
  /// known after [request]).
  Future<MicPermission> permission();

  /// Asks for the permission (the system's dialog, when Android shows it).
  Future<MicPermission> request();

  /// Starts recording, at most [maxSeconds]; null: it records.
  Future<MicTrouble?> start({required double maxSeconds});

  /// Ends the recording and hands over its samples (PCM16 little endian,
  /// 16 kHz, mono).
  Future<Uint8List> stop();

  /// Ends the recording; nothing is kept.
  Future<void> cancel();

  /// The app's page in the system settings (the microphone was blocked).
  Future<void> openSettings();

  /// A short tick: listening started, or stopped by itself.
  void haptic();

  /// [onLevel]: a chunk's level (dBFS, -96 … 0) while it records; [onEnd]:
  /// the recorder stopped by itself – `limit` (the longest recording) or
  /// `failed`.
  void listen({
    required void Function(double db) onLevel,
    required void Function(String why) onEnd,
  });
}

/// The `hu.csakos.delve/voice` channel (`VoiceRecorder.kt`).
class ChannelVoiceInput implements VoiceInput {
  const ChannelVoiceInput();

  static const _channel = MethodChannel('hu.csakos.delve/voice');

  static MicPermission _permission(String? s) => switch (s) {
    'granted' => MicPermission.granted,
    'blocked' => MicPermission.blocked,
    _ => MicPermission.denied,
  };

  @override
  Future<MicPermission> permission() async {
    try {
      return _permission(await _channel.invokeMethod<String>('permission'));
    } on MissingPluginException {
      return MicPermission.denied;
    } on PlatformException {
      return MicPermission.denied;
    }
  }

  @override
  Future<MicPermission> request() async {
    try {
      return _permission(await _channel.invokeMethod<String>('request'));
    } on MissingPluginException {
      return MicPermission.denied;
    } on PlatformException {
      return MicPermission.denied;
    }
  }

  @override
  Future<MicTrouble?> start({required double maxSeconds}) async {
    try {
      final why = await _channel.invokeMethod<String>('start', maxSeconds);
      return switch (why) {
        null => null,
        'no_permission' => MicTrouble.noPermission,
        'busy' => MicTrouble.busy,
        _ => MicTrouble.unavailable,
      };
    } on MissingPluginException {
      return MicTrouble.unavailable;
    } on PlatformException {
      return MicTrouble.unavailable;
    }
  }

  @override
  Future<Uint8List> stop() async {
    try {
      return await _channel.invokeMethod<Uint8List>('stop') ?? Uint8List(0);
    } on MissingPluginException {
      return Uint8List(0);
    } on PlatformException {
      return Uint8List(0);
    }
  }

  @override
  Future<void> cancel() async {
    try {
      await _channel.invokeMethod<void>('cancel');
    } on MissingPluginException {
      // nothing records
    } on PlatformException {
      // the recorder is gone anyway
    }
  }

  @override
  Future<void> openSettings() async {
    try {
      await _channel.invokeMethod<bool>('openSettings');
    } on MissingPluginException {
      // no settings here
    } on PlatformException {
      // nothing to open
    }
  }

  @override
  void haptic() {
    unawaited(HapticFeedback.lightImpact().catchError((Object _) {}));
  }

  @override
  void listen({
    required void Function(double db) onLevel,
    required void Function(String why) onEnd,
  }) {
    _channel.setMethodCallHandler((call) async {
      switch (call.method) {
        case 'level':
          if (call.arguments case final num db) onLevel(db.toDouble());
        case 'end':
          onEnd(call.arguments as String? ?? 'failed');
      }
      return null;
    });
  }
}

final voiceInputProvider = Provider<VoiceInput>(
  (ref) => const ChannelVoiceInput(),
);
