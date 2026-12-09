import 'package:adne/data/local_store.dart';
import 'package:adne/data/reminders.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('dexterous.com/flutter/local_notifications');
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;

  tearDown(() {
    messenger.setMockMethodCallHandler(channel, null);
    debugDefaultTargetPlatformOverride = null;
  });

  test(
    'Schedules the chosen minute and skips ineligible evaluations',
    () async {
      debugDefaultTargetPlatformOverride = TargetPlatform.android;
      AndroidFlutterLocalNotificationsPlugin.registerWith();
      final calls = <MethodCall>[];
      messenger.setMockMethodCallHandler(channel, (call) async {
        calls.add(call);
        return switch (call.method) {
          'initialize' || 'canScheduleExactNotifications' => true,
          _ => null,
        };
      });

      RowData evaluation(int id, String date, {int reminder = 1, int? score}) =>
          {
            'id': id,
            'name': 'Evaluation',
            'date': date,
            'reminder': reminder,
            'reminder_minute': 18 * 60 + 30,
            'earned_points': score,
          };
      await Reminders().refresh([
        evaluation(1, '2199-02-03'),
        evaluation(2, '2000-02-03'),
        evaluation(3, '2199-02-03', reminder: 0),
        evaluation(4, '2199-02-03', score: 0),
      ], language: 'en');

      final scheduled = calls.where((call) => call.method == 'zonedSchedule');
      final arguments = scheduled.single.arguments as Map;
      expect(arguments['id'], 1);
      final selectedTime = DateTime(2199, 2, 3, 18, 30).toUtc();
      expect(
        DateTime.parse('${arguments['scheduledDateTime']}Z'),
        selectedTime,
      );
      expect(
        arguments['platformSpecifics']['scheduleMode'],
        'exactAllowWhileIdle',
      );
    },
  );
}
