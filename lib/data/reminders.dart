import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:intl/intl.dart';
import 'package:timezone/timezone.dart' as timezone;

import '../core/formatting.dart';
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

  AndroidFlutterLocalNotificationsPlugin? get _android => _plugin
      .resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin
      >();

  Future<bool> requestPermission() async {
    await _initialize();
    return await _android?.requestNotificationsPermission() ?? false;
  }

  Future<bool> requestExactAlarmPermission() async =>
      await _android?.canScheduleExactNotifications() == true ||
      await _android?.requestExactAlarmsPermission() == true;

  Future<void> refresh(
    Iterable<RowData> evaluations, {
    required String language,
  }) async {
    await Intl.withLocale<Future<void>>(
      supportedLanguages.containsKey(language) ? language : 'es',
      () async {
        await _initialize();
        await _plugin.cancelAll();
        var exact = await _android?.canScheduleExactNotifications() == true;
        for (final evaluation in evaluations) {
          if (evaluation.integer('reminder') != 1 ||
              evaluation['earned_points'] != null) {
            continue;
          }
          final time = localDateAtMinute(
            evaluation.date('date'),
            evaluation.integer('reminder_minute'),
          );
          try {
            await _schedule(evaluation, time, exact: exact);
          } on PlatformException catch (error) {
            if (error.code != 'exact_alarms_not_permitted') rethrow;
            exact = false;
            await _schedule(evaluation, time, exact: false);
          }
        }
      },
    );
  }

  Future<void> _schedule(
    RowData evaluation,
    DateTime time, {
    required bool exact,
  }) async {
    if (!time.isAfter(DateTime.now())) return;
    await _plugin.zonedSchedule(
      evaluation.id,
      tr("Evaluation today"),
      evaluation.string('name'),
      timezone.TZDateTime.from(time, timezone.UTC),
      NotificationDetails(
        android: AndroidNotificationDetails(
          'evaluations',
          tr("Evaluations"),
          channelDescription: tr("ADNE academic reminders"),
        ),
      ),
      androidScheduleMode: exact
          ? AndroidScheduleMode.exactAllowWhileIdle
          : AndroidScheduleMode.inexactAllowWhileIdle,
    );
  }
}
