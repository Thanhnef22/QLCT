import type { SendMailOptions } from 'nodemailer';
import type { EmailCodePurpose } from '../generated/prisma/client';

export interface MailTransport {
  sendMail(mail: SendMailOptions): Promise<unknown>;
}

const MESSAGES: Record<EmailCodePurpose, { subject: string; use: string }> = {
  verify: {
    subject: 'Xác minh email cho tài khoản QLCT',
    use: 'Nhập mã này trong ứng dụng QLCT để kích hoạt tài khoản:',
  },
  reset: {
    subject: 'Đặt lại mật khẩu QLCT',
    use: 'Nhập mã này trong ứng dụng QLCT để đặt mật khẩu mới:',
  },
  delete: {
    subject: 'Xóa tài khoản QLCT',
    use: 'Nhập mã này để xóa vĩnh viễn tài khoản cùng toàn bộ dữ liệu thu chi. Không thể khôi phục sau khi xóa:',
  },
};

/** Thư không chứa họ tên: người lạ có thể đăng ký hộ với "tên" là đường dẫn lừa đảo. */
export class MailService {
  constructor(
    private readonly transport: MailTransport,
    private readonly from: string,
  ) {}

  async sendCode(
    to: string,
    purpose: EmailCodePurpose,
    code: string,
  ): Promise<void> {
    const { subject, use } = MESSAGES[purpose];
    await this.send(to, subject, [
      use,
      `    ${code}`,
      'Mã có hiệu lực trong 10 phút. Đừng gửi mã cho bất kỳ ai.',
      'Nếu bạn không yêu cầu, hãy bỏ qua thư này.',
    ]);
  }

  async sendAlreadyRegistered(to: string): Promise<void> {
    await this.send(to, 'Bạn đã có tài khoản QLCT', [
      'Có người vừa đăng ký QLCT bằng email này, nhưng email đã có tài khoản.',
      'Nếu là bạn, hãy đăng nhập. Nếu không nhớ mật khẩu, chọn "Quên mật khẩu?" ở màn hình đăng nhập.',
      'Nếu không phải bạn, hãy bỏ qua thư này. Tài khoản của bạn không thay đổi.',
    ]);
  }

  private async send(
    to: string,
    subject: string,
    paragraphs: string[],
  ): Promise<void> {
    await this.transport.sendMail({
      from: this.from,
      to,
      subject,
      text: `${['Xin chào,', ...paragraphs].join('\n\n')}\n`,
    });
  }
}
