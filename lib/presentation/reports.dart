import '../core/localization.dart';
import 'package:flutter/services.dart';
import 'package:file_picker/file_picker.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';

import '../core/brand.dart';
import '../core/formatting.dart';
import '../data/app_state.dart';
import '../data/local_store.dart';

class Reports {
  static const _teal = PdfColor.fromInt(0xFF033E44);
  static const _border = PdfColor.fromInt(0xFFE1F3F5);

  static Future<pw.Document> _document(String title) async {
    final regular = pw.Font.ttf(
      await rootBundle.load('assets/fonts/Rubik-Regular.ttf'),
    );
    final bold = pw.Font.ttf(
      await rootBundle.load('assets/fonts/Rubik-Bold.ttf'),
    );
    return pw.Document(
      title: title,
      author: 'ADNE',
      theme: pw.ThemeData.withFont(
        base: regular,
        bold: bold,
        fontFallback: [
          pw.Font.ttf(await rootBundle.load('assets/fonts/NotoSansSC.ttf')),
        ],
      ),
    );
  }

  static Future<pw.Widget> _header(String? title, List<String> lines) async {
    final logo = pw.MemoryImage(
      (await rootBundle.load(logotype)).buffer.asUint8List(),
    );
    return pw.Padding(
      padding: const pw.EdgeInsets.only(bottom: 16),
      child: pw.Row(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          pw.Image(logo, width: 100, height: 45),
          pw.SizedBox(width: 18),
          pw.Expanded(
            child: pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                if (title != null)
                  pw.Text(
                    title,
                    style: pw.TextStyle(
                      color: _teal,
                      fontWeight: pw.FontWeight.bold,
                      fontSize: 20,
                    ),
                  ),
                for (final line in lines) pw.Text(line),
              ],
            ),
          ),
        ],
      ),
    );
  }

  static List<String> studentLines(RowData profile) => [
    profile.string('full_name'),
    if (profile.string('student_number').isNotEmpty)
      tr("Student ID / National ID: {0}", [profile.string('student_number')]),
  ];

  static Future<void> shareCycle(
    AppState state,
    RowData cycle, {
    bool save = false,
  }) async {
    final doc = await _document(tr("Term report"));
    final header = await _header(tr("Term report"), [
      ...studentLines(state.profile!),
      cycle.string('name'),
      tr("{0} to {1}", [
        readableDate(cycle.date('start_date')),
        readableDate(cycle.date('end_date')),
      ]),
    ]);
    final courses = state
        .rows('courses')
        .where((course) => course.integer('cycle_id') == cycle.id);
    doc.addPage(
      pw.MultiPage(
        pageTheme: const pw.PageTheme(
          pageFormat: PdfPageFormat.a4,
          margin: pw.EdgeInsets.all(36),
        ),
        header: (_) => header,
        footer: (context) => pw.Align(
          alignment: pw.Alignment.centerRight,
          child: pw.Text('ADNE · ${context.pageNumber}'),
        ),
        build: (_) => [
          if (courses.isEmpty)
            pw.Text(tr("This term has no registered courses.")),
          for (final course in courses) ...[
            pw.Text(
              course.string('name'),
              style: pw.TextStyle(
                fontWeight: pw.FontWeight.bold,
                color: _teal,
                fontSize: 13,
              ),
            ),
            pw.Text(
              [
                course.string('code'),
                state
                    .item('careers', course.integer('career_id'))!
                    .string('name'),
              ].where((value) => value.isNotEmpty).join(' · '),
            ),
            pw.Text(
              tr("Accumulated grade: {0} / 100", [
                numeric(state.progress(course).earned),
              ]),
            ),
            pw.Text(
              tr("Graded weight: {0}% · Passing grade: {1} / 100", [
                numeric(state.progress(course).evaluated),
                numeric(course.number('passing_grade')),
              ]),
            ),
            pw.SizedBox(height: 6),
            pw.TableHelper.fromTextArray(
              headerDecoration: const pw.BoxDecoration(color: _border),
              cellStyle: const pw.TextStyle(fontSize: 9),
              headers: [
                tr("Category"),
                tr("Evaluation"),
                tr("Date"),
                tr("Points"),
              ],
              data: [
                for (final rubric in state.rubrics(course.id))
                  for (final evaluation in state.evaluations(rubric.id))
                    [
                      '${rubric.string('name')} (${numeric(rubric.number('weight'))} %)',
                      evaluation.string('name'),
                      readableDate(evaluation.date('date')),
                      evaluation['earned_points'] == null
                          ? tr("Pending")
                          : '${numeric(evaluation.number('earned_points'))} / ${numeric(evaluation.number('total_points'))}',
                    ],
              ],
            ),
            pw.SizedBox(height: 16),
          ],
        ],
      ),
    );
    final bytes = await doc.save();
    final name = 'ADNE-term-${cycle.id}.pdf';
    if (save) {
      await FilePicker.platform.saveFile(
        fileName: name,
        bytes: bytes,
        type: FileType.custom,
        allowedExtensions: ['pdf'],
      );
    } else {
      await Printing.sharePdf(bytes: bytes, filename: name);
    }
  }

  static Future<void> shareSchedule(
    RowData profile,
    List<RowData> blocks,
    String careers,
  ) async {
    final doc = await _document(tr("Weekly schedule"));
    final header = await _header(null, [
      ...studentLines(profile),
      if (careers.isNotEmpty) careers,
    ]);
    doc.addPage(
      pw.MultiPage(
        pageTheme: pw.PageTheme(
          pageFormat: PdfPageFormat.a4.landscape,
          margin: const pw.EdgeInsets.all(24),
        ),
        header: (_) => header,
        build: (_) => [
          pw.TableHelper.fromTextArray(
            headerDecoration: const pw.BoxDecoration(color: _border),
            cellStyle: const pw.TextStyle(fontSize: 7),
            headers: [tr("Time"), ...weekdays],
            data: [
              for (var hour = 7; hour <= 21; hour++)
                [
                  '${minuteLabel(hour * 60)} - ${minuteLabel(hour * 60 + 50)}',
                  for (var day = 1; day <= 6; day++)
                    [
                      for (final block in blocks)
                        if (block.integer('weekday') == day &&
                            block.integer('start_minute') <= hour * 60 &&
                            block.integer('end_minute') > hour * 60)
                          [
                            block.string('name'),
                            block.string('code'),
                            block.string('room'),
                          ].where((text) => text.isNotEmpty).join(' · '),
                    ].join('\n'),
                ],
            ],
          ),
        ],
      ),
    );
    await Printing.sharePdf(
      bytes: await doc.save(),
      filename: 'ADNE-schedule.pdf',
    );
  }
}
