import { budgetId, uuidV5 } from './budget-id';

const CATEGORY = '3f2b8c1e-5d4a-4b6f-9a7e-1c2d3e4f5a6b';

describe('budget id', () => {
  it('follows the UUID v5 standard', () => {
    // Ví dụ trong RFC 9562, phụ lục A.4.
    expect(
      uuidV5('6ba7b810-9dad-11d1-80b4-00c04fd430c8', 'www.example.com'),
    ).toBe('2ed6657d-e927-568b-95e1-2665a8aea6a2');
  });

  it('is the same on every device for one category and month', () => {
    // App Flutter phải cho đúng giá trị này.
    expect(budgetId(CATEGORY, '2026-12')).toBe(
      '79217cb8-481f-51d0-a420-2d62b556a317',
    );
    expect(budgetId(CATEGORY.toUpperCase(), '2026-12')).toBe(
      '79217cb8-481f-51d0-a420-2d62b556a317',
    );
    expect(budgetId(CATEGORY, '2027-01')).not.toBe(
      '79217cb8-481f-51d0-a420-2d62b556a317',
    );
  });
});
