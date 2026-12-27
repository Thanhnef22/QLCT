# Hệ thiết kế QLCT: Even Keel

Dựa trên mẫu [Even Keel](https://stringers.io/styles/cards/even-keel.md) của Stringers (giấy phép MIT), chuyển từ chia tiền nhóm sang thu chi cá nhân. Ý chính: **tiền bạc nhẹ nhàng, nhìn là hiểu**; chiếc cân nghiêng cho biết tháng này dư hay hụt.

## Thay đổi so với mẫu gốc
- **Màu thành viên → màu danh mục.** Màu người dùng chọn cho danh mục dùng ở ô biểu tượng và thanh phân bổ.
- **"Bạn nợ / được trả" → chi / thu.** Bên trái cân là chi, bên phải là thu.
- **Xu lẻ → ký hiệu ₫.** VND không có xu, nên ₫ được làm nhỏ (56%) và mờ.
- **SF Pro Rounded → Nunito** (đủ dấu tiếng Việt, chữ số rộng bằng nhau). SF Pro → Inter.
- **Chữ thu, chi và chữ phụ ở nền sáng đậm hơn mẫu** để đạt tương phản 4,5:1. Thanh và khối vẫn dùng màu gốc.
- Trường nhập có viền mảnh để thấy được trên nền sáng.

## Nguồn duy nhất
Màu, chữ, bo góc ở `lib/app/app_theme.dart`. Màu có nghĩa tài chính lấy từ `AppPalette.of(context)`. Không viết mã màu trong màn hình.

| Vai trò | Sáng | Tối |
|---|---|---|
| Nền | `#F5F3EE` | `#100F1C` |
| Thẻ | `#FFFFFF` | `#1C1A30` |
| Rãnh | `#ECE9E1` | `#2E2B47` |
| Mực: chữ chính, nút ở màn con | `#17152B` | `#F4F2FA` |
| Hành động (iris) | `#5B4BFF` | nền nút `#5B4BFF`, chữ `#9A8FFF` |
| Thu: chữ / khối | `#0A7A4B` / `#0FA968` | `#4BE3A4` |
| Chi: chữ / khối | `#C23A28` / `#F0503C` | `#FF8B7A` |

## Quy tắc
- Cả app chỉ có một thẻ mực: `BalanceHero` ở Trang chủ.
- Iris chỉ dành cho hành động và cột hiện tại của biểu đồ. Không dùng màu thu/chi cho nút, trừ thao tác xóa.
- Màu thu/chi luôn đi kèm dấu `+`/`-` và một từ ("Thu", "Chi").
- Nunito cho số tiền, tiêu đề, nút. Inter cho phần còn lại. Số lớn dùng `MoneyText` để tự thu nhỏ.
- Thẻ không viền. Bo góc: cân 34, thẻ 30, danh sách 28, ô nhập 18; nút là viên tròn đầu.
- Danh sách nằm trong một `FinanceCard.list`, dòng kẻ bắt đầu từ phần chữ.
- Tab dùng `tabAppBar` và `AppDock`; màn con dùng `innerAppBar` và một `DockButton` hoặc nút iris ở đáy.
- Lề màn 20. Vùng chạm tối thiểu 44. Cuối danh sách chừa `dockClearance`.
- Trống và lỗi dùng `MessagePanel`; xóa luôn hỏi lại bằng `confirmDelete`.
