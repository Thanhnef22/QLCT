# Backend giai đoạn 3: dữ liệu và đồng bộ

**Mục tiêu:** app tạo, sửa, xóa được danh mục, giao dịch, ngân sách, và nhiều thiết bị nhận đủ thay đổi của nhau qua `/sync`.

**Thiết kế:** `docs/superpowers/specs/2026-12-27-backend-api-design.md`, mục 4, 5 và 7 (đã duyệt 27/12/2026)

**Thêm vào:** không thêm gói nào, không đổi database.

## Ràng buộc chung
- `user_id` luôn lấy từ token. Bản ghi của người khác trả 404, giống bản ghi không tồn tại.
- Mỗi thay đổi khóa dòng `users`, tăng `last_revision` và gắn số đó cho bản ghi, trong cùng một giao dịch database.
- Tiền là số nguyên từ 1 đến 999.999.999.999. Ngày là `YYYY-MM-DD`, từ năm 2000 đến 2100 như app.
- Xóa là đánh dấu `deletedAt`, đồng thời bỏ số tiền và ghi chú.

## Quyết định thêm khi làm
| Việc | Cách làm | Vì sao |
|---|---|---|
| Thay đổi bị từ chối | Trả 409 hoặc 404 kèm `current`: bản trên server, hoặc `null` nếu server không có | App biết phải khôi phục về đâu |
| Sửa bản ghi đã xóa | 409 `record_deleted`, `current` là bản đã xóa | Thiết kế: đã xóa thì vẫn là đã xóa, nhưng người dùng phải được báo |
| Ghi giao dịch vào danh mục vừa bị máy khác xóa | 409 `category_not_found` | Không để giao dịch trỏ vào danh mục đã mất |
| Tạo lại ngân sách đã xóa | App gửi `create: true` khi người dùng bấm tạo mới | ID ngân sách cố định, nên server không tự phân biệt được tạo mới với sửa |
| ID ngân sách | UUID v5, không gian tên là ID danh mục, tên là tháng. Server tính lại và từ chối ID sai | Không cần thêm hằng số chung giữa app và server; cũng chặn đổi danh mục hoặc tháng |
| Đọc `/sync` | Đọc ba bảng trong cùng một ảnh chụp database | Nếu đọc lần lượt, thay đổi xen giữa có thể bị bỏ qua vĩnh viễn |
| Xóa | Trả 204, xóa lại lần nữa vẫn 204 | Mất phản hồi rồi gửi lại không báo lỗi oan |

## Dễ sai nhất
- `/sync` nhảy qua một thay đổi đang ghi dở: máy kia không bao giờ nhận được.
- Xóa danh mục đúng lúc máy khác ghi giao dịch vào danh mục đó.
- Người này sửa được hoặc dò ra bản ghi của người kia.
- Gửi lại yêu cầu cũ làm sống lại bản ghi đã xóa.
- Ngày bị lệch vì múi giờ.

## Việc
- [x] **1. Danh mục:** `ChangesService.run`, `PUT`/`DELETE /categories/{id}`. Kiểm thử: `test/finance.e2e-spec.ts`.
- [x] **2. Giao dịch:** `PUT`/`DELETE /transactions/{id}`. Cùng tệp kiểm thử.
- [x] **3. Ngân sách:** `budgetId(categoryId, month)`, `PUT`/`DELETE /budgets/{id}`. Kiểm thử thêm: `src/budgets/budget-id.spec.ts`.
- [x] **4. Đồng bộ:** `GET /sync`. Kiểm thử: `test/sync.e2e-spec.ts`.
- [x] **5. Phá thử** các cơ chế trên để chắc bài kiểm thử phát hiện được.
- [x] **6. Chạy thử trên máy thật** và cập nhật README.

## Đã kiểm tra
- 13 bài đơn vị và 100 bài với PostgreSQL 17 thật đều đạt. Phá thử 28 chỗ: lần đầu lọt 3, đã siết lại bài kiểm thử, giờ cả 28 đều bị phát hiện.
- Chạy server thật với hai thiết bị: ghi, đồng bộ, xóa, từ chối đúng. 600 lần ghi mất 3,8 giây; đồng bộ lần đầu 615 bản ghi mất 32 ms.

## Chưa làm
- App chưa dùng các API này: giai đoạn 4.
- Khôi phục database từ bản sao lưu sẽ kéo lùi `last_revision`, làm máy đã đồng bộ xa hơn bỏ sót thay đổi mới. Quy trình khôi phục ở giai đoạn 5 phải xử lý.
- Chưa giới hạn tần suất cho API dữ liệu; thiết kế chỉ yêu cầu ở `/auth` và xóa tài khoản.

## Tiếp theo
Giai đoạn 4: SQLite, SyncEngine, thay Firebase, màn hình mới trong app.
