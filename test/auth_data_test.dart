import 'package:flutter_qlct/auth/auth_error_mapper.dart';
import 'package:flutter_qlct/data/api_client.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('errors are explained in Vietnamese, never as raw messages', () {
    String api(int status, String code) => AuthErrorMapper.message(
      ApiException(status, {'code': code, 'message': 'Raw English'}),
    );
    expect(api(401, 'invalid_credentials'), 'Email hoặc mật khẩu không đúng.');
    expect(api(403, 'wrong_password'), 'Sai mật khẩu.');
    expect(api(429, 'too_many_requests'), contains('15 phút'));
    expect(api(500, 'internal_error'), contains('Máy chủ'));
    expect(api(418, 'teapot'), 'Thao tác thất bại. Vui lòng thử lại.');
    expect(
      AuthErrorMapper.message(const NetworkFailure()),
      contains('kết nối mạng'),
    );
  });
}
