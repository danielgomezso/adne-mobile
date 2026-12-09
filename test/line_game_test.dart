import 'package:adne/domain/line_game.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('tic-tac-toe detects a diagonal and rejects further moves', () {
    final game = LineGame(3, 3, 3);
    for (final cell in [0, 1, 4, 2, 8]) {
      expect(game.play(cell), isTrue);
    }
    expect(game.winner, 1);
    expect(game.play(3), isFalse);
  });

  test('tic-tac-toe distinguishes a full board from a win', () {
    final game = LineGame(3, 3, 3);
    for (final cell in [0, 1, 2, 4, 3, 5, 7, 6, 8]) {
      expect(game.play(cell), isTrue);
    }
    expect(game.winner, 0);
    expect(game.tied, isTrue);
  });

  test('four in a row drops pieces and sees a horizontal win', () {
    final game = LineGame(6, 7, 4);
    expect(game.dropIndex(0), 35);
    for (final column in [0, 0, 1, 1, 2, 2, 3]) {
      expect(game.play(game.dropIndex(column)!), isTrue);
    }
    expect(game.winner, 1);
    expect(game.dropIndex(0), 21);
  });

  test('four in a row refuses a full column', () {
    final game = LineGame(6, 7, 4);
    for (var piece = 0; piece < 6; piece++) {
      expect(game.play(game.dropIndex(2)!), isTrue);
    }
    expect(game.dropIndex(2), isNull);
    expect(game.winner, 0);
  });
}
