import '../../core/localization.dart';
import 'package:flutter/material.dart';

import '../../core/formatting.dart';
import '../../data/app_state.dart';
import '../../data/local_store.dart';
import '../common.dart';
import 'courses.dart';
import 'archived_cycle.dart';
import 'important_documents.dart';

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
      title: career == null ? tr("New degree") : tr("Edit degree"),
      controllers: [name, institution, notes, plan],
      fields: (_) => [
        FormFieldText(name, tr("Degree name"), required: true),
        FormFieldText(institution, tr("Institution or campus")),
        FormFieldText(notes, tr("Notes"), maxLines: 3),
        FormFieldText(
          plan,
          tr("Study plan link"),
          keyboard: TextInputType.url,
          validator: (value) => value.isEmpty || isWebUrl(value)
              ? null
              : tr("Use a valid http or https web address."),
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
      title: cycle == null ? tr("New academic term") : tr("Edit academic term"),
      controllers: [name],
      fields: (update) => [
        FormFieldText(name, tr("Term name"), required: true),
        DateControl(
          tr('Start date'),
          start,
          (value) => update(() => start = value),
        ),
        DateControl(tr('End date'), end, (value) => update(() => end = value)),
      ],
      save: () {
        if (dayKey(end).compareTo(dayKey(start)) < 0) {
          throw FormatException(
            tr("The end date must be on or after the start date."),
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
      state.show(tr("This item still has linked courses."));
      return;
    }
    if (await confirm(
      context,
      tr("Delete {0}", [label]),
      tr("“{0}” will be deleted.", [row.string('name')]),
      tr("Delete"),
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
          title: tr("Degrees and study plans"),
          children: [
            FilledButton.icon(
              onPressed: state.busy ? null : () => _career(context),
              icon: const Icon(Icons.add),
              label: Text(tr("New degree")),
            ),
            if (careers.isEmpty)
              EmptyMessage(
                Icons.school_outlined,
                tr("Add the degree associated with your courses."),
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
                      label: Text(tr("Open study plan")),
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
                        state.isArchived(course)
                            ? tr("Archived")
                            : tr("Active"),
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
                        child: Text(tr("Edit degree")),
                      ),
                      TextButton(
                        onPressed: state.busy
                            ? null
                            : () => _remove(
                                context,
                                'careers',
                                career,
                                tr("degree"),
                              ),
                        child: Text(tr("Delete degree")),
                      ),
                    ],
                  ),
                ],
              ),
          ],
        ),
        Section(
          title: tr("Academic terms"),
          children: [
            FilledButton.icon(
              onPressed: state.busy ? null : () => _cycle(context),
              icon: const Icon(Icons.add),
              label: Text(tr("New academic term")),
            ),
            if (cycles.isEmpty)
              EmptyMessage(
                Icons.date_range_outlined,
                tr("Set the start and end of your academic term."),
              ),
            for (final cycle in cycles)
              ListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(cycle.string('name')),
                subtitle: Text(
                  '${readableDate(cycle.date('start_date'))} – ${readableDate(cycle.date('end_date'))}'
                  '${cycle.integer('archived') == 1 ? '\n${tr('Archived')}' : ''}',
                ),
                onTap: cycle.integer('archived') == 1
                    ? () => openArchivedCycle(context, state, cycle)
                    : null,
                trailing: cycle.integer('archived') == 1
                    ? const Icon(Icons.archive_outlined)
                    : PopupMenuButton<String>(
                        enabled: !state.busy,
                        tooltip: tr("Term options"),
                        onSelected: (action) {
                          if (action == 'edit') {
                            _cycle(context, cycle);
                          } else {
                            _remove(
                              context,
                              'academic_cycles',
                              cycle,
                              tr("term"),
                            );
                          }
                        },
                        itemBuilder: (_) => [
                          PopupMenuItem(value: 'edit', child: Text(tr("Edit"))),
                          PopupMenuItem(
                            value: 'delete',
                            child: Text(tr("Delete")),
                          ),
                        ],
                      ),
              ),
          ],
        ),
        ImportantDocuments(state),
      ],
    );
  }
}
