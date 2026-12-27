import type { User } from '../generated/prisma/client';

export interface Profile {
  id: string;
  email: string;
  fullName: string;
}

/** Phần thông tin người dùng được phép rời khỏi server. */
export function toProfile({ id, email, fullName }: User): Profile {
  return { id, email, fullName };
}
