import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// How the phone's own voice ended a text.
enum SayResult {
  /// Said to the end.
  ok,

  /// Stopped ([SpeechOutput.stop]) before the end.
  stopped,

  /// The phone has no voice for Hungarian (or none at all).
  unavailable,
}

/// The speaker (V3c): the computer's voice as PCM16 mono chunks, one
/// segment of an answer after the other without a gap, or the phone's own
/// voice (Android TextToSpeech, Hungarian). Android: `SpeechChannel.kt`
/// behind the `hu.csakos.delve/speech` channel of the assistant's surface.
/// Tests: a fake.
abstract class SpeechOutput {
  /// An answer starts: other apps' sound ducks.
  Future<void> begin();

  /// Plays [pcm] (16-bit little endian, mono, [rate]) after what was written
  /// before; true once it is taken (most of it has been heard by then),
  /// false: stopped meanwhile.
  Future<bool> write(Uint8List pcm, int rate);

  /// True when everything written has been heard; false: stopped meanwhile.
  Future<bool> drain();

  /// The phone's own voice says [text].
  Future<SayResult> say(String text);

  /// Silence at once; every waiting call answers stopped.
  Future<void> stop();

  /// The answer is over: other apps' sound comes back.
  Future<void> end();
}

/// The `hu.csakos.delve/speech` channel (`SpeechChannel.kt`).
class ChannelSpeechOutput implements SpeechOutput {
  const ChannelSpeechOutput();

  static const _channel = MethodChannel('hu.csakos.delve/speech');

  Future<String?> _call(String method, [Object? args]) async {
    try {
      return await _channel.invokeMethod<String>(method, args);
    } on MissingPluginException {
      return null;
    } on PlatformException {
      return null;
    }
  }

  @override
  Future<void> begin() => _call('begin');

  @override
  Future<bool> write(Uint8List pcm, int rate) async =>
      await _call('write', {'pcm': pcm, 'rate': rate}) == 'ok';

  @override
  Future<bool> drain() async => await _call('drain') == 'ok';

  @override
  Future<SayResult> say(String text) async =>
      switch (await _call('say', {'text': text})) {
        'ok' => SayResult.ok,
        'stopped' => SayResult.stopped,
        _ => SayResult.unavailable,
      };

  @override
  Future<void> stop() => _call('stop');

  @override
  Future<void> end() => _call('end');
}

final speechOutputProvider = Provider<SpeechOutput>(
  (ref) => const ChannelSpeechOutput(),
);
