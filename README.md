# QLCT

App quản lý chi tiêu viết bằng Flutter. Dữ liệu lưu trên máy bằng SQLite và tự đồng bộ với API trong `backend/`.

## Chạy khi phát triển

1. Chạy API theo `backend/README.md`.
2. Mở máy ảo Android rồi chạy `flutter run`. App mặc định gọi `http://10.0.2.2:3000`, tức cổng 3000 của máy tính.

Điện thoại thật cắm qua USB: chạy `adb reverse tcp:3000 tcp:3000`, rồi `flutter run --dart-define=API_URL=http://localhost:3000`.

Sau khi sửa bảng trong `lib/data/database.dart`, chạy `dart run build_runner build`.

## Kiểm thử

- `flutter analyze` và `flutter test`: không cần API.
- `flutter test integration_test`: cần máy ảo Android, API và Mailpit đang chạy.

## Bản phát hành

`flutter build appbundle --dart-define=API_URL=https://địa-chỉ-api`. App không mở nếu thiếu địa chỉ HTTPS.
