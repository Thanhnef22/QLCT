import 'dart:async';

import 'package:flutter/widgets.dart';

import '../data/api_client.dart';
import '../data/database.dart';
import '../data/sync_engine.dart';
import '../finance/finance_repository.dart';

/// Dữ liệu trên máy của người đang đăng nhập.
class UserStore {
  UserStore(this.database, ApiClient api) : sync = SyncEngine(database, api) {
    finance = FinanceRepository(database, sync);
  }

  final AppDatabase database;
  final SyncEngine sync;
  late final FinanceRepository finance;

  Future<void> close() {
    sync.stop();
    return database.close();
  }
}

/// Phiên đăng nhập, và dữ liệu đi kèm phiên đó.
class AuthService extends ChangeNotifier {
  AuthService(
    this._api, {
    this._openDatabase = AppDatabase.open,
    this._deleteDatabase = AppDatabase.deleteFor,
  }) {
    _api.onSessionExpired = _closeStore;
  }

  final ApiClient _api;
  final Future<AppDatabase> Function(String userId) _openDatabase;
  final Future<void> Function(String userId) _deleteDatabase;
  UserStore? _store;

  AuthUser? get currentUser => _store == null ? null : _api.session?.user;
  bool get isSignedIn => currentUser != null;
  UserStore? get store => _store;

  /// Gọi một lần khi mở app.
  Future<void> restore() async {
    await _api.restoreSession();
    if (_api.session != null) await _openStore();
  }

  Future<void> register({
    required String fullName,
    required String email,
    required String password,
  }) => _api.request(
    'POST',
    '/auth/register',
    body: {'fullName': fullName, 'email': email, 'password': password},
  );

  Future<void> resendCode(String email) =>
      _api.request('POST', '/auth/resend-code', body: {'email': email});

  Future<void> verifyEmail({
    required String email,
    required String password,
    required String code,
  }) => _startSession('/auth/verify-email', {
    'email': email,
    'password': password,
    'code': code,
  });

  Future<void> signIn({required String email, required String password}) =>
      _startSession('/auth/login', {'email': email, 'password': password});

  Future<void> sendPasswordReset(String email) =>
      _api.request('POST', '/auth/forgot-password', body: {'email': email});

  Future<void> resetPassword({
    required String email,
    required String code,
    required String password,
  }) => _api.request(
    'POST',
    '/auth/reset-password',
    body: {'email': email, 'code': code, 'password': password},
  );

  /// Số thay đổi sẽ mất nếu đăng xuất ngay.
  Future<int> pendingCount() async => await _store?.finance.pendingCount() ?? 0;

  /// Xóa dữ liệu trên máy. Không cần mạng: báo máy chủ hủy phiên nếu được.
  Future<void> signOut() async {
    final session = _api.session;
    await _forgetUser();
    if (session == null) return;
    unawaited(
      _api
          .request(
            'POST',
            '/auth/logout',
            body: {'refreshToken': session.refreshToken},
          )
          .then<void>((_) {}, onError: (_) {}),
    );
  }

  Future<void> deleteAccount(String password) async {
    await _api.send('DELETE', '/me', body: {'password': password});
    await _forgetUser();
  }

  Future<void> _startSession(String path, Map<String, dynamic> body) async {
    final json = await _api.request('POST', path, body: body);
    await _api.setSession(Session.fromJson(json!));
    await _openStore();
  }

  Future<void> _openStore() async {
    await _store?.close();
    final store = UserStore(await _openDatabase(_api.session!.user.id), _api);
    _store = store;
    notifyListeners();
    unawaited(store.sync.sync());
  }

  /// Đóng nhưng không xóa tệp: thay đổi chưa gửi còn nguyên cho lần đăng nhập
  /// sau của chính người này.
  Future<void> _closeStore() async {
    final store = _store;
    _store = null;
    // Màn hình thôi đọc dữ liệu trước khi database đóng.
    notifyListeners();
    await store?.close();
  }

  Future<void> _forgetUser() async {
    final userId = _api.session?.user.id;
    await _api.setSession(null);
    await _closeStore();
    if (userId != null) await _deleteDatabase(userId);
  }
}

class AuthScope extends InheritedNotifier<AuthService> {
  const AuthScope({required AuthService auth, required super.child, super.key})
    : super(notifier: auth);

  /// Không đăng ký dựng lại, nên dùng được trong `initState`.
  static AuthService read(BuildContext context) =>
      context.getInheritedWidgetOfExactType<AuthScope>()!.notifier!;

  static AuthService watch(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<AuthScope>()!.notifier!;

  /// Dữ liệu của người đang đăng nhập; chỉ gọi trong màn hình sau `AuthGate`.
  static FinanceRepository finance(BuildContext context) =>
      read(context).store!.finance;
}
