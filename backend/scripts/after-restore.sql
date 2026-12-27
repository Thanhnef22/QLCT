-- Chạy trên database vừa khôi phục, TRƯỚC khi cho API kết nối.
-- Mốc đồng bộ trên điện thoại có thể đã vượt bản sao lưu; cộng 1 tỷ vào mọi mốc
-- để mỗi điện thoại tải lại toàn bộ, theo đúng thứ tự cũ.
BEGIN;
UPDATE categories SET revision = revision + 1000000000;
UPDATE transactions SET revision = revision + 1000000000;
UPDATE budgets SET revision = revision + 1000000000;
UPDATE users SET last_revision = last_revision + 1000000000;
COMMIT;
