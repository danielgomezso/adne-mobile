import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../core/brand.dart';
import '../../core/formatting.dart';
import '../../core/localization.dart';
import '../../data/app_state.dart';
import '../../data/local_store.dart';
import '../../domain/costa_rican_holidays.dart';
import '../../domain/grading.dart';
import '../common.dart';
import '../reports.dart';
import 'courses.dart';
import 'focus_timer.dart';

class DashboardScreen extends StatefulWidget {
  const DashboardScreen(
    this.state, {
    super.key,
    required this.onStudies,
    required this.onCourses,
  });
  final AppState state;
  final VoidCallback onStudies;
  final VoidCallback onCourses;

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  final agendaKey = GlobalKey();
  DateTime selected = DateUtils.dateOnly(DateTime.now());
  DateTime month = DateUtils.dateOnly(DateTime.now());
  int? cycleId;
  AppState get state => widget.state;

  void _showDay(DateTime date) {
    setState(() {
      selected = date;
      month = date;
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final agenda = agendaKey.currentContext;
      if (agenda != null) {
        Scrollable.ensureVisible(
          agenda,
          duration: const Duration(milliseconds: 220),
        );
      }
    });
  }

  Future<void> _editTask([RowData? task]) async {
    final title = TextEditingController(text: task?['title'] as String?);
    final description = TextEditingController(
      text: task?['description'] as String?,
    );
    var date = task?.date('task_date') ?? selected;
    final saved = await editForm(
      context,
      title: task == null ? tr('Add non-academic task') : tr('Edit task'),
      controllers: [title, description],
      fields: (update) => [
        DateControl(tr('Date'), date, (value) => update(() => date = value)),
        FormFieldText(title, tr('Title'), required: true),
        FormFieldText(
          description,
          tr('Description (optional)'),
          minLines: 3,
          maxLines: 6,
        ),
      ],
      save: () => state.save(
        () => state.store.write(LocalStore.nonAcademicTasks, {
          'title': title.text.trim(),
          'description': description.text.trim().isEmpty
              ? null
              : description.text,
          'task_date': dayKey(date),
        }, id: task?.id),
      ),
    );
    if (saved == true && mounted) _showDay(date);
  }

  Future<void> _deleteTask(RowData task) async {
    final accepted = await confirm(
      context,
      tr('Delete task'),
      tr('Delete the task “{0}”?', [task.string('title')]),
      tr('Delete'),
    );
    if (!accepted || !mounted) return;
    await state.run(
      () => state.store.remove(LocalStore.nonAcademicTasks, task.id),
    );
  }

  Future<void> _archive(RowData cycle) async {
    if (!await confirm(
      context,
      tr('Archive term'),
      tr('Courses will remain available in the read-only history.'),
      tr('Archive'),
    )) {
      return;
    }
    try {
      await state.save(() async {
        await state.store.write('academic_cycles', {
          'archived': 1,
        }, id: cycle.id);
        await state.refreshReminders();
      });
    } on FormatException catch (error) {
      if (!mounted) return;
      await showDialog<void>(
        context: context,
        builder: (context) => AlertDialog(
          title: Text(tr('Could not archive term')),
          scrollable: true,
          content: Text(error.message),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: Text(tr('Close')),
            ),
          ],
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final today = DateUtils.dateOnly(DateTime.now());
    final cycles =
        state
            .rows('academic_cycles')
            .where((row) => row.integer('archived') == 0)
            .toList()
          ..sort(
            (a, b) => b.date('start_date').compareTo(a.date('start_date')),
          );
    final cycle =
        cycles.where((row) => row.id == cycleId).firstOrNull ??
        cycles
            .where(
              (row) =>
                  !today.isBefore(row.date('start_date')) &&
                  !today.isAfter(row.date('end_date')),
            )
            .firstOrNull ??
        cycles.firstOrNull;
    final courses = {
      for (final course in state.rows('courses')) course.id: course,
    };
    final rubrics = {
      for (final rubric in state.rows('rubrics')) rubric.id: rubric,
    };
    final evaluationsByDate = <String, List<RowData>>{};
    final evaluationCounts = <int, int>{};
    for (final evaluation in state.rows('evaluations')) {
      evaluationsByDate
          .putIfAbsent(evaluation.string('date'), () => [])
          .add(evaluation);
      evaluationCounts.update(
        evaluation.integer('rubric_id'),
        (count) => count + 1,
        ifAbsent: () => 1,
      );
    }
    final tasksByDate = <String, List<RowData>>{};
    for (final task in state.rows(LocalStore.nonAcademicTasks)) {
      tasksByDate.putIfAbsent(task.string('task_date'), () => []).add(task);
    }
    final selectedDay = dayKey(selected);
    final selectedEvaluations = evaluationsByDate[selectedDay] ?? const [];
    final selectedTasks = tasksByDate[selectedDay] ?? const [];
    final selectedHolidays =
        costaRicanHolidays(selected.year)[selected] ?? const [];
    final start = cycle?.date('start_date');
    final end = cycle?.date('end_date');
    return ScreenList(
      keepSectionsMounted: true,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(4, 8, 4, 18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                tr("Hello, {0}", [state.profile!.string('full_name')]),
                style: Theme.of(context).textTheme.headlineSmall,
              ),
              const SizedBox(height: 4),
              Text(state.motivation(today)),
            ],
          ),
        ),
        if (cycle != null && end != null && !today.isBefore(end))
          Section(
            title: tr("Term closure"),
            subtitle: cycle.string('name'),
            children: [
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  FilledButton.icon(
                    onPressed: state.busy
                        ? null
                        : () =>
                              state.run(() => Reports.shareCycle(state, cycle)),
                    icon: const Icon(Icons.picture_as_pdf_outlined),
                    label: Text(tr("Share term report")),
                  ),
                  OutlinedButton.icon(
                    onPressed: state.busy ? null : () => _archive(cycle),
                    icon: const Icon(Icons.archive_outlined),
                    label: Text(tr("Archive term")),
                  ),
                ],
              ),
            ],
          ),
        Section(
          title: tr('Calendar'),
          trailing: PopupMenuButton<_CalendarEntry>(
            tooltip: tr('Add calendar entry'),
            icon: const Icon(Icons.add),
            enabled: !state.busy,
            onSelected: (entry) {
              switch (entry) {
                case _CalendarEntry.academic:
                  widget.onCourses();
                case _CalendarEntry.nonAcademic:
                  _editTask();
              }
            },
            itemBuilder: (_) => [
              PopupMenuItem(
                value: _CalendarEntry.academic,
                child: Text(tr('Academic')),
              ),
              PopupMenuItem(
                value: _CalendarEntry.nonAcademic,
                child: Text(tr('Non-academic')),
              ),
            ],
          ),
          children: [
            if (cycle == null)
              TextButton(
                onPressed: widget.onStudies,
                child: Text(tr("Set up an academic term")),
              ),
            if (cycle != null)
              DropdownButtonFormField<int>(
                key: ValueKey(cycle.id),
                initialValue: cycle.id,
                isExpanded: true,
                decoration: InputDecoration(labelText: tr("Academic term")),
                items: cycles
                    .map(
                      (row) => DropdownMenuItem(
                        value: row.id,
                        child: Text(
                          row.string('name'),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    )
                    .toList(),
                onChanged: (id) {
                  if (id == null) return;
                  setState(() {
                    cycleId = id;
                    selected = state
                        .item('academic_cycles', id)!
                        .date('start_date');
                    month = selected;
                  });
                },
              ),
            if (start != null && end != null)
              Padding(
                padding: const EdgeInsets.only(top: 10),
                child: Text('${readableDate(start)} – ${readableDate(end)}'),
              ),
            Row(
              children: [
                IconButton(
                  tooltip: tr("Previous month"),
                  onPressed: () => setState(
                    () => month = DateTime(month.year, month.month - 1),
                  ),
                  icon: const Icon(Icons.chevron_left),
                ),
                Expanded(
                  child: Text(
                    DateFormat.yMMMM().format(month),
                    textAlign: TextAlign.center,
                  ),
                ),
                IconButton(
                  tooltip: tr("Next month"),
                  onPressed: () => setState(
                    () => month = DateTime(month.year, month.month + 1),
                  ),
                  icon: const Icon(Icons.chevron_right),
                ),
              ],
            ),
            _Calendar(
              month: month,
              today: today,
              selected: selected,
              start: start,
              end: end,
              holidays: costaRicanHolidays(month.year),
              eventDays: evaluationsByDate.keys.toSet(),
              taskDays: tasksByDate.keys.toSet(),
              select: _showDay,
            ),
            const SizedBox(height: 12),
            Align(
              alignment: Alignment.centerLeft,
              child: Text(
                tr('Calendar legend'),
                style: Theme.of(context).textTheme.titleSmall,
              ),
            ),
            const SizedBox(height: 6),
            Wrap(
              spacing: 12,
              runSpacing: 6,
              children: [
                for (final marker in _Marker.values)
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      marker.iconFor(Theme.of(context).colorScheme, 14),
                      const SizedBox(width: 4),
                      Flexible(child: Text(marker.label)),
                    ],
                  ),
              ],
            ),
          ],
        ),
        Section(
          key: agendaKey,
          title: DateFormat.yMMMMEEEEd().format(selected),
          children: [
            for (final holiday in selectedHolidays)
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.flag_outlined),
                title: Text(_holidayName(holiday)),
              ),
            for (final (date, label) in [
              (start, 'Term starts'),
              (end, 'Term ends'),
            ])
              if (DateUtils.isSameDay(date, selected))
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(Icons.date_range),
                  title: Text(tr(label)),
                ),
            if (selectedHolidays.isEmpty &&
                !DateUtils.isSameDay(start, selected) &&
                !DateUtils.isSameDay(end, selected) &&
                selectedEvaluations.isEmpty &&
                selectedTasks.isEmpty)
              EmptyMessage(
                Icons.event_available_outlined,
                tr('Nothing scheduled for this day.'),
              ),
            if (selectedEvaluations.isNotEmpty)
              Text(
                tr('Scheduled evaluations'),
                style: Theme.of(context).textTheme.titleMedium,
              ),
            for (final evaluation in selectedEvaluations)
              _evaluationTile(
                context,
                evaluation,
                rubrics,
                courses,
                evaluationCounts,
              ),
            if (selectedTasks.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(
                  tr('Non-academic tasks'),
                  style: Theme.of(context).textTheme.titleMedium,
                ),
              ),
            for (final task in selectedTasks)
              ListTile(
                isThreeLine: task['description'] != null,
                contentPadding: EdgeInsets.zero,
                title: Text(task.string('title')),
                subtitle: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (task['description'] case final String description)
                      Text(description),
                    Wrap(
                      children: [
                        IconButton(
                          tooltip: tr('Edit task'),
                          onPressed: state.busy ? null : () => _editTask(task),
                          icon: const Icon(Icons.edit_outlined),
                        ),
                        IconButton(
                          tooltip: tr('Delete task'),
                          onPressed: state.busy
                              ? null
                              : () => _deleteTask(task),
                          icon: const Icon(Icons.delete_outline),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
          ],
        ),
        FocusTimer(state),
      ],
    );
  }

  Widget _evaluationTile(
    BuildContext context,
    RowData evaluation,
    Map<int, RowData> rubrics,
    Map<int, RowData> courses,
    Map<int, int> evaluationCounts,
  ) {
    final rubric = rubrics[evaluation.integer('rubric_id')]!;
    final course = courses[rubric.integer('course_id')]!;
    final count =
        rubric['expected_count'] as int? ?? evaluationCounts[rubric.id]!;
    final weight = numeric(rubric.number('weight') / count);
    final earned = (evaluation['earned_points'] as num?)?.toDouble();
    final notes = evaluation.string('notes');
    final reminder = evaluation.integer('reminder_minute');
    return ListTile(
      contentPadding: EdgeInsets.zero,
      title: Text(evaluation.string('name')),
      subtitle: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(course.string('name')),
          Text(tr('Weight in course: {0}%', [weight])),
          Text(
            earned == null
                ? tr('Awaiting grade')
                : tr('Grade: {0}%', [
                    numeric(
                      ScoreScale.percentage.fromPoints(
                        earned,
                        evaluation.number('total_points'),
                      ),
                    ),
                  ]),
          ),
          Text(
            evaluation.integer('reminder') == 1
                ? tr('Reminder time: {0}', [
                    TimeOfDay(
                      hour: reminder ~/ 60,
                      minute: reminder % 60,
                    ).format(context),
                  ])
                : tr('Reminder disabled'),
          ),
          if (notes.trim().isNotEmpty) ...[
            const SizedBox(height: 6),
            Text(
              tr('Notes and instructions'),
              style: Theme.of(context).textTheme.titleSmall,
            ),
            Text(notes),
          ],
        ],
      ),
      trailing: const Icon(Icons.chevron_right),
      onTap: () => openCourse(context, state, course.id),
    );
  }
}

enum _CalendarEntry { academic, nonAcademic }

class _Calendar extends StatelessWidget {
  const _Calendar({
    required this.month,
    required this.today,
    required this.selected,
    required this.start,
    required this.end,
    required this.eventDays,
    required this.taskDays,
    required this.holidays,
    required this.select,
  });
  final DateTime month;
  final DateTime today;
  final DateTime selected;
  final DateTime? start;
  final DateTime? end;
  final Set<String> eventDays;
  final Set<String> taskDays;
  final Map<DateTime, List<CostaRicanHoliday>> holidays;
  final ValueChanged<DateTime> select;

  @override
  Widget build(BuildContext context) {
    final offset = DateTime(month.year, month.month).weekday - 1;
    final count = DateUtils.getDaysInMonth(month.year, month.month);
    final weekCount = (count + offset + 6) ~/ 7;
    return Column(
      children: [
        Row(
          children: [
            for (final day in List.generate(
              7,
              (index) => DateTime(2024, 1, 1 + index),
            ))
              Expanded(
                child: Center(
                  child: Text(
                    DateFormat.E().format(day),
                    maxLines: 1,
                    overflow: TextOverflow.clip,
                    style: Theme.of(context).textTheme.labelMedium,
                  ),
                ),
              ),
          ],
        ),
        for (var week = 0; week < weekCount; week++)
          Row(
            children: [
              for (var column = 0; column < 7; column++)
                Expanded(
                  child: _day(context, week * 7 + column - offset + 1, count),
                ),
            ],
          ),
      ],
    );
  }

  Widget _day(BuildContext context, int day, int count) {
    if (day < 1 || day > count) return const SizedBox(height: 44);
    final date = DateTime(month.year, month.month, day);
    final isSelected = DateUtils.isSameDay(date, selected);
    final isToday = DateUtils.isSameDay(today, date);
    final isStart = DateUtils.isSameDay(start, date);
    final isEnd = DateUtils.isSameDay(end, date);
    final key = dayKey(date);
    final hasEvent = eventDays.contains(key);
    final hasTask = taskDays.contains(key);
    final dayHolidays = holidays[date] ?? const [];
    final colors = Theme.of(context).colorScheme;
    final markers = [
      if (isStart || isEnd) _Marker.term,
      if (dayHolidays.isNotEmpty) _Marker.holiday,
      if (hasEvent) _Marker.evaluation,
      if (hasTask) _Marker.task,
    ];
    return Semantics(
      button: true,
      selected: isSelected,
      onTap: () => select(date),
      label: [
        readableDate(date),
        if (isToday) tr("Today"),
        if (isStart) tr("Term starts"),
        if (isEnd) tr("Term ends"),
        for (final holiday in dayHolidays) _holidayName(holiday),
        if (hasEvent) tr("Scheduled evaluations"),
        if (hasTask) tr('Non-academic tasks'),
      ].join(', '),
      child: ExcludeSemantics(
        child: Padding(
          padding: const EdgeInsets.all(2),
          child: Material(
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(8),
              side: BorderSide(
                width: 2,
                color: isToday ? colors.onSurface : Colors.transparent,
              ),
            ),
            color: isSelected ? colors.surfaceContainerHighest : colors.surface,
            child: InkWell(
              onTap: () => select(date),
              borderRadius: BorderRadius.circular(8),
              child: ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 40),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      '$day',
                      style: TextStyle(
                        color: colors.onSurface,
                        fontWeight: isSelected || isToday
                            ? FontWeight.bold
                            : FontWeight.normal,
                      ),
                    ),
                    Wrap(
                      alignment: WrapAlignment.center,
                      children: [
                        for (final marker in markers) marker.iconFor(colors, 7),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

enum _Marker {
  today(Icons.radio_button_unchecked, 'Today'),
  term(Icons.square, 'Term start / end'),
  holiday(Icons.flag, 'Costa Rican holiday'),
  evaluation(Icons.circle, 'Evaluation'),
  task(Icons.diamond_outlined, 'Non-academic task');

  const _Marker(this.icon, this.message);
  final IconData icon;
  final String message;
  String get label => tr(message);

  Icon iconFor(ColorScheme colors, double size) => Icon(
    icon,
    size: size,
    color: switch (this) {
      today => colors.onSurface,
      term => colors.brightness == Brightness.dark ? teal : deepTeal,
      holiday => colors.brightness == Brightness.dark ? cyan : deepTeal,
      evaluation => colors.onSurface,
      task => colors.brightness == Brightness.dark ? cyan : deepTeal,
    },
  );
}

String _holidayName(CostaRicanHoliday holiday) => tr(switch (holiday) {
  CostaRicanHoliday.newYear => "New Year's Day",
  CostaRicanHoliday.juanSantamaria => 'Juan Santamaría Day',
  CostaRicanHoliday.holyThursday => 'Holy Thursday',
  CostaRicanHoliday.goodFriday => 'Good Friday',
  CostaRicanHoliday.laborDay => 'International Workers’ Day',
  CostaRicanHoliday.nicoyaAnnexation => 'Annexation of the Party of Nicoya',
  CostaRicanHoliday.ourLadyOfTheAngels => 'Our Lady of the Angels Day',
  CostaRicanHoliday.mothersDay => "Mother's Day",
  CostaRicanHoliday.afroCostaRicanCulture =>
    'Day of Black People and Afro-Costa Rican Culture',
  CostaRicanHoliday.independence => 'Independence Day',
  CostaRicanHoliday.armyAbolition => 'Army Abolition Day',
  CostaRicanHoliday.christmas => 'Christmas Day',
});
