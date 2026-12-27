# QLCT backend

API cho ứng dụng quản lý chi tiêu. Thiết kế: `../docs/superpowers/specs/2026-12-27-backend-api-design.md`.

Hiện có giai đoạn 1 (khung API, database), giai đoạn 2 (tài khoản) và giai đoạn 3 (danh mục, giao dịch, ngân sách, đồng bộ). App Flutter đã dùng API này từ giai đoạn 4. Đưa lên máy chủ thật: xem `DEPLOY.md`.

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
| http://localhost:3000/privacy | Chính sách quyền riêng tư, nội dung ở `pages/` |
| http://localhost:3000/delete-account | Trang xóa tài khoản |
| http://localhost:8025 | Hộp thư thử: mọi email API gửi đi khi phát triển |

## Thử luồng tài khoản

Mở http://localhost:3000/docs, bấm **Try it out** ở từng đường dẫn:

1. `POST /v1/auth/register` với email, mật khẩu (từ 8 ký tự), họ tên. Trả 204.
2. Lấy mã 6 số ở http://localhost:8025.
3. `POST /v1/auth/verify-email` với email, mật khẩu, mã. Trả `accessToken` và `refreshToken`.
4. Bấm **Authorize**, dán `accessToken`, rồi gọi `GET /v1/me`.

## Thử dữ liệu và đồng bộ

Sau khi **Authorize**:

1. `GET /v1/sync` trả 13 danh mục mặc định và mốc `revision`.
2. `PUT /v1/transactions/{id}` với `id` là một UUID bất kỳ do app sinh:
   `{"categoryId": "<id danh mục>", "amount": 85000, "occurredOn": "2026-12-27", "note": "Bữa trưa"}`
3. `GET /v1/sync?since=13` chỉ trả giao dịch vừa tạo.
4. `DELETE /v1/transactions/{id}` trả 204. Lần đồng bộ sau thấy bản ghi đó có `deletedAt`.

`PUT` thay toàn bộ bản ghi, tạo mới nếu chưa có. Gửi lại `PUT` hay `DELETE` khi mất phản hồi đều an toàn.

**Ngân sách:** `id` là UUID v5 với không gian tên là ID danh mục và tên là tháng (`2026-12`). Gửi `"create": true` khi người dùng bấm tạo mới, để dựng lại ngân sách đã xóa trước đó.

**Quy tắc cho app khi đồng bộ:**

- Gọi `/sync?since=<mốc đã lưu>`, lưu dữ liệu và `revision` trong cùng một giao dịch SQLite, lặp lại khi `hasMore` còn đúng.
- Chỉ lấy mốc từ `/sync`. Không dùng `revision` trong phản hồi của `PUT` làm mốc: giữa hai lần có thể có thay đổi từ máy khác.
- Giao dịch có thể đến trước danh mục của nó một trang, khi danh mục vừa được sửa. Đừng báo lỗi trước khi nhận hết các trang.

## Mã lỗi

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
| `not_found` | Server không có bản ghi: bỏ bản trên máy |
| `record_deleted` | Đã bị xóa từ máy khác: bỏ thay đổi |
| `category_in_use` | Danh mục còn giao dịch hoặc ngân sách: khôi phục, báo người dùng |
| `category_not_found` | Danh mục đã bị xóa: khôi phục, yêu cầu chọn danh mục khác |
| `category_not_expense` | Ngân sách chỉ dành cho danh mục chi |

Khi từ chối một thay đổi dữ liệu (năm mã cuối), API kèm `current`: bản hiện tại trên server, hoặc `null` nếu không có. App ghi đè bản trên máy bằng `current`.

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
