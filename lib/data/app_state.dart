import 'dart:async';

import 'package:flutter/foundation.dart';

import '../core/formatting.dart';
import '../domain/grading.dart';
import 'drive_backup.dart';
import 'local_store.dart';
import 'reminders.dart';

class AppState extends ChangeNotifier {
  AppState(this.store);
  final LocalStore store;
  final drive = DriveBackup();
  final reminders = Reminders();
  Map<String, List<RowData>> _data = {};
  Timer? _backupTimer;
  bool busy = false;
  bool _syncing = false;
  int _revision = 0;
  int _driveSession = 0;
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
  bool get linked => setting('drive_email').isNotEmpty;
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

  Future<void> load() async {
    _data = await store.readAll();
    final today = DateTime.now();
    if (profile != null && setting('motivation_day') != dayKey(today)) {
      await store.setSetting('motivation_text', _dailyPhrase(today));
      await store.setSetting('motivation_day', dayKey(today));
      _data = await store.readAll();
    }
    notifyListeners();
  }

  Future<void> resumeDrive() async {
    if (!linked || busy) return;
    try {
      if (drive.account == null) {
        await drive.resume(setting('drive_email'));
        notifyListeners();
      }
      if (setting('drive_pending') == '1') _scheduleBackup();
    } catch (_) {
      // The student can reconnect from their profile.
    }
  }

  Future<bool> save(Future<void> Function() operation) =>
      run(operation, form: true);

  Future<bool> run(
    Future<void> Function() operation, {
    bool changed = true,
    bool form = false,
  }) async {
    if (busy) return false;
    busy = true;
    notifyListeners();
    try {
      await operation();
      if (changed && linked) {
        _revision++;
        await store.setSetting('drive_pending', '1');
      }
      await load();
      if (changed) _scheduleBackup();
      return true;
    } on FormatException catch (error) {
      if (form) rethrow;
      notice = error.message;
    } catch (_) {
      const message =
          'No se pudo completar la acción. Revisa los datos e inténtalo de nuevo.';
      if (form) throw const FormatException(message);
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

  void _scheduleBackup() {
    if (setting('drive_pending') != '1' ||
        setting('drive_conflict') == '1' ||
        drive.account == null) {
      return;
    }
    _backupTimer?.cancel();
    _backupTimer = Timer(const Duration(seconds: 3), () {
      if (busy || _syncing) {
        _scheduleBackup();
      } else {
        unawaited(_automaticBackup());
      }
    });
  }

  Future<void> _automaticBackup() async {
    if (!linked || drive.account == null) return;
    try {
      await _upload(interactive: false);
      await load();
      _scheduleBackup();
    } on DriveConflict {
      if (linked) await _markDriveConflict();
    } catch (_) {
      // Keep pending changes for the next launch or manual sync.
    }
  }

  Future<void> _markDriveConflict() async {
    await store.setSetting('drive_conflict', '1');
    await load();
    show(
      'El respaldo de Drive cambió. En Mi perfil puedes restaurarlo o conservar los datos de este teléfono.',
    );
  }

  Future<void> _upload({
    required bool interactive,
    bool overwrite = false,
  }) async {
    if (_syncing)
      throw const FormatException('Hay un respaldo de Drive en curso.');
    _syncing = true;
    final revision = _revision;
    final session = _driveSession;
    try {
      final timestamp = await drive.upload(
        await store.exportBackup(),
        expectedModified: DateTime.tryParse(setting('drive_last')),
        overwrite: overwrite,
        interactive: interactive,
      );
      if (session != _driveSession) return;
      await store.setSetting('drive_last', timestamp.toIso8601String());
      await store.setSetting(
        'drive_pending',
        revision == _revision ? '0' : '1',
      );
      await store.setSetting('drive_conflict', '0');
    } on DriveConflict {
      if (session == _driveSession) rethrow;
    } finally {
      _syncing = false;
    }
  }

  Future<void> connect() async {
    await run(() async {
      if (_syncing)
        throw const FormatException('Hay un respaldo de Drive en curso.');
      try {
        final account = await drive.connect();
        final cloud = await drive.download();
        final fresh = profile == null;
        if (fresh && cloud != null) await store.restore(cloud.body);
        await store.enter(
          name: (account.displayName?.trim().isNotEmpty ?? false)
              ? account.displayName!
              : 'Estudiante Invitado',
          email: account.email,
        );
        if (!fresh && profile!.string('email').isEmpty) {
          await store.write('student_profile', {'email': account.email}, id: 1);
        }
        await store.setSetting('drive_email', account.email);
        await store.setSetting(
          'drive_last',
          cloud?.modified?.toIso8601String() ?? '',
        );
        await store.setSetting(
          'drive_conflict',
          !fresh && cloud != null ? '1' : '0',
        );
        await store.setSetting('drive_pending', cloud == null ? '1' : '0');
        await load();
        if (!fresh && cloud != null) {
          show(
            'Hay un respaldo en Drive. Elige restaurarlo o subir los datos de este teléfono.',
          );
        }
        if (cloud == null) _scheduleBackup();
        await refreshReminders();
      } catch (_) {
        if (!linked) {
          try {
            await drive.disconnect();
          } catch (_) {}
        }
        throw const FormatException(
          'No se pudo conectar Google Drive. Verifica la conexión, el permiso y la configuración de Google de esta compilación. Puedes seguir como invitado.',
        );
      }
    }, changed: false);
  }

  Future<void> sync() async {
    await run(() async {
      try {
        await _upload(
          interactive: true,
          overwrite: setting('drive_conflict') == '1',
        );
        show('Se guardó el respaldo en Google Drive.');
      } on DriveConflict {
        await _markDriveConflict();
      } on FormatException {
        rethrow;
      } catch (_) {
        throw const FormatException(
          'No se pudo guardar el respaldo. Verifica la conexión y vuelve a conectar tu cuenta si es necesario.',
        );
      }
    }, changed: false);
  }

  Future<void> restoreDrive() async {
    await run(() async {
      if (_syncing)
        throw const FormatException('Hay un respaldo de Drive en curso.');
      if (drive.account == null) {
        throw const FormatException('Vuelve a conectar tu cuenta de Google.');
      }
      final cloud = await drive.download();
      if (cloud == null) {
        throw const FormatException(
          'No se encontró un respaldo en Google Drive.',
        );
      }
      final email = setting('drive_email');
      await store.restore(cloud.body);
      await store.setSetting('drive_email', email);
      await store.setSetting(
        'drive_last',
        cloud.modified?.toIso8601String() ?? '',
      );
      await store.setSetting('drive_conflict', '0');
      await store.setSetting('drive_pending', '0');
      await refreshReminders();
      show('Respaldo restaurado.');
    }, changed: false);
  }

  Future<void> disconnect() async {
    _driveSession++;
    _backupTimer?.cancel();
    try {
      await drive.disconnect();
    } catch (_) {}
    await store.setSetting('drive_email', '');
    await store.setSetting('drive_last', '');
    await store.setSetting('drive_conflict', '0');
    await store.setSetting('drive_pending', '0');
  }

  Future<void> importFile(String json) async {
    if (_syncing)
      throw const FormatException('Hay un respaldo de Drive en curso.');
    final email = setting('drive_email');
    final last = setting('drive_last');
    await store.restore(json);
    await store.setSetting('drive_email', email);
    await store.setSetting('drive_last', last);
    await store.setSetting('drive_conflict', linked ? '1' : '0');
    await store.setSetting('drive_pending', '0');
    await refreshReminders();
    show('Respaldo importado.');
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
      );
    } catch (_) {
      show('Revisa los permisos de notificaciones para recibir recordatorios.');
    }
  }

  Future<void> reset() async {
    await disconnect();
    await store.reset();
    await refreshReminders();
  }

  Future<void> saveRunnerBest(int score) async {
    await store.setSetting('runner_best', score.toString());
    await load();
  }

  String motivation(DateTime date) => setting('motivation_day') == dayKey(date)
      ? setting('motivation_text')
      : _dailyPhrase(date);

  String _dailyPhrase(DateTime date) {
    const phrases = [
      'Cada avance cuenta.',
      'Un paso a la vez también te acerca a tu meta.',
      'Date espacio para aprender a tu ritmo.',
      'Lo que practicas hoy te hará avanzar mañana.',
      'Tu esfuerzo de hoy prepara tus próximos logros.',
      'Aprender también implica hacer pausas.',
    ];
    final day = DateTime.utc(date.year, date.month, date.day);
    return phrases[day.difference(DateTime.utc(2020)).inDays % phrases.length];
  }

  String get lastBackupLabel {
    final date = DateTime.tryParse(setting('drive_last'))?.toLocal();
    if (date == null) return 'Aún no hay respaldos registrados';
    return '${readableDate(date)} · ${minuteLabel(date.hour * 60 + date.minute)}';
  }

  @override
  void dispose() {
    _backupTimer?.cancel();
    super.dispose();
  }
}
