import 'dart:async';

import 'package:drift/drift.dart';
import 'package:uuid/uuid.dart';

import '../data/database.dart';
import '../data/sync_engine.dart';
import 'finance_models.dart';

class FinanceFailure implements Exception {
  const FinanceFailure(this.message);
  final String message;
}

String financeErrorMessage(Object error) => error is FinanceFailure
    ? error.message
    : 'Không thể tải hoặc lưu dữ liệu. Vui lòng thử lại.';

class FinanceTransactionSnapshot {
  const FinanceTransactionSnapshot({
    required this.items,
    this.syncState = SyncState.synced,
  });

  final List<FinanceTransaction> items;
  final SyncState syncState;
}

/// Đọc và ghi trên máy. Mỗi thay đổi vào hàng đợi trong cùng một giao dịch
/// SQLite, rồi [SyncEngine] gửi đi ở nền.
class FinanceRepository {
  FinanceRepository(this._db, this._sync);

  /// Trùng với giới hạn của API.
  static const maxAmount = 999999999999;
  static const maxNoteLength = 500;

  static const _uuid = Uuid();

  final AppDatabase _db;
  final SyncEngine _sync;

  /// Hoàn tất khi lượt đồng bộ xong, dù thành công hay không.
  Future<void> refresh() => _sync.sync();

  Stream<List<FinanceCategory>> watchCategories() =>
      _db.select(_db.categories).watch().map((rows) {
        final items = rows.map(FinanceCategory.fromRow).toList();
        items.sort((a, b) => a.name.compareTo(b.name));
        return items;
      });

  Stream<List<FinanceTransaction>> watchTransactions() => _transactions()
      .map(
        (row) => FinanceTransaction.fromRows(
          row.readTable(_db.transactions),
          row.readTable(_db.categories),
        ),
      )
      .watch();

  JoinedSelectStatement<HasResultSet, dynamic> _transactions() =>
      _db.select(_db.transactions).join([
        innerJoin(
          _db.categories,
          _db.categories.id.equalsExp(_db.transactions.categoryId),
        ),
      ])..orderBy([
        OrderingTerm.desc(_db.transactions.occurredOn),
        OrderingTerm.desc(_db.transactions.createdAt),
      ]);

  Stream<FinanceTransactionSnapshot> watchTransactionsWithSource() =>
      Stream.multi((controller) {
        List<FinanceTransaction>? items;
        void emit() {
          if (items == null) return;
          controller.add(
            FinanceTransactionSnapshot(
              items: items!,
              syncState: _sync.state.value,
            ),
          );
        }

        _sync.state.addListener(emit);
        final subscription = watchTransactions().listen(
          (value) {
            items = value;
            emit();
          },
          onError: controller.addError,
          onDone: controller.close,
        );
        controller.onCancel = () {
          _sync.state.removeListener(emit);
          return subscription.cancel();
        };
      });

  Stream<FinanceTransaction?> watchTransaction(String id) =>
      (_transactions()..where(_db.transactions.id.equals(id)))
          .map(
            (row) => FinanceTransaction.fromRows(
              row.readTable(_db.transactions),
              row.readTable(_db.categories),
            ),
          )
          .watchSingleOrNull();

  Stream<List<FinanceBudget>> watchBudgets() =>
      (_db.select(_db.budgets).join([
            innerJoin(
              _db.categories,
              _db.categories.id.equalsExp(_db.budgets.categoryId),
            ),
          ]))
          .map(
            (row) => FinanceBudget.fromRows(
              row.readTable(_db.budgets),
              row.readTable(_db.categories),
            ),
          )
          .watch()
          .map((items) {
            items.sort((a, b) {
              final byMonth = b.month.compareTo(a.month);
              return byMonth != 0
                  ? byMonth
                  : a.categoryName.compareTo(b.categoryName);
            });
            return items;
          });

  /// Thay đổi bị máy chủ từ chối mà người dùng chưa đọc.
  Stream<List<NoticeRow>> watchNotices() => _db.select(_db.notices).watch();

  Future<void> dismissNotices(List<NoticeRow> notices) => (_db.delete(
    _db.notices,
  )..where((row) => row.id.isIn(notices.map((item) => item.id)))).go();

  Future<int> pendingCount() => _db.pendingCount();

  Future<String> saveCategory({
    String? id,
    required String name,
    required String type,
    String? icon,
    String? color,
  }) async {
    final cleanName = name.trim();
    if (cleanName.isEmpty) {
      throw const FinanceFailure('Vui lòng nhập tên danh mục.');
    }
    if (cleanName.length > 50) {
      throw const FinanceFailure('Tên danh mục tối đa 50 ký tự.');
    }
    if (type != 'expense' && type != 'income') {
      throw const FinanceFailure('Vui lòng chọn loại danh mục.');
    }
    return _write(() async {
      final old = id == null ? null : await _category(id);
      if (id != null && old == null) {
        throw const FinanceFailure('Không tìm thấy danh mục.');
      }
      if (old != null && old.type != type) await _ensureUnused(old.id);
      final row = CategoryRow(
        id: id ?? _uuid.v4(),
        name: cleanName,
        type: type,
        icon: icon ?? old?.icon ?? 'category',
        color: color ?? old?.color ?? '#84939A',
      );
      await _db.into(_db.categories).insertOnConflictUpdate(row);
      await _db.enqueue(RecordKind.categories, row.id, {
        'name': row.name,
        'type': row.type,
        'icon': row.icon,
        'color': row.color,
      });
      return row.id;
    });
  }

  Future<void> deleteCategory(String id) => _write(() async {
    await _ensureUnused(id);
    await _remove(RecordKind.categories, id);
  });

  Future<String> saveTransaction({
    String? id,
    required int amount,
    required String categoryId,
    required DateTime date,
    String note = '',
  }) async {
    if (amount <= 0) throw const FinanceFailure('Số tiền phải lớn hơn 0.');
    if (amount > maxAmount) throw const FinanceFailure('Số tiền quá lớn.');
    final cleanNote = note.trim();
    if (cleanNote.length > maxNoteLength) {
      throw const FinanceFailure('Ghi chú tối đa $maxNoteLength ký tự.');
    }
    return _write(() async {
      if (await _category(categoryId) == null) {
        throw const FinanceFailure('Vui lòng chọn danh mục hợp lệ.');
      }
      final old = id == null
          ? null
          : await (_db.select(
              _db.transactions,
            )..where((row) => row.id.equals(id))).getSingleOrNull();
      if (id != null && old == null) {
        throw const FinanceFailure('Không tìm thấy giao dịch.');
      }
      final now = DateTime.now().millisecondsSinceEpoch;
      final row = TransactionRow(
        id: id ?? _uuid.v4(),
        categoryId: categoryId,
        amount: amount,
        occurredOn: _day(date),
        note: cleanNote,
        createdAt: old?.createdAt ?? now,
        updatedAt: now,
      );
      await _db.into(_db.transactions).insertOnConflictUpdate(row);
      await _db.enqueue(RecordKind.transactions, row.id, {
        'categoryId': row.categoryId,
        'amount': row.amount,
        'occurredOn': row.occurredOn,
        'note': row.note,
      });
      return row.id;
    });
  }

  Future<void> deleteTransaction(String id) =>
      _write(() => _remove(RecordKind.transactions, id));

  Future<String> saveBudget({
    String? id,
    required String categoryId,
    required String month,
    required int limitAmount,
  }) async {
    if (limitAmount <= 0) {
      throw const FinanceFailure('Hạn mức phải lớn hơn 0.');
    }
    if (limitAmount > maxAmount) {
      throw const FinanceFailure('Hạn mức quá lớn.');
    }
    if (!RegExp(r'^(20\d\d|2100)-(0[1-9]|1[0-2])$').hasMatch(month)) {
      throw const FinanceFailure('Vui lòng chọn tháng hợp lệ.');
    }
    final budgetId = budgetIdFor(categoryId, month);
    if (id != null && id != budgetId) {
      throw const FinanceFailure(
        'Không thể đổi tháng hoặc danh mục ngân sách.',
      );
    }
    return _write(() async {
      if ((await _category(categoryId))?.type != 'expense') {
        throw const FinanceFailure('Vui lòng chọn danh mục chi tiêu hợp lệ.');
      }
      final old = await (_db.select(
        _db.budgets,
      )..where((row) => row.id.equals(budgetId))).getSingleOrNull();
      if (id == null && old != null) {
        throw const FinanceFailure('Danh mục đã có ngân sách trong tháng này.');
      }
      if (id != null && old == null) {
        throw const FinanceFailure('Không tìm thấy ngân sách.');
      }
      final row = BudgetRow(
        id: budgetId,
        categoryId: categoryId,
        month: month,
        limitAmount: limitAmount,
      );
      await _db.into(_db.budgets).insertOnConflictUpdate(row);
      await _db.enqueue(RecordKind.budgets, row.id, {
        'categoryId': row.categoryId,
        'month': row.month,
        'limitAmount': row.limitAmount,
        // Cho phép máy chủ dựng lại ngân sách cùng ID đã bị xóa trước đó.
        if (id == null) 'create': true,
      });
      return budgetId;
    });
  }

  Future<void> deleteBudget(String id) =>
      _write(() => _remove(RecordKind.budgets, id));

  /// Cùng cách tính với `backend/src/budgets/budget-id.ts`: hai máy cùng tạo
  /// một ngân sách sẽ ra cùng một ID.
  static String budgetIdFor(String categoryId, String month) =>
      _uuid.v5(categoryId, month);

  Future<T> _write<T>(Future<T> Function() change) async {
    final result = await _db.transaction(change);
    unawaited(_sync.sync());
    return result;
  }

  Future<void> _remove(RecordKind kind, String id) async {
    await _db.removeRecord(kind, id);
    await _db.enqueue(kind, id);
  }

  Future<CategoryRow?> _category(String id) => (_db.select(
    _db.categories,
  )..where((row) => row.id.equals(id))).getSingleOrNull();

  Future<void> _ensureUnused(String categoryId) async {
    final transaction =
        await (_db.select(_db.transactions)
              ..where((row) => row.categoryId.equals(categoryId))
              ..limit(1))
            .getSingleOrNull();
    final budget =
        await (_db.select(_db.budgets)
              ..where((row) => row.categoryId.equals(categoryId))
              ..limit(1))
            .getSingleOrNull();
    if (transaction != null || budget != null) {
      throw const FinanceFailure(
        'Danh mục đang được dùng trong giao dịch hoặc ngân sách.',
      );
    }
  }
}

String _day(DateTime date) =>
    '${date.year.toString().padLeft(4, '0')}-'
    '${date.month.toString().padLeft(2, '0')}-'
    '${date.day.toString().padLeft(2, '0')}';
