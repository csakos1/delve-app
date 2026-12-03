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

/// A WAV's samples: 16-bit little endian PCM, mono, at [rate].
final class WavAudio {
  const WavAudio({required this.pcm, required this.rate});

  final Uint8List pcm;
  final int rate;

  Duration get length => pcmLength(pcm.length, rate: rate);
}

/// The samples of a WAV the computer's voice sent (V3c): PCM, mono, 16-bit;
/// null for anything else (or a broken file). The chunks are walked, so a
/// `LIST` chunk before `data` is fine.
WavAudio? readWav(Uint8List bytes) {
  if (bytes.length < 44) return null;
  final b = ByteData.sublistView(bytes);
  String tag(int at) => String.fromCharCodes(bytes.sublist(at, at + 4));
  if (tag(0) != 'RIFF' || tag(8) != 'WAVE') return null;
  int? rate;
  var at = 12;
  while (at + 8 <= bytes.length) {
    final id = tag(at);
    final size = b.getUint32(at + 4, Endian.little);
    final body = at + 8;
    if (id == 'fmt ') {
      if (body + 16 > bytes.length) return null;
      final format = b.getUint16(body, Endian.little);
      final channels = b.getUint16(body + 2, Endian.little);
      final bits = b.getUint16(body + 14, Endian.little);
      if (format != 1 || channels != 1 || bits != 16) return null;
      rate = b.getUint32(body + 4, Endian.little);
    } else if (id == 'data') {
      if (rate == null || rate <= 0) return null;
      final end = body + size > bytes.length ? bytes.length : body + size;
      final whole = end - (end - body) % 2;
      return WavAudio(
        pcm: Uint8List.sublistView(bytes, body, whole),
        rate: rate,
      );
    }
    at = body + size + size % 2; // chunks are padded to even sizes
  }
  return null;
}
