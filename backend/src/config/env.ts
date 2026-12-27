import { z } from 'zod';

const DEVELOPMENT_SECRET = 'development-only';

const schema = z
  .object({
    NODE_ENV: z
      .enum(['development', 'test', 'staging', 'production'])
      .default('development'),
    PORT: z.coerce.number().int().min(0).max(65535).default(3000),
    /** Số máy chủ trung gian đứng trước API; quyết định IP nào dùng để giới hạn tần suất. */
    TRUST_PROXY_HOPS: z.coerce.number().int().min(0).max(5).default(0),
    DATABASE_URL: z.url({ protocol: /^postgres(ql)?$/ }),
    AUTH_SECRET: z.string().min(32),
    SMTP_URL: z.url({ protocol: /^smtps?$/ }),
    MAIL_FROM: z.string().min(3),
    /** Hiện trên trang quyền riêng tư và trang xóa tài khoản. */
    CONTACT_EMAIL: z.email(),
    /** Để trống thì không gửi báo cáo lỗi. */
    SENTRY_DSN: z.union([z.literal(''), z.url()]).optional(),
  })
  .refine(
    (env) =>
      !isDeployed(env) || !env.AUTH_SECRET.startsWith(DEVELOPMENT_SECRET),
    { path: ['AUTH_SECRET'] },
  );

export type Env = z.infer<typeof schema>;

/** Môi trường có người dùng thật hoặc mở ra Internet. */
export function isDeployed(env: { NODE_ENV: string }): boolean {
  return env.NODE_ENV === 'staging' || env.NODE_ENV === 'production';
}

/** Dừng ngay khi thiếu cấu hình. Chỉ nêu tên biến, không in giá trị ra nhật ký. */
export function loadEnv(source: NodeJS.ProcessEnv = process.env): Env {
  const result = schema.safeParse(source);
  if (result.success) return result.data;
  const names = [
    ...new Set(result.error.issues.map((issue) => issue.path.join('.'))),
  ];
  throw new Error(`Cấu hình không hợp lệ: ${names.join(', ')}`);
}
