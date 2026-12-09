import 'package:flutter/widgets.dart';
import 'package:intl/intl.dart';

import 'translations.dart';

const supportedLanguages = {
  'es': 'Español',
  'en': 'English',
  'zh': '简体中文',
  'pt': 'Português',
};

String tr(String message, [List<Object?> arguments = const []]) {
  final language = Intl.getCurrentLocale().split('_').first;
  final template = translations[message]?[language] ?? message;
  return template.replaceAllMapped(
    RegExp(r'\{(\d+)\}'),
    (match) => arguments[int.parse(match[1]!)].toString(),
  );
}

const supportedLocales = [
  Locale('es'),
  Locale('en'),
  Locale('zh'),
  Locale('pt'),
];
