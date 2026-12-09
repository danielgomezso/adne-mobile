class LineGame {
  LineGame(this.rows, this.columns, this.target)
    : cells = List.filled(rows * columns, 0);

  final int rows;
  final int columns;
  final int target;
  final List<int> cells;
  int player = 1;
  int winner = 0;
  bool get tied => winner == 0 && !cells.contains(0);
  bool get finished => winner != 0 || tied;

  int? dropIndex(int column) {
    for (var row = rows - 1; row >= 0; row--) {
      final index = row * columns + column;
      if (cells[index] == 0) return index;
    }
    return null;
  }

  bool play(int index) {
    if (finished || cells[index] != 0) return false;
    cells[index] = player;
    final row = index ~/ columns;
    final column = index % columns;
    for (final (vertical, horizontal) in [(0, 1), (1, 0), (1, 1), (1, -1)]) {
      final count =
          1 +
          _count(row, column, vertical, horizontal) +
          _count(row, column, -vertical, -horizontal);
      if (count >= target) {
        winner = player;
        return true;
      }
    }
    player = 3 - player;
    return true;
  }

  int _count(int row, int column, int vertical, int horizontal) {
    var count = 0;
    row += vertical;
    column += horizontal;
    while (row >= 0 &&
        row < rows &&
        column >= 0 &&
        column < columns &&
        cells[row * columns + column] == player) {
      count++;
      row += vertical;
      column += horizontal;
    }
    return count;
  }
}
