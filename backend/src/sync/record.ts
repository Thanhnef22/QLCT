import { HttpStatus } from '@nestjs/common';
import { z } from 'zod';
import { ApiError } from '../common/api-error';

export const idSchema = z.uuid().toLowerCase();
/** Khớp với ràng buộc trong database; vừa với số nguyên của JSON. */
export const amountSchema = z.int().min(1).max(999_999_999_999);

/** Phần chung của mọi bản ghi được đồng bộ. */
export const syncFields = (row: {
  id: string;
  revision: bigint;
  createdAt: Date;
  updatedAt: Date;
  deletedAt: Date | null;
}) => ({
  id: row.id,
  revision: Number(row.revision),
  createdAt: row.createdAt,
  updatedAt: row.updatedAt,
  deletedAt: row.deletedAt,
});

/** Không tồn tại và thuộc về người khác dùng chung một lỗi. */
export const notFound = () =>
  new ApiError(HttpStatus.NOT_FOUND, {
    code: 'not_found',
    message: 'Record does not exist',
    current: null,
  });

const conflict = (code: string, message: string) => (current: object | null) =>
  new ApiError(HttpStatus.CONFLICT, { code, message, current });

export const recordDeleted = conflict(
  'record_deleted',
  'Record has been deleted',
);
export const categoryInUse = conflict(
  'category_in_use',
  'Category is used by a transaction or budget',
);
export const categoryNotFound = conflict(
  'category_not_found',
  'Category does not exist or has been deleted',
);
export const categoryNotExpense = conflict(
  'category_not_expense',
  'Budgets are only for expense categories',
);
