import { randomBytes } from 'node:crypto';
import { hash, verify } from '@node-rs/argon2';

/** Argon2id (mặc định của thư viện) với mức tối thiểu OWASP khuyến nghị. */
const OPTIONS = { memoryCost: 19_456, timeCost: 2, parallelism: 1 };

// Chữ có dấu có thể được gõ thành chuỗi Unicode khác nhau tùy thiết bị.
const normalize = (password: string): string => password.normalize('NFC');

export function hashPassword(password: string): Promise<string> {
  return hash(normalize(password), OPTIONS);
}

let decoy: Promise<string> | undefined;

/**
 * Không có tài khoản thì vẫn so với một mật khẩu giả, để thời gian phản hồi
 * giống lúc sai mật khẩu.
 */
export async function verifyPassword(
  passwordHash: string | undefined,
  password: string,
): Promise<boolean> {
  decoy ??= hashPassword(randomBytes(16).toString('hex'));
  const matches = await verify(
    passwordHash ?? (await decoy),
    normalize(password),
  );
  return matches && passwordHash !== undefined;
}
