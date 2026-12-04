import 'package:flutter/services.dart';

import 'assist_screen.dart';

/// The assistant's Android activity (`AssistActivity.kt`), as the surface
/// talks to it: the activity is translucent and full screen, the surface
/// draws everything on it.
abstract class AssistWindow {
  /// The surface has finished its closing motion: the activity goes, with
  /// no window animation. A run that is going on goes on on the server.
  Future<void> close();

  /// Continue in Delve: the app opens [chatId] (null: the app as it is,
  /// e.g. to pair), then the surface goes.
  Future<void> openInDelve(String? chatId);

  /// What this call saw of the screen (V1b), once the system has handed it
  /// over (at most ~1 s); null: not known here.
  Future<AssistScreen?> screen();

  /// [onShow]: the assistant was called again while the surface is up (the
  /// power button held again) – a new call starts a new chat.
  /// [onDisplayed]: the window shows the surface's first frame – the
  /// opening starts then, so that it is seen; with how the screen is turned
  /// (Android's `Display.getRotation`, 0–3: where the power button is).
  void listen({
    required void Function() onShow,
    required void Function(int rotation) onDisplayed,
  });
}

/// The `hu.csakos.delve/assist` channel of `AssistActivity.kt`.
class ChannelAssistWindow implements AssistWindow {
  const ChannelAssistWindow();

  static const _channel = MethodChannel('hu.csakos.delve/assist');

  @override
  Future<void> close() async {
    try {
      await _channel.invokeMethod<void>('close');
    } on MissingPluginException {
      // no activity (a test): nothing to close
    } on PlatformException {
      // the activity is going anyway
    }
  }

  @override
  Future<void> openInDelve(String? chatId) async {
    try {
      await _channel.invokeMethod<void>('open', chatId);
    } on MissingPluginException {
      // no activity
    } on PlatformException {
      // the chat is on the server: the app's list has it anyway
    }
  }

  @override
  Future<AssistScreen?> screen() async {
    try {
      final map = await _channel.invokeMapMethod<Object?, Object?>('screen');
      return AssistScreen.fromMap(map);
    } on MissingPluginException {
      return null;
    } on PlatformException {
      return null;
    }
  }

  @override
  void listen({
    required void Function() onShow,
    required void Function(int rotation) onDisplayed,
  }) {
    _channel.setMethodCallHandler((call) async {
      switch (call.method) {
        case 'show':
          onShow();
        case 'displayed':
          onDisplayed(call.arguments is int ? call.arguments as int : 0);
      }
      return null;
    });
  }
}
