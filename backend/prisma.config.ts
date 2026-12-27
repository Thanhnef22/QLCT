import 'dotenv/config';
import { defineConfig } from 'prisma/config';

export default defineConfig({
  schema: 'prisma/schema.prisma',
  migrations: { path: 'prisma/migrations' },
  // `prisma generate` chạy được cả khi chưa có DATABASE_URL (lúc build Docker, CI).
  datasource: { url: process.env.DATABASE_URL ?? '' },
});
