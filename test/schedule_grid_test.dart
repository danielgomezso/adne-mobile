import 'package:adne/core/brand.dart';
import 'package:adne/data/app_state.dart';
import 'package:adne/data/local_store.dart';
import 'package:adne/presentation/schedule/schedule.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/intl.dart';

class ScheduleStore extends Fake implements LocalStore {
  @override
  Future<Map<String, List<RowData>>> readAll() async => {
    'student_profile': [
      {'full_name': 'Student', 'student_number': ''},
    ],
    'schedule_blocks': [
      {
        'name': 'Applied Mathematics',
        'code': 'MA100',
        'room': '101',
        'weekday': 1,
        'start_minute': 7 * 60,
        'end_minute': 9 * 60 + 50,
        'color': 0xFF09B5C8,
      },
      {
        'name': 'History',
        'code': '',
        'room': '',
        'weekday': 1,
        'start_minute': 10 * 60,
        'end_minute': 10 * 60 + 50,
        'color': 0xFF27E0F5,
      },
    ],
  };
}

void main() {
  testWidgets('Each scheduled hour has a card for the same class', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 720);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final locale = Intl.defaultLocale;
    Intl.defaultLocale = 'en';
    addTearDown(() => Intl.defaultLocale = locale);
    final state = AppState(ScheduleStore());
    await state.load();
    addTearDown(state.dispose);
    await tester.pumpWidget(
      MaterialApp(
        theme: brandTheme(),
        home: Scaffold(body: ScheduleScreen(state)),
      ),
    );
    await tester.pumpAndSettle();

    final title = find.text('Applied Mathematics');
    expect(title, findsNWidgets(3));
    expect(find.text('Code: MA100'), findsNWidgets(3));
    expect(find.text('Room: 101'), findsNWidgets(3));
    expect(find.text('History'), findsOneWidget);
    for (var slot = 0; slot < 3; slot++) {
      final hour = '0${7 + slot}';
      expect(
        tester.getCenter(title.at(slot)).dy,
        closeTo(tester.getCenter(find.text('$hour:00\n$hour:50')).dy, 24),
      );
    }

    await tester.tap(title.last);
    await tester.pumpAndSettle();
    expect(find.text('07:00 – 09:50\nCode: MA100\nRoom: 101'), findsOneWidget);
    expect(find.text('Edit block'), findsOneWidget);
    expect(find.text('Delete block'), findsOneWidget);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();

    await tester.tap(find.text('Share / Save PNG'));
    await tester.pumpAndSettle();
    expect(title, findsNWidgets(3));
    expect(find.text('Room: 101'), findsNWidgets(3));
    expect(tester.takeException(), isNull);
  });
}
