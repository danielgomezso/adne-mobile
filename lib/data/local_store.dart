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
  static const tables = [
    'student_profile',
    'careers',
    'academic_cycles',
    'courses',
    'rubrics',
    'evaluations',
    'schedule_blocks',
    'settings',
  ];

  static Future<LocalStore> open() async {
    final schema = await rootBundle.loadString('database/schema.sql');
    final database = await openDatabase(
      path.join(await getDatabasesPath(), 'adne.db'),
      version: 1,
      onConfigure: (db) => db.execute('PRAGMA foreign_keys = ON'),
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

  Future<void> enter({
    String name = 'Estudiante Invitado',
    String email = '',
  }) async {
    await database.insert('student_profile', {
      'id': 1,
      'full_name': name,
      'email': email,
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
              throw const FormatException(
                'Los rubros del curso no pueden superar el 100 %.',
              );
            }
            final expected = values['expected_count'] as int?;
            if (id != null && expected != null) {
              final count = await _evaluationCount(transaction, id);
              if (count > expected) {
                throw const FormatException(
                  'Ya existen más evaluaciones en este rubro.',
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
              throw const FormatException(
                'El rubro ya alcanzó su cantidad de evaluaciones.',
              );
            }
          case 'academic_cycles':
            if (id != null) await _checkActiveCycle(transaction, id);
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
      throw const FormatException('El ciclo archivado es de solo lectura.');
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
          'El bloque coincide con ${conflicts.first.string('name')}.',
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
    data['settings'] = data['settings']!
        .where((row) => !row.string('key').startsWith('drive_'))
        .toList();
    return jsonEncode({'format': 'adne-backup', 'version': 1, 'tables': data});
  }

  Future<void> restore(
    String json, {
    Map<String, String> deviceSettings = const {},
  }) async {
    final payload = jsonDecode(json);
    if (payload is! Map<String, dynamic> ||
        payload['format'] != 'adne-backup' ||
        payload['version'] != 1 ||
        payload['tables'] is! Map<String, dynamic>) {
      throw const FormatException('Formato de respaldo ADNE no compatible.');
    }
    final contents = payload['tables'] as Map<String, dynamic>;
    await database.transaction((transaction) async {
      await _clear(transaction);
      for (final table in tables) {
        final columns = (await transaction.rawQuery(
          'PRAGMA table_info($table)',
        )).map((column) => column.string('name')).toSet();
        final rows = contents[table];
        if (rows is! List<dynamic>) {
          throw const FormatException('El respaldo está incompleto.');
        }
        for (final row in rows) {
          if (row is! Map<String, dynamic>) {
            throw const FormatException(
              'El respaldo contiene datos inválidos.',
            );
          }
          if (!row.keys.every(columns.contains)) {
            throw const FormatException(
              'El respaldo contiene campos desconocidos.',
            );
          }
          final key = row['key'];
          if (table == 'settings' &&
              key is String &&
              key.startsWith('drive_')) {
            continue;
          }
          await transaction.insert(table, Map<String, Object?>.from(row));
        }
      }
      for (final entry in deviceSettings.entries) {
        await transaction.insert('settings', {
          'key': entry.key,
          'value': entry.value,
        });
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
        throw const FormatException(
          'El respaldo contiene datos académicos inválidos.',
        );
      }
    });
  }

  Future<void> reset() => database.transaction(_clear);

  Future<void> _clear(Transaction transaction) async {
    for (final table in tables.reversed) {
      await transaction.delete(table);
    }
  }

  Future<void> seedDemo(DateTime today) =>
      database.transaction((transaction) async {
        if ((await transaction.query('student_profile')).isNotEmpty) return;
        String dateAt(int days) =>
            _day(DateTime(today.year, today.month, today.day + days));
        await transaction.insert('student_profile', {
          'id': 1,
          'full_name': 'Estudiante Demo',
          'student_number': 'C12345',
        });
        final career = await transaction.insert('careers', {
          'name': 'Informática Empresarial',
          'institution': 'Universidad de Costa Rica',
          'plan_url': 'https://www.ucr.ac.cr/',
          'notes': 'Ejemplo de seguimiento semestral.',
        });
        final cycle = await transaction.insert('academic_cycles', {
          'name': 'Ciclo lectivo de ejemplo',
          'start_date': dateAt(-35),
          'end_date': dateAt(65),
        });
        for (final (index, name, code) in [
          (0, 'Programación II', 'IF-2000'),
          (1, 'Bases de Datos', 'IF-3000'),
          (2, 'Estadística Aplicada', 'IF-4000'),
        ]) {
          final course = await transaction.insert('courses', {
            'name': name,
            'code': code,
            'career_id': career,
            'cycle_id': cycle,
            'passing_grade': 70,
          });
          final exams = await transaction.insert('rubrics', {
            'name': 'Exámenes',
            'course_id': course,
            'weight': 60,
            'expected_count': 2,
          });
          final projects = await transaction.insert('rubrics', {
            'name': 'Proyecto',
            'course_id': course,
            'weight': 40,
          });
          for (final (rubric, title, offset, score) in [
            (exams, 'Primer parcial', -8 + index, 41 - index * 3),
            (exams, 'Segundo parcial', 6 + index * 2, null),
            (projects, 'Entrega del proyecto', 21 + index, null),
          ]) {
            await transaction.insert('evaluations', {
              'rubric_id': rubric,
              'name': title,
              'date': dateAt(offset),
              'total_points': 50,
              'earned_points': score,
            });
          }
          for (final day in [index + 1, index + 4]) {
            await transaction.insert('schedule_blocks', {
              'course_id': course,
              'name': name,
              'code': code,
              'room': 'Laboratorio ${index + 1}',
              'weekday': day,
              'start_minute': 480 + 120 * index,
              'end_minute': 590 + 120 * index,
              'color': [0xFF09B5C8, 0xFFE1F3F5, 0xFF033E44][index],
              'group_key': 'demo-$index',
            });
          }
        }
      });
}

String _day(DateTime day) =>
    '${day.year.toString().padLeft(4, '0')}-${day.month.toString().padLeft(2, '0')}-${day.day.toString().padLeft(2, '0')}';
