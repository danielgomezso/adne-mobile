import 'package:adne/domain/grading.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('fixed counts reserve weight for missing and ungraded assessments', () {
    final progress = GradeProgress([
      (
        weight: 60,
        expectedCount: 3,
        scores: [(total: 50, earned: 40), (total: 50, earned: null)],
      ),
    ], 70);
    expect(progress.earned, 16);
    expect(progress.evaluated, 20);
    expect(progress.pending, 80);
    expect(progress.lost, 4);
    expect(progress.needed, 54);
    expect(progress.requiredAverage, 67.5);
  });

  test(
    'open counts redistribute the weight across all recorded assessments',
    () {
      final progress = GradeProgress([
        (
          weight: 60,
          expectedCount: null,
          scores: [(total: 50, earned: 40), (total: 50, earned: null)],
        ),
      ], 70);
      expect(progress.earned, 24);
      expect(progress.evaluated, 30);
    },
  );

  test('score scales round to native point precision', () {
    expect(ScoreScale.percentage.toPoints(30, 33.33), 10);
    expect(ScoreScale.grade.fromPoints(16, 20), 80);
    expect(ScoreScale.points.fromPoints(16, 20), 16);
    expect(sumWeights([33.33, 33.33, 33.34]), 100);
  });

  test('a fully evaluated failed course has no remaining average', () {
    final progress = GradeProgress([
      (weight: 100, expectedCount: 1, scores: [(total: 10, earned: 0)]),
    ], 70);
    expect(progress.requiredAverage, isNull);
  });
}
