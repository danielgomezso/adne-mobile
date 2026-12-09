import '../../core/localization.dart';
import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../core/brand.dart';
import '../../core/local_audio.dart';
import '../../data/app_state.dart';
import '../../domain/line_game.dart';
import '../common.dart';

enum GameKind {
  runner('Dino Runner', Icons.directions_run),
  ticTacToe('Tic-tac-toe', Icons.grid_3x3),
  connectFour('Connect Four', Icons.grid_on);

  const GameKind(this.message, this.icon);
  final String message;
  String get label => tr(message);
  final IconData icon;
}

class GameScreen extends StatefulWidget {
  const GameScreen(this.kind, this.state, {super.key});
  final GameKind kind;
  final AppState state;

  @override
  State<GameScreen> createState() => _GameScreenState();
}

class _GameScreenState extends State<GameScreen> {
  late final LocalAudio sound = LocalAudio(widget.state);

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
  final LocalAudio sound;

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
      widget.sound.play(game.tied ? AudioCue.draw : AudioCue.win);
    } else {
      widget.sound.play(AudioCue.jump);
    }
    setState(() {});
  }

  String _player(int player) =>
      widget.connect ? tr("Player {0}", [player]) : (player == 1 ? 'X' : 'O');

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
            ? tr("Piece in motion")
            : game.tied
            ? tr("Draw")
            : game.winner != 0
            ? tr("{0} wins", [_player(game.winner)])
            : tr("{0}’s turn", [_player(game.player)]),
        subtitle: tr("{0}: {1} · {2}: {3} · Draws: {4}", [
          _player(1),
          wins[1],
          _player(2),
          wins[2],
          wins[0],
        ]),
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
            Text(tr("Tap any cell in a column to drop a piece.")),
          const SizedBox(height: 8),
          FilledButton(
            onPressed: dropping
                ? null
                : () => setState(() => game = _newGame()),
            child: Text(tr("New game")),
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
      label: tr("Row {0}, column {1}, {2}", [
        row + 1,
        column + 1,
        player == 0 ? tr("empty") : _player(player),
      ]),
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
  final LocalAudio sound;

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
    widget.sound.play(AudioCue.jump);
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
      widget.sound.play(AudioCue.loss);
      if (score > best) {
        best = score;
        unawaited(widget.state.saveRunnerBest(best));
      }
    } else if (score ~/ 50 > lastScore ~/ 50) {
      widget.sound.play(AudioCue.milestone);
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
        subtitle: tr("Score: {0} · Best: {1}", [score, best]),
        children: [
          Semantics(
            label: tr("Dino Runner track"),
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
          if (lost) Text(tr("Game over.")),
          Text(tr("Tap the track or Jump to avoid obstacles.")),
          const SizedBox(height: 12),
          if (running)
            FilledButton(onPressed: _jump, child: Text(tr("Jump")))
          else
            FilledButton(onPressed: _start, child: Text(tr("Start"))),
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
    drawDinosaur(
      canvas,
      top: top,
      stride: math.sin(distance * math.pi / 4) * 3,
      accent: cyan,
    );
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

void drawDinosaur(
  Canvas canvas, {
  required double top,
  required double stride,
  required Color accent,
}) {
  final paint = Paint();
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
  canvas.drawRect(Rect.fromLTWH(58 + stride, top + 28, 5, 6), paint);
  canvas.drawRect(Rect.fromLTWH(71 - stride, top + 28, 5, 6), paint);
  paint.color = accent;
  canvas.drawCircle(Offset(81, top + 7), 2, paint);
}
