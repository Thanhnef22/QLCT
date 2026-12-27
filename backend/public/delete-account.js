const $ = (id) => document.getElementById(id);

const ERRORS = {
  invalid_code: 'Mã không đúng hoặc đã hết hạn. Hãy thử lại hoặc gửi mã mới.',
  validation_failed: 'Thông tin chưa hợp lệ. Vui lòng kiểm tra lại.',
  too_many_requests: 'Bạn đã thử quá nhiều lần. Vui lòng thử lại sau 15 phút.',
};

async function submit(form, path, body) {
  const button = form.querySelector('button');
  button.disabled = true;
  $('status').textContent = 'Đang xử lý…';
  try {
    const response = await fetch(`/v1/account-deletion/${path}`, {
      method: 'POST',
      headers: { 'content-type': 'application/json' },
      body: JSON.stringify(body),
    });
    if (response.ok) {
      $('status').textContent = '';
      return true;
    }
    const { code } = await response.json().catch(() => ({}));
    $('status').textContent =
      ERRORS[code] ?? 'Máy chủ đang gặp sự cố. Vui lòng thử lại sau.';
  } catch {
    $('status').textContent = 'Không có kết nối mạng. Vui lòng thử lại.';
  } finally {
    button.disabled = false;
  }
  return false;
}

$('request').addEventListener('submit', async (event) => {
  event.preventDefault();
  const email = $('email').value.trim();
  if (!(await submit(event.target, 'request', { email }))) return;
  $('address').textContent = email;
  $('request').hidden = true;
  $('confirm').hidden = false;
  $('code').focus();
});

$('confirm').addEventListener('submit', async (event) => {
  event.preventDefault();
  const body = { email: $('email').value.trim(), code: $('code').value };
  if (!(await submit(event.target, 'confirm', body))) return;
  $('confirm').hidden = true;
  $('status').textContent = 'Đã xóa tài khoản và toàn bộ dữ liệu của bạn.';
});

$('back').addEventListener('click', () => {
  $('confirm').hidden = true;
  $('confirm').reset();
  $('request').hidden = false;
  $('status').textContent = '';
  $('email').focus();
});
