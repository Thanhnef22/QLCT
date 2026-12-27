/** Dữ liệu hợp lệ để gửi lên API; `change` thay từng phần. */
export const category = (change: object = {}) => ({
  name: 'Cà phê',
  type: 'expense' as const,
  icon: 'local_cafe',
  color: '#8B7CFF',
  ...change,
});

export const transaction = (categoryId: string, change: object = {}) => ({
  categoryId,
  amount: 85_000,
  occurredOn: '2026-12-27',
  note: 'Bữa trưa',
  ...change,
});

export const budget = (categoryId: string, change: object = {}) => ({
  categoryId,
  month: '2026-12',
  limitAmount: 1_000_000,
  ...change,
});
