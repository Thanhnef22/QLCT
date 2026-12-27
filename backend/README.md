# QLCT backend

API cho ứng dụng quản lý chi tiêu. Thiết kế: `../docs/superpowers/specs/2026-12-27-backend-api-design.md`.

Hiện có giai đoạn 1 (khung API, database) và giai đoạn 2 (tài khoản). Chưa có API danh mục, giao dịch, ngân sách; app Flutter vẫn dùng Firebase.

## Chạy trên máy

Cần Node.js 22.12 trở lên và Docker Desktop đang mở. Mở terminal trong thư mục `backend`:

```bash
npm install
docker compose up -d --wait
npx prisma generate
npx prisma migrate deploy
npm run start:dev
```

Trước lần chạy đầu, sao chép `.env.example` thành `.env` (PowerShell: `Copy-Item .env.example .env`).

| Địa chỉ | Nội dung |
|---|---|
| http://localhost:3000/v1/health | Trả `{"status":"ok"}` khi API và database hoạt động |
| http://localhost:3000/docs | Tài liệu API, tắt khi `NODE_ENV=production` |
| http://localhost:8025 | Hộp thư thử: mọi email API gửi đi khi phát triển |

## Thử luồng tài khoản

Mở http://localhost:3000/docs, bấm **Try it out** ở từng đường dẫn:

1. `POST /v1/auth/register` với email, mật khẩu (từ 8 ký tự), họ tên. Trả 204.
2. Lấy mã 6 số ở http://localhost:8025.
3. `POST /v1/auth/verify-email` với email, mật khẩu, mã. Trả `accessToken` và `refreshToken`.
4. Bấm **Authorize**, dán `accessToken`, rồi gọi `GET /v1/me`.

| Mã lỗi | App cần làm |
|---|---|
| `validation_failed` | Báo lỗi ở từng ô trong `fields` |
| `invalid_credentials` | Sai email hoặc mật khẩu |
| `email_not_verified` | Mở màn hình nhập mã, gọi `/auth/resend-code` |
| `invalid_code` | Mã sai, hết hạn hoặc nhập sai quá 5 lần: gửi lại mã |
| `unauthorized` | Gọi `/auth/refresh` rồi thử lại |
| `session_expired` | Yêu cầu đăng nhập lại |
| `wrong_password` | Sai mật khẩu khi xóa tài khoản |
| `too_many_requests` | Đợi rồi thử lại, tối đa 15 phút |

Giới hạn tần suất được đếm trong bộ nhớ, nên chỉ đúng khi chạy một máy chủ API.

## Kiểm tra

```bash
npm run typecheck
npm run lint
npm test
npm run test:e2e
```

`test:e2e` xóa dữ liệu trong database `qlct_test`, không đụng tới `qlct`.

## Đổi database

Sửa `prisma/schema.prisma`, rồi chạy `npm run db:migrate -- --name ten_thay_doi`. Không sửa migration đã phát hành.
