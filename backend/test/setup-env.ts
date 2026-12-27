// Bài kiểm thử xóa dữ liệu, nên chỉ chạy trên database có tên kết thúc bằng "_test".
const url =
  process.env.TEST_DATABASE_URL ??
  'postgresql://qlct:qlct@localhost:5432/qlct_test';
if (!new URL(url).pathname.endsWith('_test')) {
  throw new Error('TEST_DATABASE_URL phải trỏ tới database có tên "..._test"');
}
Object.assign(process.env, {
  NODE_ENV: 'test',
  DATABASE_URL: url,
  AUTH_SECRET: 'test-secret-test-secret-test-secret',
  // Cổng không có máy chủ: bài kiểm thử không bao giờ gửi thư thật.
  SMTP_URL: 'smtp://127.0.0.1:1',
  MAIL_FROM: 'QLCT <no-reply@example.com>',
  CONTACT_EMAIL: 'lien-he@example.com',
  // Lỗi cố ý trong bài kiểm thử không được gửi đi đâu.
  SENTRY_DSN: '',
});
