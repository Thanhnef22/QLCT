import { HttpStatus } from '@nestjs/common';
import { ApiError } from '../common/api-error';

/** Sai mật khẩu và không có tài khoản dùng chung một lỗi. */
export const invalidCredentials = () =>
  new ApiError(HttpStatus.UNAUTHORIZED, {
    code: 'invalid_credentials',
    message: 'Email or password is incorrect',
  });

export const emailNotVerified = () =>
  new ApiError(HttpStatus.FORBIDDEN, {
    code: 'email_not_verified',
    message: 'Email is not verified',
  });

/** Sai mã, hết hạn, đã dùng và nhập sai quá số lần dùng chung một lỗi. */
export const invalidCode = () =>
  new ApiError(HttpStatus.BAD_REQUEST, {
    code: 'invalid_code',
    message: 'Code is incorrect or no longer valid',
  });

/** Token truy cập không dùng được: app thử đổi token rồi gửi lại. */
export const unauthorized = () =>
  new ApiError(HttpStatus.UNAUTHORIZED, {
    code: 'unauthorized',
    message: 'Access token is missing or not valid',
  });

/** Phiên đã kết thúc: app phải yêu cầu đăng nhập lại. */
export const sessionExpired = () =>
  new ApiError(HttpStatus.UNAUTHORIZED, {
    code: 'session_expired',
    message: 'Session has ended',
  });

/** Không dùng 401 để app không nhầm với token hết hạn. */
export const wrongPassword = () =>
  new ApiError(HttpStatus.FORBIDDEN, {
    code: 'wrong_password',
    message: 'Password is incorrect',
  });
