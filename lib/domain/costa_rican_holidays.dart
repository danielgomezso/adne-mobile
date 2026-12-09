enum CostaRicanHoliday {
  newYear,
  juanSantamaria,
  holyThursday,
  goodFriday,
  laborDay,
  nicoyaAnnexation,
  ourLadyOfTheAngels,
  mothersDay,
  afroCostaRicanCulture,
  independence,
  armyAbolition,
  christmas,
}

Map<DateTime, List<CostaRicanHoliday>> costaRicanHolidays(int year) {
  final easter = _easterSunday(year);
  DateTime beforeEaster(int days) =>
      DateTime(year, easter.month, easter.day - days);
  final holidays = <DateTime, List<CostaRicanHoliday>>{};
  for (final (date, holiday) in [
    (DateTime(year, 1, 1), CostaRicanHoliday.newYear),
    (DateTime(year, 4, 11), CostaRicanHoliday.juanSantamaria),
    (beforeEaster(3), CostaRicanHoliday.holyThursday),
    (beforeEaster(2), CostaRicanHoliday.goodFriday),
    (DateTime(year, 5, 1), CostaRicanHoliday.laborDay),
    (DateTime(year, 7, 25), CostaRicanHoliday.nicoyaAnnexation),
    (DateTime(year, 8, 2), CostaRicanHoliday.ourLadyOfTheAngels),
    (DateTime(year, 8, 15), CostaRicanHoliday.mothersDay),
    (DateTime(year, 8, 31), CostaRicanHoliday.afroCostaRicanCulture),
    (DateTime(year, 9, 15), CostaRicanHoliday.independence),
    (DateTime(year, 12, 1), CostaRicanHoliday.armyAbolition),
    (DateTime(year, 12, 25), CostaRicanHoliday.christmas),
  ]) {
    holidays.putIfAbsent(date, () => []).add(holiday);
  }
  return holidays;
}

// Gregorian Easter using the Meeus/Jones/Butcher computus.
DateTime _easterSunday(int year) {
  final goldenYear = year % 19;
  final century = year ~/ 100;
  final withinCentury = year % 100;
  final lunarCorrection = (century - (century + 8) ~/ 25 + 1) ~/ 3;
  final epact =
      (19 * goldenYear + century - century ~/ 4 - lunarCorrection + 15) % 30;
  final weekdayCorrection =
      (32 +
          2 * (century % 4) +
          2 * (withinCentury ~/ 4) -
          epact -
          withinCentury % 4) %
      7;
  final adjustment = (goldenYear + 11 * epact + 22 * weekdayCorrection) ~/ 451;
  final date = epact + weekdayCorrection - 7 * adjustment + 114;
  return DateTime(year, date ~/ 31, date % 31 + 1);
}
