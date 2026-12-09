import 'package:flutter/material.dart';

import '../../core/formatting.dart';
import '../../core/localization.dart';
import '../../data/app_state.dart';
import '../../data/local_store.dart';
import '../common.dart';
import '../reports.dart';
import 'courses.dart';

void openArchivedCycle(BuildContext context, AppState state, RowData cycle) {
  Navigator.push<void>(
    context,
    MaterialPageRoute(builder: (_) => _ArchivedCycle(state, cycle)),
  );
}

class _ArchivedCycle extends StatelessWidget {
  const _ArchivedCycle(this.state, this.cycle);
  final AppState state;
  final RowData cycle;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: state,
    builder: (context, _) => Scaffold(
      appBar: AppBar(title: Text(cycle.string('name'))),
      body: ScreenList(
        children: [
          Section(
            title: tr('Archived term'),
            subtitle:
                '${readableDate(cycle.date('start_date'))} – ${readableDate(cycle.date('end_date'))}',
            children: [
              Text(tr('Read only')),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final (save, icon, label) in [
                    (false, Icons.share_outlined, 'Share term report'),
                    (true, Icons.download, 'Save term report'),
                  ])
                    OutlinedButton.icon(
                      onPressed: state.busy
                          ? null
                          : () => state.run(
                              () =>
                                  Reports.shareCycle(state, cycle, save: save),
                            ),
                      icon: Icon(icon),
                      label: Text(tr(label)),
                    ),
                ],
              ),
            ],
          ),
          Section(
            title: tr('Courses'),
            children: [
              for (final course
                  in state
                      .rows('courses')
                      .where(
                        (course) => course.integer('cycle_id') == cycle.id,
                      ))
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(course.string('name')),
                  subtitle: Text(
                    tr('Accumulated grade: {0} / 100', [
                      numeric(state.progress(course).earned),
                    ]),
                  ),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => openCourse(context, state, course.id),
                ),
            ],
          ),
        ],
      ),
    ),
  );
}
