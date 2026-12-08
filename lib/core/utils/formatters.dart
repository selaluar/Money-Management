import 'package:flutter/services.dart';
import 'package:intl/intl.dart';

/// Format mata uang Rupiah.
class Rupiah {
  Rupiah._();

  /// 150000 -> "Rp150.000", -5000 -> "-Rp5.000".
  static String format(int value, {bool withSign = false}) {
    final abs = value.abs();
    final body = 'Rp${_group(abs)}';
    if (value < 0) return '-$body';
    if (withSign && value > 0) return '+$body';
    return body;
  }

  /// Hanya pemisah ribuan tanpa "Rp": 150000 -> "150.000".
  static String group(int value) =>
      value < 0 ? '-${_group(value.abs())}' : _group(value);

  static String _group(int v) {
    // Implementasi manual agar tidak bergantung pada data locale.
    final s = v.toString();
    final buf = StringBuffer();
    for (var i = 0; i < s.length; i++) {
      final fromEnd = s.length - i;
      buf.write(s[i]);
      if (fromEnd > 1 && fromEnd % 3 == 1) buf.write('.');
    }
    return buf.toString();
  }

  /// Format ringkas: 1500000 -> "1,5jt", 120000 -> "120rb".
  static String compact(int value) {
    final neg = value < 0;
    final v = value.abs();
    String out;
    if (v >= 1000000000) {
      out = '${_trim(v / 1000000000)}M';
    } else if (v >= 1000000) {
      out = '${_trim(v / 1000000)}jt';
    } else if (v >= 1000) {
      out = '${_trim(v / 1000)}rb';
    } else {
      out = v.toString();
    }
    return neg ? '-$out' : out;
  }

  static String _trim(double d) {
    final s = d >= 100 ? d.toStringAsFixed(0) : d.toStringAsFixed(1);
    final t = s.endsWith('.0') ? s.substring(0, s.length - 2) : s;
    return t.replaceAll('.', ',');
  }

  /// "Rp150.000" / "150.000" -> 150000. Mengembalikan null bila tidak valid.
  static int? parse(String text) {
    final digits = text.replaceAll(RegExp(r'[^0-9]'), '');
    if (digits.isEmpty) return null;
    if (digits.length > 15) return null;
    return int.tryParse(digits);
  }
}

/// Input formatter yang otomatis menambahkan pemisah ribuan saat mengetik.
class RupiahInputFormatter extends TextInputFormatter {
  /// Batas maksimum nominal (Rp999 triliun).
  static const int maxDigits = 15;

  @override
  TextEditingValue formatEditUpdate(
      TextEditingValue oldValue, TextEditingValue newValue) {
    var digits = newValue.text.replaceAll(RegExp(r'[^0-9]'), '');
    // Hilangkan nol di depan.
    digits = digits.replaceFirst(RegExp(r'^0+'), '');
    if (digits.isEmpty) {
      return const TextEditingValue(
          text: '', selection: TextSelection.collapsed(offset: 0));
    }
    if (digits.length > maxDigits) return oldValue;
    final formatted = Rupiah.group(int.parse(digits));
    return TextEditingValue(
      text: formatted,
      selection: TextSelection.collapsed(offset: formatted.length),
    );
  }
}

/// Format tanggal berbahasa Indonesia.
class DateFmt {
  DateFmt._();

  static final _full = DateFormat('EEEE, d MMMM y', 'id_ID');
  static final _dayMonthYear = DateFormat('d MMM y', 'id_ID');
  static final _dayMonth = DateFormat('d MMM', 'id_ID');
  static final _monthYear = DateFormat('MMMM y', 'id_ID');
  static final _shortMonth = DateFormat('MMM', 'id_ID');
  static final _time = DateFormat('HH:mm', 'id_ID');
  static final _dateTime = DateFormat('d MMM y, HH:mm', 'id_ID');
  static final _fileStamp = DateFormat('yyyyMMdd_HHmmss');

  static String full(DateTime d) => _full.format(d);
  static String dayMonthYear(DateTime d) => _dayMonthYear.format(d);
  static String dayMonth(DateTime d) => _dayMonth.format(d);
  static String monthYear(DateTime d) => _monthYear.format(d);
  static String shortMonth(DateTime d) => _shortMonth.format(d);
  static String time(DateTime d) => _time.format(d);
  static String dateTime(DateTime d) => _dateTime.format(d);
  static String fileStamp(DateTime d) => _fileStamp.format(d);

  static String range(DateTime a, DateTime b) {
    if (a.year == b.year && a.month == b.month && a.day == b.day) {
      return dayMonthYear(a);
    }
    if (a.year == b.year) return '${dayMonth(a)} – ${dayMonthYear(b)}';
    return '${dayMonthYear(a)} – ${dayMonthYear(b)}';
  }
}
