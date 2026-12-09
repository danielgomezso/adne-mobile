import 'dart:async';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:audioplayers/audioplayers.dart';

import '../data/app_state.dart';

enum AudioCue { jump, milestone, win, loss, draw, interval }

class LocalAudio {
  LocalAudio(this.state);
  final AppState state;
  final _audio = AudioPlayer();
  final _clips = <AudioCue, Uint8List>{};

  void play(AudioCue tone) {
    if (state.muted) return;
    unawaited(_play(tone));
  }

  Future<void> _play(AudioCue tone) async {
    try {
      final bytes = _clips.putIfAbsent(
        tone,
        () => _wav(switch (tone) {
          AudioCue.jump => [420, 570],
          AudioCue.milestone => [620, 780, 980],
          AudioCue.win => [520, 660, 790, 1040],
          AudioCue.loss => [380, 280, 160],
          AudioCue.interval => [520, 660],
          AudioCue.draw => [440, 370, 440],
        }),
      );
      await _audio.stop();
      await _audio.play(BytesSource(bytes, mimeType: 'audio/wav'));
    } catch (_) {
      // Audio feedback is optional.
    }
  }

  Uint8List _wav(List<int> frequencies) {
    const sampleRate = 16000;
    const samplesPerNote = 1280;
    final length = frequencies.length * samplesPerNote;
    final data = ByteData(44 + length * 2);
    void ascii(int offset, String value) {
      for (var i = 0; i < value.length; i++) {
        data.setUint8(offset + i, value.codeUnitAt(i));
      }
    }

    void size32(int offset, int value) =>
        data.setUint32(offset, value, Endian.little);
    void size16(int offset, int value) =>
        data.setUint16(offset, value, Endian.little);
    ascii(0, 'RIFF');
    size32(4, length * 2 + 36);
    ascii(8, 'WAVEfmt ');
    size32(16, 16);
    size16(20, 1);
    size16(22, 1);
    size32(24, sampleRate);
    size32(28, sampleRate * 2);
    size16(32, 2);
    size16(34, 16);
    ascii(36, 'data');
    size32(40, length * 2);
    for (var sample = 0; sample < length; sample++) {
      final note = sample ~/ samplesPerNote;
      final position = sample % samplesPerNote;
      final envelope = math
          .min(position / 100, (samplesPerNote - position) / 250)
          .clamp(0.0, 1.0);
      final wave = math.sin(
        2 * math.pi * frequencies[note] * position / sampleRate,
      );
      data.setInt16(
        44 + sample * 2,
        (wave * envelope * 5200).round(),
        Endian.little,
      );
    }
    return data.buffer.asUint8List();
  }

  void dispose() => unawaited(_audio.dispose());
}
