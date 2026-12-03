import 'dart:typed_data';

/// The microphone's rate (`VoiceRecorder.kt`).
const int kVoiceRate = 16000;

/// [pcm] (16-bit little endian samples, mono, [rate]) as a WAV file – the
/// 44-byte RIFF header in front, the samples as they are.
Uint8List wavOf(Uint8List pcm, {int rate = kVoiceRate}) {
  final size = pcm.length - pcm.length % 2; // whole samples only
  final out = Uint8List(44 + size);
  final h = ByteData.sublistView(out, 0, 44);
  void tag(int at, String s) {
    for (var i = 0; i < 4; i++) {
      h.setUint8(at + i, s.codeUnitAt(i));
    }
  }

  tag(0, 'RIFF');
  h.setUint32(4, 36 + size, Endian.little);
  tag(8, 'WAVE');
  tag(12, 'fmt ');
  h
    ..setUint32(16, 16, Endian.little) // the fmt chunk's size
    ..setUint16(20, 1, Endian.little) // PCM
    ..setUint16(22, 1, Endian.little) // mono
    ..setUint32(24, rate, Endian.little)
    ..setUint32(28, rate * 2, Endian.little) // bytes per second
    ..setUint16(32, 2, Endian.little) // bytes per frame
    ..setUint16(34, 16, Endian.little); // bits per sample
  tag(36, 'data');
  h.setUint32(40, size, Endian.little);
  out.setRange(44, 44 + size, pcm);
  return out;
}

/// How long [bytes] of 16-bit mono samples at [rate] play.
Duration pcmLength(int bytes, {int rate = kVoiceRate}) =>
    Duration(microseconds: (bytes ~/ 2) * 1000000 ~/ rate);
