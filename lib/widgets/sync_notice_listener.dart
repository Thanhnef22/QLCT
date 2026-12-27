import 'dart:async';

import 'package:flutter/material.dart';

import '../auth/auth_service.dart';
import '../data/database.dart';

/// Báo những thay đổi bị máy chủ từ chối. Thông báo nằm trong SQLite nên còn
/// nguyên sau khi tắt app, cho đến khi người dùng bấm đã hiểu.
class SyncNoticeListener extends StatefulWidget {
  const SyncNoticeListener({
    required this.auth,
    required this.navigatorKey,
    required this.child,
    super.key,
  });

  final AuthService auth;
  final GlobalKey<NavigatorState> navigatorKey;
  final Widget child;

  @override
  State<SyncNoticeListener> createState() => _SyncNoticeListenerState();
}

class _SyncNoticeListenerState extends State<SyncNoticeListener> {
  StreamSubscription<List<NoticeRow>>? _subscription;
  UserStore? _store;
  bool _open = false;

  @override
  void initState() {
    super.initState();
    widget.auth.addListener(_follow);
    _follow();
  }

  @override
  void dispose() {
    widget.auth.removeListener(_follow);
    _subscription?.cancel();
    super.dispose();
  }

  void _follow() {
    final store = widget.auth.store;
    if (identical(store, _store)) return;
    _store = store;
    _listen();
  }

  void _listen() {
    _subscription?.cancel();
    _subscription = _store?.finance.watchNotices().listen(_show);
  }

  Future<void> _show(List<NoticeRow> notices) async {
    if (notices.isEmpty || _open) return;
    final context = widget.navigatorKey.currentContext;
    final store = _store;
    if (store == null) return;
    if (context == null) return _retryNextFrame();
    _open = true;
    final read = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (context) => AlertDialog(
        title: const Text('Có thay đổi không được lưu'),
        content: SingleChildScrollView(
          child: Text(notices.map((item) => item.message).join('\n\n')),
        ),
        actions: [
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Đã hiểu'),
          ),
        ],
      ),
    );
    _open = false;
    if (!mounted || !identical(store, _store)) return;
    // Chuyển trang, như lúc vừa đăng nhập, có thể đóng hộp thoại trước khi đọc.
    if (read != true) return _retryNextFrame();
    // Xóa xong, luồng dữ liệu tự báo lại những thông báo đến sau.
    await store.finance.dismissNotices(notices);
  }

  void _retryNextFrame() {
    WidgetsBinding.instance
      ..addPostFrameCallback((_) {
        if (mounted) _listen();
      })
      ..ensureVisualUpdate();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
