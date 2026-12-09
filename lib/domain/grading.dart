enum ScoreScale {
  percentage,
  grade,
  points;

  double toPoints(double score, double total) {
    if (this == points) return score;
    return ((score * 100).round() * (total * 100).round() / 10000).round() /
        100;
  }

  double fromPoints(double score, double total) =>
      this == points ? score : score / total * 100;
}

typedef Score = ({double total, double? earned});
typedef GradingGroup = ({
  double weight,
  int? expectedCount,
  List<Score> scores,
});

class GradeProgress {
  GradeProgress(Iterable<GradingGroup> groups, double passingGrade) {
    for (final group in groups) {
      final count = group.expectedCount ?? group.scores.length;
      if (count == 0) continue;
      final weight = group.weight / count;
      for (final score in group.scores) {
        final points = score.earned;
        if (points == null) continue;
        earned += weight * points / score.total;
        evaluated += weight;
      }
    }
    needed = (passingGrade - earned).clamp(0.0, 100.0);
    if (needed < 1e-9) needed = 0;
  }

  double earned = 0;
  double evaluated = 0;
  late double needed;

  double get pending => (100 - evaluated).clamp(0.0, 100.0);
  double get lost => (evaluated - earned).clamp(0.0, 100.0);
  double? get requiredAverage => needed == 0
      ? 0
      : pending < 1e-9
      ? null
      : needed / pending * 100;
}

double sumWeights(Iterable<double> weights) =>
    weights.fold<int>(0, (total, weight) => total + (weight * 100).round()) /
    100;
