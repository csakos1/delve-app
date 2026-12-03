import 'package:flutter/foundation.dart';

/// `tts_plan` (API 31, V3c): an answer as the computer's voice reads it –
/// the text of the `POST /tts` requests in order (numbers, units and dates
/// written out, a code block or a table as one sentence), and whether it
/// was cut (the last segment then says the rest is on the screen).
@immutable
class TtsPlan {
  const TtsPlan({required this.segments, this.cut = false});

  factory TtsPlan.fromJson(Map<String, Object?> json) => TtsPlan(
    segments: [
      for (final s in json['segments'] as List<Object?>? ?? const [])
        if (s is String && s.trim().isNotEmpty) s,
    ],
    cut: json['cut'] as bool? ?? false,
  );

  final List<String> segments;
  final bool cut;

  Map<String, Object?> toJson() => {'segments': segments, 'cut': cut};
}
