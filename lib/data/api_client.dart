import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:http/http.dart' as http;

/// Không tới được máy chủ: mất mạng, hết thời gian chờ, lỗi bắt tay TLS.
class NetworkFailure implements Exception {
  const NetworkFailure();
}

/// Phiên đã kết thúc trên máy chủ; người dùng phải đăng nhập lại.
class SessionExpired implements Exception {
  const SessionExpired();
}

/// Máy chủ trả lời lỗi. `code` là mã trong README của backend.
class ApiException implements Exception {
  const ApiException(this.status, [this.body = const {}]);

  final int status;
  final Map<String, dynamic> body;

  String get code => body['code'] is String ? body['code'] as String : '';

  /// API từ chối rõ ràng một thay đổi dữ liệu. Phản hồi lạ, như trang lỗi của
  /// proxy hay đường dẫn không tồn tại, không tính: thay đổi phải được giữ lại.
  bool get isRejection =>
      (status == 400 && code == 'validation_failed') ||
      ((status == 404 || status == 409) && body.containsKey('current'));
}

class AuthUser {
  const AuthUser({
    required this.id,
    required this.email,
    required this.fullName,
  });

  AuthUser.fromJson(Map<String, dynamic> json)
    : this(
        id: json['id'] as String,
        email: json['email'] as String,
        fullName: json['fullName'] as String,
      );

  final String id;
  final String email;
  final String fullName;

  Map<String, dynamic> toJson() => {
    'id': id,
    'email': email,
    'fullName': fullName,
  };
}

class Session {
  const Session({
    required this.accessToken,
    required this.refreshToken,
    required this.user,
  });

  Session.fromJson(Map<String, dynamic> json)
    : this(
        accessToken: json['accessToken'] as String,
        refreshToken: json['refreshToken'] as String,
        user: AuthUser.fromJson(json['user'] as Map<String, dynamic>),
      );

  final String accessToken;
  final String refreshToken;
  final AuthUser user;

  Map<String, dynamic> toJson() => {
    'accessToken': accessToken,
    'refreshToken': refreshToken,
    'user': user.toJson(),
  };
}

/// Địa chỉ API, đặt khi build: `--dart-define=API_URL=https://...`.
/// Mặc định là máy đang phát triển, nhìn từ máy ảo Android.
String configuredApiUrl() {
  const url = String.fromEnvironment(
    'API_URL',
    defaultValue: 'http://10.0.2.2:3000',
  );
  if (kReleaseMode && !url.startsWith('https://')) {
    throw StateError('Bản phát hành cần --dart-define=API_URL=https://...');
  }
  return url;
}

class ApiClient {
  ApiClient(
    this.baseUrl, {
    http.Client? client,
    this._storage = const FlutterSecureStorage(),
    this.timeout = const Duration(seconds: 15),
  }) : _client = client ?? http.Client();

  static const _sessionKey = 'session';

  final String baseUrl;
  final Duration timeout;
  final http.Client _client;
  final FlutterSecureStorage _storage;
  Session? _session;
  Future<void>? _refreshing;

  /// Gọi khi máy chủ báo phiên đã kết thúc.
  VoidCallback? onSessionExpired;

  Session? get session => _session;

  Future<void> restoreSession() async {
    try {
      final saved = await _storage.read(key: _sessionKey);
      if (saved == null) return;
      _session = Session.fromJson(jsonDecode(saved) as Map<String, dynamic>);
    } catch (_) {
      // Khóa của Keystore mất hoặc dữ liệu hỏng: coi như chưa đăng nhập.
      await _storage.delete(key: _sessionKey);
    }
  }

  Future<void> setSession(Session? session) async {
    _session = session;
    if (session == null) {
      await _storage.delete(key: _sessionKey);
    } else {
      await _storage.write(
        key: _sessionKey,
        value: jsonEncode(session.toJson()),
      );
    }
  }

  /// Gọi API với tư cách người đang đăng nhập, tự đổi token khi hết hạn.
  Future<Map<String, dynamic>?> send(
    String method,
    String path, {
    Map<String, dynamic>? body,
  }) async {
    final used = _session;
    if (used == null) throw const SessionExpired();
    try {
      return await request(method, path, body: body, token: used.accessToken);
    } on ApiException catch (error) {
      if (error.status != 401) rethrow;
    }
    await _refresh(used);
    final renewed = _session;
    // Người khác có thể đã đăng nhập trong lúc chờ.
    if (renewed?.user.id != used.user.id) throw const SessionExpired();
    return request(method, path, body: body, token: renewed!.accessToken);
  }

  /// Nhiều yêu cầu cùng gặp token hết hạn chỉ đổi token một lần: dùng lại token
  /// cũ quá 30 giây bị máy chủ coi là lộ và hủy phiên.
  Future<void> _refresh(Session used) async {
    if (!identical(_session, used)) return;
    return _refreshing ??= _renew(used).whenComplete(() => _refreshing = null);
  }

  Future<void> _renew(Session used) async {
    try {
      final json = await request(
        'POST',
        '/auth/refresh',
        body: {'refreshToken': used.refreshToken},
      );
      // Người dùng có thể đã đăng xuất trong lúc chờ.
      if (identical(_session, used)) await setSession(Session.fromJson(json!));
    } on ApiException catch (error) {
      if (error.code != 'session_expired') rethrow;
      if (identical(_session, used)) {
        await setSession(null);
        onSessionExpired?.call();
      }
      throw const SessionExpired();
    }
  }

  Future<Map<String, dynamic>?> request(
    String method,
    String path, {
    Map<String, dynamic>? body,
    String? token,
  }) async {
    final request = http.Request(method, Uri.parse('$baseUrl/v1$path'));
    if (token != null) request.headers['authorization'] = 'Bearer $token';
    if (body != null) {
      request.headers['content-type'] = 'application/json';
      request.body = jsonEncode(body);
    }
    final http.Response response;
    try {
      response = await _client
          .send(request)
          .then(http.Response.fromStream)
          .timeout(timeout);
    } on TimeoutException {
      throw const NetworkFailure();
    } on IOException {
      throw const NetworkFailure();
    } on http.ClientException {
      throw const NetworkFailure();
    }
    if (response.statusCode == 204) return null;
    Object? json;
    try {
      json = jsonDecode(utf8.decode(response.bodyBytes));
    } on FormatException {
      json = null;
    }
    if (response.statusCode == 200 && json is Map<String, dynamic>) return json;
    throw ApiException(
      response.statusCode,
      json is Map<String, dynamic> ? json : const {},
    );
  }
}
