import 'dart:math' as math;

/// What [SilenceDetector] says after a chunk.
enum SilenceVerdict {
  /// Go on recording.
  listening,

  /// Speech was heard and has been followed by enough silence: the
  /// question is over.
  done,

  /// Nothing like speech for too long: give up.
  nothingHeard,
}

/// Decides when a spoken question is over, from the microphone's level (one
/// dBFS value per [chunk], as `VoiceRecorder.kt` sends them).
///
/// The room's noise is the quietest level of the first [calibration]; from
/// then on it follows the level: down at once, up slowly ([rise] dB per
/// chunk), so a voice that goes on does not become “noise” but a noisy room
/// soon does (and a voice already there in the first chunks is corrected at
/// its first pause). A chunk is voiced when it is [above] dB over the noise
/// (the threshold kept between [lowest] and [highest]). Speech is heard
/// after [minSpeech] of voiced chunks in a row; after that, [endSilence]
/// without a voiced chunk ends the question. With no speech within
/// [noSpeech] it gives up. Levels at or below [digitalSilence] (the
/// recorder's first, empty buffers) say nothing about the room.
class SilenceDetector {
  SilenceDetector({
    this.chunk = const Duration(milliseconds: 60),
    this.calibration = const Duration(milliseconds: 300),
    this.endSilence = const Duration(milliseconds: 1200),
    this.noSpeech = const Duration(seconds: 6),
    this.minSpeech = const Duration(milliseconds: 180),
    this.above = 10,
    this.rise = 0.15,
    this.lowest = -50,
    this.highest = -20,
    this.digitalSilence = -90,
  });

  final Duration chunk;
  final Duration calibration;
  final Duration endSilence;
  final Duration noSpeech;
  final Duration minSpeech;
  final double above;
  final double rise;
  final double lowest;
  final double highest;
  final double digitalSilence;

  double? _noise;
  int _seen = 0;
  int _voicedRun = 0;
  int _quietRun = 0;
  bool _heard = false;

  /// Speech has been heard.
  bool get heard => _heard;

  /// The noise as followed so far (null: nothing measured yet).
  double? get noise => _noise;

  /// The level a chunk needs to count as voiced.
  double get threshold =>
      ((_noise ?? lowest - above) + above).clamp(lowest, highest);

  int _chunks(Duration d) =>
      math.max(1, (d.inMicroseconds / chunk.inMicroseconds).ceil());

  SilenceVerdict add(double db) {
    _seen++;
    final real = db > digitalSilence;
    final noise = _noise;
    if (_seen <= _chunks(calibration)) {
      // the room before anything is judged
      if (real) _noise = noise == null ? db : math.min(noise, db);
      return SilenceVerdict.listening;
    }
    if (real) {
      _noise = noise == null || db < noise ? db : math.min(db, noise + rise);
    }
    final voiced = real && db >= threshold;
    if (voiced) {
      _voicedRun++;
      _quietRun = 0;
      if (_voicedRun >= _chunks(minSpeech)) _heard = true;
    } else {
      _voicedRun = 0;
      _quietRun++;
    }
    if (_heard && _quietRun >= _chunks(endSilence)) {
      return SilenceVerdict.done;
    }
    if (!_heard && _seen >= _chunks(noSpeech)) {
      return SilenceVerdict.nothingHeard;
    }
    return SilenceVerdict.listening;
  }
}

/// A level for the waveform's bars: 0 (quiet, [quiet] dBFS and below) – 1
/// (loud, [loud] and above).
double levelOf(double db, {double quiet = -60, double loud = -15}) =>
    ((db - quiet) / (loud - quiet)).clamp(0.0, 1.0);
