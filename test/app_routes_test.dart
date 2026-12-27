import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_qlct/app/app_routes.dart';
import 'package:flutter_qlct/auth/auth_gate.dart';
import 'package:flutter_qlct/auth/auth_service.dart';
import 'package:flutter_qlct/screens/login_screen.dart';

import 'support/fake_api.dart';

void main() {
  testWidgets('unauthenticated users see login at startup', (tester) async {
    await tester.pumpWidget(
      AuthScope(
        auth: AuthService(FakeApi().client()),
        child: const MaterialApp(home: AuthGate()),
      ),
    );
    await tester.pump();
    expect(find.byType(LoginScreen), findsOneWidget);
  });

  test('declares the core navigation paths', () {
    expect(
      AppRoutes.all,
      containsAll(<String>[
        AppRoutes.onboarding,
        AppRoutes.start,
        AppRoutes.login,
        AppRoutes.register,
        AppRoutes.verifyEmail,
        AppRoutes.resetPassword,
        AppRoutes.home,
        AppRoutes.transactions,
        AppRoutes.addTransaction,
        AppRoutes.transactionDetail,
        AppRoutes.reports,
        AppRoutes.budgets,
        AppRoutes.categories,
        AppRoutes.settings,
      ]),
    );
  });
}
