import { execFileSync } from 'node:child_process';

export default function globalSetup(): void {
  const url =
    process.env.TEST_DATABASE_URL ??
    'postgresql://qlct:qlct@localhost:5432/qlct_test';
  execFileSync(
    process.execPath,
    ['node_modules/prisma/build/index.js', 'migrate', 'deploy'],
    { env: { ...process.env, DATABASE_URL: url }, stdio: 'inherit' },
  );
}
