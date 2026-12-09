import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';

import '../../core/brand.dart';
import '../../core/formatting.dart';
import '../../data/app_state.dart';
import '../../data/local_store.dart';
import '../../domain/grading.dart';
import '../common.dart';

const scaleLabels = {
  ScoreScale.percentage: 'Porcentaje (%)',
  ScoreScale.grade: 'Nota base 100',
  ScoreScale.points: 'Puntos',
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
          title: 'Cursos activos',
          children: [
            FilledButton.icon(
              onPressed: canAdd && !state.busy
                  ? () => _editCourse(context, state)
                  : null,
              icon: const Icon(Icons.add),
              label: const Text('Nuevo curso'),
            ),
            if (!canAdd)
              const EmptyMessage(
                Icons.info_outline,
                'Crea una carrera y un ciclo activo desde Estudios para agregar cursos.',
              ),
            if (canAdd && courses.isEmpty)
              const EmptyMessage(
                Icons.menu_book_outlined,
                'Todavía no tienes cursos activos.',
              ),
            for (final course in courses) _CourseTile(state, course),
          ],
        ),
        Section(
          title: 'Historial',
          children: [
            if (archived.isEmpty)
              const EmptyMessage(
                Icons.history,
                'Los cursos archivados aparecerán aquí.',
              ),
            for (final course in archived) _CourseTile(state, course),
          ],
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
    title: course == null ? 'Nuevo curso' : 'Editar curso',
    controllers: [name, code, grade],
    fields: (_) => [
      FormFieldText(name, 'Nombre del curso', required: true),
      FormFieldText(code, 'Código (opcional)'),
      _RowPicker('Carrera', careers, career, (value) => career = value),
      _RowPicker('Ciclo lectivo', cycles, cycle, (value) => cycle = value),
      FormFieldText(
        grade,
        'Nota mínima de aprobación',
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
      title: rubric == null ? 'Nuevo rubro' : 'Editar rubro',
      controllers: [name, weight, count],
      fields: (update) => [
        FormFieldText(name, 'Nombre del rubro', required: true),
        FormFieldText(
          weight,
          'Peso (%)',
          keyboard: decimalKeyboard,
          validator: (value) => numberRange(value, min: .01),
        ),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: Text(fixed ? 'Cantidad fija' : 'Por definir / No se sabe'),
          value: fixed,
          onChanged: (value) => update(() => fixed = value),
        ),
        if (fixed)
          FormFieldText(
            count,
            'Cantidad de evaluaciones',
            keyboard: TextInputType.number,
            validator: (value) => (int.tryParse(value) ?? 0) > 0
                ? null
                : 'Ingresa un entero mayor que cero.',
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
    var date = evaluation?.date('date') ?? DateTime.now();
    var reminder = evaluation?['reminder'] == 1;
    bool scoreChanged = false;
    await editForm(
      context,
      title: evaluation == null ? 'Nueva evaluación' : 'Editar evaluación',
      controllers: [name, total, score],
      fields: (update) => [
        FormFieldText(name, 'Nombre de la evaluación', required: true),
        DateControl('Fecha', date, (value) => update(() => date = value)),
        FormFieldText(
          total,
          'Puntos totales',
          keyboard: decimalKeyboard,
          validator: (value) => numberRange(value, min: .01, max: 1000000),
          onChanged: (_) => scoreChanged = true,
        ),
        Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: DropdownButtonFormField<ScoreScale>(
            initialValue: inputScale,
            decoration: const InputDecoration(labelText: 'Escala de entrada'),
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
          'Resultado (opcional)',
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
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: const Text('Recordatorio a las 08:00'),
          value: reminder,
          onChanged: (value) => update(() => reminder = value),
        ),
      ],
      save: () => state.save(() async {
        if (reminder && !await state.reminders.requestPermission()) {
          reminder = false;
          state.show(
            'Android bloqueó las notificaciones. La evaluación se guardará.',
          );
        }
        final rawTotal = parseNumber(total.text)!;
        final max = (rawTotal * 100).round() / 100;
        final raw = parseNumber(score.text);
        final earned = raw == null
            ? null
            : !scoreChanged && initial != null
            ? initial.toDouble()
            : inputScale.toPoints(raw, max);
        await state.store.write('evaluations', {
          'name': name.text.trim(),
          'rubric_id': rubric.id,
          'date': dayKey(date),
          'total_points': max,
          'earned_points': earned,
          'reminder': reminder ? 1 : 0,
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
      'Eliminar $label',
      'Se eliminará «${row.string('name')}» y sus datos asociados.',
      'Eliminar',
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
    if (earned == null) return 'Pendiente de calificar';
    final total = evaluation.number('total_points');
    final result = numeric(scale.fromPoints(earned.toDouble(), total));
    return switch (scale) {
      ScoreScale.percentage => '$result %',
      ScoreScale.grade => '$result / 100',
      ScoreScale.points => '$result / ${numeric(total)} pts',
    };
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: state,
    builder: (context, _) {
      final course = state.item('courses', widget.courseId);
      if (course == null) {
        return Scaffold(appBar: AppBar(title: const Text('Curso')));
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
                tooltip: 'Opciones del curso',
                enabled: editable,
                onSelected: (action) async {
                  if (action == 'edit') {
                    await _editCourse(context, state, course);
                  } else if (await _remove(
                        context,
                        'courses',
                        course,
                        'curso',
                      ) &&
                      context.mounted) {
                    Navigator.pop(context);
                  }
                },
                itemBuilder: (_) => const [
                  PopupMenuItem(value: 'edit', child: Text('Editar curso')),
                  PopupMenuItem(value: 'delete', child: Text('Eliminar curso')),
                ],
              ),
          ],
        ),
        body: ScreenList(
          children: [
            if (archived)
              const EmptyMessage(
                Icons.archive_outlined,
                'Curso archivado · Solo lectura',
              ),
            _ProgressCard(state.progress(course)),
            Section(
              title: 'Rubros y evaluaciones',
              children: [
                if (weight < 100)
                  Text(
                    'Peso asignado: ${numeric(weight)} %. Faltan ${numeric(100 - weight)} % por asignar.',
                  ),
                const SizedBox(height: 10),
                DropdownButtonFormField<ScoreScale>(
                  initialValue: scale,
                  decoration: const InputDecoration(
                    labelText: 'Mostrar resultados en',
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
                    label: const Text('Agregar rubro'),
                  ),
                ],
              ],
            ),
            for (final rubric in rubrics)
              Section(
                title: rubric.string('name'),
                subtitle:
                    '${numeric(rubric.number('weight'))} % · '
                    '${rubric['expected_count'] ?? 'Por definir'}',
                children: [
                  for (final evaluation in state.evaluations(rubric.id))
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      title: Text(evaluation.string('name')),
                      subtitle: Text(
                        '${readableDate(evaluation.date('date'))} · ${_result(evaluation)}',
                      ),
                      trailing: archived
                          ? null
                          : PopupMenuButton<String>(
                              tooltip: 'Opciones de la evaluación',
                              enabled: editable,
                              onSelected: (action) => action == 'edit'
                                  ? _editEvaluation(context, rubric, evaluation)
                                  : _remove(
                                      context,
                                      'evaluations',
                                      evaluation,
                                      'evaluación',
                                    ),
                              itemBuilder: (_) => const [
                                PopupMenuItem(
                                  value: 'edit',
                                  child: Text('Editar evaluación'),
                                ),
                                PopupMenuItem(
                                  value: 'delete',
                                  child: Text('Eliminar evaluación'),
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
                          child: const Text('Agregar evaluación'),
                        ),
                        TextButton(
                          onPressed: editable
                              ? () => _editRubric(context, course, rubric)
                              : null,
                          child: const Text('Editar rubro'),
                        ),
                        TextButton(
                          onPressed: editable
                              ? () =>
                                    _remove(context, 'rubrics', rubric, 'rubro')
                              : null,
                          child: const Text('Eliminar rubro'),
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
      (progress.earned, deepTeal, 'Ganado'),
      (progress.lost, teal, 'Perdido'),
      (progress.pending, subtleBorder, 'Pendiente'),
    ];
    final requiredAverage = progress.requiredAverage;
    return Section(
      title: 'Progreso del curso',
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
        Text('Nota acumulada: ${numeric(progress.earned)} / 100'),
        Text('Peso evaluado: ${numeric(progress.evaluated)} %'),
        Text('Puntos para aprobar: ${numeric(progress.needed)}'),
        Text(
          'Promedio mínimo restante: ${requiredAverage == null ? 'Sin peso restante' : '${numeric(requiredAverage)} / 100'}',
        ),
        if (requiredAverage != null && requiredAverage > 100 + 1e-9)
          const Text('La aprobación requiere más de 100 en el peso restante.'),
      ],
    );
  }
}
