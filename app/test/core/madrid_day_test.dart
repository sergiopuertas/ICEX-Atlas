import 'package:flutter_test/flutter_test.dart';
import 'package:icex_atlas/core/utils/madrid_day.dart';

void main() {
  test('invierno UTC+1 y verano UTC+2, con el cambio a la 01:00 UTC', () {
    expect(madridOffset(DateTime.utc(2026, 12, 15, 9)), const Duration(hours: 1));
    expect(madridOffset(DateTime.utc(2026, 7, 2)), const Duration(hours: 2));
    // 2027: el último domingo de marzo es el 28 y el de octubre, el 31.
    expect(madridOffset(DateTime.utc(2027, 3, 28, 0, 59)), const Duration(hours: 1));
    expect(madridOffset(DateTime.utc(2027, 3, 28, 1)), const Duration(hours: 2));
    expect(madridOffset(DateTime.utc(2027, 10, 31, 0, 59)), const Duration(hours: 2));
    expect(madridOffset(DateTime.utc(2027, 10, 31, 1)), const Duration(hours: 1));
  });

  test('la fecha de Madrid cambia antes que la de UTC', () {
    expect(madridDate(DateTime.utc(2026, 12, 15, 22, 59)), '2026-12-15');
    expect(madridDate(DateTime.utc(2026, 12, 15, 23)), '2026-12-16');
    expect(madridDate(DateTime.utc(2027, 7, 1, 22)), '2027-07-02');
  });

  test('próxima medianoche de Madrid, también en los días de cambio de hora', () {
    expect(nextMadridMidnight(DateTime.utc(2026, 12, 15, 9)), DateTime.utc(2026, 12, 15, 23));
    expect(nextMadridMidnight(DateTime.utc(2026, 12, 15, 23)), DateTime.utc(2026, 12, 16, 23));
    expect(nextMadridMidnight(DateTime.utc(2027, 7, 1, 10)), DateTime.utc(2027, 7, 1, 22));
    // Sábado 27/3/2027 (invierno) → la medianoche del domingo aún es UTC+1.
    expect(nextMadridMidnight(DateTime.utc(2027, 3, 27, 12)), DateTime.utc(2027, 3, 27, 23));
    // Domingo 28/3 (ya verano) → la del lunes es UTC+2.
    expect(nextMadridMidnight(DateTime.utc(2027, 3, 28, 12)), DateTime.utc(2027, 3, 28, 22));
    expect(nextMadridMidnight(DateTime.utc(2027, 10, 31, 12)), DateTime.utc(2027, 10, 31, 23));
  });
}
