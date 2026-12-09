import '../../core/localization.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';

import '../../core/brand.dart';
import '../../core/formatting.dart';
import '../../data/app_state.dart';
import '../../data/local_store.dart';
import '../../domain/grading.dart';
import '../common.dart';

Map<ScoreScale, String> get scaleLabels => {
  ScoreScale.percentage: tr("Percentage (%)"),
  ScoreScale.grade: tr("Grade out of 100"),
  ScoreScale.points: tr("Points"),
};

void openCourse(BuildContext context, AppState state, int id) {
  Navigator.push<void>(
    context,
    MaterialPageRoute(builder: (_) => CourseScreen(state, id)),
  );
}

class CoursesScreen extends StatelessWidget {
  const CoursesScreen(this.state, {super.key});
  final AppState state;

  @override
  Widget build(BuildContext context) {
    final courses = state.activeCourses;
    final archived = state.rows('courses').where(state.isArchived);
    final canAdd =
        state.rows('careers').isNotEmpty &&
        state
            .rows('academic_cycles')
            .any((row) => row.integer('archived') == 0);
    return ScreenList(
      children: [
        Section(
          title: tr("Active courses"),
          children: [
            FilledButton.icon(
              onPressed: canAdd && !state.busy
                  ? () => _editCourse(context, state)
                  : null,
              icon: const Icon(Icons.add),
              label: Text(tr("New course")),
            ),
            if (!canAdd)
              EmptyMessage(
                Icons.info_outline,
                tr(
                  "Create a degree and an active term in Studies before adding courses.",
                ),
              ),
            if (canAdd && courses.isEmpty)
              EmptyMessage(
                Icons.menu_book_outlined,
                tr("You have no active courses yet."),
              ),
            for (final course in courses) _CourseTile(state, course),
          ],
        ),
        Card(
          child: ExpansionTile(
            title: Text(tr("Course history")),
            childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
            children: [
              if (archived.isEmpty)
                EmptyMessage(
                  Icons.history,
                  tr("Archived courses will appear here."),
                ),
              for (final course in archived) _CourseTile(state, course),
            ],
          ),
        ),
      ],
    );
  }
}

class _CourseTile extends StatelessWidget {
  const _CourseTile(this.state, this.course);
  final AppState state;
  final RowData course;

  @override
  Widget build(BuildContext context) => ListTile(
    contentPadding: EdgeInsets.zero,
    title: Text(course.string('name')),
    subtitle: Text(
      [
        course.string('code'),
        state
            .item('academic_cycles', course.integer('cycle_id'))!
            .string('name'),
      ].where((value) => value.isNotEmpty).join(' · '),
    ),
    trailing: const Icon(Icons.chevron_right),
    onTap: () => openCourse(context, state, course.id),
  );
}

Future<void> _editCourse(
  BuildContext context,
  AppState state, [
  RowData? course,
]) async {
  final careers = state.rows('careers');
  final cycles = state
      .rows('academic_cycles')
      .where((row) => row.integer('archived') == 0)
      .toList();
  if (careers.isEmpty || cycles.isEmpty) return;
  final name = TextEditingController(text: course?['name'] as String?);
  final code = TextEditingController(text: course?['code'] as String?);
  final grade = TextEditingController(
    text: numeric(
      course?.number('passing_grade') ?? state.profile!.number('passing_grade'),
    ),
  );
  var career = course?.integer('career_id') ?? careers.first.id;
  var cycle = course?.integer('cycle_id') ?? cycles.first.id;
  await editForm(
    context,
    title: course == null ? tr("New course") : tr("Edit course"),
    controllers: [name, code, grade],
    fields: (_) => [
      FormFieldText(name, tr("Course name"), required: true),
      FormFieldText(code, tr("Code (optional)")),
      _RowPicker(tr("Degree"), careers, career, (value) => career = value),
      _RowPicker(tr("Academic term"), cycles, cycle, (value) => cycle = value),
      FormFieldText(
        grade,
        tr("Minimum passing grade"),
        keyboard: decimalKeyboard,
        validator: numberRange,
      ),
    ],
    save: () => state.save(() async {
      await state.store.write('courses', {
        'name': name.text.trim(),
        'code': code.text.trim(),
        'career_id': career,
        'cycle_id': cycle,
        'passing_grade': parseNumber(grade.text)!,
      }, id: course?.id);
      await state.refreshReminders();
    }),
  );
}

class _RowPicker extends StatelessWidget {
  const _RowPicker(this.label, this.rows, this.value, this.changed);
  final String label;
  final List<RowData> rows;
  final int value;
  final ValueChanged<int> changed;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: DropdownButtonFormField<int>(
      isExpanded: true,
      initialValue: value,
      decoration: InputDecoration(labelText: label),
      items: rows
          .map(
            (row) => DropdownMenuItem(
              value: row.id,
              child: Text(row.string('name'), overflow: TextOverflow.ellipsis),
            ),
          )
          .toList(),
      onChanged: (newValue) {
        if (newValue != null) changed(newValue);
      },
    ),
  );
}

class CourseScreen extends StatefulWidget {
  const CourseScreen(this.state, this.courseId, {super.key});
  final AppState state;
  final int courseId;

  @override
  State<CourseScreen> createState() => _CourseScreenState();
}

class _CourseScreenState extends State<CourseScreen> {
  ScoreScale scale = ScoreScale.percentage;
  AppState get state => widget.state;

  Future<void> _editRubric(
    BuildContext context,
    RowData course, [
    RowData? rubric,
  ]) async {
    final name = TextEditingController(text: rubric?['name'] as String?);
    final weight = TextEditingController(
      text: rubric == null ? '' : numeric(rubric.number('weight')),
    );
    final count = TextEditingController(
      text: rubric?['expected_count']?.toString(),
    );
    var fixed = rubric?['expected_count'] != null;
    await editForm(
      context,
      title: rubric == null ? tr("New category") : tr("Edit category"),
      controllers: [name, weight, count],
      fields: (update) => [
        FormFieldText(name, tr("Category name"), required: true),
        FormFieldText(
          weight,
          tr("Weight (%)"),
          keyboard: decimalKeyboard,
          validator: (value) => numberRange(value, min: .01),
        ),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: Text(fixed ? tr("Fixed count") : tr("To be determined")),
          value: fixed,
          onChanged: (value) => update(() => fixed = value),
        ),
        if (fixed)
          FormFieldText(
            count,
            tr("Evaluation count"),
            keyboard: TextInputType.number,
            validator: (value) => (int.tryParse(value) ?? 0) > 0
                ? null
                : tr("Enter a whole number greater than zero."),
          ),
      ],
      save: () => state.save(
        () => state.store.write('rubrics', {
          'name': name.text.trim(),
          'course_id': course.id,
          'weight': (parseNumber(weight.text)! * 100).round() / 100,
          'expected_count': fixed ? int.parse(count.text.trim()) : null,
        }, id: rubric?.id),
      ),
    );
  }

  Future<void> _editEvaluation(
    BuildContext context,
    RowData rubric, [
    RowData? evaluation,
  ]) async {
    final name = TextEditingController(text: evaluation?['name'] as String?);
    final total = TextEditingController(
      text: evaluation == null
          ? '100'
          : numeric(evaluation.number('total_points')),
    );
    var inputScale = scale;
    final initial = evaluation?['earned_points'] as num?;
    final score = TextEditingController(
      text: initial == null
          ? ''
          : numeric(
              inputScale.fromPoints(
                initial.toDouble(),
                evaluation!.number('total_points'),
              ),
            ),
    );
    final notes = TextEditingController(text: evaluation?['notes'] as String?);
    var date = evaluation?.date('date') ?? DateTime.now();
    var reminder = evaluation?['reminder'] == 1;
    final savedMinute = evaluation?['reminder_minute'] as int? ?? 480;
    var reminderTime = TimeOfDay(
      hour: savedMinute ~/ 60,
      minute: savedMinute % 60,
    );
    bool scoreChanged = false;
    await editForm(
      context,
      title: evaluation == null ? tr("New evaluation") : tr("Edit evaluation"),
      controllers: [name, total, score, notes],
      fields: (update) => [
        FormFieldText(name, tr("Evaluation name"), required: true),
        DateControl(tr("Date"), date, (value) => update(() => date = value)),
        FormFieldText(
          total,
          tr("Total points"),
          keyboard: decimalKeyboard,
          validator: (value) => numberRange(value, min: .01, max: 1000000),
          onChanged: (_) => scoreChanged = true,
        ),
        Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: DropdownButtonFormField<ScoreScale>(
            initialValue: inputScale,
            isExpanded: true,
            decoration: InputDecoration(labelText: tr("Input scale")),
            items: [
              for (final entry in scaleLabels.entries)
                DropdownMenuItem(value: entry.key, child: Text(entry.value)),
            ],
            onChanged: (value) {
              if (value == null) return;
              final current = parseNumber(score.text);
              final points = parseNumber(total.text);
              if (current != null && points != null && points > 0) {
                final normalized = !scoreChanged && initial != null
                    ? initial.toDouble()
                    : inputScale.toPoints(current, points);
                score.text = numeric(value.fromPoints(normalized, points));
              }
              update(() => inputScale = value);
            },
          ),
        ),
        FormFieldText(
          score,
          tr("Result (optional)"),
          keyboard: decimalKeyboard,
          onChanged: (_) => scoreChanged = true,
          validator: (value) => numberRange(
            value,
            max: inputScale == ScoreScale.points
                ? parseNumber(total.text) ?? 100
                : 100,
            optional: true,
          ),
        ),
        FormFieldText(
          notes,
          tr("Notes and instructions (optional)"),
          minLines: 2,
          maxLines: 4,
        ),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: Text(tr("Evaluation reminder")),
          value: reminder,
          onChanged: (value) => update(() => reminder = value),
        ),
        if (reminder)
          Builder(
            builder: (fieldContext) => OutlinedButton.icon(
              icon: const Icon(Icons.schedule),
              label: Text(
                tr("Reminder time: {0}", [reminderTime.format(fieldContext)]),
              ),
              onPressed: () async {
                final selected = await showTimePicker(
                  context: fieldContext,
                  initialTime: reminderTime,
                  helpText: tr("Choose reminder time"),
                );
                if (selected != null && fieldContext.mounted) {
                  update(() => reminderTime = selected);
                }
              },
            ),
          ),
      ],
      save: () => state.save(() async {
        final rawTotal = parseNumber(total.text)!;
        final max = (rawTotal * 100).round() / 100;
        final raw = parseNumber(score.text);
        final earned = raw == null
            ? null
            : !scoreChanged && initial != null
            ? initial.toDouble()
            : inputScale.toPoints(raw, max);
        final reminderMinute = reminderTime.hour * 60 + reminderTime.minute;
        if (reminder &&
            earned == null &&
            localDateAtMinute(date, reminderMinute).isAfter(DateTime.now())) {
          if (!await state.reminders.requestPermission()) {
            reminder = false;
            state.show(
              tr(
                "Android blocked notifications. The evaluation will still be saved.",
              ),
            );
          } else if (!await state.reminders.requestExactAlarmPermission()) {
            state.show(
              tr(
                "Without exact alarm permission, the reminder may be delayed.",
              ),
            );
          }
        }
        await state.store.write('evaluations', {
          'name': name.text.trim(),
          'rubric_id': rubric.id,
          'date': dayKey(date),
          'total_points': max,
          'earned_points': earned,
          'reminder': reminder ? 1 : 0,
          'reminder_minute': reminderMinute,
          'notes': notes.text.trim(),
        }, id: evaluation?.id);
        await state.refreshReminders();
      }),
    );
  }

  Future<bool> _remove(
    BuildContext context,
    String table,
    RowData row,
    String label,
  ) async {
    if (!await confirm(
      context,
      tr("Delete {0}", [label]),
      tr("“{0}” and its associated data will be deleted.", [
        row.string('name'),
      ]),
      tr("Delete"),
    )) {
      return false;
    }
    return state.run(() async {
      await state.store.remove(table, row.id);
      await state.refreshReminders();
    });
  }

  String _result(RowData evaluation) {
    final earned = evaluation['earned_points'] as num?;
    if (earned == null) return tr("Awaiting grade");
    final total = evaluation.number('total_points');
    final result = numeric(scale.fromPoints(earned.toDouble(), total));
    return switch (scale) {
      ScoreScale.percentage => '$result %',
      ScoreScale.grade => '$result / 100',
      ScoreScale.points => tr("{0} / {1} pts", [result, numeric(total)]),
    };
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: state,
    builder: (context, _) {
      final course = state.item('courses', widget.courseId);
      if (course == null) {
        return Scaffold(appBar: AppBar(title: Text(tr("Course"))));
      }
      final archived = state.isArchived(course);
      final rubrics = state.rubrics(course.id);
      final weight = sumWeights(
        rubrics.map((rubric) => rubric.number('weight')),
      );
      final editable = !archived && !state.busy;
      return Scaffold(
        appBar: AppBar(
          title: Text(course.string('name')),
          actions: [
            if (!archived)
              PopupMenuButton<String>(
                tooltip: tr("Course options"),
                enabled: editable,
                onSelected: (action) async {
                  if (action == 'edit') {
                    await _editCourse(context, state, course);
                  } else if (await _remove(
                        context,
                        'courses',
                        course,
                        tr("course"),
                      ) &&
                      context.mounted) {
                    Navigator.pop(context);
                  }
                },
                itemBuilder: (_) => [
                  PopupMenuItem(value: 'edit', child: Text(tr("Edit course"))),
                  PopupMenuItem(
                    value: 'delete',
                    child: Text(tr("Delete course")),
                  ),
                ],
              ),
          ],
        ),
        body: ScreenList(
          children: [
            if (archived)
              EmptyMessage(
                Icons.archive_outlined,
                tr("Archived course · Read only"),
              ),
            _ProgressCard(state.progress(course)),
            Section(
              title: tr("Categories and evaluations"),
              children: [
                if (weight < 100)
                  Text(
                    tr("Assigned weight: {0}%. Unassigned: {1}%.", [
                      numeric(weight),
                      numeric(100 - weight),
                    ]),
                  ),
                const SizedBox(height: 10),
                DropdownButtonFormField<ScoreScale>(
                  initialValue: scale,
                  decoration: InputDecoration(
                    labelText: tr("Display results as"),
                  ),
                  items: [
                    for (final entry in scaleLabels.entries)
                      DropdownMenuItem(
                        value: entry.key,
                        child: Text(entry.value),
                      ),
                  ],
                  onChanged: (value) {
                    if (value != null) setState(() => scale = value);
                  },
                ),
                if (!archived) ...[
                  const SizedBox(height: 10),
                  OutlinedButton.icon(
                    onPressed: editable
                        ? () => _editRubric(context, course)
                        : null,
                    icon: const Icon(Icons.add),
                    label: Text(tr("Add category")),
                  ),
                ],
              ],
            ),
            for (final rubric in rubrics)
              Section(
                title: rubric.string('name'),
                subtitle:
                    '${numeric(rubric.number('weight'))} % · '
                    '${rubric['expected_count'] ?? tr("To be set")}',
                children: [
                  for (final evaluation in state.evaluations(rubric.id))
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      title: Text(evaluation.string('name')),
                      subtitle: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '${readableDate(evaluation.date('date'))} · ${_result(evaluation)}',
                          ),
                          if (evaluation.integer('reminder') == 1)
                            Text(
                              tr("Reminder time: {0}", [
                                TimeOfDay(
                                  hour:
                                      evaluation.integer('reminder_minute') ~/
                                      60,
                                  minute:
                                      evaluation.integer('reminder_minute') %
                                      60,
                                ).format(context),
                              ]),
                            ),
                          if (evaluation.string('notes').trim().isNotEmpty) ...[
                            const SizedBox(height: 8),
                            Text(
                              tr("Notes and instructions"),
                              style: Theme.of(context).textTheme.titleSmall,
                            ),
                            Text(evaluation.string('notes')),
                          ],
                        ],
                      ),
                      trailing: archived
                          ? null
                          : PopupMenuButton<String>(
                              tooltip: tr("Evaluation options"),
                              enabled: editable,
                              onSelected: (action) => action == 'edit'
                                  ? _editEvaluation(context, rubric, evaluation)
                                  : _remove(
                                      context,
                                      'evaluations',
                                      evaluation,
                                      tr("evaluation"),
                                    ),
                              itemBuilder: (_) => [
                                PopupMenuItem(
                                  value: 'edit',
                                  child: Text(tr("Edit evaluation")),
                                ),
                                PopupMenuItem(
                                  value: 'delete',
                                  child: Text(tr("Delete evaluation")),
                                ),
                              ],
                            ),
                    ),
                  if (!archived)
                    Wrap(
                      spacing: 8,
                      children: [
                        OutlinedButton(
                          onPressed: editable
                              ? () => _editEvaluation(context, rubric)
                              : null,
                          child: Text(tr("Add evaluation")),
                        ),
                        TextButton(
                          onPressed: editable
                              ? () => _editRubric(context, course, rubric)
                              : null,
                          child: Text(tr("Edit category")),
                        ),
                        TextButton(
                          onPressed: editable
                              ? () => _remove(
                                  context,
                                  'rubrics',
                                  rubric,
                                  tr("category"),
                                )
                              : null,
                          child: Text(tr("Delete category")),
                        ),
                      ],
                    ),
                ],
              ),
          ],
        ),
      );
    },
  );
}

class _ProgressCard extends StatelessWidget {
  const _ProgressCard(this.progress);
  final GradeProgress progress;

  @override
  Widget build(BuildContext context) {
    final parts = [
      (progress.earned, deepTeal, tr("Earned")),
      (progress.lost, teal, tr("Lost")),
      (progress.pending, subtleBorder, tr("Pending")),
    ];
    final requiredAverage = progress.requiredAverage;
    return Section(
      title: tr("Course progress"),
      children: [
        SizedBox(
          height: 132,
          child: Stack(
            alignment: Alignment.center,
            children: [
              ExcludeSemantics(
                child: PieChart(
                  PieChartData(
                    startDegreeOffset: -90,
                    centerSpaceRadius: 45,
                    sectionsSpace: 2,
                    sections: [
                      for (final (value, color, _) in parts)
                        if (value > 0)
                          PieChartSectionData(
                            value: value,
                            color: color,
                            radius: 13,
                            showTitle: false,
                          ),
                    ],
                  ),
                ),
              ),
              Text(
                '${numeric(progress.earned)}\n/ 100',
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.titleLarge,
              ),
            ],
          ),
        ),
        Wrap(
          spacing: 12,
          runSpacing: 4,
          children: [
            for (final (value, color, label) in parts)
              Chip(
                avatar: CircleAvatar(backgroundColor: color),
                label: Text('$label ${numeric(value)} %'),
              ),
          ],
        ),
        const SizedBox(height: 10),
        Text(tr("Accumulated grade: {0} / 100", [numeric(progress.earned)])),
        Text(tr("Graded weight: {0}%", [numeric(progress.evaluated)])),
        Text(tr("Points needed to pass: {0}", [numeric(progress.needed)])),
        Text(
          tr("Minimum average on remaining work: {0}", [
            requiredAverage == null
                ? tr("No remaining weight")
                : '${numeric(requiredAverage)} / 100',
          ]),
        ),
        if (requiredAverage != null && requiredAverage > 100 + 1e-9)
          Text(tr("Passing requires more than 100 on the remaining work.")),
      ],
    );
  }
}
