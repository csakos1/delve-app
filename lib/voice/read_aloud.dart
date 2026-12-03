import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';

import '../api/api_error.dart';
import 'speech_output.dart';
import 'speech_text.dart';
import 'wav.dart';

/// Where the words come from: the computer cuts the answer up (numbers,
/// units written out) and speaks it (API 31). Android: [DelveApi] behind
/// the assistant's gate; tests: a fake.
abstract class SpeechSource {
  /// The computer may speak (API 31 and `/meta`'s `tts`).
  bool get hasVoice;

  /// The answer as the computer's voice reads it; null: the server cannot
  /// say (older than API 31) – the app cuts it up itself.
  Future<List<String>?> prepare(String markdown);

  /// One segment spoken by the computer.
  Future<WavAudio> speak(String text, CancelToken cancel);
}

enum ReadPhase {
  idle,

  /// The answer is being cut up, the first words fetched: the line moves,
  /// the time stands.
  preparing,
  speaking,
}

/// Why reading stopped by itself.
enum ReadTrouble {
  /// Neither the computer nor the phone has a voice for it.
  noVoice,
}

/// One answer being read, as the card shows it.
@immutable
class ReadingView {
  const ReadingView({
    required this.phase,
    required this.phoneVoice,
    required this.segment,
    required this.total,
    required this.segmentLength,
    this.startedAt,
  });

  final ReadPhase phase;

  /// The phone's own voice reads (the computer cannot).
  final bool phoneVoice;

  /// The segment heard now, of [total]; [segmentLength]: how long it plays.
  final int segment;
  final int total;
  final Duration segmentLength;

  /// The first word (null while preparing).
  final DateTime? startedAt;
}

/// Reading an answer aloud (V3c): the segments one after the other, the
/// next one fetched while one plays; when the computer cannot speak (busy,
/// away, failed – at the start or halfway) the phone's own voice reads the
/// rest. One answer at a time: a new one stops the one before.
class ReadAloud extends ChangeNotifier {
  ReadAloud({required this.output, required this.source});

  final SpeechOutput output;
  final SpeechSource source;

  ReadPhase _phase = ReadPhase.idle;
  int? _messageId;
  bool _phoneVoice = false;
  int _segment = 0;
  int _total = 0;
  Duration _segmentLength = Duration.zero;
  DateTime? _startedAt;
  ReadTrouble? _trouble;

  /// Bumped by every start and stop: work of an earlier one gives up.
  int _gen = 0;
  final Set<CancelToken> _fetches = {};
  bool _disposed = false;

  ReadPhase get phase => _phase;
  bool get active => _phase != ReadPhase.idle;

  /// The message being read.
  int? get messageId => _messageId;
  bool get phoneVoice => _phoneVoice;
  ReadTrouble? get trouble => _trouble;

  bool isReading(int messageId) => active && _messageId == messageId;

  /// What the card shows for [messageId] (null: not being read).
  ReadingView? viewOf(int messageId) => !isReading(messageId)
      ? null
      : ReadingView(
          phase: _phase,
          phoneVoice: _phoneVoice,
          segment: _segment,
          total: _total,
          segmentLength: _segmentLength,
          startedAt: _startedAt,
        );

  void clearTrouble() => _trouble = null;

  /// Reads [markdown] (the answer [messageId] as written); whatever was
  /// being read stops.
  Future<void> read(int messageId, String markdown) async {
    final wasActive = active;
    final gen = _next();
    _phase = ReadPhase.preparing;
    _messageId = messageId;
    _phoneVoice = false;
    _segment = 0;
    _total = 0;
    _segmentLength = Duration.zero;
    _startedAt = null;
    _trouble = null;
    _notify();
    if (wasActive) await output.stop();

    var voice = source.hasVoice;
    List<String>? segments;
    try {
      segments = await source.prepare(markdown);
    } on ApiUnreachable {
      voice = false; // no use asking it to speak either
    } on Object {
      // too long for the server, or it failed: cut up here
    }
    if (gen != _gen) return;
    if (segments == null || segments.isEmpty) {
      segments = speechSegments(markdown);
    }
    if (segments.isEmpty) {
      await _end(gen);
      return;
    }
    _total = segments.length;
    _phoneVoice = !voice;
    await output.begin();
    if (gen != _gen) return;

    final said = segments;
    Future<WavAudio?> fetch(int i) async {
      final cancel = CancelToken();
      _fetches.add(cancel);
      try {
        return await source.speak(said[i], cancel);
      } on Object {
        return null;
      } finally {
        _fetches.remove(cancel);
      }
    }

    var next = voice ? fetch(0) : null;
    var written = false;
    for (var i = 0; i < said.length; i++) {
      if (gen != _gen) return;
      if (!_phoneVoice) {
        final audio = await next;
        if (gen != _gen) return;
        if (audio != null) {
          // the next one comes while this one plays
          next = i + 1 < said.length ? fetch(i + 1) : null;
          _at(i, audio.length);
          if (!await output.write(audio.pcm, audio.rate)) {
            await _end(gen);
            return;
          }
          written = true;
          continue;
        }
        // the computer cannot speak: the phone reads the rest, after what
        // was written has been heard
        _phoneVoice = true;
        if (written && !await output.drain()) {
          await _end(gen);
          return;
        }
        written = false;
        if (gen != _gen) return;
      }
      _at(i, _estimate(said[i]));
      switch (await output.say(said[i])) {
        case SayResult.ok:
          break;
        case SayResult.stopped:
          await _end(gen);
          return;
        case SayResult.unavailable:
          if (gen == _gen) _trouble = ReadTrouble.noVoice;
          await _end(gen);
          return;
      }
    }
    if (written && !await output.drain()) {
      await _end(gen);
      return;
    }
    await _end(gen);
  }

  /// Silence at once (Stop, the microphone, a new question, the surface
  /// going).
  Future<void> stop() async {
    if (!active) return;
    _next();
    _phase = ReadPhase.idle;
    _messageId = null;
    _notify();
    await output.stop();
    await output.end();
  }

  int _next() {
    for (final f in _fetches) {
      f.cancel();
    }
    _fetches.clear();
    return ++_gen;
  }

  void _at(int segment, Duration length) {
    _phase = ReadPhase.speaking;
    _segment = segment;
    _segmentLength = length;
    _startedAt ??= DateTime.now();
    _notify();
  }

  /// This reading is over (unless another one took its place).
  Future<void> _end(int gen) async {
    if (gen != _gen) return;
    _next();
    _phase = ReadPhase.idle;
    _messageId = null;
    _notify();
    await output.end();
  }

  /// About how long the phone takes to say [text] (~14 characters a
  /// second): the progress line's pace.
  static Duration _estimate(String text) =>
      Duration(milliseconds: 300 + text.length * 70);

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    if (active) {
      _next();
      _phase = ReadPhase.idle;
      unawaited(output.stop().then((_) => output.end()));
    }
    _disposed = true;
    super.dispose();
  }
}
