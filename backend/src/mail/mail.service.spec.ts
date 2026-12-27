import { createTransport } from 'nodemailer';
import { MailService } from './mail.service';

describe('MailService', () => {
  const sent: { subject: string; text: string; to: { address: string }[] }[] =
    [];
  const transport = createTransport({ jsonTransport: true });
  const service = new MailService(
    {
      sendMail: async (mail) => {
        const info = await transport.sendMail(mail);
        sent.push(JSON.parse(info.message as unknown as string));
      },
    },
    'QLCT <no-reply@example.com>',
  );

  beforeEach(() => {
    sent.length = 0;
  });

  it.each([
    ['verify', 'Xác minh'],
    ['reset', 'Đặt lại mật khẩu'],
    ['delete', 'Xóa tài khoản'],
  ] as const)(
    'sends the %s code to the right person',
    async (purpose, title) => {
      await service.sendCode('an@example.com', purpose, '012345');
      expect(sent).toHaveLength(1);
      expect(sent[0].to).toEqual([{ address: 'an@example.com', name: '' }]);
      expect(sent[0].subject).toContain(title);
      // Tiêu đề hiện trên màn hình khóa, nên không chứa mã.
      expect(sent[0].subject).not.toContain('012345');
      expect(sent[0].text).toContain('012345');
      expect(sent[0].text).toContain('10 phút');
    },
  );

  it('tells an existing owner without sending any code', async () => {
    await service.sendAlreadyRegistered('an@example.com');
    expect(sent[0].text).not.toMatch(/\d{6}/);
  });
});
