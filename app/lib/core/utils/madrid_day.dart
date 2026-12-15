/// Día de Madrid, el que usa el servidor para los pasatiempos (`games.today()`).
///
/// Sin base de datos de zonas horarias: España peninsular sigue la regla de la UE
/// (CET, UTC+1; horario de verano CEST, UTC+2, del último domingo de marzo al último
/// domingo de octubre, con el cambio a la 01:00 UTC).
library;

/// Diferencia con UTC en Madrid en el instante [utc].
Duration madridOffset(DateTime utc) {
  final t = utc.toUtc();
  final start = _lastSunday(t.year, 3);
  final end = _lastSunday(t.year, 10);
  final summer = !t.isBefore(start) && t.isBefore(end);
  return Duration(hours: summer ? 2 : 1);
}

/// Fecha (`AAAA-MM-DD`) en Madrid en el instante [utc].
String madridDate(DateTime utc) {
  final local = utc.toUtc().add(madridOffset(utc));
  String two(int n) => n.toString().padLeft(2, '0');
  return '${local.year}-${two(local.month)}-${two(local.day)}';
}

/// Próxima medianoche de Madrid después de [utc], en UTC.
DateTime nextMadridMidnight(DateTime utc) {
  final t = utc.toUtc();
  final local = t.add(madridOffset(t));
  final midnightLocal = DateTime.utc(local.year, local.month, local.day + 1);
  // La medianoche nunca cae en un cambio de hora (se hace a las 02:00/03:00 locales).
  final guess = midnightLocal.subtract(const Duration(hours: 1));
  return midnightLocal.subtract(madridOffset(guess));
}

/// Último domingo del mes, a la 01:00 UTC (hora del cambio en la UE).
DateTime _lastSunday(int year, int month) {
  final lastDay = DateTime.utc(year, month + 1, 0);
  final back = lastDay.weekday % 7; // domingo = 7 → 0
  return DateTime.utc(year, month, lastDay.day - back, 1);
}
