import 'dart:async';
import 'dart:typed_data';

import 'package:delve/api/api_error.dart';
import 'package:delve/api/models/models.dart';
import 'package:delve/haptics/haptics.dart';
import 'package:delve/voice/read_aloud.dart';
import 'package:delve/voice/silence.dart';
import 'package:delve/voice/speech_output.dart';
import 'package:delve/voice/speech_text.dart';
import 'package:delve/voice/voice_input.dart';
import 'package:delve/voice/voice_take.dart';
import 'package:delve/voice/wav.dart';
import 'package:dio/dio.dart' show CancelToken;
import 'package:flutter_test/flutter_test.dart';

import 'support/voice_fakes.dart';

/// Every pending microtask and zero-delay future runs.
Future<void> _settle() async {
  for (var i = 0; i < 10; i++) {
    await Future<void>.delayed(Duration.zero);
  }
}

void main() {
  group('SilenceDetector', () {
    /// The verdicts until the first that is not `listening`: (verdict, at
    /// which chunk, 1-based).
    (SilenceVerdict, int) run(Iterable<double> levels) {
      final d = SilenceDetector();
      var i = 0;
      for (final db in levels) {
        i++;
        final v = d.add(db);
        if (v != SilenceVerdict.listening) return (v, i);
      }
      return (SilenceVerdict.listening, i);
    }

    List<double> times(double db, int n) => List.filled(n, db);

    test('a quiet room: the question ends 1.2 s after the speech', () {
      expect(run([...times(-60, 5), ...times(-25, 10), ...times(-60, 30)]), (
        SilenceVerdict.done,
        35,
      ));
    });

    test('nothing said: it gives up after 6 s', () {
      expect(run(times(-60, 200)), (SilenceVerdict.nothingHeard, 100));
    });

    test('a click is no speech', () {
      expect(run([...times(-60, 5), ...times(-25, 2), ...times(-60, 200)]), (
        SilenceVerdict.nothingHeard,
        100,
      ));
    });

    test('a pause shorter than 1.2 s does not end it', () {
      expect(
        run([
          ...times(-60, 5),
          ...times(-25, 10),
          ...times(-60, 15),
          ...times(-25, 10),
          ...times(-60, 30),
        ]),
        (SilenceVerdict.done, 60),
      );
    });

    test('a noisy room: its noise is not speech', () {
      expect(run([...times(-38, 5), ...times(-20, 15), ...times(-38, 40)]), (
        SilenceVerdict.done,
        40,
      ));
    });

    test("the recorder's empty first buffers say nothing about the room", () {
      expect(
        run([
          ...times(-96, 3),
          ...times(-60, 5),
          ...times(-25, 10),
          ...times(-60, 30),
        ]),
        (SilenceVerdict.done, 38),
      );
    });

    test('speech from the first chunk on: corrected at its first pause', () {
      expect(
        run([
          ...times(-25, 20),
          ...times(-58, 3),
          ...times(-25, 10),
          ...times(-58, 30),
        ]),
        (SilenceVerdict.done, 53),
      );
    });

    test('the bars: -60 dBFS and below is 0, -15 and above 1', () {
      expect(levelOf(-96), 0);
      expect(levelOf(-60), 0);
      expect(levelOf(-37.5), closeTo(0.5, 1e-9));
      expect(levelOf(-15), 1);
      expect(levelOf(0), 1);
    });
  });

  group('WAV', () {
    test('the 44-byte header in front of the samples', () {
      final pcm = Uint8List.fromList(List.generate(3200, (i) => i % 256));
      final wav = wavOf(pcm);
      expect(wav.length, 44 + 3200);
      final h = ByteData.sublistView(wav);
      String tag(int at) => String.fromCharCodes(wav.sublist(at, at + 4));
      expect(tag(0), 'RIFF');
      expect(h.getUint32(4, Endian.little), 36 + 3200);
      expect(tag(8), 'WAVE');
      expect(tag(12), 'fmt ');
      expect(h.getUint32(16, Endian.little), 16);
      expect(h.getUint16(20, Endian.little), 1); // PCM
      expect(h.getUint16(22, Endian.little), 1); // mono
      expect(h.getUint32(24, Endian.little), 16000);
      expect(h.getUint32(28, Endian.little), 32000);
      expect(h.getUint16(32, Endian.little), 2);
      expect(h.getUint16(34, Endian.little), 16);
      expect(tag(36), 'data');
      expect(h.getUint32(40, Endian.little), 3200);
      expect(wav.sublist(44), pcm);
    });

    test('a half sample at the end is left out', () {
      final wav = wavOf(Uint8List(5));
      expect(wav.length, 44 + 4);
      expect(ByteData.sublistView(wav).getUint32(40, Endian.little), 4);
    });

    test('the length of the samples', () {
      expect(pcmLength(32000), const Duration(seconds: 1));
      expect(pcmLength(9600), const Duration(milliseconds: 300));
    });
  });

  group('VoiceTake', () {
    late FakeVoice mic;
    late List<Uint8List> sent;
    late List<String> texts;

    /// The haptics the take asked for (H4b).
    late List<HapticRecipe> felt;

    /// [answers] in turn: an [SttResult] comes back, an [ApiError] is
    /// thrown, a [Completer] waits.
    VoiceTake take(List<Object> answers) {
      mic = FakeVoice();
      sent = [];
      texts = [];
      felt = [];
      var n = 0;
      final t = VoiceTake(
        input: mic,
        transcribe: (wav) async {
          sent.add(wav);
          final a = answers[n < answers.length ? n : answers.length - 1];
          n++;
          if (a is Completer<SttResult>) return a.future;
          if (a is ApiError) throw a;
          return a as SttResult;
        },
        onText: texts.add,
        haptic: felt.add,
      );
      addTearDown(t.dispose);
      return t;
    }

    test(
      'listens, ends by silence, sends the WAV, the text comes back',
      () async {
        final t = take([const SttResult(text: ' Mennyi a vízállás? ')]);
        expect(await t.start(maxSeconds: 60), isTrue);
        expect(t.phase, VoicePhase.listening);
        expect(mic.starts, [60.0]);
        expect(felt, [HapticRecipe.listenOn]);
        mic.question();
        expect(t.elapsed, const Duration(milliseconds: 60 * 35));
        expect(t.levels, hasLength(35));
        await _settle();
        expect(mic.stops, 1);
        // stopped by itself: the voice breathes out
        expect(felt, [HapticRecipe.listenOn, HapticRecipe.listenOff]);
        expect(sent.single.sublist(0, 4), 'RIFF'.codeUnits);
        expect(t.phase, VoicePhase.recognised);
        expect(t.text, 'Mennyi a vízállás?');
        expect(texts, ['Mennyi a vízállás?']);
        t.done();
        expect((t.phase, t.text), (VoicePhase.idle, null));
      },
    );

    test('the bars keep the newest 48 levels', () async {
      final t = take([const SttResult(text: 'x')]);
      await t.start(maxSeconds: 60);
      mic
        ..silence(5)
        ..speak(60);
      expect(t.levels, hasLength(kVoiceLevels));
      expect(t.levels.last, levelOf(-25));
    });

    test('the permission: asked when not there; denied, blocked', () async {
      var t = take([const SttResult(text: 'x')]);
      mic
        ..state = MicPermission.denied
        ..dialog = MicPermission.granted;
      expect(await t.start(maxSeconds: 60), isTrue);
      expect(mic.requested, 1);

      t = take([const SttResult(text: 'x')]);
      mic
        ..state = MicPermission.denied
        ..dialog = MicPermission.denied;
      expect(await t.start(maxSeconds: 60), isFalse);
      expect((t.phase, t.failure), (VoicePhase.idle, VoiceFailure.micDenied));
      expect(t.failure!.passing, isTrue);
      expect(mic.starts, isEmpty);

      mic.dialog = MicPermission.blocked;
      expect(await t.start(maxSeconds: 60), isFalse);
      expect(t.failure, VoiceFailure.micBlocked);
      expect(t.failure!.passing, isFalse);
    });

    test('a microphone held by another app', () async {
      final t = take([const SttResult(text: 'x')]);
      mic.trouble = MicTrouble.busy;
      expect(await t.start(maxSeconds: 60), isFalse);
      expect(t.failure, VoiceFailure.micBusy);
    });

    test('nothing heard in 6 s: dropped, nothing sent', () async {
      final t = take([const SttResult(text: 'x')]);
      await t.start(maxSeconds: 60);
      mic.silence(100);
      await _settle();
      expect((mic.cancels, mic.stops), (1, 0));
      expect(t.failure, VoiceFailure.nothingHeard);
      expect(sent, isEmpty);
    });

    test('Stop at once: too short to be a question', () async {
      final t = take([const SttResult(text: 'x')]);
      await t.start(maxSeconds: 60);
      mic.samples = Uint8List(9000); // 0.28 s
      await t.finish();
      expect(t.failure, VoiceFailure.nothingHeard);
      expect(sent, isEmpty);
    });

    test('the limit: by the time listened, and by the recorder', () async {
      var t = take([const SttResult(text: 'x')]);
      await t.start(maxSeconds: 0.3);
      mic.silence(5);
      await _settle();
      expect(mic.stops, 1);
      expect(t.phase, VoicePhase.recognised);

      t = take([const SttResult(text: 'x')]);
      await t.start(maxSeconds: 60);
      mic.end('limit');
      await _settle();
      expect(mic.stops, 1);
      expect(t.phase, VoicePhase.recognised);

      t = take([const SttResult(text: 'x')]);
      await t.start(maxSeconds: 60);
      mic.end('failed');
      await _settle();
      expect(mic.cancels, 1);
      expect(t.failure, VoiceFailure.micBusy);
    });

    test('503: Retry sends the same recording again', () async {
      final t = take([
        const ApiRequestError(503, code: 'stt_unavailable'),
        const SttResult(text: 'mehet'),
      ]);
      await t.start(maxSeconds: 60);
      mic.question();
      await _settle();
      expect(t.failure, VoiceFailure.sttUnavailable);
      expect(t.canRetry, isTrue);
      await t.retry();
      expect(sent, hasLength(2));
      expect(identical(sent[0], sent[1]), isTrue);
      expect(
        (t.phase, t.text, t.failure),
        (VoicePhase.recognised, 'mehet', null),
      );
      expect(mic.starts, hasLength(1));
    });

    test('what each failure is', () {
      expect(
        VoiceFailure.of(const ApiRequestError(503, code: 'stt_unavailable')),
        VoiceFailure.sttUnavailable,
      );
      expect(
        VoiceFailure.of(const ApiRequestError(422, code: 'empty')),
        VoiceFailure.nothingHeard,
      );
      expect(
        VoiceFailure.of(const ApiRequestError(422, code: 'bad_audio')),
        VoiceFailure.badAudio,
      );
      expect(
        VoiceFailure.of(const ApiRequestError(413, code: 'too_large')),
        VoiceFailure.badAudio,
      );
      expect(
        VoiceFailure.of(const ApiRequestError(404)),
        VoiceFailure.serverTooOld,
      );
      expect(
        VoiceFailure.of(const ApiRequestError(502, code: 'stt_failed')),
        VoiceFailure.sttFailed,
      );
      expect(
        VoiceFailure.of(const ApiUnreachable('pc', 'timeout')),
        VoiceFailure.unreachable,
      );
      expect(VoiceFailure.unreachable.retryable, isTrue);
      expect(VoiceFailure.badAudio.retryable, isFalse);
    });

    test('a failure that cannot be retried keeps no recording', () async {
      final t = take([const ApiRequestError(422, code: 'bad_audio')]);
      await t.start(maxSeconds: 60);
      mic.question();
      await _settle();
      expect(t.failure, VoiceFailure.badAudio);
      expect(t.canRetry, isFalse);
    });

    test('an empty text back is nothing heard', () async {
      final t = take([const SttResult(text: '   ')]);
      await t.start(maxSeconds: 60);
      mic.question();
      await _settle();
      expect(
        (t.phase, t.failure),
        (VoicePhase.idle, VoiceFailure.nothingHeard),
      );
      expect(texts, isEmpty);
    });

    test(
      'cancelled while the text is on its way: the late text is dropped',
      () async {
        final answer = Completer<SttResult>();
        final t = take([answer]);
        await t.start(maxSeconds: 60);
        mic.question();
        await _settle();
        expect(t.phase, VoicePhase.transcribing);
        await t.cancel();
        answer.complete(const SttResult(text: 'késő'));
        await _settle();
        expect((t.phase, t.text), (VoicePhase.idle, null));
        expect(texts, isEmpty);
      },
    );

    test('cancelled while it listens: the recording is dropped', () async {
      final t = take([const SttResult(text: 'x')]);
      await t.start(maxSeconds: 60);
      mic.speak(5);
      await t.cancel();
      expect((mic.cancels, mic.recording), (1, false));
      expect(t.phase, VoicePhase.idle);
      mic.speak(5); // nothing records any more
      expect(t.levels, hasLength(5));
    });
  });

  group('reading aloud (V3c)', () {
    group('the app cuts an answer up itself', () {
      test('the first sentence alone, then about 200 characters a segment; '
          'the Markdown marks go, links say their text', () {
        final segments = speechSegments(
          '## Vízállás\n\n'
          'A **Balaton** vízállása ma *118 cm* Siófoknál. '
          'Tegnap óta 2 cm-t emelkedett. '
          'A részletek [a vízügy oldalán](https://www.vizugy.hu/) vannak.\n\n'
          '- első pont\n'
          '- második `pont`\n',
        );
        expect(segments.first, 'Vízállás.');
        expect(
          segments.skip(1).join(' '),
          [
            'A Balaton vízállása ma 118 cm Siófoknál.',
            'Tegnap óta 2 cm-t emelkedett.',
            'A részletek a vízügy oldalán vannak.',
            'első pont.',
            'második pont.',
          ].join(' '),
        );
        for (final s in segments) {
          expect(s.length, lessThanOrEqualTo(kSpeechSegment));
        }
      });

      test('a code block and a table are one sentence each; a bare link is '
          '“a link”', () {
        final segments = speechSegments(
          'Futtasd ezt:\n\n'
          '```bash\nsystemctl restart delve\n```\n\n'
          '| GPU | °C |\n|---|---|\n| 4070S | 61 |\n\n'
          'Lásd: https://example.org/docs',
        );
        expect(segments.join(' '), contains(kSpeechCode));
        expect(segments.join(' '), contains(kSpeechTable));
        expect(segments.join(' '), isNot(contains('systemctl')));
        expect(segments.join(' '), isNot(contains('4070S')));
        expect(segments.last, endsWith('Lásd: a link.'));
      });

      test('a long answer stops after about 1500 characters with a sentence '
          'that says the rest is on the screen', () {
        final text = List.filled(
          60,
          'Ez egy hosszabb mondat a teszthez.',
        ).join(' ');
        final segments = speechSegments(text);
        expect(segments.last, kSpeechRest);
        final said = segments.take(segments.length - 1).join(' ');
        expect(said.length, lessThanOrEqualTo(kSpeechReadMax + 40));
      });

      test('nothing to say: no segments', () {
        expect(speechSegments(''), isEmpty);
        expect(speechSegments('\n\n---\n'), isEmpty);
      });
    });

    group('readWav', () {
      test('the samples and the rate of a PCM16 mono WAV; a LIST chunk '
          'before the data is passed over', () {
        final pcm = Uint8List.fromList(List.generate(480, (i) => i % 256));
        final plain = readWav(wavOf(pcm, rate: 24000))!;
        expect(plain.rate, 24000);
        expect(plain.pcm, pcm);
        expect(plain.length, const Duration(milliseconds: 10));

        final wav = wavOf(pcm, rate: 24000);
        final list = [...'LIST'.codeUnits, 4, 0, 0, 0, ...'INFO'.codeUnits];
        final withList = Uint8List.fromList([
          ...wav.sublist(0, 36),
          ...list,
          ...wav.sublist(36),
        ]);
        ByteData.sublistView(
          withList,
        ).setUint32(4, withList.length - 8, Endian.little);
        expect(readWav(withList)!.pcm, pcm);
      });

      test('anything else is null: stereo, 8-bit, not a WAV, cut short', () {
        final wav = wavOf(Uint8List(100), rate: 24000);
        final stereo = Uint8List.fromList(wav);
        ByteData.sublistView(stereo).setUint16(22, 2, Endian.little);
        expect(readWav(stereo), isNull);
        final bits8 = Uint8List.fromList(wav);
        ByteData.sublistView(bits8).setUint16(34, 8, Endian.little);
        expect(readWav(bits8), isNull);
        expect(
          readWav(Uint8List.fromList('not a wav at all'.codeUnits)),
          isNull,
        );
        expect(readWav(wav.sublist(0, 30)), isNull);
      });
    });

    group('ReadAloud', () {
      test('the segments in order, the next one fetched while one plays; '
          'drained, then over', () async {
        final speech = FakeSpeech(hold: true);
        final source = _FakeSource(['Első.', 'Második.', 'Harmadik.']);
        final r = ReadAloud(output: speech, source: source);
        addTearDown(r.dispose);
        unawaited(r.read(7, 'the answer'));
        await _settle();
        expect(source.prepared, ['the answer']);
        expect(r.isReading(7), isTrue);
        expect(r.viewOf(7)!.phase, ReadPhase.speaking);
        expect(r.viewOf(7)!.total, 3);
        // the first plays, the second is already here
        expect(speech.log, ['begin', 'write 4800@24000']);
        expect(source.spoken, ['Első.', 'Második.']);
        speech.finish();
        await _settle();
        expect(source.spoken, ['Első.', 'Második.', 'Harmadik.']);
        expect(r.viewOf(7)!.segment, 1);
        speech.finish();
        await _settle();
        speech.finish();
        await _settle();
        expect(speech.log.last, 'drain');
        expect(r.active, isTrue);
        speech.finish();
        await _settle();
        expect(r.active, isFalse);
        expect(speech.log.last, 'end');
        expect(speech.said, isEmpty);
      });

      test('stop: silence at once, the fetch given up, nothing more', () async {
        final speech = FakeSpeech(hold: true);
        final source = _FakeSource(['Első.', 'Második.'])..hold = true;
        final r = ReadAloud(output: speech, source: source);
        addTearDown(r.dispose);
        unawaited(r.read(1, 'x'));
        await _settle();
        expect(r.phase, ReadPhase.preparing);
        await r.stop();
        expect(r.active, isFalse);
        expect(speech.log, ['begin', 'stop', 'end']);
        await _settle();
        expect(source.cancelled, 1);
        expect(speech.written, isEmpty);
      });

      test('the computer fails halfway: what was written is heard, the '
          'phone reads the rest', () async {
        final speech = FakeSpeech();
        final source = _FakeSource(['Első.', 'Második.', 'Harmadik.'])
          ..failFrom = 1;
        final r = ReadAloud(output: speech, source: source);
        addTearDown(r.dispose);
        await r.read(1, 'x');
        expect(speech.log, [
          'begin',
          'write 4800@24000',
          'drain',
          'say Második.',
          'say Harmadik.',
          'end',
        ]);
        expect(r.active, isFalse);
      });

      test('no voice on the computer: the phone reads every segment; '
          'unreachable: the app cuts the answer up itself', () async {
        final speech = FakeSpeech();
        final source = _FakeSource(['Egy.'])..voice = false;
        final r = ReadAloud(output: speech, source: source);
        addTearDown(r.dispose);
        await r.read(1, 'x');
        expect(speech.said, ['Egy.']);
        expect(source.spoken, isEmpty);

        final away = _FakeSource(['Egy.'])..unreachable = true;
        final r2 = ReadAloud(output: speech, source: away);
        addTearDown(r2.dispose);
        speech.said.clear();
        await r2.read(2, 'Első mondat. Második mondat.');
        expect(speech.said, ['Első mondat.', 'Második mondat.']);
        expect(away.spoken, isEmpty); // no use asking it to speak
      });

      test('neither the computer nor the phone has a voice: the trouble is '
          'said once', () async {
        final speech = FakeSpeech()..phone = SayResult.unavailable;
        final source = _FakeSource(['Egy.', 'Kettő.'])..voice = false;
        final r = ReadAloud(output: speech, source: source);
        addTearDown(r.dispose);
        await r.read(1, 'x');
        expect(r.trouble, ReadTrouble.noVoice);
        expect(speech.said, ['Egy.']);
        expect(r.active, isFalse);
        r.clearTrouble();
        expect(r.trouble, isNull);
      });

      test('a new answer stops the one being read', () async {
        final speech = FakeSpeech(hold: true);
        final source = _FakeSource(['Egy.', 'Kettő.']);
        final r = ReadAloud(output: speech, source: source);
        addTearDown(r.dispose);
        unawaited(r.read(1, 'x'));
        await _settle();
        unawaited(r.read(2, 'y'));
        await _settle();
        expect(r.isReading(1), isFalse);
        expect(r.isReading(2), isTrue);
        expect(speech.log, [
          'begin',
          'write 4800@24000',
          'stop',
          'begin',
          'write 4800@24000',
        ]);
      });
    });
  });
}

/// The computer's side: [segments] for any answer, a WAV per segment;
/// [hold]: the speaking waits until cancelled; [failFrom]: that segment and
/// the later ones fail (busy).
class _FakeSource implements SpeechSource {
  _FakeSource(this.segments);

  final List<String> segments;
  bool voice = true;
  bool hold = false;
  bool unreachable = false;
  int? failFrom;
  final prepared = <String>[];
  final spoken = <String>[];
  int cancelled = 0;

  @override
  bool get hasVoice => voice;

  @override
  Future<List<String>?> prepare(String markdown) async {
    prepared.add(markdown);
    if (unreachable) throw const ApiUnreachable('pc', 'timeout');
    return segments;
  }

  @override
  Future<WavAudio> speak(String text, CancelToken cancel) async {
    spoken.add(text);
    if (hold) {
      await cancel.whenCancel;
      cancelled++;
      throw const ApiCancelled();
    }
    final i = segments.indexOf(text);
    if (failFrom case final from? when i >= from) {
      throw const ApiRequestError(503, code: 'tts_busy');
    }
    return WavAudio(pcm: Uint8List(4800), rate: 24000);
  }
}
