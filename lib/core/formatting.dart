import 'localization.dart';
import 'package:intl/intl.dart';

String numeric(num value) => NumberFormat('0.##').format(value);
String dayKey(DateTime date) => DateFormat('yyyy-MM-dd', 'en').format(date);
String readableDate(DateTime date) => DateFormat.yMMMd().format(date);
DateTime localDateAtMinute(DateTime day, int minute) =>
    DateTime(day.year, day.month, day.day, minute ~/ 60, minute % 60);
String minuteLabel(int minute) =>
    '${(minute ~/ 60).toString().padLeft(2, '0')}:${(minute % 60).toString().padLeft(2, '0')}';
List<String> get weekdays => [
  tr("Monday"),
  tr("Tuesday"),
  tr("Wednesday"),
  tr("Thursday"),
  tr("Friday"),
  tr("Saturday"),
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
