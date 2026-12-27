# Backend giai đoạn 1: nền API

**Mục tiêu:** API NestJS khởi động được, có đủ bảng dữ liệu với ràng buộc ở database, một dạng lỗi thống nhất và kiểm tra tự động.

**Thiết kế:** `docs/superpowers/specs/2026-12-27-backend-api-design.md` (đã duyệt 27/12/2026)

**Công nghệ:** Node.js 22.12+, NestJS 12, Prisma 7, PostgreSQL 17, Vitest, Docker Compose.

## Ràng buộc chung
- Đường dẫn bắt đầu bằng `/v1`. Lỗi có dạng `{ code, message, fields?, current? }`.
- Tiền từ 1 đến 999.999.999.999 VND, kiểu `bigint`. ID là UUID. Ghi chú tối đa 500, tên danh mục 1–50 ký tự.
- Không in giá trị bí mật hay nội dung lỗi database ra nhật ký hoặc phản hồi.
- Bài kiểm thử chỉ chạy trên database có tên kết thúc bằng `_test`.

## Dễ sai nhất
- Giao dịch trỏ sang danh mục của người khác: database phải từ chối.
- Ngày giao dịch lệch một ngày do múi giờ.
- Xóa người dùng bị khóa ngoại chặn, hoặc để sót dữ liệu.
- Lỗi bất ngờ làm lộ email hay dữ liệu qua phản hồi.
- JSON hỏng hoặc quá lớn bị báo thành lỗi 500.

## Việc
- [x] **1. Cấu hình:** `src/config/env.ts` — `loadEnv(source?): Env`; thiếu biến thì dừng và chỉ nêu tên biến. Kiểm thử: `src/config/env.spec.ts`.
- [x] **2. Database:** `prisma/schema.prisma`, migration `20261227000000_init` kèm các `CHECK`; `PrismaService`. Kiểm thử: `test/schema.e2e-spec.ts`.
- [x] **3. Khung HTTP:** `ApiError`, `ApiErrorFilter`, `setupApp(app)`, `GET /v1/health`, tài liệu `/docs` tắt ở môi trường thật. Kiểm thử: `test/app.e2e-spec.ts`.
- [x] **4. Môi trường:** `docker-compose.yml`, `Dockerfile`, `.env.example`, `backend/README.md`.
- [x] **5. Kiểm tra tự động:** `.github/workflows/ci.yml`.
- [ ] **6. Chạy thử trên máy thật:** `docker compose up -d --wait`, `npx prisma migrate deploy`, `npm run test:e2e`, build Docker image.

## Khác với thiết kế
- Prisma 8 đã phát hành chính thức ngày 22/12/2026. Vẫn dùng Prisma 7 vì bản 8 còn quá mới; xem lại trước khi phát hành.

## Tiếp theo
Giai đoạn 2: tài khoản (đăng ký, xác minh email, đăng nhập, đổi token, quên mật khẩu, xóa tài khoản).
