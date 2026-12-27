# Giai đoạn 5: triển khai

**Mục tiêu:** chủ dự án tạo được bản chạy thật chỉ bằng cách làm theo `backend/DEPLOY.md`; có sao lưu, theo dõi lỗi, trang quyền riêng tư và trang xóa tài khoản.

**Thiết kế:** `docs/superpowers/specs/2026-12-27-backend-api-design.md`, mục 9, 10 và 13 (đã duyệt 27/12/2026)

**Thêm:** `@sentry/node` (API), `sentry` (app).

## Quyết định thêm khi làm
| Việc | Cách làm | Vì sao |
|---|---|---|
| Trang web | API tự phục vụ `/privacy` và `/delete-account` | Không cần thêm máy chủ, tên miền hay CORS |
| Email liên hệ | Biến `CONTACT_EMAIL` bắt buộc | Không thể lỡ phát hành trang với địa chỉ mẫu |
| Báo lỗi | Chỉ gửi loại lỗi, mã lỗi và vị trí trong mã | Thông điệp lỗi database có thể chứa email, số tiền, ghi chú |
| Báo lỗi từ app | Gói `sentry` thuần Dart, không dùng `sentry_flutter` | Phần Android của `sentry_flutter` gửi dữ liệu không qua bộ lọc; tắt nó thì báo cáo mất âm thầm (đã gặp khi thử) |
| Sao lưu | GitHub Actions gọi Render tạo bản xuất mỗi ngày; Render giữ 7 ngày | Dữ liệu không đi qua repo công khai; gói Hobby chỉ khôi phục được trong 3 ngày |
| Sau khi khôi phục | Cộng 1 tỷ vào mọi `revision` | Mốc đồng bộ của app có thể đã vượt database cũ; cộng thêm để mọi máy tải lại từ đầu |
| Thử nghiệm và chạy thật | Hai tệp Blueprint riêng | Chủ dự án chọn trả tiền cho một hay cả hai |
| Số lớp proxy của Render | Đo bằng `scripts/check-deploy.mjs` | Tài liệu Render không nêu; đặt sai thì mọi người dùng chung một bộ đếm chống dò mật khẩu |

## Dễ sai nhất
- Lỗi gửi cho Sentry mang theo dữ liệu người dùng.
- Khôi phục database xong, app bỏ sót thay đổi mới.
- Trang web bị chính sách CSP chặn script.
- Khôi phục làm sống lại tài khoản đã xóa.

## Việc
- [x] **1. Trang web.** Kiểm thử: `test/pages.e2e-spec.ts`.
- [x] **2. Theo dõi lỗi.** Kiểm thử: `src/common/error-reporting.spec.ts`, `test/error_reporting_test.dart`.
- [x] **3. Sao lưu, khôi phục.** Kiểm thử: `test/restore.e2e-spec.ts` và diễn tập với `pg_dump`.
- [x] **4. Cấu hình Render, hướng dẫn.**

## Đã kiểm tra
- API: 15 kiểm thử đơn vị, 107 kiểm thử với PostgreSQL thật. App: 110 kiểm thử và luồng đầy đủ trên máy ảo Android.
- Diễn tập trên máy bằng image thật: migration, `pg_dump`, khôi phục sang database mới, `after-restore.sql`.
- Trang xóa tài khoản: thao tác thật trong trình duyệt, cả mã sai và mã đúng.
- Báo lỗi từ Android tới máy nhận thử: có loại lỗi và vị trí, không có thông điệp.

## Chưa làm
- Chưa triển khai lên Render: cần tài khoản, thẻ thanh toán, tên miền và dịch vụ email của chủ dự án.
- Vì vậy chưa chạy thật: hai tệp Blueprint, `backup.yml`, số lớp proxy, khôi phục trên Render.

## Tiếp theo
Giai đoạn 6: mã app, khóa ký, liên kết chính sách trong app, khai báo cho Google Play.
