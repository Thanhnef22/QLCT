# Triển khai lên Render

Giá Render ngày 27/12/2026: máy chủ API 7 USD/tháng, database 6 USD/tháng, chưa kể dung lượng (0,30 USD/GB). Bản thử nghiệm tốn thêm chừng đó nếu bạn dùng.

Không dùng gói miễn phí cho bản chạy thật: database bị xóa sau 30 ngày, không có sao lưu, và máy chủ không gửi được email qua cổng 465/587.

## 1. Chuẩn bị

- [ ] Tên miền, ví dụ `example.com`.
- [ ] Dịch vụ gửi email có SMTP (Resend, Brevo, Postmark…). Xác minh tên miền ở đó và thêm bản ghi SPF, DKIM, DMARC, nếu không thư dễ vào mục rác.
- [ ] Tài khoản Render, có thẻ thanh toán.
- [ ] Tài khoản Sentry, tạo hai dự án: Node.js cho API, Flutter cho app. Có thể bỏ qua lúc đầu.
- [ ] Code đã được gộp vào nhánh `main`.

## 2. Tạo máy chủ

Trên Render: **New > Blueprint**, chọn repo này. Render đọc `render.yaml` và hỏi các giá trị:

| Biến | Giá trị |
|---|---|
| `SMTP_URL` | `smtp://tên:mật-khẩu@máy-chủ:587`. Ký tự đặc biệt trong mật khẩu phải mã hóa kiểu URL (`@` thành `%40`) |
| `MAIL_FROM` | `QLCT <no-reply@example.com>` |
| `CONTACT_EMAIL` | Email bạn đọc hằng ngày, hiện công khai trên trang web |
| `SENTRY_DSN` | DSN của dự án Node.js, hoặc để trống |

`AUTH_SECRET` được Render tự sinh. Đừng đổi: đổi là mọi người bị đăng xuất.

Bản thử nghiệm (không bắt buộc): tạo thêm một Blueprint, đặt **Blueprint Path** là `render.staging.yaml`. Bản này tự triển khai khi CI trên `main` đạt.

## 3. Kiểm tra ngay sau khi triển khai

```bash
node scripts/check-deploy.mjs https://địa-chỉ-api
```

Làm theo hướng dẫn về `TRUST_PROXY_HOPS` mà lệnh in ra. **Đừng bỏ qua:** đặt sai thì mọi người dùng chung một bộ đếm chống dò mật khẩu, một người thử sai có thể khóa tất cả; hoặc kẻ xấu né được bộ đếm.

Rồi thử thật một lượt: đăng ký bằng email của bạn, xem thư có vào hộp thư đến không, xóa tài khoản đó ở `/delete-account`.

Gắn tên miền riêng ở **Settings > Custom Domains** trước khi phát hành app, vì địa chỉ API nằm cứng trong app đã cài.

## 4. Bật sao lưu hằng ngày

Render tự cho khôi phục về thời điểm bất kỳ trong 3 ngày (gói Hobby) hoặc 7 ngày (gói Pro). Để có bản sao 7 ngày trên gói Hobby, `.github/workflows/backup.yml` yêu cầu Render tạo thêm một bản mỗi ngày:

1. Render, **Account Settings > API Keys**: tạo khóa. Khóa này có toàn quyền trên tài khoản Render, đừng dán ở đâu khác.
2. GitHub, **Settings > Secrets and variables > Actions**: thêm secret `RENDER_API_KEY` và variable `RENDER_POSTGRES_ID` (dạng `dpg-...`, lấy từ địa chỉ trang database).
3. Tab **Actions > Sao lưu database > Run workflow**, rồi kiểm tra có bản mới ở trang **Recovery** của database trên Render.

GitHub tắt lịch chạy nếu repo công khai không có hoạt động trong 60 ngày, và gửi email báo. Khi đó bấm bật lại.

## 5. Phát hành bản mới

Chạy thật: trên Render bấm **Manual Deploy > Deploy latest commit**. Migration chạy trước; nếu lỗi thì bản cũ vẫn hoạt động.

Quay lại bản cũ: **Events > Rollback**. Rollback không hoàn tác migration, nên migration xóa hoặc đổi tên cột phải tách thành hai lần phát hành.

## 6. Khôi phục khi mất dữ liệu

Tập một lần trên Render trước khi phát hành app.

1. **Suspend** máy chủ API để không ai ghi thêm.
2. Trang **Recovery** của database: khôi phục về thời điểm trước sự cố. Render tạo một database **mới**.
3. **Bắt buộc**, trước khi API dùng database mới: mở **Shell** của máy chủ API (tạm Resume nếu cần) và chạy

   ```bash
   DATABASE_URL='<Internal Database URL của database mới>' npx prisma db execute --file scripts/after-restore.sql
   ```

   Thiếu bước này, điện thoại đã đồng bộ sẽ bỏ sót thay đổi mới. Chỉ chạy một lần.
4. Đổi `DATABASE_URL` của API sang database mới, triển khai lại, rồi chạy lại mục 3.
5. Xóa lại những tài khoản đã xóa sau thời điểm sao lưu, vì chúng sống lại cùng bản sao. Đối chiếu với database cũ nếu còn đọc được.
6. Sửa `RENDER_POSTGRES_ID` ở GitHub sang database mới.

Giao dịch tạo sau thời điểm sao lưu vẫn còn trên điện thoại đã ghi nó, nhưng không tự gửi lại lên máy chủ. Hãy báo người dùng.

## 7. Build app dùng máy chủ thật

```bash
flutter build appbundle --dart-define=API_URL=https://địa-chỉ-api --dart-define=SENTRY_DSN=<DSN của dự án Flutter>
```

## 8. Theo dõi

- Sentry: bật thông báo qua email khi có lỗi mới. Báo cáo chỉ có loại lỗi và vị trí trong mã.
- Một dịch vụ kiểm tra từ bên ngoài (UptimeRobot, Better Stack…) gọi `/v1/health` mỗi 5 phút.
- Chỉ chạy **một** máy chủ API: bộ đếm chống dò mật khẩu nằm trong bộ nhớ.
