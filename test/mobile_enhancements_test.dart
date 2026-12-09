import 'package:adne/core/localization.dart';
import 'package:adne/core/translations.dart';
import 'package:adne/domain/costa_rican_holidays.dart';
import 'package:adne/domain/theme_schedule.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/intl.dart';

void main() {
  test('The theme schedule supports overnight and daytime windows', () {
    bool dark(int minute, int start, int end) => isDarkAt(
      minute: minute,
      darkStart: start,
      lightStart: end,
      automatic: true,
      manualDark: false,
    );
    expect(dark(1079, 1080, 360), isFalse);
    expect(dark(1080, 1080, 360), isTrue);
    expect(dark(359, 1080, 360), isTrue);
    expect(dark(360, 1080, 360), isFalse);
    expect(dark(480, 480, 600), isTrue);
    expect(dark(600, 480, 600), isFalse);
    expect(dark(600, 600, 600), isFalse);
    expect(
      isDarkAt(
        minute: 720,
        darkStart: 1080,
        lightStart: 360,
        automatic: false,
        manualDark: true,
      ),
      isTrue,
    );
  });

  test('Costa Rican holidays include both Holy Week dates and overlaps', () {
    final calendar = costaRicanHolidays(2026);
    expect(calendar[DateTime(2026, 4, 2)], [CostaRicanHoliday.holyThursday]);
    expect(calendar[DateTime(2026, 4, 3)], [CostaRicanHoliday.goodFriday]);
    expect(calendar[DateTime(2026, 8, 31)], [
      CostaRicanHoliday.afroCostaRicanCulture,
    ]);
    expect(calendar[DateTime(2026, 12, 1)], [CostaRicanHoliday.armyAbolition]);
    expect(
      calendar.values.expand((holidays) => holidays).toSet(),
      CostaRicanHoliday.values.toSet(),
    );
    expect(
      costaRicanHolidays(2036)[DateTime(2036, 4, 11)],
      containsAll([
        CostaRicanHoliday.juanSantamaria,
        CostaRicanHoliday.goodFriday,
      ]),
    );
  });

  test('Every translated message preserves the English placeholders', () {
    final placeholder = RegExp(r'\{\d+\}');
    Set<String> arguments(String value) =>
        placeholder.allMatches(value).map((match) => match[0]!).toSet();
    for (final entry in translations.entries) {
      expect(entry.value.keys.toSet(), {'es', 'pt', 'zh'});
      for (final translation in entry.value.values) {
        expect(arguments(translation), arguments(entry.key), reason: entry.key);
      }
    }
    expect(
      Intl.withLocale('zh', () => tr('Round {0} of {1}', [2, 4])),
      '第 2 轮，共 4 轮',
    );
  });
}
