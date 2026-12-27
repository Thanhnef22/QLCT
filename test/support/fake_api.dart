import 'dart:convert';
import 'dart:io';

import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:flutter_qlct/data/api_client.dart';
import 'package:flutter_qlct/data/database.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

const foodId = '11111111-1111-4111-8111-111111111111';
const salaryId = '22222222-2222-4222-8222-222222222222';
const password = 'mat-khau-cua-an';

AppDatabase memoryDatabase() {
  // Mỗi thiết bị giả lập có database riêng, không dùng chung.
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  return AppDatabase(
    DatabaseConnection(
      NativeDatabase.memory(),
      closeStreamsSynchronously: true,
    ),
  );
}

/// Cùng quy tắc với API thật, đủ cho kiểm thử đồng bộ và đăng nhập.
class FakeApi {
  FakeApi() {
    _store('categories', foodId, {
      'name': 'Ăn uống',
      'type': 'expense',
      'icon': 'restaurant',
      'color': '#FF796B',
    });
    _store('categories', salaryId, {
      'name': 'Lương',
      'type': 'income',
      'icon': 'payments',
      'color': '#18B892',
    });
  }

  final records = <String, Map<String, Map<String, dynamic>>>{
    'categories': {},
    'transactions': {},
    'budgets': {},
  };
  final log = <String>[];
  int revision = 0;
  int tokens = 0;
  bool offline = false;
  int pageSize = 500;
  Set<String> validAccess = {};
  Set<String> validRefresh = {};

  /// Chạy trước khi xử lý; trả về phản hồi để thay cho máy chủ.
  Future<http.Response?> Function(http.Request request)? before;

  /// Xử lý xong nhưng app không nhận được phản hồi.
  bool loseNextResponse = false;

  ApiClient client({Duration timeout = const Duration(seconds: 2)}) =>
      ApiClient(
        'http://api.test',
        client: MockClient(_handle),
        timeout: timeout,
      );

  Session newSession([String id = 'an']) {
    final access = 'access-${++tokens}', refresh = 'refresh-$tokens';
    validAccess.add(access);
    validRefresh.add(refresh);
    return Session(
      accessToken: access,
      refreshToken: refresh,
      user: AuthUser(id: id, email: '$id@example.com', fullName: 'Nguyễn An'),
    );
  }

  Map<String, dynamic>? record(String kind, String id) => records[kind]![id];

  /// Thay đổi đến từ một thiết bị khác.
  void put(String kind, String id, Map<String, dynamic> body) =>
      _store(kind, id, body);
  void delete(String kind, String id) => _store(kind, id, {
    ...records[kind]![id]!,
    'deletedAt': '2026-12-27T00:00:00.000Z',
  });

  Map<String, dynamic> _store(
    String kind,
    String id,
    Map<String, dynamic> body,
  ) => records[kind]![id] = {
    'createdAt': '2026-12-27T00:00:00.000Z',
    'updatedAt': '2026-12-27T00:00:00.000Z',
    'deletedAt': null,
    ...body,
    'id': id,
    'revision': ++revision,
  };

  Future<http.Response> _handle(http.Request request) async {
    if (offline) throw const SocketException('offline');
    log.add('${request.method} ${request.url.path.substring(3)}');
    final replaced = await before?.call(request);
    if (replaced != null) return replaced;
    final response = _answer(request);
    if (loseNextResponse) {
      loseNextResponse = false;
      throw const SocketException('lost');
    }
    return response;
  }

  http.Response _answer(http.Request request) {
    final path = request.url.pathSegments.skip(1).toList();
    final body = request.body.isEmpty
        ? <String, dynamic>{}
        : jsonDecode(request.body) as Map<String, dynamic>;
    if (path.first == 'auth') return _auth(path[1], body);
    final token = request.headers['authorization']?.substring(7);
    if (!validAccess.contains(token)) return error(401, 'unauthorized');
    if (path.first == 'me') {
      return body['password'] == password
          ? http.Response('', 204)
          : error(403, 'wrong_password');
    }
    if (path.first == 'sync') return _sync(request.url);
    return request.method == 'PUT'
        ? _put(path[0], path[1], body)
        : _delete(path[0], path[1]);
  }

  http.Response _auth(String action, Map<String, dynamic> body) {
    switch (action) {
      case 'refresh':
        if (!validRefresh.remove(body['refreshToken'])) {
          return error(401, 'session_expired');
        }
        return json(newSession().toJson());
      case 'login':
        if (body['password'] != password) {
          return error(401, 'invalid_credentials');
        }
        final id = (body['email'] as String).split('@').first;
        return id == 'moi'
            ? error(403, 'email_not_verified')
            : json(newSession(id).toJson());
      case 'verify-email':
        return body['code'] == '123456' && body['password'] == password
            ? json(newSession('moi').toJson())
            : error(400, 'invalid_code');
      case 'reset-password' when body['code'] != '123456':
        return error(400, 'invalid_code');
      default:
        return http.Response('', 204);
    }
  }

  http.Response _put(String kind, String id, Map<String, dynamic> body) {
    final current = records[kind]![id];
    final create = body.remove('create') == true;
    if (current?['deletedAt'] != null && !create) {
      return error(409, 'record_deleted', current: current);
    }
    if (kind != 'categories') {
      final category = records['categories']![body['categoryId']];
      if (category == null || category['deletedAt'] != null) {
        return error(409, 'category_not_found', current: current);
      }
    }
    return json(_store(kind, id, body));
  }

  http.Response _delete(String kind, String id) {
    final current = records[kind]![id];
    if (current == null) return error(404, 'not_found', current: null);
    if (kind == 'categories' &&
        [...records['transactions']!.values, ...records['budgets']!.values].any(
          (item) => item['categoryId'] == id && item['deletedAt'] == null,
        )) {
      return error(409, 'category_in_use', current: current);
    }
    if (current['deletedAt'] == null) delete(kind, id);
    return http.Response('', 204);
  }

  http.Response _sync(Uri url) {
    final since = int.parse(url.queryParameters['since']!);
    final all =
        [
          for (final MapEntry(key: kind, value: items) in records.entries)
            for (final item in items.values)
              if ((item['revision'] as int) > since) (kind: kind, item: item),
        ]..sort(
          (a, b) =>
              (a.item['revision'] as int).compareTo(b.item['revision'] as int),
        );
    final page = all.take(pageSize).toList();
    return json({
      for (final kind in records.keys)
        kind: [
          for (final entry in page)
            if (entry.kind == kind) entry.item,
        ],
      'revision': page.isEmpty ? since : page.last.item['revision'],
      'hasMore': all.length > pageSize,
    });
  }

  static http.Response json(Map<String, dynamic> body, [int status = 200]) =>
      http.Response.bytes(utf8.encode(jsonEncode(body)), status);

  static http.Response error(
    int status,
    String code, {
    Object? current = _none,
  }) => json({
    'code': code,
    'message': code,
    if (!identical(current, _none)) 'current': current,
  }, status);
  static const _none = Object();
}
