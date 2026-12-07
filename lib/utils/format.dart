const _months = [
  'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
  'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
];

/// R 1 250 000.00 (non-breaking spaces between thousands).
String formatMoney(double value, {bool signed = false}) {
  if (value.isNaN || value.isInfinite) return 'R\u00A00.00';
  final fixed = value.abs().toStringAsFixed(2);
  final isZero = fixed == '0.00';
  final parts = fixed.split('.');
  final intPart = parts[0];
  final buf = StringBuffer();
  for (var i = 0; i < intPart.length; i++) {
    buf.write(intPart[i]);
    final remaining = intPart.length - i - 1;
    if (remaining > 0 && remaining % 3 == 0) buf.write('\u00A0');
  }
  String sign = '';
  if (!isZero && value < 0) {
    sign = '-';
  } else if (!isZero && signed && value > 0) {
    sign = '+';
  }
  return '${sign}R\u00A0${buf.toString()}.${parts[1]}';
}

const String kHiddenMoney = 'R\u00A0\u2022\u2022\u2022\u2022\u2022\u2022';

bool sameDay(DateTime a, DateTime b) =>
    a.year == b.year && a.month == b.month && a.day == b.day;

String dayLabel(DateTime d) {
  final now = DateTime.now();
  if (sameDay(d, now)) return 'Today';
  if (sameDay(d, now.subtract(const Duration(days: 1)))) return 'Yesterday';
  final base = '${d.day} ${_months[d.month - 1]}';
  return d.year == now.year ? base : '$base ${d.year}';
}

String timeLabel(DateTime d) =>
    '${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}';

/// "today", "yesterday", "5 days ago", "3 months ago".
String agoLabel(DateTime d) {
  final days = DateTime.now().difference(d).inDays;
  if (days <= 0) return 'today';
  if (days == 1) return 'yesterday';
  if (days < 30) return '$days days ago';
  if (days < 365) {
    final m = days ~/ 30;
    return m == 1 ? '1 month ago' : '$m months ago';
  }
  final y = days ~/ 365;
  return y == 1 ? '1 year ago' : '$y years ago';
}

String greeting() {
  final h = DateTime.now().hour;
  if (h < 12) return 'Good morning';
  if (h < 18) return 'Good afternoon';
  return 'Good evening';
}

String capitalise(String s) =>
    s.isEmpty ? s : '${s[0].toUpperCase()}${s.substring(1)}';

String csvEscape(String v) {
  if (v.contains(',') || v.contains('"') || v.contains('\n')) {
    return '"${v.replaceAll('"', '""')}"';
  }
  return v;
}
