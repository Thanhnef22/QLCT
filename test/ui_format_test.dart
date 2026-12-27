import 'package:flutter/services.dart';
import 'package:flutter_qlct/finance/finance_format.dart';
import 'package:flutter_qlct/finance/finance_models.dart';
import 'package:flutter_qlct/finance/finance_statistics.dart';
import 'package:flutter_qlct/widgets/balance_hero.dart';
import 'package:flutter_qlct/widgets/user_avatar.dart';
import 'package:flutter_test/flutter_test.dart';

TextEditingValue _type(String text, {int? cursor, String before = ''}) =>
    const VndInputFormatter().formatEditUpdate(
      TextEditingValue(text: before),
      TextEditingValue(
        text: text,
        selection: TextSelection.collapsed(offset: cursor ?? text.length),
      ),
    );

FinanceTransaction _item(String type, int amount, DateTime date) =>
    FinanceTransaction(
      id: '$amount',
      amount: amount,
      categoryId: 'c',
      categoryName: 'Danh mục',
      categoryIcon: 'category',
      categoryColor: '#84939A',
      type: type,
      note: '',
      date: date,
    );

void main() {
  test('amount input groups thousands and parses back', () {
    expect(_type('1250000').text, '1.250.000');
    expect(parseVnd(_type('1250000').text), 1250000);
    expect(_type('').text, '');
    expect(_type('007').text, '7');
    expect(_type('12a3').text, '123');
  });

  test('amount input keeps the cursor beside the same digit', () {
    // Gõ thêm số 9 sau số 1 của "1.250".
    final value = _type('19.250', cursor: 2);
    expect(value.text, '19.250');
    expect(value.selection.extentOffset, 2);
    expect(_type('1250000').selection.extentOffset, 9);
  });

  test('backspace next to a separator removes a digit instead of sticking', () {
    // Xóa dấu chấm của "19.250": con trỏ phải về trước dấu chấm.
    final value = _type('19250', cursor: 2);
    expect(value.text, '19.250');
    expect(value.selection.extentOffset, 2);
  });

  test('amount input refuses more than twelve digits', () {
    expect(
      _type('9999999999999', before: '999.999.999.999').text,
      '999.999.999.999',
    );
  });

  test('days are named relative to now, across a month boundary', () {
    final now = DateTime(2026, 10, 1, 8);
    expect(formatDay(DateTime(2026, 10, 1, 23), now), 'Hôm nay');
    expect(formatDay(DateTime(2026, 9, 30), now), 'Hôm qua');
    expect(formatDay(DateTime(2026, 9, 29), now), '29/09/2026');
  });

  test('weekday names cover both ends of the week', () {
    expect(formatWeekday(DateTime(2026, 12, 28)), 'Thứ hai, 28/12/2026');
    expect(formatWeekday(DateTime(2026, 12, 27)), 'Chủ nhật, 27/12/2026');
  });

  test('balance beam leans toward the heavier side', () {
    expect(BalanceHero.tiltOf(0, 0), 0);
    expect(BalanceHero.tiltOf(500, 500), 0);
    expect(BalanceHero.tiltOf(1000, 0), 1);
    expect(BalanceHero.tiltOf(0, 1000), -1);
    expect(BalanceHero.tiltOf(1000, 750), .25);
  });

  test('given name is the last word, capitalised', () {
    expect(givenNameOf('Nguyen thai anh'), 'Anh');
    expect(givenNameOf(' An '), 'An');
    expect(givenNameOf(''), '');
  });

  test('transactions group by day with a net total', () {
    final days = groupByDay([
      _item('income', 500, DateTime(2026, 9, 26, 9)),
      _item('expense', 200, DateTime(2026, 9, 26, 7)),
      _item('expense', 100, DateTime(2026, 9, 25)),
    ]);
    expect(days.map((day) => day.items.length), [2, 1]);
    expect(days.map((day) => day.net), [300, -100]);
  });
}
