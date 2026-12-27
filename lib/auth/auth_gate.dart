import 'package:flutter/material.dart';

import '../screens/home_screen.dart';
import '../screens/login_screen.dart';
import 'auth_service.dart';

/// Chỉ hiện trang bên trong khi đã đăng nhập, kể cả khi phiên hết giữa chừng.
class AuthGate extends StatelessWidget {
  const AuthGate({this.protectedPage, super.key});

  final Widget? protectedPage;

  @override
  Widget build(BuildContext context) => AuthScope.watch(context).isSignedIn
      ? protectedPage ?? const HomeScreen()
      : const LoginScreen();
}
