import 'package:intl/intl.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/timezone.dart' as timezone;

import '../core/localization.dart';
import 'local_store.dart';

class Reminders {
  final _plugin = FlutterLocalNotificationsPlugin();
  bool _initialized = false;

  Future<void> _initialize() async {
    if (_initialized) return;
    await _plugin.initialize(
      const InitializationSettings(
        android: AndroidInitializationSettings('@mipmap/ic_launcher'),
      ),
    );
    _initialized = true;
  }

  Future<bool> requestPermission() async {
    await _initialize();
    final android = _plugin
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >();
    return await android?.requestNotificationsPermission() ?? false;
  }

  Future<void> refresh(
    Iterable<RowData> evaluations, {
    required String language,
  }) async {
    await Intl.withLocale<Future<void>>(
      supportedLanguages.containsKey(language) ? language : 'es',
      () async {
        await _initialize();
        await _plugin.cancelAll();
        for (final evaluation in evaluations) {
          if (evaluation.integer('reminder') != 1 ||
              evaluation['earned_points'] != null) {
            continue;
          }
          final day = evaluation.date('date');
          final time = DateTime(day.year, day.month, day.day, 8);
          if (!time.isAfter(DateTime.now())) continue;
          await _plugin.zonedSchedule(
            evaluation.id,
            tr("Evaluation today"),
            evaluation.string('name'),
            timezone.TZDateTime.from(time.toUtc(), timezone.UTC),
            NotificationDetails(
              android: AndroidNotificationDetails(
                'evaluations',
                tr("Evaluations"),
                channelDescription: tr("ADNE academic reminders"),
              ),
            ),
            androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
          );
        }
      },
    );
  }
}
