import 'package:intl/intl.dart';

String numeric(num value) => NumberFormat('0.##', 'es_CR').format(value);
String dayKey(DateTime date) => DateFormat('yyyy-MM-dd').format(date);
String readableDate(DateTime date) => DateFormat.yMMMd('es_CR').format(date);
String minuteLabel(int minute) =>
    '${(minute ~/ 60).toString().padLeft(2, '0')}:${(minute % 60).toString().padLeft(2, '0')}';
const weekdays = [
  'Lunes',
  'Martes',
  'Miércoles',
  'Jueves',
  'Viernes',
  'Sábado',
];
double? parseNumber(String value) {
  final parsed = double.tryParse(value.trim().replaceAll(',', '.'));
  return parsed != null && parsed.isFinite ? parsed : null;
}

bool isWebUrl(String input) {
  final uri = Uri.tryParse(input);
  return uri != null &&
      (uri.scheme == 'https' || uri.scheme == 'http') &&
      uri.host.contains('.') &&
      uri.userInfo.isEmpty &&
      !input.contains(RegExp(r'\s'));
}
