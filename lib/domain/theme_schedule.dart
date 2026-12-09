bool isDarkAt({
  required int minute,
  required int darkStart,
  required int lightStart,
  required bool automatic,
  required bool manualDark,
}) {
  if (!automatic || darkStart == lightStart) return manualDark;
  if (darkStart < lightStart) {
    return minute >= darkStart && minute < lightStart;
  }
  return minute >= darkStart || minute < lightStart;
}
