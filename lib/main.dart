import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'app/app_routes.dart';
import 'app/app_theme.dart';
import 'app/error_reporting.dart';
import 'app/theme_controller.dart';
import 'auth/auth_service.dart';
import 'data/api_client.dart';
import 'widgets/sync_notice_listener.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await startErrorReporting();
  LicenseRegistry.addLicense(() async* {
    for (final font in const ['Inter', 'Nunito']) {
      final license = await rootBundle.loadString('assets/fonts/OFL-$font.txt');
      yield LicenseEntryWithLineBreaks([font], license);
    }
  });
  final auth = AuthService(ApiClient(configuredApiUrl()));
  final preferences = await SharedPreferences.getInstance();
  await auth.restore();
  runApp(QlctApp(auth: auth, themeController: ThemeController(preferences)));
}

class QlctApp extends StatefulWidget {
  const QlctApp({required this.auth, this.themeController, super.key});

  final AuthService auth;
  final ThemeController? themeController;

  @override
  State<QlctApp> createState() => _QlctAppState();
}

class _QlctAppState extends State<QlctApp> {
  final _navigatorKey = GlobalKey<NavigatorState>();
  late final AppLifecycleListener _lifecycle;
  ThemeController? _controller;

  @override
  void initState() {
    super.initState();
    _lifecycle = AppLifecycleListener(
      onResume: () => widget.auth.store?.sync.sync(),
    );
    _controller = widget.themeController;
    if (_controller == null) {
      SharedPreferences.getInstance().then((preferences) {
        if (mounted) setState(() => _controller = ThemeController(preferences));
      });
    }
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final controller = _controller;
    if (controller == null) {
      return const MaterialApp(
        debugShowCheckedModeBanner: false,
        home: Scaffold(body: Center(child: CircularProgressIndicator())),
      );
    }
    return AuthScope(
      auth: widget.auth,
      child: ThemeControllerScope(
        controller: controller,
        child: AnimatedBuilder(
          animation: controller,
          builder: (context, _) => MaterialApp(
            title: 'QLCT',
            navigatorKey: _navigatorKey,
            builder: (_, child) => SyncNoticeListener(
              auth: widget.auth,
              navigatorKey: _navigatorKey,
              child: child!,
            ),
            debugShowCheckedModeBanner: false,
            theme: AppTheme.light,
            darkTheme: AppTheme.dark,
            themeMode: controller.mode,
            locale: const Locale('vi'),
            supportedLocales: const [Locale('vi')],
            localizationsDelegates: GlobalMaterialLocalizations.delegates,
            initialRoute: AppRoutes.start,
            onGenerateRoute: AppRoutes.onGenerateRoute,
          ),
        ),
      ),
    );
  }
}
