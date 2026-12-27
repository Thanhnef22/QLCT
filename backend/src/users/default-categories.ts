import type { CategoryType } from '../generated/prisma/client';

/** Danh mục có sẵn của tài khoản mới. Biểu tượng có trong `lib/finance/finance_visuals.dart`. */
export const DEFAULT_CATEGORIES: readonly {
  name: string;
  icon: string;
  color: string;
  type: CategoryType;
}[] = [
  { name: 'Ăn uống', icon: 'restaurant', color: '#FF796B', type: 'expense' },
  { name: 'Mua sắm', icon: 'shopping_bag', color: '#8B7CFF', type: 'expense' },
  {
    name: 'Di chuyển',
    icon: 'directions_car',
    color: '#F5B84B',
    type: 'expense',
  },
  { name: 'Giải trí', icon: 'movie', color: '#659BE8', type: 'expense' },
  { name: 'Hóa đơn', icon: 'receipt_long', color: '#48BFA6', type: 'expense' },
  {
    name: 'Sức khỏe',
    icon: 'medical_services',
    color: '#F28BAC',
    type: 'expense',
  },
  { name: 'Giáo dục', icon: 'school', color: '#6EAADE', type: 'expense' },
  { name: 'Khác', icon: 'more_horiz', color: '#84939A', type: 'expense' },
  { name: 'Lương', icon: 'payments', color: '#18B892', type: 'income' },
  { name: 'Thưởng', icon: 'redeem', color: '#E6AE49', type: 'income' },
  { name: 'Đầu tư', icon: 'trending_up', color: '#5FA8D3', type: 'income' },
  { name: 'Kinh doanh', icon: 'storefront', color: '#8C9AE8', type: 'income' },
  { name: 'Khác', icon: 'more_horiz', color: '#84939A', type: 'income' },
];
