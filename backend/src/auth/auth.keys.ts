import { createHmac } from 'node:crypto';

export type KeyPurpose = 'access-token' | 'refresh-token' | 'email-code';

/** Mỗi mục đích dùng một khóa riêng, sinh từ một `AUTH_SECRET` duy nhất. */
export function deriveKey(secret: string, purpose: KeyPurpose): Buffer {
  return createHmac('sha256', secret).update(`qlct:${purpose}`).digest();
}
