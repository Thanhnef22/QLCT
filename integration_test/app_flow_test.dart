import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_qlct/app/theme_controller.dart';
import 'package:flutter_qlct/auth/auth_service.dart';
import 'package:flutter_qlct/data/api_client.dart';
import 'package:flutter_qlct/data/sync_engine.dart';
import 'package:flutter_qlct/main.dart';
import 'package:flutter_qlct/screens/home_screen.dart';
import 'package:flutter_qlct/screens/login_screen.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:integration_test/integration_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Cần API và Mailpit đang chạy trên máy phát triển, xem `backend/README.md`.
/// Lệnh: `flutter test integration_test`.
const _mailpit = 'http://10.0.2.2:8025';

class _Network extends http.BaseClient {
  final _inner = http.Client();
  bool offline = false;

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) =>
      offline ? throw const SocketException('offline') : _inner.send(request);
}

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('register, work offline, sync, restart and delete the account', (
    tester,
  ) async {
    final email = 'test-${DateTime.now().microsecondsSinceEpoch}@example.com';
    const password = 'mat-khau-thu-123';
    final network = _Network();
    var auth = AuthService(ApiClient(configuredApiUrl(), client: network));

    Future<void> until(String what, bool Function() ready) async {
      for (var i = 0; i < 150; i++) {
        await tester.pump(const Duration(milliseconds: 100));
        if (ready()) return;
      }
      fail('Chờ quá lâu: $what');
    }

    Future<void> show(Finder finder) =>
        until('$finder', () => finder.evaluate().isNotEmpty);
    Future<void> tap(Finder finder) async {
      await show(finder);
      await tester.ensureVisible(finder.last);
      await tester.pump(const Duration(milliseconds: 400));
      await tester.tap(finder.last);
      await tester.pump(const Duration(milliseconds: 400));
    }

    Future<void> enter(String label, String text) async {
      final field = find.widgetWithText(TextFormField, label);
      await show(field);
      await tester.ensureVisible(field);
      await tester.enterText(field, text);
    }

    Future<void> start() async => tester.pumpWidget(
      QlctApp(
        key: UniqueKey(),
        auth: auth,
        themeController: ThemeController(await SharedPreferences.getInstance()),
      ),
    );

    // Thiết bị thứ hai: gọi thẳng API bằng phiên riêng.
    final other = ApiClient(configuredApiUrl());
    Future<Map<String, dynamic>> serverCopy() async {
      final login = await other.request(
        'POST',
        '/auth/login',
        body: {'email': email, 'password': password},
      );
      return (await other.request(
        'GET',
        '/sync?since=0',
        token: login!['accessToken'] as String,
      ))!;
    }

    await start();
    await tap(find.text('Đăng ký'));
    await enter('Họ và tên', 'Nguyễn An');
    await enter('Email', email);
    await enter('Mật khẩu', password);
    await enter('Xác nhận mật khẩu', password);
    FocusManager.instance.primaryFocus?.unfocus();
    await tap(find.widgetWithText(FilledButton, 'Tạo tài khoản'));
    await enter('Mã xác nhận', await _code(email));
    await tap(find.widgetWithText(FilledButton, 'Xác minh'));
    await show(find.byType(HomeScreen));

    await auth.store!.sync.sync();
    expect(auth.store!.sync.state.value, SyncState.synced);
    final categories = await auth.store!.finance.watchCategories().first;
    expect(categories, hasLength(13));

    // Ghi khi mất mạng: thấy ngay trên màn hình, chưa lên máy chủ.
    network.offline = true;
    final food = categories.firstWhere((item) => item.name == 'Ăn uống');
    await auth.store!.finance.saveTransaction(
      amount: 85000,
      categoryId: food.id,
      date: DateTime.now(),
      note: 'Bún bò',
    );
    await show(find.textContaining('Đang chờ kết nối'));
    await show(find.textContaining('85.000'));
    expect((await serverCopy())['transactions'], isEmpty);

    // Tắt rồi mở lại app khi vẫn mất mạng: phiên và thay đổi còn nguyên.
    await tester.pumpWidget(const SizedBox());
    await auth.store!.close();
    auth = AuthService(ApiClient(configuredApiUrl(), client: network));
    await auth.restore();
    expect(auth.currentUser!.email, email);
    expect(await auth.pendingCount(), 1);
    await start();
    await show(find.textContaining('85.000'));

    network.offline = false;
    await auth.store!.sync.sync();
    await auth.store!.sync.sync();
    expect(await auth.pendingCount(), 0);
    final [saved] = (await serverCopy())['transactions'] as List;
    expect(saved['amount'], 85000);
    expect(saved['note'], 'Bún bò');

    tester
        .state<NavigatorState>(find.byType(Navigator).first)
        .pushNamed('/settings');
    await tap(find.text('Xóa tài khoản'));
    await enter('Mật khẩu', password);
    await tap(find.text('Xóa vĩnh viễn'));
    await show(find.byType(LoginScreen));
    await expectLater(serverCopy(), throwsA(isA<ApiException>()));
  });
}

Future<String> _code(String email) async {
  for (var i = 0; i < 40; i++) {
    final found = await http.get(
      Uri.parse('$_mailpit/api/v1/search?query=to:$email'),
    );
    final messages = jsonDecode(found.body)['messages'] as List;
    if (messages.isNotEmpty) {
      final message = await http.get(
        Uri.parse('$_mailpit/api/v1/message/${messages.first['ID']}'),
      );
      return RegExp(r'\b\d{6}\b')
          .firstMatch(jsonDecode(message.body)['Text'] as String)!
          .group(0)!;
    }
    await Future<void>.delayed(const Duration(milliseconds: 250));
  }
  fail('Không nhận được thư xác minh.');
}
