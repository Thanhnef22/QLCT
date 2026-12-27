import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:sentry/sentry.dart';

import '../finance/finance_format.dart';
import 'api_client.dart';
import 'database.dart';

enum SyncState {
  /// Lần đồng bộ gần nhất thành công, hoặc chưa thử lần nào.
  synced,

  /// Không tới được máy chủ; đang chờ thử lại.
  waiting,

  /// Máy chủ trả lời lỗi; đang chờ thử lại.
  failed,
}

/// Gửi hàng đợi rồi nhận thay đổi mới. Mỗi lúc chỉ chạy một lượt.
class SyncEngine {
  SyncEngine(
    this._db,
    this._api, {
    this.firstRetry = const Duration(seconds: 2),
  });

  static const _longestRetry = Duration(seconds: 60);

  final AppDatabase _db;
  final ApiClient _api;
  final Duration firstRetry;
  final ValueNotifier<SyncState> _state = ValueNotifier(SyncState.synced);

  Future<void>? _running;
  Timer? _retry;
  int _failures = 0;
  bool _again = false;
  bool _stopped = false;

  ValueListenable<SyncState> get state => _state;

  /// Đồng bộ ngay. Nếu đang chạy thì chạy thêm một lượt sau đó, để không bỏ sót
  /// thay đổi vừa ghi. Không bao giờ ném lỗi: kết quả nằm ở [state].
  Future<void> sync() {
    if (_stopped) return Future.value();
    _again = true;
    return _running ??= _run();
  }

  void stop() {
    _stopped = true;
    _retry?.cancel();
  }

  Future<void> _run() async {
    // Nhường một nhịp để `_running` được gán trước khi `finally` có thể chạy.
    await null;
    _retry?.cancel();
    try {
      while (_again) {
        _again = false;
        await _push();
        await _pull();
      }
      _failures = 0;
      _state.value = SyncState.synced;
    } on SessionExpired {
      // AuthService đưa về màn hình đăng nhập; hàng đợi còn nguyên trong tệp.
    } catch (error, stack) {
      if (_stopped) return;
      // Lỗi trong mã, không phải lỗi mạng hay máy chủ: cần được biết để sửa.
      if (error is! NetworkFailure && error is! ApiException) {
        unawaited(Sentry.captureException(error, stackTrace: stack));
      }
      _state.value = error is NetworkFailure
          ? SyncState.waiting
          : SyncState.failed;
      _scheduleRetry();
    } finally {
      _running = null;
    }
  }

  void _scheduleRetry() {
    final wait = firstRetry * pow(2, min(_failures++, 5)).toInt();
    _retry = Timer(wait < _longestRetry ? wait : _longestRetry, sync);
  }

  /// Sau mỗi lần chờ mạng: dừng nếu người dùng đã đăng xuất.
  void _ensureActive() {
    if (_stopped) throw const SessionExpired();
  }

  Future<void> _push() async {
    while (true) {
      _ensureActive();
      final change = await _db.nextChange();
      if (change == null) return;
      final body = change.body;
      try {
        final saved = await _api.send(
          body == null ? 'DELETE' : 'PUT',
          '/${change.kind.name}/${change.recordId}',
          body: body == null ? null : jsonDecode(body) as Map<String, dynamic>,
        );
        _ensureActive();
        await _db.transaction(() async {
          if (await _finish(change) && saved != null) {
            await _db.applyRecord(change.kind, saved);
          }
        });
      } on ApiException catch (error) {
        if (!error.isRejection) rethrow;
        _ensureActive();
        await _reject(change, error);
      }
    }
  }

  /// Bỏ thay đổi khỏi hàng đợi. Trả `false` nếu bản ghi còn thay đổi mới hơn
  /// đang chờ, khi đó bản trên máy không được ghi đè.
  Future<bool> _finish(OutboxRow change) async {
    await (_db.delete(
      _db.outbox,
    )..where((row) => row.seq.equals(change.seq))).go();
    return !await _db.isPending(change.kind, change.recordId);
  }

  Future<void> _reject(OutboxRow change, ApiException error) =>
      _db.transaction(() async {
        // Xóa thứ không còn trên máy chủ: kết quả đúng như người dùng muốn.
        if (change.body != null || error.status != 404) {
          final message = await _describe(change, error.code);
          await _db
              .into(_db.notices)
              .insert(NoticesCompanion.insert(message: message));
        }
        if (!await _finish(change)) return;
        final current = error.body['current'];
        if (current is Map<String, dynamic>) {
          await _db.applyRecord(change.kind, current);
        } else {
          await _db.removeRecord(change.kind, change.recordId);
        }
        // API không cho biết bản hiện tại: tải lại từ đầu để lấy.
        if (!error.body.containsKey('current')) await _db.saveCursor(0);
      });

  Future<void> _pull() async {
    while (true) {
      final since = await _db.cursor();
      final page = await _api.send('GET', '/sync?since=$since');
      _ensureActive();
      await _db.transaction(() async {
        for (final kind in RecordKind.values) {
          for (final record in page![kind.name] as List) {
            final json = record as Map<String, dynamic>;
            // Máy chủ sẽ trả lời về thay đổi đang chờ này khi nó được gửi.
            if (await _db.isPending(kind, json['id'] as String)) continue;
            await _db.applyRecord(kind, json);
          }
        }
        await _db.saveCursor(page!['revision'] as int);
      });
      if (page!['hasMore'] != true) return;
    }
  }

  Future<String> _describe(OutboxRow change, String code) async {
    final body = change.body == null
        ? const <String, dynamic>{}
        : jsonDecode(change.body!) as Map<String, dynamic>;
    Future<String> category(Object? id) async {
      final row = await (_db.select(
        _db.categories,
      )..where((row) => row.id.equals('$id'))).getSingleOrNull();
      return row == null ? '' : ' “${row.name}”';
    }

    final subject = switch (change.kind) {
      RecordKind.categories =>
        body['name'] == null
            ? 'Danh mục${await category(change.recordId)}'
            : 'Danh mục “${body['name']}”',
      RecordKind.transactions when body.isNotEmpty =>
        'Giao dịch ${formatVnd(body['amount'] as int)} ngày '
            '${formatDate(DateTime.parse(body['occurredOn'] as String))}'
            '${body['note'] == '' ? '' : ' (${body['note']})'}',
      RecordKind.transactions => 'Giao dịch',
      RecordKind.budgets when body.isNotEmpty =>
        'Ngân sách${await category(body['categoryId'])} ${formatVnd(body['limitAmount'] as int)}',
      RecordKind.budgets => 'Ngân sách',
    };
    final reason = switch (code) {
      'record_deleted' ||
      'not_found' => 'đã bị xóa trên thiết bị khác nên không sửa được',
      'category_in_use' =>
        'đang được dùng trong giao dịch hoặc ngân sách ở thiết bị khác',
      'category_not_found' => 'không lưu được vì danh mục đã bị xóa',
      'category_not_expense' =>
        'không lưu được vì danh mục không còn là khoản chi',
      _ => 'không được máy chủ chấp nhận',
    };
    return '$subject $reason.';
  }
}
