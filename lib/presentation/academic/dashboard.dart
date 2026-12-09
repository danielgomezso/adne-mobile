import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../core/brand.dart';
import '../../core/formatting.dart';
import '../../data/app_state.dart';
import '../../data/local_store.dart';
import '../common.dart';
import '../reports.dart';
import 'courses.dart';

class DashboardScreen extends StatefulWidget {
  const DashboardScreen(this.state, {super.key, required this.onStudies});
  final AppState state;
  final VoidCallback onStudies;

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  DateTime selected = DateUtils.dateOnly(DateTime.now());
  DateTime month = DateUtils.dateOnly(DateTime.now());
  int? cycleId;
  AppState get state => widget.state;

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
    final courseByRubric = {
      for (final course in state.activeCourses)
        if (cycle == null || course.integer('cycle_id') == cycle.id)
          for (final rubric in state.rubrics(course.id)) rubric.id: course,
    };
    final byDate = <String, List<RowData>>{};
    for (final evaluation in state.rows('evaluations')) {
      if (!courseByRubric.containsKey(evaluation.integer('rubric_id'))) {
        continue;
      }
      byDate.putIfAbsent(evaluation.string('date'), () => []).add(evaluation);
    }
    final selectedEvaluations = byDate[dayKey(selected)] ?? const [];
    final start = cycle?.date('start_date');
    final end = cycle?.date('end_date');
    return ScreenList(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(4, 8, 4, 18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Hola, ${state.profile!.string('full_name')}',
                style: Theme.of(context).textTheme.headlineSmall,
              ),
              const SizedBox(height: 4),
              Text(state.motivation(today)),
            ],
          ),
        ),
        if (cycle != null && end != null && !today.isBefore(end))
          Section(
            title: 'Cierre de ciclo',
            subtitle: cycle.string('name'),
            children: [
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  FilledButton.icon(
                    onPressed: state.busy
                        ? null
                        : () => state.run(
                            () => Reports.shareCycle(state, cycle),
                            changed: false,
                          ),
                    icon: const Icon(Icons.picture_as_pdf_outlined),
                    label: const Text('Compartir reporte semestral'),
                  ),
                  OutlinedButton.icon(
                    onPressed: state.busy
                        ? null
                        : () async {
                            if (await confirm(
                              context,
                              'Archivar ciclo',
                              'Los cursos quedarán disponibles en el historial de solo lectura.',
                              'Archivar',
                            )) {
                              await state.run(() async {
                                await state.store.write('academic_cycles', {
                                  'archived': 1,
                                }, id: cycle.id);
                                await state.refreshReminders();
                              });
                            }
                          },
                    icon: const Icon(Icons.archive_outlined),
                    label: const Text('Archivar ciclo'),
                  ),
                ],
              ),
            ],
          ),
        Section(
          title: 'Calendario académico',
          children: [
            if (cycle == null)
              TextButton(
                onPressed: widget.onStudies,
                child: const Text('Configurar ciclo lectivo'),
              ),
            if (cycle != null)
              DropdownButtonFormField<int>(
                key: ValueKey(cycle.id),
                initialValue: cycle.id,
                isExpanded: true,
                decoration: const InputDecoration(labelText: 'Ciclo lectivo'),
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
                  tooltip: 'Mes anterior',
                  onPressed: () => setState(
                    () => month = DateTime(month.year, month.month - 1),
                  ),
                  icon: const Icon(Icons.chevron_left),
                ),
                Expanded(
                  child: Text(
                    DateFormat.yMMMM('es_CR').format(month),
                    textAlign: TextAlign.center,
                  ),
                ),
                IconButton(
                  tooltip: 'Mes siguiente',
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
              eventDays: byDate.keys.toSet(),
              select: (date) => setState(() => selected = date),
            ),
            const SizedBox(height: 12),
            const Text('• Evaluación   ·   Borde: inicio o fin del ciclo'),
          ],
        ),
        Section(
          title: readableDate(selected),
          children: [
            if (selectedEvaluations.isEmpty)
              const EmptyMessage(
                Icons.event_available_outlined,
                'Sin evaluaciones programadas.',
              ),
            for (final evaluation in selectedEvaluations)
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: Icon(
                  evaluation.integer('reminder') == 1
                      ? Icons.notifications_active_outlined
                      : Icons.event_note,
                ),
                title: Text(evaluation.string('name')),
                subtitle: Text(
                  courseByRubric[evaluation.integer('rubric_id')]!.string(
                    'name',
                  ),
                ),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => openCourse(
                  context,
                  state,
                  courseByRubric[evaluation.integer('rubric_id')]!.id,
                ),
              ),
          ],
        ),
      ],
    );
  }
}

class _Calendar extends StatelessWidget {
  const _Calendar({
    required this.month,
    required this.today,
    required this.selected,
    required this.start,
    required this.end,
    required this.eventDays,
    required this.select,
  });
  final DateTime month;
  final DateTime today;
  final DateTime selected;
  final DateTime? start;
  final DateTime? end;
  final Set<String> eventDays;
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
            for (final label in ['L', 'M', 'M', 'J', 'V', 'S', 'D'])
              Expanded(
                child: Center(
                  child: Text(
                    label,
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
    final hasEvent = eventDays.contains(dayKey(date));
    final foreground = isSelected ? Colors.white : deepTeal;
    return Semantics(
      button: true,
      selected: isSelected,
      label: [
        readableDate(date),
        if (isToday) 'Hoy',
        if (isStart) 'Inicio de ciclo',
        if (isEnd) 'Fin de ciclo',
        if (hasEvent) 'Evaluaciones programadas',
      ].join(', '),
      child: ExcludeSemantics(
        child: Padding(
          padding: const EdgeInsets.all(2),
          child: Material(
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(8),
              side: BorderSide(
                color: isStart || isEnd || isToday
                    ? deepTeal
                    : Colors.transparent,
              ),
            ),
            color: isSelected
                ? deepTeal
                : hasEvent
                ? subtleBorder
                : Colors.white,
            child: InkWell(
              onTap: () => select(date),
              borderRadius: BorderRadius.circular(8),
              child: SizedBox(
                height: 40,
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text('$day', style: TextStyle(color: foreground)),
                    if (hasEvent)
                      Icon(
                        Icons.circle,
                        size: 5,
                        color: isSelected ? cyan : deepTeal,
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
