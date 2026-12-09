import '../../core/localization.dart';
import 'dart:ui' as ui;

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:share_plus/share_plus.dart';

import '../../core/brand.dart';
import '../../core/formatting.dart';
import '../../data/app_state.dart';
import '../../data/local_store.dart';
import '../common.dart';
import '../reports.dart';

String get _formatNote => tr(
  "This class block schedule format is recommended for the University of Costa Rica (UCR).",
);
const _firstHour = 7;
const _lastHour = 21;
const _rowHeight = 72.0;
const _dayWidth = 142.0;
const _timeWidth = 72.0;

class ScheduleScreen extends StatelessWidget {
  const ScheduleScreen(this.state, {super.key});
  final AppState state;

  String get _careers {
    final blocks = state.rows('schedule_blocks');
    final ids = blocks.map((row) => row['course_id']).toSet();
    final relevant = state
        .rows('courses')
        .where((course) => ids.contains(course.id))
        .map(
          (course) => state
              .item('careers', course.integer('career_id'))!
              .string('name'),
        )
        .toSet();
    if (relevant.isEmpty) {
      final careers = state.rows('careers');
      if (careers.length == 1) return careers.single.string('name');
    }
    return relevant.join(' · ');
  }

  Future<void> _edit(BuildContext context, [RowData? block]) async {
    final groupKey =
        block?['group_key'] as String? ??
        DateTime.now().microsecondsSinceEpoch.toString();
    final name = TextEditingController(text: block?['name'] as String?);
    final code = TextEditingController(text: block?['code'] as String?);
    final room = TextEditingController(text: block?['room'] as String?);
    final days = block == null
        ? <int>{1}
        : state
              .rows('schedule_blocks')
              .where((row) => row.string('group_key') == groupKey)
              .map((row) => row.integer('weekday'))
              .toSet();
    final active = state.activeCourses;
    var courseId = block?['course_id'] as int?;
    if (!active.any((course) => course.id == courseId)) courseId = null;
    var start = block?['start_minute'] as int? ?? 420;
    var end = block?['end_minute'] as int? ?? 470;
    var color = HSVColor.fromColor(
      Color(block?['color'] as int? ?? teal.toARGB32()),
    );
    await editForm(
      context,
      title: block == null ? tr("New block") : tr("Edit block"),
      controllers: [name, code, room],
      fields: (update) => [
        Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: DropdownButtonFormField<int>(
            isExpanded: true,
            initialValue: courseId ?? 0,
            decoration: InputDecoration(labelText: tr("Linked course")),
            items: [
              DropdownMenuItem(value: 0, child: Text(tr("Custom name"))),
              for (final course in active)
                DropdownMenuItem(
                  value: course.id,
                  child: Text(
                    course.string('name'),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
            ],
            onChanged: (value) => update(() {
              courseId = value == 0 ? null : value;
              if (courseId != null) {
                final course = state.item('courses', courseId!)!;
                name.text = course.string('name');
                code.text = course.string('code');
              }
            }),
          ),
        ),
        FormFieldText(name, tr("Course name"), required: true),
        FormFieldText(code, tr("Code (optional)")),
        FormFieldText(room, tr("Room (optional)")),
        Text(tr("Days of the week")),
        Wrap(
          spacing: 6,
          runSpacing: 2,
          children: [
            for (var day = 1; day <= 6; day++)
              FilterChip(
                label: Text(weekdays[day - 1]),
                selected: days.contains(day),
                onSelected: (value) => update(() {
                  if (value) {
                    days.add(day);
                  } else {
                    days.remove(day);
                  }
                }),
              ),
          ],
        ),
        const SizedBox(height: 12),
        _TimePicker(tr("Start time"), start, false, (value) => start = value),
        _TimePicker(tr("End time"), end, true, (value) => end = value),
        DecoratedBox(
          decoration: BoxDecoration(
            color: color.toColor(),
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: subtleBorder),
          ),
          child: Padding(
            padding: const EdgeInsets.all(8),
            child: Text(
              tr("Block color"),
              style: TextStyle(color: _contrast(color.toColor())),
            ),
          ),
        ),
        _ColorSlider(
          tr("Hue"),
          color.hue,
          360,
          (value) => update(() => color = color.withHue(value)),
        ),
        _ColorSlider(
          tr("Saturation"),
          color.saturation,
          1,
          (value) => update(() => color = color.withSaturation(value)),
        ),
        _ColorSlider(
          tr("Brightness"),
          color.value,
          1,
          (value) => update(() => color = color.withValue(value)),
        ),
      ],
      save: () {
        if (days.isEmpty) {
          throw FormatException(tr("Select at least one day."));
        }
        if (end <= start) {
          throw FormatException(
            tr("The end time must be after the start time."),
          );
        }
        return state.save(
          () => state.store.writeSchedule(groupKey, days, {
            'course_id': courseId,
            'name': name.text.trim(),
            'code': code.text.trim(),
            'room': room.text.trim(),
            'start_minute': start,
            'end_minute': end,
            'color': color.toColor().toARGB32(),
          }),
        );
      },
    );
  }

  Future<void> _options(BuildContext context, RowData block) async {
    final details = _blockDetails(block);
    final options = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      builder: (context) => SafeArea(
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ListTile(
                title: Text(block.string('name')),
                subtitle: Text(
                  [
                    '${minuteLabel(block.integer('start_minute'))} – ${minuteLabel(block.integer('end_minute'))}',
                    ...details,
                  ].join('\n'),
                ),
              ),
              ListTile(
                leading: const Icon(Icons.edit_outlined),
                title: Text(tr("Edit block")),
                onTap: () => Navigator.pop(context, 'edit'),
              ),
              ListTile(
                leading: const Icon(Icons.delete_outline),
                title: Text(tr("Delete block")),
                onTap: () => Navigator.pop(context, 'delete'),
              ),
            ],
          ),
        ),
      ),
    );
    if (!context.mounted) return;
    if (options == 'edit') {
      await _edit(context, block);
      return;
    }
    if (options == 'delete' &&
        await confirm(
          context,
          tr("Delete block"),
          tr("This block will be removed from all selected days."),
          tr("Delete"),
        )) {
      await state.run(
        () => state.store.deleteSchedule(block.string('group_key')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final profile = state.profile!;
    final blocks = state.rows('schedule_blocks');
    final careers = _careers;
    final header = _ScheduleHeader(profile, careers);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
          child: Wrap(
            spacing: 8,
            runSpacing: 4,
            children: [
              FilledButton.icon(
                onPressed: state.busy ? null : () => _edit(context),
                icon: const Icon(Icons.add),
                label: Text(tr("Add block")),
              ),
              OutlinedButton(
                onPressed: state.busy
                    ? null
                    : () => Navigator.push<void>(
                        context,
                        MaterialPageRoute(
                          builder: (_) =>
                              _ScheduleExport(profile, careers, blocks),
                        ),
                      ),
                child: Text(tr("Share / Save PNG")),
              ),
              OutlinedButton(
                onPressed: state.busy
                    ? null
                    : () => state.run(
                        () => Reports.shareSchedule(profile, blocks, careers),
                      ),
                child: Text(tr("Export PDF")),
              ),
            ],
          ),
        ),
        Expanded(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                header,
                _ScheduleGrid(
                  blocks,
                  fixedTime: true,
                  onBlock: (block) => _options(context, block),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 10),
                  child: Text(_formatNote),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _TimePicker extends StatelessWidget {
  const _TimePicker(this.label, this.time, this.end, this.changed);
  final String label;
  final int time;
  final bool end;
  final ValueChanged<int> changed;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: DropdownButtonFormField<int>(
      initialValue: time,
      decoration: InputDecoration(labelText: label),
      items: [
        for (var hour = _firstHour; hour <= _lastHour; hour++)
          DropdownMenuItem(
            value: hour * 60 + (end ? 50 : 0),
            child: Text(minuteLabel(hour * 60 + (end ? 50 : 0))),
          ),
      ],
      onChanged: (value) {
        if (value != null) changed(value);
      },
    ),
  );
}

class _ColorSlider extends StatelessWidget {
  const _ColorSlider(this.label, this.value, this.max, this.changed);
  final String label;
  final double value;
  final double max;
  final ValueChanged<double> changed;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      SizedBox(width: 92, child: Text(label)),
      Expanded(
        child: Semantics(
          label: label,
          child: Slider(value: value, max: max, onChanged: changed),
        ),
      ),
    ],
  );
}

Color _contrast(Color color) =>
    color.computeLuminance() > 0.179 ? Colors.black : Colors.white;

List<String> _blockDetails(RowData block) => [
  if (block.string('code').isNotEmpty) tr('Code: {0}', [block.string('code')]),
  if (block.string('room').isNotEmpty) tr('Room: {0}', [block.string('room')]),
];

class _ScheduleHeader extends StatelessWidget {
  const _ScheduleHeader(this.profile, this.careers);
  final RowData profile;
  final String careers;

  @override
  Widget build(BuildContext context) => ColoredBox(
    color: Colors.white,
    child: Padding(
      padding: const EdgeInsets.all(12),
      child: Row(
        children: [
          Image.asset(
            logotype,
            width: 102,
            height: 42,
            fit: BoxFit.contain,
            semanticLabel: 'ADNE',
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  profile.string('full_name'),
                  style: Theme.of(
                    context,
                  ).textTheme.titleMedium?.copyWith(color: deepTeal),
                ),
                if (profile.string('student_number').isNotEmpty)
                  Text(
                    tr("Student ID / National ID · {0}", [
                      profile.string('student_number'),
                    ]),
                    style: const TextStyle(color: deepTeal),
                  ),
                if (careers.isNotEmpty)
                  Text(careers, style: const TextStyle(color: deepTeal)),
              ],
            ),
          ),
        ],
      ),
    ),
  );
}

class _ScheduleGrid extends StatelessWidget {
  const _ScheduleGrid(this.blocks, {required this.fixedTime, this.onBlock});
  final List<RowData> blocks;
  final bool fixedTime;
  final ValueChanged<RowData>? onBlock;

  @override
  Widget build(BuildContext context) {
    final blocksBySlot = {
      for (final block in blocks)
        for (
          var hour = block.integer('start_minute') ~/ 60;
          hour <= block.integer('end_minute') ~/ 60;
          hour++
        )
          (block.integer('weekday'), hour): block,
    };
    final hours = Column(
      children: [
        _GridCell(_timeWidth, label: tr("Time"), heading: true),
        for (var hour = _firstHour; hour <= _lastHour; hour++)
          _GridCell(
            _timeWidth,
            label: '${minuteLabel(hour * 60)}\n${minuteLabel(hour * 60 + 50)}',
          ),
      ],
    );
    final days = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (var day = 1; day <= 6; day++)
          Column(
            children: [
              _GridCell(_dayWidth, label: weekdays[day - 1], heading: true),
              for (var hour = _firstHour; hour <= _lastHour; hour++)
                if (blocksBySlot[(day, hour)] case final block?)
                  _GridCell(
                    _dayWidth,
                    child: Padding(
                      padding: const EdgeInsets.all(2),
                      child: _BlockTile(
                        block,
                        onBlock == null ? null : () => onBlock!(block),
                      ),
                    ),
                  )
                else
                  const _GridCell(_dayWidth),
            ],
          ),
      ],
    );
    return Row(
      mainAxisSize: fixedTime ? MainAxisSize.max : MainAxisSize.min,
      children: [
        hours,
        if (fixedTime)
          Expanded(
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: days,
            ),
          )
        else
          days,
      ],
    );
  }
}

class _GridCell extends StatelessWidget {
  const _GridCell(this.width, {this.label, this.heading = false, this.child});
  final String? label;
  final double width;
  final bool heading;
  final Widget? child;

  @override
  Widget build(BuildContext context) => Container(
    width: width,
    height: _rowHeight * (MediaQuery.textScalerOf(context).scale(12) / 12),
    alignment: Alignment.center,
    decoration: BoxDecoration(
      color: heading ? deepTeal : Colors.white,
      border: const Border(
        bottom: BorderSide(color: subtleBorder),
        right: BorderSide(color: subtleBorder),
      ),
    ),
    child: child != null
        ? SizedBox.expand(child: child)
        : Text(
            label ?? '',
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.labelMedium?.copyWith(
              color: heading ? Colors.white : deepTeal,
            ),
          ),
  );
}

class _BlockTile extends StatelessWidget {
  const _BlockTile(this.block, this.onTap);
  final RowData block;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final color = Color(block.integer('color'));
    final name = block.string('name');
    final details = _blockDetails(block);
    final textTheme = Theme.of(context).textTheme;
    final foreground = _contrast(color);
    return Tooltip(
      message: [name, ...details].join('\n'),
      child: Material(
        color: color,
        borderRadius: BorderRadius.circular(8),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(8),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 6),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Flexible(
                  flex: 2,
                  child: Text(
                    name,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: textTheme.labelMedium?.copyWith(
                      color: foreground,
                      fontWeight: FontWeight.w600,
                      height: 1.12,
                    ),
                  ),
                ),
                for (final detail in details)
                  Flexible(
                    child: Text(
                      detail,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: textTheme.labelSmall?.copyWith(
                        color: foreground,
                        height: 1.12,
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _ScheduleExport extends StatefulWidget {
  const _ScheduleExport(this.profile, this.careers, this.blocks);
  final RowData profile;
  final String careers;
  final List<RowData> blocks;

  @override
  State<_ScheduleExport> createState() => _ScheduleExportState();
}

class _ScheduleExportState extends State<_ScheduleExport> {
  final boundary = GlobalKey();
  bool busy = false;

  Future<void> _export(bool share) async {
    setState(() => busy = true);
    try {
      await WidgetsBinding.instance.endOfFrame;
      final render =
          boundary.currentContext?.findRenderObject() as RenderRepaintBoundary?;
      final image = await render?.toImage(pixelRatio: 2);
      if (image == null) throw StateError('Schedule image is unavailable.');
      final data = await image.toByteData(format: ui.ImageByteFormat.png);
      image.dispose();
      final bytes = data!.buffer.asUint8List();
      const name = 'ADNE-schedule.png';
      if (share) {
        await SharePlus.instance.share(
          ShareParams(
            files: [XFile.fromData(bytes, mimeType: 'image/png', name: name)],
            fileNameOverrides: [name],
          ),
        );
      } else {
        await FilePicker.platform.saveFile(
          fileName: name,
          type: FileType.custom,
          allowedExtensions: ['png'],
          bytes: bytes,
        );
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(tr("Could not export the image."))),
        );
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(tr("Export schedule"))),
    body: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.all(12),
          child: Wrap(
            spacing: 12,
            children: [
              FilledButton(
                onPressed: busy ? null : () => _export(true),
                child: Text(tr("Share PNG")),
              ),
              OutlinedButton(
                onPressed: busy ? null : () => _export(false),
                child: Text(tr("Save PNG")),
              ),
            ],
          ),
        ),
        Expanded(
          child: SingleChildScrollView(
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: RepaintBoundary(
                key: boundary,
                child: ColoredBox(
                  color: Colors.white,
                  child: SizedBox(
                    width: _timeWidth + _dayWidth * 6 + 24,
                    child: Padding(
                      padding: const EdgeInsets.all(12),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          _ScheduleHeader(widget.profile, widget.careers),
                          _ScheduleGrid(widget.blocks, fixedTime: false),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    ),
  );
}
