import 'dart:convert';
import 'dart:io';

import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

part 'database.g.dart';

/// Loại bản ghi được đồng bộ. Tên trùng với đường dẫn của API.
enum RecordKind { categories, transactions, budgets }

@DataClassName('CategoryRow')
class Categories extends Table {
  TextColumn get id => text()();
  TextColumn get name => text()();
  TextColumn get type => text()();
  TextColumn get icon => text()();
  TextColumn get color => text()();

  @override
  Set<Column> get primaryKey => {id};
}

@DataClassName('TransactionRow')
@TableIndex(name: 'transactions_by_day', columns: {#occurredOn, #createdAt})
@TableIndex(name: 'transactions_by_category', columns: {#categoryId})
class Transactions extends Table {
  TextColumn get id => text()();

  /// Không ràng buộc khóa ngoại: khi đồng bộ, giao dịch có thể đến trước danh
  /// mục của nó một trang.
  TextColumn get categoryId => text()();
  IntColumn get amount => integer()();

  /// `YYYY-MM-DD`, không có giờ nên không lệch theo múi giờ.
  TextColumn get occurredOn => text()();
  TextColumn get note => text()();

  /// Mili giây UTC; quyết định thứ tự trong cùng một ngày.
  IntColumn get createdAt => integer()();
  IntColumn get updatedAt => integer()();

  @override
  Set<Column> get primaryKey => {id};
}

@DataClassName('BudgetRow')
class Budgets extends Table {
  TextColumn get id => text()();
  TextColumn get categoryId => text()();
  TextColumn get month => text()();
  IntColumn get limitAmount => integer()();

  @override
  Set<Column> get primaryKey => {id};
}

/// Thay đổi chờ gửi, theo đúng thứ tự người dùng thực hiện.
@DataClassName('OutboxRow')
class Outbox extends Table {
  IntColumn get seq => integer().autoIncrement()();
  TextColumn get kind => textEnum<RecordKind>()();
  TextColumn get recordId => text()();

  /// Nội dung JSON của `PUT`; trống nghĩa là xóa.
  TextColumn get body => text().nullable()();
}

/// Thay đổi bị máy chủ từ chối mà người dùng chưa đọc.
@DataClassName('NoticeRow')
class Notices extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get message => text()();
}

/// Mốc đã nhận từ `/sync`; chỉ có một dòng.
@DataClassName('CursorRow')
class SyncCursor extends Table {
  IntColumn get id => integer().withDefault(const Constant(0))();
  IntColumn get revision => integer()();

  @override
  Set<Column> get primaryKey => {id};
}

@DriftDatabase(
  tables: [Categories, Transactions, Budgets, Outbox, Notices, SyncCursor],
)
class AppDatabase extends _$AppDatabase {
  AppDatabase(super.executor);

  /// Mỗi người dùng một tệp: không bao giờ lẫn dữ liệu, và thay đổi chưa gửi
  /// còn nguyên khi người khác đăng nhập trên cùng máy.
  static Future<AppDatabase> open(String userId) async =>
      AppDatabase(NativeDatabase.createInBackground(await _file(userId)));

  static Future<void> deleteFor(String userId) async {
    final file = await _file(userId);
    for (final suffix in const ['', '-journal', '-wal', '-shm']) {
      final part = File('${file.path}$suffix');
      if (await part.exists()) await part.delete();
    }
  }

  static Future<File> _file(String userId) async => File(
    p.join((await getApplicationSupportDirectory()).path, 'qlct_$userId.db'),
  );

  @override
  int get schemaVersion => 1;

  Future<void> enqueue(
    RecordKind kind,
    String id, [
    Map<String, dynamic>? body,
  ]) => into(outbox).insert(
    OutboxCompanion.insert(
      kind: kind,
      recordId: id,
      body: Value(body == null ? null : jsonEncode(body)),
    ),
  );

  Future<OutboxRow?> nextChange() =>
      (select(outbox)
            ..orderBy([(row) => OrderingTerm.asc(row.seq)])
            ..limit(1))
          .getSingleOrNull();

  Future<int> pendingCount() => outbox.count().getSingle();

  Future<bool> isPending(RecordKind kind, String id) async =>
      await (select(outbox)
            ..where(
              (row) => row.kind.equalsValue(kind) & row.recordId.equals(id),
            )
            ..limit(1))
          .getSingleOrNull() !=
      null;

  Future<int> cursor() async =>
      (await select(syncCursor).getSingleOrNull())?.revision ?? 0;

  Future<void> saveCursor(int revision) => into(syncCursor)
      .insertOnConflictUpdate(
        SyncCursorCompanion.insert(id: const Value(0), revision: revision),
      );

  /// Ghi bản của máy chủ đè lên bản trên máy; bản có dấu xóa thì xóa.
  Future<void> applyRecord(RecordKind kind, Map<String, dynamic> json) async {
    final id = json['id'] as String;
    if (json['deletedAt'] != null) return removeRecord(kind, id);
    switch (kind) {
      case RecordKind.categories:
        await into(categories).insertOnConflictUpdate(
          CategoryRow(
            id: id,
            name: json['name'] as String,
            type: json['type'] as String,
            icon: json['icon'] as String,
            color: json['color'] as String,
          ),
        );
      case RecordKind.transactions:
        await into(transactions).insertOnConflictUpdate(
          TransactionRow(
            id: id,
            categoryId: json['categoryId'] as String,
            amount: json['amount'] as int,
            occurredOn: json['occurredOn'] as String,
            note: json['note'] as String,
            createdAt: _millis(json['createdAt']),
            updatedAt: _millis(json['updatedAt']),
          ),
        );
      case RecordKind.budgets:
        await into(budgets).insertOnConflictUpdate(
          BudgetRow(
            id: id,
            categoryId: json['categoryId'] as String,
            month: json['month'] as String,
            limitAmount: json['limitAmount'] as int,
          ),
        );
    }
  }

  Future<void> removeRecord(RecordKind kind, String id) => switch (kind) {
    RecordKind.categories => (delete(
      categories,
    )..where((row) => row.id.equals(id))).go(),
    RecordKind.transactions => (delete(
      transactions,
    )..where((row) => row.id.equals(id))).go(),
    RecordKind.budgets => (delete(
      budgets,
    )..where((row) => row.id.equals(id))).go(),
  };

  static int _millis(Object? iso) =>
      DateTime.parse(iso as String).millisecondsSinceEpoch;
}
