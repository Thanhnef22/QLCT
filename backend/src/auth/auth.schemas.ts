import { z } from 'zod';

const email = z.string().trim().toLowerCase().max(254).pipe(z.email());
const newPassword = z.string().min(8).max(128);
/** Khi kiểm tra mật khẩu cũ chỉ chặn chuỗi quá dài. */
const password = z.string().min(1).max(128);
const code = z.string().regex(/^\d{6}$/);
const fullName = z
  .string()
  .trim()
  .min(1)
  .max(100)
  .regex(/^\P{Cc}*$/u);

export const registerSchema = z.object({
  email,
  password: newPassword,
  fullName,
});
export const emailSchema = z.object({ email });
export const verifyEmailSchema = z.object({ email, password, code });
export const loginSchema = z.object({ email, password });
export const refreshSchema = z.object({
  refreshToken: z.string().min(1).max(200),
});
export const resetPasswordSchema = z.object({
  email,
  code,
  password: newPassword,
});
export const confirmDeletionSchema = z.object({ email, code });
export const renameSchema = z.object({ fullName });
export const deleteAccountSchema = z.object({ password });

export type RegisterInput = z.infer<typeof registerSchema>;
export type EmailInput = z.infer<typeof emailSchema>;
export type VerifyEmailInput = z.infer<typeof verifyEmailSchema>;
export type LoginInput = z.infer<typeof loginSchema>;
export type RefreshInput = z.infer<typeof refreshSchema>;
export type ResetPasswordInput = z.infer<typeof resetPasswordSchema>;
export type ConfirmDeletionInput = z.infer<typeof confirmDeletionSchema>;
export type RenameInput = z.infer<typeof renameSchema>;
export type DeleteAccountInput = z.infer<typeof deleteAccountSchema>;
