import { ThrottlerModule, type ThrottlerOptions } from '@nestjs/throttler';
import type { AuthenticatedRequest } from './access.guard';

const WINDOW = 15 * 60_000;

/** Nhiều người dùng 4G có thể chung một IP, nên giới hạn theo IP để rộng. */
const byIp: ThrottlerOptions = { name: 'ip', ttl: WINDOW, limit: 100 };

/** Chặn dò mật khẩu và mã của một tài khoản từ nhiều IP. */
const byAccount: ThrottlerOptions = {
  name: 'account',
  ttl: WINDOW,
  limit: 10,
  skipIf: (context) =>
    !accountOf(context.switchToHttp().getRequest<AuthenticatedRequest>()),
  getTracker: (request) => accountOf(request as AuthenticatedRequest)!,
};

/** Đổi token diễn ra tự động và token không đoán được, nên chỉ chặn lạm dụng. */
export const REFRESH_LIMIT = { ip: { ttl: WINDOW, limit: 1_000 } };

/** Bộ đếm nằm trong bộ nhớ: đúng khi chạy một máy chủ, mất khi khởi động lại. */
export const RateLimitModule = ThrottlerModule.forRoot([byIp, byAccount]);

/** Chạy trước bước kiểm tra dữ liệu nên phải tự chuẩn hóa email. */
function accountOf(request: AuthenticatedRequest): string | undefined {
  if (request.user) return request.user.id;
  const email = (request.body as { email?: unknown } | undefined)?.email;
  return typeof email === 'string'
    ? email.trim().toLowerCase().slice(0, 254) || undefined
    : undefined;
}
