import 'package:adne/core/brand.dart';
import 'package:adne/core/formatting.dart';
import 'package:adne/data/app_state.dart';
import 'package:adne/data/local_store.dart';
import 'package:adne/presentation/academic/dashboard.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:intl/intl.dart';

class CalendarStore extends Fake implements LocalStore {
  CalendarStore(String date)
    : data = {
        'student_profile': [
          {'full_name': 'Student'},
        ],
        'courses': [
          {'id': 1, 'name': 'Math'},
        ],
        'rubrics': [
          {'id': 1, 'course_id': 1, 'weight': 40, 'expected_count': 2},
        ],
        'evaluations': [
          {
            'id': 1,
            'rubric_id': 1,
            'name': 'Quiz',
            'date': date,
            'reminder': 1,
            'reminder_minute': 1110,
            'notes': 'Bring a calculator.\nShow your work.',
            'total_points': 20,
            'earned_points': 15,
          },
        ],
        LocalStore.nonAcademicTasks: [],
      };

  final Map<String, List<RowData>> data;

  @override
  Future<Map<String, List<RowData>>> readAll() async => data;

  @override
  Future<void> write(String table, RowData values, {int? id}) async {
    expect(table, LocalStore.nonAcademicTasks);
    final rows = data[table]!;
    if (id == null) {
      rows.add({...values, 'id': 1});
    } else {
      rows.singleWhere((row) => row.id == id).addAll(values);
    }
  }

  @override
  Future<void> remove(String table, int id) async {
    expect(table, LocalStore.nonAcademicTasks);
    data[table]!.removeWhere((row) => row.id == id);
  }
}

void main() {
  setUpAll(initializeDateFormatting);

  testWidgets('Calendar opens Courses and manages tasks beside evaluations', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final locale = Intl.defaultLocale;
    Intl.defaultLocale = 'en';
    addTearDown(() => Intl.defaultLocale = locale);
    final now = DateTime.now();
    final date = DateTime(now.year, now.month, 15);
    final store = CalendarStore(dayKey(date));
    final state = AppState(store);
    await state.load();
    addTearDown(state.dispose);
    var openedCourses = false;
    await tester.pumpWidget(
      MaterialApp(
        theme: brandTheme(),
        home: Scaffold(
          body: ListenableBuilder(
            listenable: state,
            builder: (context, child) => DashboardScreen(
              state,
              onStudies: () {},
              onCourses: () => openedCourses = true,
            ),
          ),
        ),
      ),
    );

    final menu = find.byTooltip('Add calendar entry');
    await tester.tap(menu);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Academic'));
    await tester.pumpAndSettle();
    expect(openedCourses, isTrue);

    final day = find.text('15');
    await tester.ensureVisible(day);
    await tester.pumpAndSettle();
    final dayPosition = tester.getTopLeft(day);
    await tester.tap(day);
    await tester.pumpAndSettle();
    expect(tester.getTopLeft(day), dayPosition);
    await tester.scrollUntilVisible(find.text('Quiz'), 100);
    await tester.pumpAndSettle();
    expect(find.text('Quiz'), findsOneWidget);
    expect(find.text('Math'), findsOneWidget);
    expect(find.text('Weight in course: 20%'), findsOneWidget);
    expect(find.text('Grade: 75%'), findsOneWidget);
    expect(find.textContaining('Reminder time:'), findsOneWidget);
    expect(find.text('Bring a calculator.\nShow your work.'), findsOneWidget);

    await tester.scrollUntilVisible(menu, -100);
    await tester.pumpAndSettle();
    await tester.tap(menu);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Non-academic'));
    await tester.pumpAndSettle();
    final save = find.widgetWithText(FilledButton, 'Save');
    await tester.tap(save);
    await tester.pumpAndSettle();
    expect(find.text('Complete this field.'), findsOneWidget);
    await tester.enterText(find.byType(TextFormField).first, 'Personal task');
    await tester.enterText(
      find.byType(TextFormField).last,
      'Line one\nLine two',
    );
    await tester.tap(save);
    await tester.pumpAndSettle();
    expect(
      store.data[LocalStore.nonAcademicTasks]!.single['task_date'],
      dayKey(date),
    );
    final description = find.text('Line one\nLine two');
    await tester.scrollUntilVisible(description, 100);
    expect(description, findsOneWidget);
    await tester.scrollUntilVisible(day, -100);
    await tester.pumpAndSettle();
    expect(
      find.bySemanticsLabel(
        RegExp('Scheduled evaluations, Non-academic tasks'),
      ),
      findsOneWidget,
    );

    final edit = find.byTooltip('Edit task');
    await tester.scrollUntilVisible(edit, 100);
    await tester.pumpAndSettle();
    await tester.tap(edit);
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextFormField).first, 'Updated task');
    await tester.tap(
      find.widgetWithText(OutlinedButton, 'Date · ${readableDate(date)}'),
    );
    await tester.pumpAndSettle();
    await tester.tap(
      find.descendant(
        of: find.byType(DatePickerDialog),
        matching: find.text('16'),
      ),
    );
    await tester.tap(find.widgetWithText(TextButton, 'OK'));
    await tester.pumpAndSettle();
    await tester.tap(save);
    await tester.pumpAndSettle();
    expect(
      store.data[LocalStore.nonAcademicTasks]!.single['task_date'],
      dayKey(DateTime(now.year, now.month, 16)),
    );
    await tester.scrollUntilVisible(day, -100);
    await tester.scrollUntilVisible(find.text('Updated task'), 100);
    expect(find.text('Updated task'), findsOneWidget);

    final delete = find.byTooltip('Delete task');
    await tester.ensureVisible(delete);
    await tester.pumpAndSettle();
    await tester.tap(delete);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(find.text('Updated task'), findsOneWidget);
    await tester.tap(delete);
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Delete'));
    await tester.pumpAndSettle();
    expect(find.text('Updated task'), findsNothing);
    expect(store.data[LocalStore.nonAcademicTasks], isEmpty);

    final startTimer = find.widgetWithText(FilledButton, 'Start');
    final pauseTimer = find.widgetWithText(FilledButton, 'Pause');
    await tester.scrollUntilVisible(startTimer, 100);
    await tester.pumpAndSettle();
    await tester.tap(startTimer);
    await tester.pump();
    await tester.scrollUntilVisible(day, -100);
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(pauseTimer, 100);
    await tester.pumpAndSettle();
    await tester.tap(pauseTimer);
    await tester.pump();
    expect(startTimer, findsOneWidget);
  });
}
