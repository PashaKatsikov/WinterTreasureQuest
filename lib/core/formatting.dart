import 'package:intl/intl.dart';

final NumberFormat _exactFormat = NumberFormat.decimalPattern('en_US');
final NumberFormat _compactFormat = NumberFormat.compact(locale: 'en_US');

/// Compact, English-only number formatting used across the HUD.
String formatCoins(num value) {
  final v = value.abs();
  if (v < 1000) return _grouped(value.round());
  if (v < 1000000) {
    final k = value / 1000;
    return '${_trim(k, v < 10000 ? 2 : 1)}K';
  }
  if (v < 1000000000) {
    final m = value / 1000000;
    return '${_trim(m, v < 10000000 ? 2 : 1)}M';
  }
  return '${_trim(value / 1000000000, 2)}B';
}

/// Full grouped value, used where the exact amount matters (balance, paytable).
///
/// Backed by `package:intl` NumberFormat so grouping matches the platform
/// convention rather than a hand-rolled buffer.
String formatExact(num value) => _exactFormat.format(value.round());

/// Compact 1.2M / 3.4B style formatting for HUD-only surfaces where the
/// exact value does not matter.
String formatCompact(num value) => _compactFormat.format(value);

String formatMultiplier(double value) {
  if (value >= 100) return '${value.toStringAsFixed(1)}x';
  return '${value.toStringAsFixed(2)}x';
}

String _trim(num value, int digits) {
  var s = value.toStringAsFixed(digits);
  if (s.contains('.')) {
    s = s.replaceFirst(RegExp(r'0+$'), '');
    s = s.replaceFirst(RegExp(r'\.$'), '');
  }
  return s;
}

String _grouped(int value) {
  final negative = value < 0;
  final digits = value.abs().toString();
  final out = StringBuffer();
  for (var i = 0; i < digits.length; i++) {
    if (i > 0 && (digits.length - i) % 3 == 0) out.write(',');
    out.write(digits[i]);
  }
  return negative ? '-$out' : out.toString();
}

String formatDuration(Duration d) {
  if (d.isNegative) return '00:00';
  final h = d.inHours;
  final m = d.inMinutes % 60;
  final s = d.inSeconds % 60;
  if (h > 0) return '${_two(h)}:${_two(m)}:${_two(s)}';
  return '${_two(m)}:${_two(s)}';
}

String _two(int v) => v.toString().padLeft(2, '0');
