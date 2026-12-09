import 'dart:async';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/material.dart';

import '../../core/brand.dart';
import '../../data/app_state.dart';
import '../../domain/line_game.dart';
import '../common.dart';

enum GameKind {
  runner('Dino Runner', Icons.directions_run),
  ticTacToe('Gato (3 en Raya)', Icons.grid_3x3),
  connectFour('4 en Raya', Icons.grid_on);

  const GameKind(this.label, this.icon);
  final String label;
  final IconData icon;
}

enum _Tone { jump, milestone, win, loss, draw }

class _Sound {
  _Sound(this.state);
  final AppState state;
  final _audio = AudioPlayer();
  final _clips = <_Tone, Uint8List>{};

  void play(_Tone tone) {
    if (state.muted) return;
    unawaited(_play(tone));
  }

  Future<void> _play(_Tone tone) async {
    try {
      final bytes = _clips.putIfAbsent(
        tone,
        () => _wav(switch (tone) {
          _Tone.jump => [420, 570],
          _Tone.milestone => [620, 780, 980],
          _Tone.win => [520, 660, 790, 1040],
          _Tone.loss => [380, 280, 160],
          _Tone.draw => [440, 370, 440],
        }),
      );
      await _audio.stop();
      await _audio.play(BytesSource(bytes, mimeType: 'audio/wav'));
    } catch (_) {
      // Games remain playable if audio output is unavailable.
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

class GameScreen extends StatefulWidget {
  const GameScreen(this.kind, this.state, {super.key});
  final GameKind kind;
  final AppState state;

  @override
  State<GameScreen> createState() => _GameScreenState();
}

class _GameScreenState extends State<GameScreen> {
  late final _Sound sound = _Sound(widget.state);

  @override
  void dispose() {
    sound.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(widget.kind.label)),
    body: Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 510),
        child: widget.kind == GameKind.runner
            ? _Runner(widget.state, sound)
            : _Board(widget.kind == GameKind.connectFour, sound),
      ),
    ),
  );
}

class _Board extends StatefulWidget {
  const _Board(this.connect, this.sound);
  final bool connect;
  final _Sound sound;

  @override
  State<_Board> createState() => _BoardState();
}

class _BoardState extends State<_Board> with SingleTickerProviderStateMixin {
  late LineGame game = _newGame();
  late final animation = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 350),
  );
  int? landing;
  bool dropping = false;
  final wins = [0, 0, 0];

  LineGame _newGame() => widget.connect ? LineGame(6, 7, 4) : LineGame(3, 3, 3);

  Future<void> _play(int position) async {
    if (game.finished || dropping) return;
    final index = widget.connect
        ? game.dropIndex(position % game.columns)
        : position;
    if (index == null || !game.play(index)) return;
    if (widget.connect) {
      setState(() {
        landing = index;
        dropping = true;
      });
      try {
        await animation.forward(from: 0).orCancel;
      } on TickerCanceled {
        return;
      }
      if (!mounted) return;
      dropping = false;
      landing = null;
    }
    if (game.finished) {
      wins[game.winner]++;
      widget.sound.play(game.tied ? _Tone.draw : _Tone.win);
    } else {
      widget.sound.play(_Tone.jump);
    }
    setState(() {});
  }

  String _player(int player) =>
      widget.connect ? 'Jugador $player' : (player == 1 ? 'X' : 'O');

  @override
  void dispose() {
    animation.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ScreenList(
    children: [
      Section(
        title: dropping
            ? 'Ficha en movimiento'
            : game.tied
            ? 'Empate'
            : game.winner != 0
            ? 'Ganó ${_player(game.winner)}'
            : 'Turno de ${_player(game.player)}',
        subtitle:
            '${_player(1)}: ${wins[1]} · ${_player(2)}: ${wins[2]} · Empates: ${wins[0]}',
        children: [
          LayoutBuilder(
            builder: (context, constraints) {
              final size = constraints.maxWidth / game.columns;
              return ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: ColoredBox(
                  color: widget.connect ? deepTeal : subtleBorder,
                  child: Column(
                    children: [
                      for (var row = 0; row < game.rows; row++)
                        Row(
                          children: [
                            for (
                              var column = 0;
                              column < game.columns;
                              column++
                            )
                              _tile(row * game.columns + column, size),
                          ],
                        ),
                    ],
                  ),
                ),
              );
            },
          ),
          const SizedBox(height: 12),
          if (widget.connect)
            const Text(
              'Toca cualquier casilla de una columna para soltar la ficha.',
            ),
          const SizedBox(height: 8),
          FilledButton(
            onPressed: dropping
                ? null
                : () => setState(() => game = _newGame()),
            child: const Text('Nueva partida'),
          ),
        ],
      ),
    ],
  );

  Widget _tile(int index, double size) {
    final player = game.cells[index];
    final row = index ~/ game.columns;
    final column = index % game.columns;
    final shape = widget.connect ? BoxShape.circle : BoxShape.rectangle;
    final token = Container(
      margin: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        shape: shape,
        color: player == 0
            ? mutedSurface
            : player == 1
            ? cyan
            : teal,
      ),
      alignment: Alignment.center,
      child: player == 0
          ? null
          : Text(
              player == 1
                  ? (widget.connect ? '1' : 'X')
                  : (widget.connect ? '2' : 'O'),
              style: const TextStyle(
                color: deepTeal,
                fontWeight: FontWeight.bold,
              ),
            ),
    );
    return Semantics(
      button: true,
      label:
          'Fila ${row + 1}, columna ${column + 1}, ${player == 0 ? 'vacía' : _player(player)}',
      child: ExcludeSemantics(
        child: InkWell(
          onTap: () => _play(index),
          child: SizedBox.square(
            dimension: size,
            child: landing != index
                ? token
                : AnimatedBuilder(
                    animation: animation,
                    child: token,
                    builder: (context, child) => Transform.translate(
                      offset: Offset(
                        0,
                        -(row + 1) *
                            size *
                            (1 - Curves.easeInCubic.transform(animation.value)),
                      ),
                      child: child,
                    ),
                  ),
          ),
        ),
      ),
    );
  }
}

class _Runner extends StatefulWidget {
  const _Runner(this.state, this.sound);
  final AppState state;
  final _Sound sound;

  @override
  State<_Runner> createState() => _RunnerState();
}

class _RunnerState extends State<_Runner> with SingleTickerProviderStateMixin {
  late final clock = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 1),
  )..addListener(_frame);
  double? previous;
  double elevation = 0;
  double verticalSpeed = 0;
  double distance = 0;
  double obstacle = 390;
  double obstacleHeight = 24;
  bool running = false;
  bool lost = false;
  int best = 0;
  final random = math.Random();

  int get score => distance.floor();

  @override
  void initState() {
    super.initState();
    best = int.tryParse(widget.state.setting('runner_best')) ?? 0;
  }

  void _start() {
    setState(() {
      previous = null;
      elevation = 0;
      verticalSpeed = 0;
      distance = 0;
      obstacle = 390;
      obstacleHeight = 24;
      lost = false;
      running = true;
    });
    clock.repeat();
  }

  void _jump() {
    if (!running || elevation > 0) return;
    elevation = 0.01;
    verticalSpeed = 325;
    widget.sound.play(_Tone.jump);
  }

  void _frame() {
    if (!running) return;
    final elapsed = (clock.lastElapsedDuration?.inMicroseconds ?? 0) / 1000000;
    final step = (elapsed - (previous ?? elapsed)).clamp(0.0, .04);
    previous = elapsed;
    final lastScore = score;
    distance += step * 12;
    if (elevation > 0) {
      elevation = math.max(0, elevation + verticalSpeed * step);
      verticalSpeed -= 810 * step;
    }
    obstacle -= step * (165 + math.min(190, distance * .55));
    if (obstacle < -24) {
      obstacle = 360 + random.nextDouble() * 104;
      obstacleHeight = 18 + random.nextDouble() * 16;
    }
    if (obstacle < 82 && obstacle + 19 > 55 && elevation < obstacleHeight - 2) {
      running = false;
      lost = true;
      clock.stop();
      widget.sound.play(_Tone.loss);
      if (score > best) {
        best = score;
        unawaited(widget.state.saveRunnerBest(best));
      }
    } else if (score ~/ 50 > lastScore ~/ 50) {
      widget.sound.play(_Tone.milestone);
    }
    setState(() {});
  }

  @override
  void dispose() {
    clock.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ScreenList(
    children: [
      Section(
        title: 'Dino Runner',
        subtitle: 'Puntos: $score · HI: $best',
        children: [
          Semantics(
            label: 'Pista de Dino Runner',
            child: GestureDetector(
              onTap: _jump,
              child: AspectRatio(
                aspectRatio: 360 / 164,
                child: CustomPaint(
                  painter: _TrailPainter(
                    elevation,
                    distance,
                    obstacle,
                    obstacleHeight,
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: 12),
          if (lost) const Text('Fin del intento.'),
          const Text(
            'Toca la pista o el botón Saltar para esquivar los obstáculos.',
          ),
          const SizedBox(height: 12),
          if (running)
            FilledButton(onPressed: _jump, child: const Text('Saltar'))
          else
            FilledButton(onPressed: _start, child: const Text('Iniciar')),
        ],
      ),
    ],
  );
}

class _TrailPainter extends CustomPainter {
  const _TrailPainter(
    this.elevation,
    this.distance,
    this.obstacle,
    this.obstacleHeight,
  );
  final double elevation;
  final double distance;
  final double obstacle;
  final double obstacleHeight;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width / 360, size.height / 164);
    canvas.clipRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(0, 0, 360, 164),
        const Radius.circular(12),
      ),
    );
    final paint = Paint()..color = subtleBorder;
    canvas.drawPaint(paint);
    paint.color = cyan;
    canvas.drawCircle(const Offset(290, 38), 15, paint);
    paint.color = deepTeal;
    paint.strokeWidth = 2;
    canvas.drawLine(const Offset(0, 136), const Offset(360, 136), paint);
    paint.color = teal;
    for (var left = -(distance * 9) % 42 - 42; left < 360; left += 42) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(left, 147, 16, 2),
          const Radius.circular(1),
        ),
        paint,
      );
    }
    final top = 102 - elevation;
    paint.color = deepTeal;
    final tail = Path()
      ..moveTo(58, top + 20)
      ..lineTo(43, top + 15)
      ..lineTo(55, top + 27)
      ..close();
    canvas.drawPath(tail, paint);
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(54, top + 13, 24, 17),
        const Radius.circular(7),
      ),
      paint,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(68, top, 20, 20),
        const Radius.circular(5),
      ),
      paint,
    );
    final stride = ((distance / 2).floor().isEven ? 1 : -1) * 3.0;
    canvas.drawRect(Rect.fromLTWH(58 + stride, top + 28, 5, 6), paint);
    canvas.drawRect(Rect.fromLTWH(71 - stride, top + 28, 5, 6), paint);
    paint.color = cyan;
    canvas.drawCircle(Offset(81, top + 7), 2, paint);
    paint.color = deepTeal;
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(obstacle, 136 - obstacleHeight, 19, obstacleHeight),
        const Radius.circular(5),
      ),
      paint,
    );
    paint.color = teal;
    canvas.drawRect(
      Rect.fromLTWH(obstacle + 4, 140 - obstacleHeight, 11, 4),
      paint,
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(_TrailPainter oldDelegate) =>
      oldDelegate.elevation != elevation ||
      oldDelegate.distance != distance ||
      oldDelegate.obstacle != obstacle ||
      oldDelegate.obstacleHeight != obstacleHeight;
}
