# Backend riêng cho QLCT: NestJS + PostgreSQL

Trạng thái: **đã duyệt ngày 27/12/2026**. Mục ghi *(đề xuất)* là lựa chọn của người thiết kế, chủ dự án đã duyệt chung.

## 1. Mục tiêu

Thay Firebase bằng API tự viết, đủ chất lượng để phát hành trên Google Play rồi App Store. Người dùng vẫn đăng nhập, ghi thu chi, đặt ngân sách và xem báo cáo như hiện nay, kể cả khi mất mạng.

**Có trong bản đầu**
- Đăng ký, xác minh email, đăng nhập, quên mật khẩu, đăng xuất, xóa tài khoản.
- Danh mục, giao dịch, ngân sách, đồng bộ nhiều thiết bị, ghi khi ngoại tuyến.
- Trang web: chính sách quyền riêng tư, yêu cầu xóa tài khoản.
- Triển khai thật, sao lưu, theo dõi lỗi, kiểm thử tự động.

**Để sau bản đầu** *(đề xuất)*: ví và chuyển tiền, xuất PDF/XLSX, thông báo (thiết kế 27/9, chưa làm trong code); giao dịch định kỳ; đăng nhập Google/Apple.

**Không làm**: ảnh hóa đơn, kết nối ngân hàng, thanh toán trong app, trang quản trị.

**Coi là thất bại nếu**: người này đọc được dữ liệu người kia; giao dịch ghi khi mất mạng bị mất âm thầm; giao diện hiện có phải viết lại.

## 2. Các phương án đã xem xét

| Phương án | Đánh đổi | Kết quả |
|---|---|---|
| A. Hoàn thiện Firebase | Nhanh nhất, phụ thuộc Google | Không chọn |
| **B. NestJS + PostgreSQL** | Chủ động và thể hiện kỹ năng backend; phải tự lo bảo mật, vận hành, ngoại tuyến | **Chủ dự án chọn** |
| C. Supabase | Đổi nền tảng nhưng vẫn phải viết lại phần dữ liệu | Không chọn |

Thiết kế này thay thế các quyết định "không thêm backend" và "không thêm SQLite" trong thiết kế ngày 27/9.

## 3. Kiến trúc

```text
Flutter app
  màn hình -> FinanceRepository -> SQLite trên máy (Drift)
                                     |  hàng đợi thay đổi
                                     v
                                  SyncEngine --HTTPS--> NestJS API --> PostgreSQL
                                                           |-> dịch vụ email
```

- App luôn đọc và ghi vào SQLite trước; SyncEngine gửi và nhận thay đổi ở nền.
- Cùng một repo: Flutter giữ ở thư mục gốc, API ở `backend/`. *(đề xuất)*
- API là một ứng dụng duy nhất, chia module: `auth`, `users`, `categories`, `transactions`, `budgets`, `sync`, `mail`, `health`.
- Công nghệ *(đề xuất)*: Node.js 22, NestJS 12, Prisma 7 (Prisma 8 mới ra ngày 22/12/2026, chưa dùng vội), PostgreSQL 17, Docker Compose khi phát triển, Mailpit để xem email thử.
- Không dùng Redis hay microservice; quy mô bản đầu chưa cần.

## 4. Dữ liệu

Tiền là số nguyên VND (`bigint`, từ 1 đến 999.999.999.999). Mọi ID là UUID; bản ghi tạo từ app dùng ID do app sinh để gửi lại không bị trùng.

| Bảng | Cột chính |
|---|---|
| `users` | `id`, `email` (chữ thường, duy nhất), `password_hash`, `full_name`, `email_verified_at`, `last_revision` |
| `sessions` | `id`, `user_id`, `token_hash`, `previous_token_hash`, `rotated_at`, `expires_at`, `revoked_at` |
| `email_codes` | `user_id`, `purpose` (verify/reset/delete), `code_hash`, `attempts`, `expires_at`, `used_at` |
| `categories` | `id`, `user_id`, `name` (1–50), `type` (income/expense), `icon`, `color` |
| `transactions` | `id`, `user_id`, `category_id`, `amount`, `occurred_on` (date), `note` (tối đa 500) |
| `budgets` | `id`, `user_id`, `category_id`, `month` (YYYY-MM), `limit_amount` |

- Ba bảng tài chính có thêm `created_at`, `updated_at`, `deleted_at`, `revision`.
- Khóa ngoại danh mục gồm cả `user_id`, nên database cũng chặn việc trỏ sang danh mục của người khác.
- `occurred_on` chỉ lưu ngày vì app chỉ cho chọn ngày; tránh lệch ngày theo múi giờ. Thứ tự trong ngày theo `created_at`.
- Loại thu/chi lấy từ danh mục, không lưu lặp trong giao dịch. **Thay đổi hành vi:** đổi tên danh mục thì giao dịch cũ cũng hiện tên mới. *(đề xuất)*
- ID ngân sách sinh cố định từ danh mục + tháng (UUID v5), nên hai máy cùng tạo một ngân sách sẽ gộp làm một.
- Chỉ mục: `(user_id, revision)` cho cả ba bảng; `(user_id, occurred_on)` cho giao dịch.

**Quy tắc giữ nguyên:** không xóa hoặc đổi loại danh mục đang được dùng; ngân sách chỉ dành cho danh mục chi; tài khoản mới có 13 danh mục mặc định, nay do server tạo.

## 5. API `/v1`

| Phương thức | Đường dẫn | Việc |
|---|---|---|
| POST | `/auth/register`, `/auth/verify-email`, `/auth/resend-code` | Tạo và kích hoạt tài khoản |
| POST | `/auth/login`, `/auth/refresh`, `/auth/logout` | Phiên đăng nhập |
| POST | `/auth/forgot-password`, `/auth/reset-password` | Đặt lại mật khẩu |
| GET, PATCH | `/me` | Xem, đổi tên |
| DELETE | `/me` | Xóa tài khoản, cần nhập lại mật khẩu |
| POST | `/account-deletion/request`, `/account-deletion/confirm` | Xóa từ trang web bằng mã gửi qua email |
| PUT, DELETE | `/categories/{id}`, `/transactions/{id}`, `/budgets/{id}` | Tạo/sửa, xóa; gọi lại nhiều lần vẫn an toàn |
| GET | `/sync?since={revision}&limit=500` | Lấy thay đổi sau một mốc |
| GET | `/health` | Kiểm tra API và database |

Lỗi có dạng `{ "code", "message", "fields?", "current?" }`; app dịch `code` sang tiếng Việt. Tài liệu OpenAPI tự sinh, chỉ mở ở môi trường phát triển và thử nghiệm.

Không có API báo cáo ở bản đầu: app tính từ SQLite bằng hàm thống kê sẵn có nên xem được khi mất mạng.

## 6. Đăng nhập và bảo mật

- Mật khẩu tối thiểu 8 ký tự (hiện là 6), băm bằng Argon2id.
- Token truy cập sống 15 phút. Token làm mới sống 60 ngày, đổi sau mỗi lần dùng, server chỉ lưu bản băm.
- Token cũ dùng lại trong 30 giây được chấp nhận để tránh đăng xuất oan khi rớt mạng; sau đó coi là bị lộ và hủy phiên.
- Phải xác minh email trước lần đăng nhập đầu. Mã 6 số, hết hạn sau 10 phút, sai tối đa 5 lần.
- Đăng ký và quên mật khẩu trả cùng một phản hồi dù email có tồn tại hay không; nội dung chi tiết nằm trong email.
- Đặt lại mật khẩu sẽ hủy mọi phiên.
- Giới hạn tần suất theo IP và email ở các đường dẫn `/auth` và xóa tài khoản.
- `user_id` luôn lấy từ token, không nhận từ app. Bản ghi của người khác trả về 404.
- App lưu token trong Keychain/Keystore. Nhật ký không ghi mật khẩu, token, mã, số tiền hay ghi chú.
- Khóa bí mật chỉ nằm trong biến môi trường, không commit.

## 7. Ngoại tuyến và đồng bộ

**Gửi đi.** Mỗi thao tác ghi vào SQLite và hàng đợi trong cùng một giao dịch, rồi giao diện cập nhật ngay. Hàng đợi gửi tuần tự: danh mục mới luôn đến trước giao dịch dùng nó.

**Nhận về.** Mỗi thay đổi trên server khóa dòng `users`, tăng `last_revision` và gắn số đó cho bản ghi. App hỏi "có gì sau mốc N", lưu trang dữ liệu và mốc mới trong cùng một giao dịch. Bản ghi đang có thay đổi chờ gửi thì không bị ghi đè.

**Khi xung đột**
- Hai máy cùng sửa: thay đổi đến server sau được giữ.
- Đã xóa rồi máy khác sửa: vẫn là đã xóa. Riêng ngân sách được tạo lại nếu app gửi yêu cầu tạo mới.
- Server từ chối (ví dụ xóa danh mục mà máy khác vừa dùng): API trả bản hiện tại trong `current`; app khôi phục và báo rõ lý do.

**Khi lỗi**
- Mất mạng hoặc lỗi 5xx: giữ trong hàng đợi, thử lại với khoảng chờ tăng dần.
- 401: làm mới token rồi gửi lại. Phiên hết hạn: yêu cầu đăng nhập, vẫn giữ dữ liệu chờ gửi.
- 4xx khác: đưa thay đổi ra khỏi hàng đợi, khôi phục và báo người dùng.

Đồng bộ chạy khi mở app, có mạng lại, sau khi ghi và khi kéo để tải lại. Không hứa đồng bộ khi app đã tắt. Đăng xuất xóa dữ liệu trên máy; nếu còn thay đổi chưa gửi thì cảnh báo trước. Lần đăng nhập đầu trên máy mới cần có mạng.

Bản ghi đã xóa giữ lại dấu xóa, nhưng xóa số tiền và ghi chú trên server.

## 8. Thay đổi trong app Flutter

- Giữ chữ ký công khai của `FinanceRepository`, thay phần bên trong. Các màn hình đã nhận repository từ ngoài nên thay đổi ít.
- `AuthService` đang được tạo thẳng trong trang chủ, đăng nhập, đăng ký và `AuthGate`; chuyển sang truyền từ ngoài.
- Bỏ `fromDoc`, thay bằng chuyển đổi từ SQLite/JSON. Hàm thống kê, quy tắc ngân sách và giao diện giữ nguyên.
- Trang chủ và báo cáo truy vấn theo tháng thay vì đọc toàn bộ.
- Thêm màn hình nhập mã xác minh, đặt lại mật khẩu, xóa tài khoản. Banner phân biệt "đang chờ đồng bộ" và "đồng bộ lỗi".
- Gỡ các gói Firebase khi API đã thay thế xong. Mục tiêu là Android và iOS; không duy trì bản Web/Windows. *(đề xuất)*

**Dữ liệu Firebase cũ:** không chuyển sang; người dùng đăng ký lại. *(đề xuất, đúng nếu hiện chỉ có tài khoản thử)*

## 9. Vận hành

- Máy chủ *(đề xuất)*: Render, khu vực Singapore, triển khai bằng Docker. Có thể chuyển sang VPS vì mọi thứ nằm trong Docker.
- Ba môi trường: máy cá nhân, thử nghiệm, chạy thật; database và khóa riêng.
- GitHub Actions kiểm tra mỗi lần đẩy code. Bản chạy thật cần bấm duyệt; migration chạy trước khi đổi phiên bản.
- Sao lưu hằng ngày, giữ 7 ngày, và phải khôi phục thử thành công một lần trước khi phát hành.
- Sentry theo dõi lỗi app và API, đã lọc dữ liệu tài chính.
- Tác vụ hằng ngày dọn mã và phiên hết hạn.

## 10. Điều kiện lên store

- Mã app riêng thay `com.example.flutter_qlct`, khóa ký riêng, tên và biểu tượng app.
- Xóa tài khoản trong app và trên web. Dữ liệu bị xóa ngay; bản sao lưu hết hạn sau 7 ngày, có nêu trong chính sách.
- Khai báo Data safety (Google) và App Privacy (Apple).
- Tài khoản mẫu đã xác minh cho người duyệt app.
- iOS cần máy Mac hoặc dịch vụ build trên cloud và tài khoản Apple Developer.

## 11. Kiểm thử

- API: chạy với PostgreSQL thật trong Docker, không giả lập database.
- Với **mọi** đường dẫn dữ liệu: người B không đọc, sửa, xóa được dữ liệu người A.
- Đăng nhập: đổi token, dùng lại token cũ, mã hết hạn, nhập sai quá số lần.
- Đồng bộ: gửi lặp, mất phản hồi giữa chừng, hai máy cùng sửa, ghi ngoại tuyến rồi có mạng, server từ chối.
- App: giữ các bài kiểm thử giao diện hiện có; thêm kiểm thử SQLite, SyncEngine và một luồng đầy đủ trên máy ảo Android.

## 12. Thứ tự thực hiện

1. **Nền API:** khung dự án, database, Docker, kiểm tra tự động.
2. **Tài khoản:** đăng ký đến xóa tài khoản, email.
3. **Dữ liệu và đồng bộ:** danh mục, giao dịch, ngân sách, `/sync`.
4. **App:** SQLite, SyncEngine, thay Firebase, màn hình mới.
5. **Triển khai:** thử nghiệm, chạy thật, sao lưu, theo dõi, trang web.
6. **Phát hành:** Google Play, sau đó App Store.

Mỗi giai đoạn có kế hoạch riêng và chạy được trước khi sang giai đoạn sau. App vẫn dùng Firebase đến hết giai đoạn 3.

## 13. Chủ dự án cần quyết định

| Việc | Cần trước |
|---|---|
| Firebase có dữ liệu thật cần giữ không? | Duyệt thiết kế |
| Tên miền (cho email, API, trang web) | Giai đoạn 5 |
| Chi phí máy chủ hằng tháng | Giai đoạn 5 |
| Mã app chính thức, tên app | Giai đoạn 6 |
| Tài khoản Google Play, Apple Developer | Giai đoạn 6 |
