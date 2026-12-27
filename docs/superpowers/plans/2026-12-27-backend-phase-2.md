# Backend giai đoạn 2: tài khoản

**Mục tiêu:** đăng ký, xác minh email, đăng nhập, đổi token, quên mật khẩu, đổi tên và xóa tài khoản chạy được trọn vòng trên API.

**Thiết kế:** `docs/superpowers/specs/2026-12-27-backend-api-design.md`, mục 5, 6 và 9 (đã duyệt 27/12/2026)

**Thêm vào:** `@node-rs/argon2`, `@nestjs/jwt`, `@nestjs/throttler`, `nodemailer`. Database không đổi.

## Ràng buộc chung
- Mật khẩu 8–128 ký tự, Argon2id. Token truy cập 15 phút; token làm mới 60 ngày, đổi sau mỗi lần dùng, token cũ được nhận thêm 30 giây.
- Mã email 6 số, 10 phút, sai tối đa 5 lần. Database chỉ giữ bản băm của mã và token.
- Đăng ký, gửi lại mã, quên mật khẩu, yêu cầu xóa: luôn trả 204, dù email có tồn tại hay không.
- Nhật ký không có email, mật khẩu, token hay mã.

## Quyết định thêm khi làm
| Việc | Cách làm | Vì sao |
|---|---|---|
| Xác minh email | Phải gửi cả mật khẩu và mã | Người lạ có thể đăng ký bằng email của bạn với mật khẩu của họ, rồi chờ bạn nhập mã |
| Token mới sau khi đổi | Tính từ token cũ và khóa bí mật | Mất phản hồi rồi gửi lại trong 30 giây vẫn nhận đúng token cũ, không bị đăng xuất |
| Token truy cập | Mỗi yêu cầu kiểm tra phiên còn hiệu lực | Đăng xuất, đổi mật khẩu có tác dụng ngay, không phải đợi 15 phút |
| Gửi mã | Cách nhau 60 giây, tối đa 10 mã mỗi ngày cho mỗi loại | Chặn dội thư và đoán mã |
| Quên mật khẩu khi chưa xác minh | Đặt lại xong thì coi như đã xác minh | Nhận được mã đã chứng minh là chủ email |
| Mật khẩu | Chuẩn hóa Unicode NFC trước khi băm | Cùng chữ có dấu, Android và iPhone có thể gửi chuỗi khác nhau |
| Nội dung email | Không chèn họ tên | Người lạ có thể đăng ký email của người khác với "tên" là đường dẫn lừa đảo |

## Dễ sai nhất
- Hai yêu cầu đổi token cùng lúc làm người dùng bị đăng xuất.
- Đoán mã song song để vượt giới hạn 5 lần.
- Phản hồi hoặc thời gian phản hồi cho biết email đã đăng ký.
- Đăng nhập đúng lúc đang đặt lại mật khẩu: phiên cũ còn sống.
- Xóa tài khoản để sót dữ liệu, hoặc token cũ vẫn dùng được.

## Việc
- [x] **1. Nền:** thêm biến `AUTH_SECRET`, `SMTP_URL`, `MAIL_FROM`, `TRUST_PROXY_HOPS`; lỗi `validation_failed` kèm `fields`; `BackgroundTasks`. Kiểm thử: `src/config/env.spec.ts`.
- [x] **2. Email:** `MailService.sendCode(to, purpose, code)`, `sendAlreadyRegistered(to)`. Kiểm thử: `src/mail/mail.service.spec.ts`.
- [x] **3. Đăng ký và xác minh:** `EmailCodeService.issue/consume`, 13 danh mục mặc định. Kiểm thử: `test/auth.e2e-spec.ts`.
- [x] **4. Phiên:** `SessionService.open/refresh/revoke`, `AccessGuard`, đăng nhập, đăng xuất. Kiểm thử: `test/session.e2e-spec.ts`.
- [x] **5. Quên mật khẩu, `/me`, xóa tài khoản.** Kiểm thử: `test/account.e2e-spec.ts`.
- [x] **6. Giới hạn tần suất và dọn dẹp hằng ngày.** Kiểm thử: `test/limits.e2e-spec.ts`.
- [ ] **7. Chạy thử trên máy thật** với PostgreSQL và Mailpit trong Docker.

## Đã kiểm tra
- Kiểm thử đơn vị và kiểm thử với PostgreSQL 16 thật. Phá thử 12 cơ chế bảo mật, cả 12 đều bị bài kiểm thử phát hiện.
- Chạy bản build: gửi thư qua SMTP, xác minh, đăng nhập. Máy chủ thư hỏng thì chỉ ghi mã lỗi. Môi trường thật từ chối khóa mẫu và không gửi mã qua kết nối không mã hóa.

## Chưa làm
- Giới hạn tần suất dùng bộ nhớ của một tiến trình. Cần chuyển sang kho dùng chung nếu chạy nhiều máy chủ.
- Trang web xóa tài khoản: giai đoạn 5. Màn hình trong app: giai đoạn 4.

## Tiếp theo
Giai đoạn 3: danh mục, giao dịch, ngân sách và `/sync`.
