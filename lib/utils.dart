/// 金额、日期格式化，与 Web 版 app.js 保持一致
library;

String pad2(int n) => n < 10 ? '0$n' : '$n';

/// 分 → "1,234.56"（负数带 -）
String num(int cents) {
  final neg = cents < 0;
  final v = cents.abs();
  final yuan = (v ~/ 100).toString();
  final dec = (v % 100).toString().padLeft(2, '0');
  final buf = StringBuffer();
  for (var i = 0; i < yuan.length; i++) {
    if (i > 0 && (yuan.length - i) % 3 == 0) buf.write(',');
    buf.write(yuan[i]);
  }
  return '${neg ? '-' : ''}$buf.$dec';
}

/// 分 → "¥1,234.56"
String money(int cents) => '¥${num(cents)}';

/// 不带千分位，键盘输入显示用（12.5 显示 12.5 而不是 12.50）
String numPlain(int cents) {
  final s = (cents / 100).toStringAsFixed(2);
  if (s.endsWith('.00')) return s.substring(0, s.length - 3);
  if (s.endsWith('0')) return s.substring(0, s.length - 1);
  return s;
}

const weekNames = ['一', '二', '三', '四', '五', '六', '日'];

String weekdayOf(DateTime d) => '星期${weekNames[d.weekday - 1]}';

String monthLabel(DateTime d) => '${d.year}年${d.month}月';

String dayLabel(DateTime d) => '${d.month}月${d.day}日';

String dateStr(DateTime d) => '${d.year}-${pad2(d.month)}-${pad2(d.day)}';

String timeStr(DateTime d) => '${pad2(d.hour)}:${pad2(d.minute)}';

bool sameDay(DateTime a, DateTime b) =>
    a.year == b.year && a.month == b.month && a.day == b.day;

/// "刚刚" / "13:08" 之类的短时间
String shortTime(DateTime d) => timeStr(d);

String shortDate(DateTime d) {
  final now = DateTime.now();
  if (sameDay(d, now)) return '今天 ${timeStr(d)}';
  if (sameDay(d, now.subtract(const Duration(days: 1)))) return '昨天 ${timeStr(d)}';
  return '${d.month}月${d.day}日 ${timeStr(d)}';
}

/// 把输入字符串解析成分（"12.5" → 1250）
int parseCents(String s) {
  final t = s.replaceAll(',', '').trim();
  if (t.isEmpty) return 0;
  final d = double.tryParse(t) ?? 0;
  return (d * 100).round();
}
