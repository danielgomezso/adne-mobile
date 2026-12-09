import 'package:flutter/material.dart';

import '../../core/formatting.dart';
import '../../data/app_state.dart';
import '../../data/local_store.dart';
import '../common.dart';
import 'courses.dart';

class StudiesScreen extends StatelessWidget {
  const StudiesScreen(this.state, {super.key});
  final AppState state;

  Future<void> _career(BuildContext context, [RowData? career]) async {
    final name = TextEditingController(text: career?['name'] as String?);
    final institution = TextEditingController(
      text: career?['institution'] as String?,
    );
    final notes = TextEditingController(text: career?['notes'] as String?);
    final plan = TextEditingController(text: career?['plan_url'] as String?);
    await editForm(
      context,
      title: career == null ? 'Nueva carrera' : 'Editar carrera',
      controllers: [name, institution, notes, plan],
      fields: (_) => [
        FormFieldText(name, 'Nombre de la carrera', required: true),
        FormFieldText(institution, 'Institución o sede'),
        FormFieldText(notes, 'Notas', maxLines: 3),
        FormFieldText(
          plan,
          'Enlace al plan de estudios',
          keyboard: TextInputType.url,
          validator: (value) => value.isEmpty || isWebUrl(value)
              ? null
              : 'Usa una dirección web válida con http o https.',
        ),
      ],
      save: () => state.save(
        () => state.store.write('careers', {
          'name': name.text.trim(),
          'institution': institution.text.trim(),
          'notes': notes.text.trim(),
          'plan_url': plan.text.trim(),
        }, id: career?.id),
      ),
    );
  }

  Future<void> _cycle(BuildContext context, [RowData? cycle]) async {
    final name = TextEditingController(text: cycle?['name'] as String?);
    var start = cycle?.date('start_date') ?? DateTime.now();
    var end =
        cycle?.date('end_date') ??
        DateTime.now().add(const Duration(days: 120));
    await editForm(
      context,
      title: cycle == null ? 'Nuevo ciclo lectivo' : 'Editar ciclo lectivo',
      controllers: [name],
      fields: (update) => [
        FormFieldText(name, 'Nombre del ciclo', required: true),
        DateControl('Inicio', start, (value) => update(() => start = value)),
        DateControl('Fin', end, (value) => update(() => end = value)),
      ],
      save: () {
        if (dayKey(end).compareTo(dayKey(start)) < 0) {
          throw const FormatException(
            'La fecha final debe ser igual o posterior al inicio.',
          );
        }
        return state.save(
          () => state.store.write('academic_cycles', {
            'name': name.text.trim(),
            'start_date': dayKey(start),
            'end_date': dayKey(end),
          }, id: cycle?.id),
        );
      },
    );
  }

  Future<void> _remove(
    BuildContext context,
    String table,
    RowData row,
    String label,
  ) async {
    final foreignKey = table == 'careers' ? 'career_id' : 'cycle_id';
    if (state
        .rows('courses')
        .any((course) => course.integer(foreignKey) == row.id)) {
      state.show('Este elemento todavía tiene cursos vinculados.');
      return;
    }
    if (await confirm(
      context,
      'Eliminar $label',
      'Se eliminará «${row.string('name')}».',
      'Eliminar',
    )) {
      await state.run(() => state.store.remove(table, row.id));
    }
  }

  @override
  Widget build(BuildContext context) {
    final careers = state.rows('careers');
    final cycles = state.rows('academic_cycles');
    return ScreenList(
      children: [
        Section(
          title: 'Carreras y planes de estudios',
          children: [
            FilledButton.icon(
              onPressed: state.busy ? null : () => _career(context),
              icon: const Icon(Icons.add),
              label: const Text('Nueva carrera'),
            ),
            if (careers.isEmpty)
              const EmptyMessage(
                Icons.school_outlined,
                'Agrega la carrera a la que pertenecen tus cursos.',
              ),
            for (final career in careers)
              ExpansionTile(
                key: ValueKey('career-${career.id}'),
                tilePadding: EdgeInsets.zero,
                title: Text(career.string('name')),
                subtitle: career.string('institution').isEmpty
                    ? null
                    : Text(career.string('institution')),
                children: [
                  if (career.string('notes').isNotEmpty)
                    Text(career.string('notes')),
                  if (career.string('plan_url').isNotEmpty)
                    TextButton.icon(
                      onPressed: () =>
                          openLink(context, career.string('plan_url')),
                      icon: const Icon(Icons.open_in_new),
                      label: const Text('Abrir plan de estudios'),
                    ),
                  for (final course
                      in state
                          .rows('courses')
                          .where(
                            (row) => row.integer('career_id') == career.id,
                          ))
                    ListTile(
                      dense: true,
                      title: Text(course.string('name')),
                      subtitle: Text(
                        state.isArchived(course) ? 'Archivado' : 'Activo',
                      ),
                      trailing: const Icon(Icons.chevron_right),
                      onTap: () => openCourse(context, state, course.id),
                    ),
                  Wrap(
                    spacing: 8,
                    children: [
                      TextButton(
                        onPressed: state.busy
                            ? null
                            : () => _career(context, career),
                        child: const Text('Editar carrera'),
                      ),
                      TextButton(
                        onPressed: state.busy
                            ? null
                            : () => _remove(
                                context,
                                'careers',
                                career,
                                'carrera',
                              ),
                        child: const Text('Eliminar carrera'),
                      ),
                    ],
                  ),
                ],
              ),
          ],
        ),
        Section(
          title: 'Ciclos lectivos',
          children: [
            FilledButton.icon(
              onPressed: state.busy ? null : () => _cycle(context),
              icon: const Icon(Icons.add),
              label: const Text('Nuevo ciclo lectivo'),
            ),
            if (cycles.isEmpty)
              const EmptyMessage(
                Icons.date_range_outlined,
                'Define el inicio y el fin de tu ciclo lectivo.',
              ),
            for (final cycle in cycles)
              ListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(cycle.string('name')),
                subtitle: Text(
                  '${readableDate(cycle.date('start_date'))} – ${readableDate(cycle.date('end_date'))}'
                  '${cycle.integer('archived') == 1 ? '\nArchivado' : ''}',
                ),
                trailing: cycle.integer('archived') == 1
                    ? const Icon(Icons.archive_outlined)
                    : PopupMenuButton<String>(
                        enabled: !state.busy,
                        tooltip: 'Opciones del ciclo',
                        onSelected: (action) {
                          if (action == 'edit') {
                            _cycle(context, cycle);
                          } else {
                            _remove(context, 'academic_cycles', cycle, 'ciclo');
                          }
                        },
                        itemBuilder: (_) => const [
                          PopupMenuItem(value: 'edit', child: Text('Editar')),
                          PopupMenuItem(
                            value: 'delete',
                            child: Text('Eliminar'),
                          ),
                        ],
                      ),
              ),
          ],
        ),
      ],
    );
  }
}
