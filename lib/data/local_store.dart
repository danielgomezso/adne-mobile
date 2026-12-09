import '../core/localization.dart';
import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:path/path.dart' as path;
import 'package:sqflite/sqflite.dart';

import '../domain/grading.dart';

typedef RowData = Map<String, Object?>;

extension RowFields on RowData {
  int integer(String key) => this[key]! as int;
  int get id => integer('id');
  String string(String key) => this[key]! as String;
  double number(String key) => (this[key]! as num).toDouble();
  DateTime date(String key) => DateTime.parse(string(key));
}

class LocalStore {
  LocalStore(this.database);

  final Database database;
  static const schemaVersion = 4;
  static const nonAcademicTasks = 'non_academic_tasks';
  static const tables = [
    'student_profile',
    'careers',
    'academic_cycles',
    'courses',
    'rubrics',
    'evaluations',
    'schedule_blocks',
    'important_documents',
    'settings',
    nonAcademicTasks,
  ];

  static Future<LocalStore> open() async {
    final schema = await rootBundle.loadString('database/schema.sql');
    final database = await openDatabase(
      path.join(await getDatabasesPath(), 'adne.db'),
      version: schemaVersion,
      onConfigure: (db) => db.execute('PRAGMA foreign_keys = ON'),
      onUpgrade: (db, oldVersion, _) async {
        if (oldVersion < 2) {
          await db.execute(
            'ALTER TABLE student_profile RENAME TO legacy_profile',
          );
          await db.execute(schema.split(';').first);
          await db.execute('''
            INSERT INTO student_profile (id, full_name, student_number, email, passing_grade)
            SELECT id, full_name, CASE WHEN trim(student_number) = ''
              THEN identity_number ELSE student_number END, email, passing_grade
            FROM legacy_profile
          ''');
          await db.execute('DROP TABLE legacy_profile');
          await db.execute(
            schema
                .split(';')
                .firstWhere(
                  (sql) => sql.trimLeft().startsWith(
                    'CREATE TABLE important_documents',
                  ),
                ),
          );
          await db.delete('settings', where: "key GLOB 'drive_*'");
        }
        if (oldVersion < 3) {
          await db.execute(
            'ALTER TABLE evaluations ADD COLUMN reminder_minute INTEGER '
            'NOT NULL DEFAULT 480 CHECK (reminder_minute BETWEEN 0 AND 1439)',
          );
          await db.execute(
            "ALTER TABLE evaluations ADD COLUMN notes TEXT NOT NULL DEFAULT ''",
          );
        }
        if (oldVersion < 4) {
          await db.execute(
            schema
                .split(';')
                .firstWhere(
                  (sql) => sql.trimLeft().startsWith(
                    'CREATE TABLE $nonAcademicTasks',
                  ),
                ),
          );
        }
      },
      onCreate: (db, version) async {
        for (final sql in schema.split(';').map((sql) => sql.trim())) {
          if (sql.isNotEmpty) await db.execute(sql);
        }
      },
    );
    return LocalStore(database);
  }

  Future<Map<String, List<RowData>>> readAll() => database.transaction(
    (transaction) async => {
      for (final table in tables) table: await transaction.query(table),
    },
  );

  Future<void> setSetting(String key, String value) async {
    await database.insert('settings', {
      'key': key,
      'value': value,
    }, conflictAlgorithm: ConflictAlgorithm.replace);
  }

  Future<void> enter(String name) async {
    await database.insert('student_profile', {
      'id': 1,
      'full_name': name,
    }, conflictAlgorithm: ConflictAlgorithm.ignore);
  }

  Future<void> write(String table, RowData values, {int? id}) =>
      database.transaction((transaction) async {
        switch (table) {
          case 'courses':
            await _checkActiveCycle(transaction, values.integer('cycle_id'));
            if (id != null) await _checkEditable(transaction, table, id);
          case 'rubrics':
            final course = values.integer('course_id');
            await _checkEditable(transaction, 'courses', course);
            final others = await transaction.query(
              'rubrics',
              where: 'course_id = ? AND id != ?',
              whereArgs: [course, id ?? -1],
            );
            if (sumWeights([
                  values.number('weight'),
                  ...others.map((row) => row.number('weight')),
                ]) >
                100) {
              throw FormatException(
                tr("Course category weights cannot exceed 100%."),
              );
            }
            final expected = values['expected_count'] as int?;
            if (id != null && expected != null) {
              final count = await _evaluationCount(transaction, id);
              if (count > expected) {
                throw FormatException(
                  tr("This category already has more evaluations than that."),
                );
              }
            }
          case 'evaluations':
            final rubricId = values.integer('rubric_id');
            final rubric = (await transaction.query(
              'rubrics',
              where: 'id = ?',
              whereArgs: [rubricId],
            )).single;
            await _checkEditable(
              transaction,
              'courses',
              rubric.integer('course_id'),
            );
            if (id != null) await _checkEditable(transaction, table, id);
            final expected = rubric['expected_count'] as int?;
            if (expected != null &&
                await _evaluationCount(transaction, rubricId, except: id) >=
                    expected) {
              throw FormatException(
                tr("This category has reached its evaluation limit."),
              );
            }
          case 'academic_cycles':
            if (id != null) {
              await _checkActiveCycle(transaction, id);
              if (values['archived'] == 1) {
                await _validateArchive(transaction, id);
              }
            }
        }
        if (id == null) {
          await transaction.insert(table, values);
        } else {
          await transaction.update(
            table,
            values,
            where: 'id = ?',
            whereArgs: [id],
          );
        }
      });

  Future<void> _validateArchive(Transaction transaction, int cycleId) async {
    final courses = await transaction.query(
      'courses',
      where: 'cycle_id = ?',
      whereArgs: [cycleId],
    );
    final issues = <String>[];
    for (final course in courses) {
      final rubrics = await transaction.query(
        'rubrics',
        where: 'course_id = ?',
        whereArgs: [course.id],
      );
      final name = course.string('name');
      if (sumWeights(rubrics.map((rubric) => rubric.number('weight'))) != 100) {
        issues.add(tr("{0} — Category weights must total 100%", [name]));
      }
      for (final rubric in rubrics) {
        final evaluations = await transaction.query(
          'evaluations',
          where: 'rubric_id = ?',
          whereArgs: [rubric.id],
        );
        final required = rubric['expected_count'] as int? ?? 1;
        final label = '$name / ${rubric.string('name')}';
        if (evaluations.length < required) {
          issues.add(tr("{0} — Evaluations still need to be added", [label]));
        }
        for (final evaluation in evaluations.where(
          (row) => row['earned_points'] == null,
        )) {
          issues.add('$label / ${evaluation.string('name')}');
        }
      }
    }
    if (issues.isNotEmpty) {
      throw FormatException(
        tr(
          "Finish grading and complete all categories before archiving.\n{0}",
          [issues.join('\n')],
        ),
      );
    }
  }

  Future<int> _evaluationCount(
    Transaction transaction,
    int rubricId, {
    int? except,
  }) async {
    final rows = await transaction.rawQuery(
      'SELECT COUNT(*) FROM evaluations WHERE rubric_id = ? AND id != ?',
      [rubricId, except ?? -1],
    );
    return Sqflite.firstIntValue(rows)!;
  }

  Future<void> _checkActiveCycle(Transaction transaction, int cycleId) async {
    final rows = await transaction.query(
      'academic_cycles',
      where: 'id = ?',
      whereArgs: [cycleId],
    );
    if (rows.single.integer('archived') == 1) {
      throw FormatException(tr("The archived term is read-only."));
    }
  }

  Future<void> _checkEditable(
    Transaction transaction,
    String table,
    int id,
  ) async {
    final sql = switch (table) {
      'courses' => 'SELECT cycle_id FROM courses WHERE id = ?',
      'rubrics' =>
        'SELECT c.cycle_id FROM rubrics r JOIN courses c ON c.id = r.course_id WHERE r.id = ?',
      'evaluations' =>
        'SELECT c.cycle_id FROM evaluations e JOIN rubrics r ON r.id = e.rubric_id JOIN courses c ON c.id = r.course_id WHERE e.id = ?',
      _ => throw ArgumentError.value(table),
    };
    final rows = await transaction.rawQuery(sql, [id]);
    await _checkActiveCycle(transaction, rows.single.integer('cycle_id'));
  }

  Future<void> remove(String table, int id) => database.transaction((
    transaction,
  ) async {
    if (['courses', 'rubrics', 'evaluations'].contains(table)) {
      await _checkEditable(transaction, table, id);
    }
    if (table == 'academic_cycles') await _checkActiveCycle(transaction, id);
    await transaction.delete(table, where: 'id = ?', whereArgs: [id]);
  });

  Future<void> writeSchedule(
    String key,
    Set<int> days,
    RowData values,
  ) => database.transaction((transaction) async {
    for (final day in days) {
      final conflicts = await transaction.query(
        'schedule_blocks',
        where:
            'group_key != ? AND weekday = ? AND start_minute < ? AND end_minute > ?',
        whereArgs: [key, day, values['end_minute'], values['start_minute']],
      );
      if (conflicts.isNotEmpty) {
        throw FormatException(
          tr("The block overlaps with {0}.", [conflicts.first.string('name')]),
        );
      }
    }
    await transaction.delete(
      'schedule_blocks',
      where: 'group_key = ?',
      whereArgs: [key],
    );
    for (final day in days) {
      await transaction.insert('schedule_blocks', {
        ...values,
        'weekday': day,
        'group_key': key,
      });
    }
  });

  Future<void> deleteSchedule(String key) async {
    await database.delete(
      'schedule_blocks',
      where: 'group_key = ?',
      whereArgs: [key],
    );
  }

  Future<String> exportBackup() async {
    final data = await readAll();
    return jsonEncode({
      'format': 'adne-backup',
      'version': schemaVersion,
      'tables': data,
    });
  }

  Future<void> restore(String json) async {
    final payload = jsonDecode(json);
    if (payload is! Map<String, dynamic> ||
        payload['format'] != 'adne-backup' ||
        payload['version'] is! int ||
        !(payload['version'] as int >= 1 &&
            payload['version'] as int <= schemaVersion) ||
        payload['tables'] is! Map<String, dynamic>) {
      throw FormatException(tr("Unsupported ADNE backup format."));
    }
    final version = payload['version'] as int;
    final legacy = version == 1;
    final contents = payload['tables'] as Map<String, dynamic>;
    await database.transaction((transaction) async {
      await _clear(transaction);
      for (final table in tables) {
        final columns = (await transaction.rawQuery(
          'PRAGMA table_info($table)',
        )).map((column) => column.string('name')).toSet();
        final rows =
            (legacy && table == 'important_documents') ||
                (version < 4 && table == nonAcademicTasks)
            ? const <Object?>[]
            : contents[table];
        if (rows is! List<dynamic>) {
          throw FormatException(tr("The backup is incomplete."));
        }
        for (final row in rows) {
          if (row is! Map<String, dynamic>) {
            throw FormatException(tr("The backup contains invalid data."));
          }
          final values = Map<String, Object?>.from(row);
          if (legacy && table == 'student_profile') {
            final identity = values.remove('identity_number');
            final studentNumber = values['student_number'];
            if (studentNumber == null ||
                studentNumber is String && studentNumber.trim().isEmpty) {
              values['student_number'] = identity ?? '';
            }
          }
          if (!values.keys.every(columns.contains)) {
            throw FormatException(tr("The backup contains unknown fields."));
          }
          if (table == 'evaluations') {
            final minute = values['reminder_minute'];
            if ((values.containsKey('reminder_minute') &&
                    (minute is! int || minute < 0 || minute >= 1440)) ||
                (values.containsKey('notes') && values['notes'] is! String)) {
              throw FormatException(tr("The backup contains invalid data."));
            }
          }
          if (table == nonAcademicTasks) {
            final title = values['title'];
            final description = values['description'];
            if (values['id'] is! int ||
                title is! String ||
                title.trim().isEmpty ||
                (description != null && description is! String) ||
                values['task_date'] is! String ||
                values['created_at'] is! String) {
              throw FormatException(tr("The backup contains invalid data."));
            }
          }
          final key = row['key'];
          if (table == 'settings' &&
              key is String &&
              key.startsWith('drive_')) {
            continue;
          }
          await transaction.insert(table, values);
        }
      }
      final invalidWeights = await transaction.rawQuery(
        'SELECT course_id FROM rubrics GROUP BY course_id HAVING SUM(ROUND(weight * 100)) > 10000',
      );
      final invalidCounts = await transaction.rawQuery(
        'SELECT r.id FROM rubrics r JOIN evaluations e ON e.rubric_id = r.id '
        'WHERE r.expected_count IS NOT NULL GROUP BY r.id HAVING COUNT(*) > r.expected_count',
      );
      final overlaps = await transaction.rawQuery(
        'SELECT a.id FROM schedule_blocks a JOIN schedule_blocks b ON a.id < b.id '
        'AND a.weekday = b.weekday AND a.start_minute < b.end_minute AND a.end_minute > b.start_minute LIMIT 1',
      );
      final hasProfile = (await transaction.query(
        'student_profile',
      )).isNotEmpty;
      if (!hasProfile ||
          invalidWeights.isNotEmpty ||
          invalidCounts.isNotEmpty ||
          overlaps.isNotEmpty) {
        throw FormatException(tr("The backup contains invalid academic data."));
      }
    });
  }

  Future<void> reset() => database.transaction(_clear);

  Future<void> _clear(Transaction transaction) async {
    for (final table in tables.reversed) {
      await transaction.delete(table);
    }
  }
}
