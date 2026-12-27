abstract final class AuthValidation {
  static String? name(String? value) {
    final name = value?.trim() ?? '';
    if (name.isEmpty) return 'Vui lòng nhập họ tên.';
    return name.length > 100 ? 'Họ tên tối đa 100 ký tự.' : null;
  }

  static String? email(String? value) {
    final email = value?.trim() ?? '';
    if (email.isEmpty) return 'Vui lòng nhập email.';
    if (!RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$').hasMatch(email)) {
      return 'Email không hợp lệ.';
    }
    return null;
  }

  static String? registrationPassword(String? value) {
    if (value == null || value.isEmpty) return 'Vui lòng nhập mật khẩu.';
    if (value.length < 8) return 'Mật khẩu cần ít nhất 8 ký tự.';
    if (value.length > 128) return 'Mật khẩu tối đa 128 ký tự.';
    return null;
  }

  static String? code(String? value) =>
      RegExp(r'^\d{6}$').hasMatch(value?.trim() ?? '')
      ? null
      : 'Vui lòng nhập mã gồm 6 chữ số.';

  static String? loginPassword(String? value) =>
      value == null || value.isEmpty ? 'Vui lòng nhập mật khẩu.' : null;

  static String? confirmPassword(String? value, String password) {
    if (value == null || value.isEmpty) return 'Vui lòng xác nhận mật khẩu.';
    return value != password ? 'Mật khẩu xác nhận không khớp.' : null;
  }
}
