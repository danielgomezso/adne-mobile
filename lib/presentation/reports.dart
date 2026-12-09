import 'package:flutter/services.dart';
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
      theme: pw.ThemeData.withFont(base: regular, bold: bold),
    );
  }

  static Future<pw.Widget> _header(String title, List<String> lines) async {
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
      'Carné: ${profile.string('student_number')}',
  ];

  static Future<void> shareCycle(AppState state, RowData cycle) async {
    final doc = await _document('Reporte semestral');
    final header = await _header('Reporte semestral', [
      ...studentLines(state.profile!),
      cycle.string('name'),
      '${readableDate(cycle.date('start_date'))} a ${readableDate(cycle.date('end_date'))}',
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
            pw.Text('Este ciclo no tiene cursos registrados.'),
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
              'Nota acumulada: ${numeric(state.progress(course).earned)} / 100',
            ),
            pw.Text(
              'Peso evaluado: ${numeric(state.progress(course).evaluated)} % · Mínimo de aprobación: ${numeric(course.number('passing_grade'))} / 100',
            ),
            pw.SizedBox(height: 6),
            pw.TableHelper.fromTextArray(
              headerDecoration: const pw.BoxDecoration(color: _border),
              cellStyle: const pw.TextStyle(fontSize: 9),
              headers: ['Rubro', 'Evaluación', 'Fecha', 'Puntos'],
              data: [
                for (final rubric in state.rubrics(course.id))
                  for (final evaluation in state.evaluations(rubric.id))
                    [
                      '${rubric.string('name')} (${numeric(rubric.number('weight'))} %)',
                      evaluation.string('name'),
                      readableDate(evaluation.date('date')),
                      evaluation['earned_points'] == null
                          ? 'Pendiente'
                          : '${numeric(evaluation.number('earned_points'))} / ${numeric(evaluation.number('total_points'))}',
                    ],
              ],
            ),
            pw.SizedBox(height: 16),
          ],
        ],
      ),
    );
    await Printing.sharePdf(
      bytes: await doc.save(),
      filename: 'ADNE-reporte-ciclo-${cycle.id}.pdf',
    );
  }

  static Future<void> shareSchedule(
    RowData profile,
    List<RowData> blocks,
    String careers,
  ) async {
    final doc = await _document('Horario semanal');
    final header = await _header('Horario semanal', [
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
            headers: ['Hora', ...weekdays],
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
          pw.SizedBox(height: 8),
          pw.Text(
            'Este formato de horario por bloques lectivos es recomendado para la Universidad de Costa Rica (UCR).',
            style: const pw.TextStyle(fontSize: 8),
          ),
        ],
      ),
    );
    await Printing.sharePdf(
      bytes: await doc.save(),
      filename: 'ADNE-horario.pdf',
    );
  }
}
