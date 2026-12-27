import '../data/api_client.dart';

abstract final class AuthErrorMapper {
  static String message(Object error) => switch (error) {
    NetworkFailure() => 'Không có kết nối mạng. Vui lòng thử lại.',
    SessionExpired() => 'Phiên đăng nhập đã hết. Vui lòng đăng nhập lại.',
    ApiException(code: 'invalid_credentials') =>
      'Email hoặc mật khẩu không đúng.',
    ApiException(code: 'email_not_verified') => 'Email chưa được xác minh.',
    ApiException(code: 'invalid_code') =>
      'Mã không đúng hoặc đã hết hạn. Hãy thử lại hoặc gửi mã mới.',
    ApiException(code: 'wrong_password') => 'Sai mật khẩu.',
    ApiException(code: 'validation_failed') =>
      'Thông tin chưa hợp lệ. Vui lòng kiểm tra lại.',
    ApiException(code: 'too_many_requests') =>
      'Bạn đã thử quá nhiều lần. Vui lòng thử lại sau 15 phút.',
    ApiException(status: >= 500) =>
      'Máy chủ đang gặp sự cố. Vui lòng thử lại sau.',
    _ => 'Thao tác thất bại. Vui lòng thử lại.',
  };
}
