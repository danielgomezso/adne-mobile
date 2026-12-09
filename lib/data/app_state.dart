import 'package:flutter/foundation.dart';

import '../core/localization.dart';
import '../domain/grading.dart';
import 'local_store.dart';
import 'reminders.dart';

class AppState extends ChangeNotifier {
  AppState(this.store);
  final LocalStore store;
  final reminders = Reminders();
  Map<String, List<RowData>> _data = {};
  bool busy = false;
  String? notice;

  List<RowData> rows(String table) => _data[table] ?? const [];
  RowData? item(String table, int id) =>
      rows(table).where((row) => row.id == id).firstOrNull;
  RowData? get profile => rows('student_profile').firstOrNull;
  String setting(String key) =>
      rows(
            'settings',
          ).where((row) => row.string('key') == key).firstOrNull?['value']
          as String? ??
      '';
  bool get muted => setting('sound_muted') == '1';
  List<RowData> get activeCourses =>
      rows('courses').where((row) => !isArchived(row)).toList();
  bool isArchived(RowData course) =>
      item(
        'academic_cycles',
        course.integer('cycle_id'),
      )?.integer('archived') ==
      1;
  List<RowData> rubrics(int id) =>
      rows('rubrics').where((row) => row.integer('course_id') == id).toList();
  List<RowData> evaluations(int id) => rows(
    'evaluations',
  ).where((row) => row.integer('rubric_id') == id).toList();

  GradeProgress progress(RowData course) => GradeProgress(
    rubrics(course.id).map(
      (rubric) => (
        weight: rubric.number('weight'),
        expectedCount: rubric['expected_count'] as int?,
        scores: evaluations(rubric.id)
            .map(
              (evaluation) => (
                total: evaluation.number('total_points'),
                earned: (evaluation['earned_points'] as num?)?.toDouble(),
              ),
            )
            .toList(),
      ),
    ),
    course.number('passing_grade'),
  );

  String get language {
    final code = setting('language');
    return supportedLanguages.containsKey(code) ? code : 'es';
  }

  int themeTime(String key, int fallback) {
    final time = int.tryParse(setting(key));
    return time != null && time >= 0 && time < 1440 ? time : fallback;
  }

  Future<bool> updateSetting(String key, String value) => run(() async {
    await store.setSetting(key, value);
    if (key == 'language') await refreshReminders();
  });

  Future<void> load() async {
    _data = await store.readAll();
    notifyListeners();
  }

  Future<bool> save(Future<void> Function() operation) =>
      run(operation, form: true);

  Future<bool> run(
    Future<void> Function() operation, {
    bool form = false,
  }) async {
    if (busy) return false;
    busy = true;
    notifyListeners();
    try {
      await operation();
      await load();
      return true;
    } on FormatException catch (error) {
      if (form) rethrow;
      notice = error.message;
    } catch (_) {
      final message = tr(
        "Could not complete the action. Check the data and try again.",
      );
      if (form) throw FormatException(message);
      notice = message;
    } finally {
      busy = false;
      notifyListeners();
    }
    return false;
  }

  void show(String message) {
    notice = message;
    notifyListeners();
  }

  Future<void> importFile(String json) async {
    await store.restore(json);
    await refreshReminders();
    show(tr("Backup imported."));
  }

  Future<void> refreshReminders() async {
    final data = await store.readAll();
    try {
      final cycles = data['academic_cycles']!
          .where((cycle) => cycle.integer('archived') == 0)
          .map((row) => row.id)
          .toSet();
      final courses = data['courses']!
          .where((course) => cycles.contains(course.integer('cycle_id')))
          .map((row) => row.id)
          .toSet();
      final rubrics = data['rubrics']!
          .where((rubric) => courses.contains(rubric.integer('course_id')))
          .map((row) => row.id)
          .toSet();
      await reminders.refresh(
        data['evaluations']!.where(
          (evaluation) => rubrics.contains(evaluation.integer('rubric_id')),
        ),
        language:
            data['settings']!
                .where((row) => row.string('key') == 'language')
                .firstOrNull
                ?.string('value') ??
            'es',
      );
    } catch (_) {
      show(tr("Check notification permissions to receive reminders."));
    }
  }

  Future<void> reset() async {
    await store.reset();
    await refreshReminders();
  }

  Future<void> saveRunnerBest(int score) async {
    await store.setSetting('runner_best', score.toString());
    await load();
  }

  String motivation(DateTime date) => _dailyPhrase(date);

  String _dailyPhrase(DateTime date) {
    final phrases = [
      tr("Every step counts."),
      tr("One step at a time brings you closer to your goal."),
      tr("Give yourself space to learn at your own pace."),
      tr("What you practice today helps you move forward tomorrow."),
      tr("Today's effort prepares you for future achievements."),
      tr("Taking breaks is part of learning."),
    ];
    final day = DateTime.utc(date.year, date.month, date.day);
    return phrases[day.difference(DateTime.utc(2020)).inDays % phrases.length];
  }
}
