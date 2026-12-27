import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_qlct/data/sync_engine.dart';
import 'package:flutter_qlct/finance/finance_models.dart';
import 'package:flutter_qlct/finance/finance_repository.dart';
import 'package:flutter_qlct/screens/home_screen.dart';
import 'package:flutter_qlct/screens/reports_screen.dart';

class CacheRepository implements FinanceRepository {
  CacheRepository(this.snapshots);
  final Stream<FinanceTransactionSnapshot> snapshots;

  @override
  Stream<FinanceTransactionSnapshot> watchTransactionsWithSource() => snapshots;

  @override
  Stream<List<FinanceBudget>> watchBudgets() => Stream.value([]);

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  const waiting =
      'Đang chờ kết nối. Thay đổi được lưu trên máy và sẽ tự đồng bộ.';
  const failed =
      'Đồng bộ gặp lỗi. Dữ liệu vẫn được lưu trên máy và sẽ tự thử lại.';

  testWidgets(
    'Home tells waiting from failed, and clears the banner once synced',
    (tester) async {
      final controller = StreamController<FinanceTransactionSnapshot>();
      addTearDown(controller.close);
      await tester.pumpWidget(
        MaterialApp(
          home: HomeScreen(
            repository: CacheRepository(controller.stream),
            now: DateTime(2026, 9),
            displayName: 'An',
          ),
        ),
      );
      Future<void> show(SyncState state) {
        controller.add(
          FinanceTransactionSnapshot(items: const [], syncState: state),
        );
        return tester.pumpAndSettle();
      }

      await show(SyncState.waiting);
      expect(find.text(waiting), findsOneWidget);
      await show(SyncState.failed);
      expect(find.text(failed), findsOneWidget);
      expect(find.text(waiting), findsNothing);
      await show(SyncState.synced);
      expect(find.text(failed), findsNothing);
    },
  );

  testWidgets('Reports shows the banner while waiting', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: ReportsScreen(
          repository: CacheRepository(
            Stream.value(
              const FinanceTransactionSnapshot(
                items: [],
                syncState: SyncState.waiting,
              ),
            ),
          ),
          now: DateTime(2026, 9),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text(waiting), findsOneWidget);
  });

  testWidgets('transaction stream error shows retry instead of blank screen', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: HomeScreen(
          repository: CacheRepository(Stream.error(Exception('unavailable'))),
          now: DateTime(2026, 9),
          displayName: 'An',
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.textContaining('Thử lại'), findsWidgets);
  });
}
