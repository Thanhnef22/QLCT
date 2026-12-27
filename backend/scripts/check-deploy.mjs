// Kiểm tra một bản đã triển khai: node scripts/check-deploy.mjs https://địa-chỉ-api
const base = process.argv[2]?.replace(/\/$/, '');
if (!base) {
  console.error('Dùng: node scripts/check-deploy.mjs https://địa-chỉ-api');
  process.exit(2);
}
const get = (path, headers) => fetch(base + path, { headers });
let failed = false;
const check = (name, ok, hint = '') => {
  if (!ok) failed = true;
  console.log(`${ok ? 'ĐẠT ' : 'HỎNG'}  ${name}${ok || !hint ? '' : `: ${hint}`}`);
};

check('Dùng HTTPS', base.startsWith('https://'));
check('API và database hoạt động', (await get('/v1/health')).ok);
check(
  'Đã tắt tài liệu API',
  (await get('/docs')).status === 404,
  'bản chạy thật cần NODE_ENV=production (bản thử nghiệm thì bỏ qua)',
);
for (const path of ['/privacy', '/delete-account', '/delete-account.js']) {
  check(`Mở được ${path}`, (await get(path)).ok);
}

// Địa chỉ API nhìn thấy phải là của máy này, và không giả được bằng tiêu đề.
const seen = async (headers) =>
  (await (await get('/v1/health/ip', headers)).json()).ip.replace(/^::ffff:/, '');
const real = await seen();
const spoofed = await seen({ 'x-forwarded-for': '1.2.3.4' });
check(
  'Không giả được địa chỉ IP',
  real === spoofed,
  'giảm TRUST_PROXY_HOPS đi 1',
);
console.log(`
API thấy máy này có địa chỉ ${real}.
So với địa chỉ công khai của bạn (tìm "what is my ip" trên Google):
- giống nhau: TRUST_PROXY_HOPS đã đúng;
- khác nhau: tăng TRUST_PROXY_HOPS thêm 1 rồi chạy lại.`);
process.exit(failed ? 1 : 0);
