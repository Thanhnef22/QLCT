import { createHash } from 'node:crypto';

/** Hai máy cùng tạo ngân sách cho một danh mục và tháng sẽ ra cùng một ID. */
export const budgetId = (categoryId: string, month: string): string =>
  uuidV5(categoryId, month);

/** RFC 9562, mục 5.5. */
export function uuidV5(namespace: string, name: string): string {
  const bytes = createHash('sha1')
    .update(Buffer.from(namespace.replaceAll('-', ''), 'hex'))
    .update(name)
    .digest()
    .subarray(0, 16);
  bytes[6] = (bytes[6] & 0x0f) | 0x50;
  bytes[8] = (bytes[8] & 0x3f) | 0x80;
  return bytes
    .toString('hex')
    .replace(/^(.{8})(.{4})(.{4})(.{4})/, '$1-$2-$3-$4-');
}
