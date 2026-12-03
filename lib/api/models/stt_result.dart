import 'package:flutter/foundation.dart';

/// `stt_result` (API 30, V3a): what the computer heard in a recording – the
/// text with the server's corrections applied (`/etc/delve/stt-fixes.conf`),
/// the recording's length and the recognizer's own time. Nothing of it is
/// stored on the server.
@immutable
class SttResult {
  const SttResult({required this.text, this.seconds = 0, this.ms = 0});

  factory SttResult.fromJson(Map<String, Object?> json) => SttResult(
    text: json['text'] as String? ?? '',
    seconds: (json['seconds'] as num?)?.toDouble() ?? 0,
    ms: (json['ms'] as num?)?.toInt() ?? 0,
  );

  final String text;

  /// The recording's length.
  final double seconds;

  /// How long the recognizer took (decoding and the model).
  final int ms;

  Map<String, Object?> toJson() => {'text': text, 'seconds': seconds, 'ms': ms};
}
