import 'dart:typed_data';

import 'package:delve/voice/voice_input.dart';

/// The microphone as `VoiceRecorder.kt` would be: the permission and what
/// its dialog answers, a take that a test feeds with levels ([level],
/// [speak], [silence]) and ends ([end]), the samples [stop] hands over.
class FakeVoice implements VoiceInput {
  FakeVoice({
    this.state = MicPermission.granted,
    this.dialog = MicPermission.granted,
  });

  /// The permission as it is.
  MicPermission state;

  /// What the system dialog answers (and then is).
  MicPermission dialog;
  int requested = 0;

  /// The next start fails so.
  MicTrouble? trouble;

  bool recording = false;
  final starts = <double>[];
  int stops = 0;
  int cancels = 0;
  int haptics = 0;
  int settingsOpened = 0;

  /// What the next [stop] hands over (default: 2 s of samples).
  Uint8List samples = Uint8List(16000 * 2 * 2);

  void Function(double db)? _onLevel;
  void Function(String why)? _onEnd;

  @override
  Future<MicPermission> permission() async =>
      state == MicPermission.blocked ? MicPermission.denied : state;

  @override
  Future<MicPermission> request() async {
    requested++;
    state = dialog;
    return dialog;
  }

  @override
  Future<MicTrouble?> start({required double maxSeconds}) async {
    if (trouble case final t?) return t;
    starts.add(maxSeconds);
    recording = true;
    return null;
  }

  @override
  Future<Uint8List> stop() async {
    stops++;
    recording = false;
    return samples;
  }

  @override
  Future<void> cancel() async {
    if (recording) cancels++;
    recording = false;
  }

  @override
  Future<void> openSettings() async => settingsOpened++;

  @override
  void haptic() => haptics++;

  @override
  void listen({
    required void Function(double db) onLevel,
    required void Function(String why) onEnd,
  }) {
    _onLevel = onLevel;
    _onEnd = onEnd;
  }

  /// One 60 ms chunk at [db].
  void level(double db) {
    if (recording) _onLevel!(db);
  }

  /// [chunks] of speech (-25 dBFS).
  void speak([int chunks = 10]) {
    for (var i = 0; i < chunks; i++) {
      level(-25);
    }
  }

  /// [chunks] of a quiet room (-60 dBFS); 20 end a question that was heard.
  void silence([int chunks = 20]) {
    for (var i = 0; i < chunks; i++) {
      level(-60);
    }
  }

  /// A spoken question as the detector hears it: the quiet room first,
  /// speech, then silence until it is over.
  void question() {
    silence(5);
    speak();
    silence();
  }

  /// The recorder stopped by itself (`limit` / `failed`).
  void end(String why) => _onEnd!(why);
}
