import 'dart:async';

import 'package:flutter/foundation.dart';

import '../api/api_error.dart';
import '../api/models/models.dart';
import '../haptics/haptics.dart';
import 'silence.dart';
import 'voice_input.dart';
import 'wav.dart';

/// Where a spoken question is.
enum VoicePhase {
  /// Nothing: the microphone is off.
  idle,

  /// The microphone records; the bars follow its level.
  listening,

  /// The recording is on its way to the computer.
  transcribing,

  /// The text is back ([VoiceTake.text]); the one who listens decides what
  /// becomes of it (the assistant: sent after 1 s unless Undo), then calls
  /// [VoiceTake.done].
  recognised,
}

/// Why a spoken question came to nothing.
enum VoiceFailure {
  /// The microphone was not allowed (it may be asked again).
  micDenied,

  /// The microphone is denied for good: only the app's settings allow it.
  micBlocked,

  /// Another app holds the microphone, or the phone gave none.
  micBusy,

  /// Nothing like speech, or an empty text back.
  nothingHeard,

  /// 503: speech recognition does not run on the computer.
  sttUnavailable,

  /// The recognizer failed (502) or answered something unexpected.
  sttFailed,

  /// 413 / 422: the recording itself was refused (too long, not audio).
  badAudio,

  /// No answer from the server.
  unreachable,

  /// The server has no speech to text yet (older than API 30).
  serverTooOld;

  /// The same recording may go again (Retry).
  bool get retryable => switch (this) {
    VoiceFailure.sttUnavailable ||
    VoiceFailure.sttFailed ||
    VoiceFailure.unreachable => true,
    _ => false,
  };

  /// Said for a moment only (the others stay until something else happens).
  bool get passing => switch (this) {
    VoiceFailure.micDenied ||
    VoiceFailure.nothingHeard ||
    VoiceFailure.serverTooOld ||
    VoiceFailure.badAudio => true,
    _ => false,
  };

  static VoiceFailure of(ApiError e) => switch (e) {
    ApiRequestError(status: 503) => sttUnavailable,
    ApiRequestError(code: 'empty') => nothingHeard,
    ApiRequestError(status: 404 || 405) => serverTooOld,
    ApiRequestError(status: 413 || 422) => badAudio,
    ApiUnreachable() => unreachable,
    _ => sttFailed,
  };
}

/// How many levels the bars keep (the newest at the right).
const int kVoiceLevels = 48;

/// Shorter than this is no question (a tap on the microphone and Stop).
const Duration kVoiceMinLength = Duration(milliseconds: 300);

/// One spoken question at a time (V3): the microphone, the level bars, the
/// end of the question by silence ([SilenceDetector]) or Stop, the recording
/// to the computer as WAV, the text back. The recording is kept in memory
/// only until the text is back – or, when that failed, for Retry while the
/// surface is up.
///
/// Its haptics (H4b): [haptic] gets `listenOn` when the microphone starts
/// and `listenOff` when it stops by itself (silence, its limit, nothing
/// heard); Stop by hand says nothing (the finger knows), and nothing plays
/// while it listens.
class VoiceTake extends ChangeNotifier {
  VoiceTake({
    required this.input,
    required this.transcribe,
    this.onText,
    this.haptic,
    this.chunk = const Duration(milliseconds: 60),
    SilenceDetector Function()? detector,
  }) : _newDetector = detector ?? SilenceDetector.new;

  final VoiceInput input;

  /// The recording (WAV) to text: `POST /stt`; throws an [ApiError].
  final Future<SttResult> Function(Uint8List wav) transcribe;

  /// The text is back (phase [VoicePhase.recognised]).
  final void Function(String text)? onText;

  /// Plays a haptic (the surface's; null: none).
  final void Function(HapticRecipe recipe)? haptic;

  /// One level per chunk (the recorder's 60 ms).
  final Duration chunk;
  final SilenceDetector Function() _newDetector;

  VoicePhase _phase = VoicePhase.idle;
  VoicePhase get phase => _phase;

  bool get busy =>
      _phase == VoicePhase.listening || _phase == VoicePhase.transcribing;

  /// The newest levels (0 – 1), oldest first, at most [kVoiceLevels].
  List<double> get levels => List.unmodifiable(_levels);
  final List<double> _levels = [];

  int _chunks = 0;

  /// How long it has listened.
  Duration get elapsed => chunk * _chunks;

  /// The recognised text (phase [VoicePhase.recognised]).
  String? get text => _text;
  String? _text;

  VoiceFailure? get failure => _failure;
  VoiceFailure? _failure;

  /// The last recording, kept for Retry after a failure that allows it.
  Uint8List? _wav;

  bool get canRetry =>
      _wav != null && _failure != null && _failure!.retryable && !busy;

  double _maxSeconds = 60;
  SilenceDetector? _detector;

  /// Bumped by every take and every cancel, so a late answer of an earlier
  /// one is dropped.
  int _take = 0;
  bool _disposed = false;

  void _changed() {
    if (!_disposed) notifyListeners();
  }

  /// Asks for the microphone when it must, then listens. False: it did not
  /// start ([failure] says why, when it is worth saying).
  Future<bool> start({required double maxSeconds}) async {
    if (busy) return false;
    final take = ++_take;
    _failure = null;
    _text = null;
    _wav = null;
    _phase = VoicePhase.idle;
    _changed();
    var permission = await input.permission();
    if (permission != MicPermission.granted) {
      if (take != _take || _disposed) return false;
      permission = await input.request();
    }
    if (take != _take || _disposed) return false;
    if (permission != MicPermission.granted) {
      _fail(
        permission == MicPermission.blocked
            ? VoiceFailure.micBlocked
            : VoiceFailure.micDenied,
      );
      return false;
    }
    input.listen(onLevel: _level, onEnd: _ended);
    final trouble = await input.start(maxSeconds: maxSeconds);
    if (take != _take || _disposed) {
      if (trouble == null) unawaited(input.cancel());
      return false;
    }
    if (trouble != null) {
      _fail(
        trouble == MicTrouble.noPermission
            ? VoiceFailure.micDenied
            : VoiceFailure.micBusy,
      );
      return false;
    }
    _maxSeconds = maxSeconds;
    _levels.clear();
    _chunks = 0;
    _detector = _newDetector();
    _phase = VoicePhase.listening;
    haptic?.call(HapticRecipe.listenOn);
    _changed();
    return true;
  }

  void _level(double db) {
    if (_phase != VoicePhase.listening || _disposed) return;
    _chunks++;
    _levels.add(levelOf(db));
    if (_levels.length > kVoiceLevels) _levels.removeAt(0);
    final verdict = _detector!.add(db);
    _changed();
    final full = elapsed.inMilliseconds >= _maxSeconds * 1000;
    if (verdict == SilenceVerdict.done || full) {
      haptic?.call(HapticRecipe.listenOff);
      unawaited(finish());
    } else if (verdict == SilenceVerdict.nothingHeard) {
      haptic?.call(HapticRecipe.listenOff);
      unawaited(_giveUp());
    }
  }

  void _ended(String why) {
    if (_phase != VoicePhase.listening || _disposed) return;
    if (why == 'limit') {
      haptic?.call(HapticRecipe.listenOff);
      unawaited(finish());
    } else {
      unawaited(_abandon(VoiceFailure.micBusy));
    }
  }

  /// The question is over (Stop, or silence): the recording goes to the
  /// computer.
  Future<void> finish() async {
    if (_phase != VoicePhase.listening) return;
    final take = _take;
    _phase = VoicePhase.transcribing;
    _changed();
    final pcm = await input.stop();
    if (take != _take || _disposed) return;
    if (pcmLength(pcm.length) < kVoiceMinLength) {
      _fail(VoiceFailure.nothingHeard);
      return;
    }
    _wav = wavOf(pcm);
    await _recognise(take);
  }

  /// The same recording again, after a failure that allows it.
  Future<void> retry() async {
    if (!canRetry) return;
    final take = ++_take;
    _failure = null;
    _phase = VoicePhase.transcribing;
    _changed();
    await _recognise(take);
  }

  Future<void> _recognise(int take) async {
    try {
      final result = await transcribe(_wav!);
      if (take != _take || _disposed) return;
      final text = result.text.trim();
      if (text.isEmpty) {
        _wav = null;
        _fail(VoiceFailure.nothingHeard);
        return;
      }
      _wav = null;
      _text = text;
      _phase = VoicePhase.recognised;
      onText?.call(text);
      _changed();
    } on ApiError catch (e) {
      if (take != _take || _disposed) return;
      final failure = VoiceFailure.of(e);
      if (!failure.retryable) _wav = null;
      _fail(failure);
    }
  }

  Future<void> _giveUp() => _abandon(VoiceFailure.nothingHeard);

  Future<void> _abandon(VoiceFailure failure) async {
    if (_phase != VoicePhase.listening) return;
    _take++;
    _phase = VoicePhase.idle;
    await input.cancel();
    _fail(failure);
  }

  void _fail(VoiceFailure failure) {
    _failure = failure;
    _phase = VoicePhase.idle;
    _changed();
  }

  /// The recognised text was taken (sent, or left in the field).
  void done() {
    if (_phase != VoicePhase.recognised) return;
    _phase = VoicePhase.idle;
    _text = null;
    _changed();
  }

  /// The failure was said (or is no longer worth saying).
  void clearFailure() {
    if (_failure == null) return;
    _failure = null;
    _wav = null;
    _changed();
  }

  /// Everything stops: a recording is dropped, a late text is ignored.
  Future<void> cancel() async {
    final was = _phase;
    _take++;
    _phase = VoicePhase.idle;
    _text = null;
    _failure = null;
    _wav = null;
    _changed();
    if (was == VoicePhase.listening) await input.cancel();
  }

  @override
  void dispose() {
    if (_phase == VoicePhase.listening) unawaited(input.cancel());
    _disposed = true;
    _take++;
    super.dispose();
  }
}
