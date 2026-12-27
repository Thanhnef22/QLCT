import 'package:flutter/services.dart';

/// Nhóm chuỗi chữ số theo hàng nghìn: `1250000` thành `1.250.000`.
String groupThousands(String digits) {
  final parts = <String>[];
  for (var end = digits.length; end > 0; end -= 3) {
    final start = end < 3 ? 0 : end - 3;
    parts.insert(0, digits.substring(start, end));
  }
  return parts.join('.');
}

String formatVnd(int value) =>
    '${value < 0 ? '-' : ''}${groupThousands(value.abs().toString())} ₫';

/// Tự chấm hàng nghìn khi gõ số tiền và giữ đúng vị trí con trỏ.
class VndInputFormatter extends TextInputFormatter {
  const VndInputFormatter();

  /// 999.999.999.999 ₫, trùng giới hạn của backend.
  static const maxDigits = 12;

  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    final digits = newValue.text
        .replaceAll(RegExp(r'\D'), '')
        .replaceFirst(RegExp(r'^0+(?=\d)'), '');
    if (digits.length > maxDigits) return oldValue;
    final text = groupThousands(digits);
    final cursor = newValue.selection.extentOffset;
    final after = cursor < 0
        ? 0
        : newValue.text.substring(cursor).replaceAll(RegExp(r'\D'), '').length;
    var offset = text.length;
    var remaining = after;
    while (offset > 0 && remaining > 0) {
      offset--;
      if (text[offset] != '.') remaining--;
    }
    // Đứng trước dấu chấm, để phím xóa lùi xóa chữ số chứ không kẹt ở dấu chấm.
    if (offset > 0 && text[offset - 1] == '.') offset--;
    return TextEditingValue(
      text: text,
      selection: TextSelection.collapsed(offset: offset),
    );
  }
}

int? parseVnd(String input) {
  final digits = input.trim().replaceAll(RegExp(r'[.\s]'), '');
  if (!RegExp(r'^\d+$').hasMatch(digits)) return null;
  final value = int.tryParse(digits);
  return value != null && value > 0 ? value : null;
}

String formatDate(DateTime date) =>
    '${date.day.toString().padLeft(2, '0')}/${date.month.toString().padLeft(2, '0')}/${date.year}';

/// "Hôm nay", "Hôm qua" hoặc ngày đầy đủ.
String formatDay(DateTime date, DateTime now) {
  bool sameDay(DateTime other) =>
      date.year == other.year &&
      date.month == other.month &&
      date.day == other.day;
  if (sameDay(now)) return 'Hôm nay';
  if (sameDay(DateTime(now.year, now.month, now.day - 1))) return 'Hôm qua';
  return formatDate(date);
}

/// "Chủ nhật, 27/12/2026".
String formatWeekday(DateTime date) {
  const names = [
    'Thứ hai',
    'Thứ ba',
    'Thứ tư',
    'Thứ năm',
    'Thứ sáu',
    'Thứ bảy',
    'Chủ nhật',
  ];
  return '${names[date.weekday - 1]}, ${formatDate(date)}';
}

String formatMonth(DateTime date) => 'Tháng ${date.month}, ${date.year}';

String monthKey(DateTime date) =>
    '${date.year}-${date.month.toString().padLeft(2, '0')}';
