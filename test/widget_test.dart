import 'package:flutter_test/flutter_test.dart';
import 'package:ledger_app/utils.dart';

void main() {
  test('金额格式化', () {
    expect(num(1250), '12.50');
    expect(money(1250), '¥12.50');
    expect(num(123456789), '1,234,567.89');
    expect(numPlain(1250), '12.5');
    expect(parseCents('12.5'), 1250);
  });

  test('日期格式化', () {
    final d = DateTime(2026, 11, 7, 13, 8);
    expect(dateStr(d), '2026-11-07');
    expect(timeStr(d), '13:08');
    expect(dayLabel(d), '11月7日');
    expect(weekdayOf(d), '星期六');
  });
}
