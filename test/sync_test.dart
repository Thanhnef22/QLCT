import 'dart:async';

import 'package:flutter_qlct/data/api_client.dart';
import 'package:flutter_qlct/data/database.dart';
import 'package:flutter_qlct/data/sync_engine.dart';
import 'package:flutter_qlct/finance/finance_models.dart';
import 'package:flutter_qlct/finance/finance_repository.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;

import 'support/fake_api.dart';

class Device {
  Device(this.api, this.database, Duration retry)
    : engine = SyncEngine(database, api, firstRetry: retry) {
    finance = FinanceRepository(database, engine);
  }

  final ApiClient api;
  final AppDatabase database;
  final SyncEngine engine;
  late final FinanceRepository finance;

  Future<List<FinanceTransaction>> transactions() =>
      finance.watchTransactions().first;
  Future<List<String>> notices() async => [
    for (final notice in await finance.watchNotices().first) notice.message,
  ];
  Future<String> add({
    int amount = 85000,
    String categoryId = foodId,
    String note = 'Bữa trưa',
    DateTime? date,
  }) => finance.saveTransaction(
    amount: amount,
    categoryId: categoryId,
    date: date ?? DateTime(2026, 12, 27, 23, 59),
    note: note,
  );
}

void main() {
  late FakeApi server;

  Future<Device> device({Duration retry = const Duration(minutes: 1)}) async {
    final api = server.client();
    await api.setSession(server.newSession());
    final result = Device(api, memoryDatabase(), retry);
    addTearDown(() async {
      result.engine.stop();
      await result.database.close();
    });
    await result.engine.sync();
    return result;
  }

  setUp(() {
    TestWidgetsFlutterBinding.ensureInitialized();
    FlutterSecureStorage.setMockInitialValues({});
    server = FakeApi();
  });

  group('writing', () {
    test('offline changes show at once and are sent in order later', () async {
      final phone = await device();
      server.offline = true;
      final category = await phone.finance.saveCategory(
        name: ' Cà phê ',
        type: 'expense',
      );
      final id = await phone.add(categoryId: category);
      final budget = await phone.finance.saveBudget(
        categoryId: category,
        month: '2026-12',
        limitAmount: 500000,
      );
      final [item] = await phone.transactions();
      expect(item.categoryName, 'Cà phê');
      expect(item.date, DateTime(2026, 12, 27));
      await phone.engine.sync();
      expect(phone.engine.state.value, SyncState.waiting);
      expect(await phone.finance.pendingCount(), 3);

      server.offline = false;
      server.log.clear();
      await phone.engine.sync();
      expect(phone.engine.state.value, SyncState.synced);
      expect(server.log, [
        'PUT /categories/$category',
        'PUT /transactions/$id',
        'PUT /budgets/$budget',
        'GET /sync',
      ]);
      expect(await phone.finance.pendingCount(), 0);
      expect(server.record('transactions', id)!['occurredOn'], '2026-12-27');
    });

    test('a lost response never duplicates a transaction', () async {
      final phone = await device();
      server.loseNextResponse = true;
      final id = await phone.add();
      await phone.engine.sync();
      await phone.engine.sync();
      expect(server.records['transactions']!.keys, [id]);
      expect(await phone.transactions(), hasLength(1));
      expect(await phone.notices(), isEmpty);
    });

    test('an edit made while the old one is in flight survives', () async {
      final phone = await device();
      final arrived = Completer<void>(), release = Completer<void>();
      final shown = <int>[];
      server.before = (request) async {
        if (request.method != 'PUT') return null;
        shown.add((await phone.transactions()).single.amount);
        if (!arrived.isCompleted) {
          arrived.complete();
          await release.future;
        }
        return null;
      };
      final id = await phone.add(amount: 1000);
      await arrived.future;
      await phone.finance.saveTransaction(
        id: id,
        amount: 2000,
        categoryId: foodId,
        date: DateTime(2026, 12, 27),
      );
      release.complete();
      await phone.engine.sync();
      expect(shown, [1000, 2000]);
      expect((await phone.transactions()).single.amount, 2000);
      expect(server.record('transactions', id)!['amount'], 2000);
    });

    test('sends nothing more once stopped', () async {
      final phone = await device();
      server.offline = true;
      await phone.add();
      await phone.add();
      await phone.engine.sync();
      server.offline = false;
      server.log.clear();
      server.before = (_) async {
        phone.engine.stop();
        return null;
      };
      await phone.engine.sync();
      expect(server.log, hasLength(1));
    });

    test('retries by itself once the network is back', () async {
      final phone = await device(retry: const Duration(milliseconds: 20));
      server.offline = true;
      final id = await phone.add();
      await phone.engine.sync();
      server.offline = false;
      await Future<void>.delayed(const Duration(milliseconds: 300));
      expect(server.record('transactions', id), isNotNull);
      expect(phone.engine.state.value, SyncState.synced);
    });

    test('keeps changes when the answer is not from the API', () async {
      final phone = await device();
      for (final answer in [
        http.Response('<html>Not found</html>', 404),
        http.Response('<html>Welcome to Wi-Fi</html>', 200),
        FakeApi.error(404, 'not_found'),
        FakeApi.error(500, 'internal_error'),
        FakeApi.error(429, 'too_many_requests'),
      ]) {
        server.before = (_) async => answer;
        await phone.add();
        await phone.engine.sync();
        expect(phone.engine.state.value, SyncState.failed);
      }
      expect(await phone.notices(), isEmpty);
      server.before = null;
      await phone.engine.sync();
      expect(server.records['transactions'], hasLength(5));
    });

    test('checks the same limits as the API before saving', () async {
      final phone = await device();
      final finance = phone.finance;
      final month = '2026-12';
      for (final attempt in <Future<Object?> Function()>[
        () => phone.add(amount: 0),
        () => phone.add(amount: 1000000000000),
        () => phone.add(note: 'x' * 501),
        () => phone.add(categoryId: 'khong-co'),
        () => finance.saveCategory(name: ' ', type: 'expense'),
        () => finance.saveBudget(
          categoryId: salaryId,
          month: month,
          limitAmount: 1,
        ),
        () => finance.saveBudget(
          categoryId: foodId,
          month: '1999-12',
          limitAmount: 1,
        ),
      ]) {
        await expectLater(attempt(), throwsA(isA<FinanceFailure>()));
      }
      expect(await finance.pendingCount(), 0);
    });

    test('a used category keeps its type and cannot be deleted', () async {
      final phone = await device();
      final id = await phone.add();
      final finance = phone.finance;
      await expectLater(
        finance.deleteCategory(foodId),
        throwsA(isA<FinanceFailure>()),
      );
      await expectLater(
        finance.saveCategory(id: foodId, name: 'Ăn', type: 'income'),
        throwsA(isA<FinanceFailure>()),
      );
      await finance.saveCategory(id: foodId, name: 'Ăn', type: 'expense');
      expect((await phone.transactions()).single.categoryName, 'Ăn');
      await finance.deleteTransaction(id);
      await finance.deleteCategory(foodId);
      await phone.engine.sync();
      expect(server.record('categories', foodId)!['deletedAt'], isNotNull);
    });
  });

  group('budgets', () {
    test('use the same id as the server', () {
      // Cùng giá trị trong backend/src/budgets/budget-id.spec.ts.
      expect(
        FinanceRepository.budgetIdFor(
          '3f2b8c1e-5d4a-4b6f-9a7e-1c2d3e4f5a6b',
          '2026-12',
        ),
        '79217cb8-481f-51d0-a420-2d62b556a317',
      );
    });

    test('can be created again after being deleted', () async {
      final phone = await device();
      Future<String> create([int amount = 1000]) => phone.finance.saveBudget(
        categoryId: foodId,
        month: '2026-12',
        limitAmount: amount,
      );
      final id = await create();
      await expectLater(create(), throwsA(isA<FinanceFailure>()));
      await phone.finance.deleteBudget(id);
      await phone.engine.sync();
      expect(server.record('budgets', id)!['deletedAt'], isNotNull);
      await create(2000);
      await phone.engine.sync();
      expect(server.record('budgets', id)!['deletedAt'], isNull);
      expect(
        (await phone.finance.watchBudgets().first).single.limitAmount,
        2000,
      );
      expect(await phone.notices(), isEmpty);
    });
  });

  group('two devices', () {
    test('receive changes and deletions, page by page', () async {
      final phone = await device(), tablet = await device();
      server.pageSize = 2;
      final ids = [for (var i = 1; i <= 5; i++) await phone.add(amount: i)];
      await phone.engine.sync();
      await tablet.engine.sync();
      expect((await tablet.transactions()).map((item) => item.id), {...ids});
      await phone.finance.deleteTransaction(ids.first);
      await phone.engine.sync();
      await tablet.engine.sync();
      expect(await tablet.transactions(), hasLength(4));
    });

    test('a waiting edit is not overwritten by a download', () async {
      final phone = await device(), tablet = await device();
      final id = await phone.add(amount: 1000);
      await phone.engine.sync();
      await tablet.engine.sync();
      await phone.finance.saveTransaction(
        id: id,
        amount: 2000,
        categoryId: foodId,
        date: DateTime(2026, 12, 27),
      );
      await phone.engine.sync();
      // Máy kia sửa đúng lúc /sync đang trả lời.
      server.before = (request) async {
        if (!request.url.path.endsWith('sync')) return null;
        server.before = null;
        server.offline = true;
        unawaited(
          tablet.finance.saveTransaction(
            id: id,
            amount: 3000,
            categoryId: foodId,
            date: DateTime(2026, 12, 27),
          ),
        );
        await Future<void>.delayed(const Duration(milliseconds: 50));
        return null;
      };
      await tablet.engine.sync();
      expect((await tablet.transactions()).single.amount, 3000);
      server.offline = false;
      await tablet.engine.sync();
      expect(server.record('transactions', id)!['amount'], 3000);
    });

    test('editing what the other deleted removes it and says why', () async {
      final phone = await device(), tablet = await device();
      final id = await phone.add();
      await phone.engine.sync();
      await tablet.engine.sync();
      await phone.finance.deleteTransaction(id);
      await phone.engine.sync();
      await tablet.finance.saveTransaction(
        id: id,
        amount: 90000,
        categoryId: foodId,
        date: DateTime(2026, 12, 27),
        note: 'Phở',
      );
      await tablet.engine.sync();
      expect(await tablet.transactions(), isEmpty);
      expect(await tablet.notices(), [
        'Giao dịch 90.000 ₫ ngày 27/12/2026 (Phở) đã bị xóa trên thiết bị khác nên không sửa được.',
      ]);
      await tablet.finance.dismissNotices(
        await tablet.finance.watchNotices().first,
      );
      expect(await tablet.notices(), isEmpty);
    });

    test('a category the other still uses comes back after deletion', () async {
      final phone = await device(), tablet = await device();
      await phone.add();
      await phone.engine.sync();
      await tablet.finance.deleteCategory(foodId);
      await tablet.engine.sync();
      final names = (await tablet.finance.watchCategories().first).map(
        (item) => item.name,
      );
      expect(names, contains('Ăn uống'));
      expect((await tablet.notices()).single, contains('đang được dùng'));
      expect(await tablet.transactions(), hasLength(1));
    });

    test('a transaction in a category the other deleted is reported', () async {
      final phone = await device(), tablet = await device();
      await phone.finance.deleteCategory(foodId);
      await phone.engine.sync();
      await tablet.add();
      await tablet.engine.sync();
      expect((await tablet.notices()).single, contains('85.000 ₫'));
      expect(await tablet.finance.pendingCount(), 0);
    });

    test('deleting twice is not an error', () async {
      final phone = await device(), tablet = await device();
      final id = await phone.add();
      await phone.engine.sync();
      await tablet.engine.sync();
      server.records['transactions']!.remove(id);
      await tablet.finance.deleteTransaction(id);
      await tablet.engine.sync();
      expect(await tablet.notices(), isEmpty);
      expect(await tablet.finance.pendingCount(), 0);
    });
  });

  test('an invalid change is replaced by the copy on the server', () async {
    final phone = await device();
    final id = await phone.add(amount: 1000);
    await phone.engine.sync();
    server.before = (request) async => request.method == 'PUT'
        ? FakeApi.error(400, 'validation_failed')
        : null;
    await phone.finance.saveTransaction(
      id: id,
      amount: 2000,
      categoryId: foodId,
      date: DateTime(2026, 12, 27),
    );
    await phone.engine.sync();
    expect((await phone.transactions()).single.amount, 1000);
    expect(await phone.notices(), hasLength(1));
  });

  test('changes wait on the phone when the session ends', () async {
    final phone = await device();
    server.validAccess.clear();
    server.validRefresh.clear();
    await phone.add();
    await phone.engine.sync();
    expect(await phone.finance.pendingCount(), 1);
    await phone.api.setSession(server.newSession());
    await phone.engine.sync();
    expect(server.records['transactions'], hasLength(1));
  });

  test('same-day transactions are listed newest first', () async {
    final phone = await device();
    server.offline = true;
    final first = await phone.add();
    await Future<void>.delayed(const Duration(milliseconds: 5));
    final second = await phone.add();
    final older = await phone.add(date: DateTime(2026, 12, 26));
    expect((await phone.transactions()).map((item) => item.id), [
      second,
      first,
      older,
    ]);
  });
}
