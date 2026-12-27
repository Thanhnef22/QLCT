import * as Sentry from '@sentry/node';
import type { Env } from '../config/env';

/** Gửi lỗi về Sentry nếu có `SENTRY_DSN`; không có thì chỉ ghi nhật ký. */
export function startErrorReporting({
  SENTRY_DSN,
  NODE_ENV,
}: Pick<Env, 'SENTRY_DSN' | 'NODE_ENV'>): void {
  if (!SENTRY_DSN) return;
  Sentry.init({
    dsn: SENTRY_DSN,
    environment: NODE_ENV,
    // Bỏ các bộ thu thập mặc định: chúng gửi kèm yêu cầu, nhật ký và biến.
    defaultIntegrations: false,
    integrations: [
      Sentry.onUncaughtExceptionIntegration(),
      Sentry.onUnhandledRejectionIntegration(),
    ],
    beforeSend: scrub,
  });
}

/** `where` là đường dẫn dạng mẫu hoặc tên việc chạy nền, không chứa dữ liệu. */
export function reportError(error: unknown, where: string): void {
  Sentry.captureException(error, { tags: { where, code: errorCode(error) } });
}

/** Mã lỗi hệ thống như ECONNREFUSED, P2002; không chứa dữ liệu người dùng. */
export function errorCode(error: unknown): string {
  const code = (error as { code?: unknown } | null)?.code;
  return typeof code === 'string' ? code : '';
}

/** Chỉ giữ những phần biết chắc không chứa dữ liệu người dùng. */
function scrub(event: Sentry.ErrorEvent): Sentry.ErrorEvent {
  return {
    type: undefined,
    event_id: event.event_id,
    timestamp: event.timestamp,
    platform: event.platform,
    level: event.level,
    environment: event.environment,
    tags: { where: event.tags?.where, code: event.tags?.code },
    exception: {
      values: event.exception?.values?.map(({ type, stacktrace }) => ({
        type,
        stacktrace: {
          frames: stacktrace?.frames?.map((frame) => ({
            filename: frame.filename,
            function: frame.function,
            lineno: frame.lineno,
            colno: frame.colno,
            in_app: frame.in_app,
          })),
        },
      })),
    },
  };
}
