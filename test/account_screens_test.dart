import 'package:flutter/material.dart';
import 'package:flutter_qlct/app/theme_controller.dart';
import 'package:flutter_qlct/auth/auth_service.dart';
import 'package:flutter_qlct/data/database.dart';
import 'package:flutter_qlct/main.dart';
import 'package:flutter_qlct/screens/home_screen.dart';
import 'package:flutter_qlct/screens/login_screen.dart';
import 'package:flutter_qlct/screens/settings_screen.dart';
import 'package:flutter_qlct/screens/verify_email_screen.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/fake_api.dart';

void main() {
  late FakeApi server;
  late AuthService auth;

  setUp(() {
    FlutterSecureStorage.setMockInitialValues({});
    SharedPreferences.setMockInitialValues({});
    server = FakeApi();
    auth = AuthService(
      server.client(),
      openDatabase: (_) async => memoryDatabase(),
      deleteDatabase: (_) async {},
    );
  });

  Future<void> open(WidgetTester tester) async {
    tester.view.physicalSize = const Size(400, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      QlctApp(
        auth: auth,
        themeController: ThemeController(await SharedPreferences.getInstance()),
      ),
    );
    await tester.pumpAndSettle();
  }

  /// Dừng bộ đếm thử lại trước khi kiểm thử kết thúc.
  Future<void> close(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox());
    await auth.store?.close();
    await tester.pumpAndSettle();
  }

  Finder field(String label) => find.widgetWithText(TextFormField, label);
  Future<void> tap(WidgetTester tester, String label) async {
    await tester.ensureVisible(find.text(label).last);
    await tester.tap(find.text(label).last);
    await tester.pumpAndSettle();
  }

  Future<void> signIn(WidgetTester tester, String email) async {
    await tester.enterText(field('Email'), email);
    await tester.enterText(field('Mật khẩu'), password);
    await tester.tap(find.widgetWithText(FilledButton, 'Đăng nhập'));
    await tester.pumpAndSettle();
  }

  Future<void> openSettings(WidgetTester tester) async {
    tester
        .state<NavigatorState>(find.byType(Navigator).first)
        .pushNamed('/settings');
    await tester.pumpAndSettle();
  }

  testWidgets('an unverified account goes from login to code to home', (
    tester,
  ) async {
    await open(tester);
    await signIn(tester, 'moi@example.com');
    expect(find.byType(VerifyEmailScreen), findsOneWidget);
    expect(server.log, contains('POST /auth/resend-code'));
    await tester.enterText(field('Mã xác nhận'), '000000');
    await tap(tester, 'Xác minh');
    expect(find.textContaining('Mã không đúng'), findsOneWidget);
    await tester.enterText(field('Mã xác nhận'), '123456');
    await tap(tester, 'Xác minh');
    expect(find.byType(HomeScreen), findsOneWidget);
    await close(tester);
  });

  testWidgets('a forgotten password is replaced with a code', (tester) async {
    await open(tester);
    await tap(tester, 'Quên mật khẩu?');
    await tester.enterText(field('Email'), 'an@example.com');
    await tap(tester, 'Gửi mã');
    await tester.enterText(field('Mã xác nhận'), '123456');
    await tester.enterText(field('Mật khẩu mới'), 'mat-khau-moi');
    await tap(tester, 'Đổi mật khẩu');
    expect(find.byType(LoginScreen), findsOneWidget);
    expect(server.log, [
      'POST /auth/forgot-password',
      'POST /auth/reset-password',
    ]);
    await close(tester);
  });

  testWidgets('signing out warns about unsent changes', (tester) async {
    await open(tester);
    await signIn(tester, 'an@example.com');
    server.offline = true;
    await auth.store!.finance.saveCategory(name: 'Mới', type: 'expense');
    await tester.pumpAndSettle();
    await openSettings(tester);
    await tap(tester, 'Đăng xuất');
    expect(find.textContaining('1 thay đổi chưa gửi'), findsOneWidget);
    await tap(tester, 'Ở lại');
    expect(auth.isSignedIn, isTrue);
    await tap(tester, 'Đăng xuất');
    await tap(tester, 'Vẫn đăng xuất');
    expect(find.byType(LoginScreen), findsOneWidget);
    await close(tester);
  });

  testWidgets('deleting the account asks for the password', (tester) async {
    await open(tester);
    await signIn(tester, 'an@example.com');
    await openSettings(tester);
    await tap(tester, 'Xóa tài khoản');
    await tester.enterText(field('Mật khẩu'), 'sai-mat-khau');
    await tap(tester, 'Xóa vĩnh viễn');
    expect(find.text('Sai mật khẩu.'), findsOneWidget);
    await tester.enterText(field('Mật khẩu'), password);
    await tap(tester, 'Xóa vĩnh viễn');
    expect(find.byType(SettingsScreen), findsNothing);
    expect(find.byType(LoginScreen), findsOneWidget);
    await close(tester);
  });

  testWidgets('a rejected change is shown until it is read', (tester) async {
    await open(tester);
    await signIn(tester, 'an@example.com');
    await auth.store!.database
        .into(auth.store!.database.notices)
        .insert(NoticesCompanion.insert(message: 'Giao dịch đã bị xóa.'));
    await tester.pumpAndSettle();
    expect(find.text('Giao dịch đã bị xóa.'), findsOneWidget);
    await tap(tester, 'Đã hiểu');
    expect(find.text('Giao dịch đã bị xóa.'), findsNothing);
    final database = auth.store!.database;
    expect(await database.select(database.notices).get(), isEmpty);
    await close(tester);
  });
}
