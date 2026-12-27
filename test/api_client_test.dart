import 'package:flutter_qlct/data/api_client.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;

import 'support/fake_api.dart';

void main() {
  late FakeApi server;
  late ApiClient api;

  setUp(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    FlutterSecureStorage.setMockInitialValues({});
    server = FakeApi();
    api = server.client();
    await api.setSession(server.newSession());
  });

  Future<Map<String, dynamic>?> sync() => api.send('GET', '/sync?since=0');

  test(
    'renews an expired token once for many requests, then resends',
    () async {
      server.validAccess.clear();
      final pages = await Future.wait([sync(), sync(), sync()]);
      expect(pages.every((page) => page!['revision'] == 2), isTrue);
      expect(
        server.log.where((line) => line == 'POST /auth/refresh').length,
        1,
      );
      final reopened = server.client();
      await reopened.restoreSession();
      expect(reopened.session!.refreshToken, api.session!.refreshToken);
    },
  );

  test('ends the session only when the server says so', () async {
    var expired = 0;
    api.onSessionExpired = () => expired++;
    server.validAccess.clear();
    server.before = (request) async => request.url.path.endsWith('refresh')
        ? http.Response('Bad gateway', 502)
        : null;
    await expectLater(sync(), throwsA(isA<ApiException>()));
    expect(api.session, isNotNull);

    server.before = null;
    server.validRefresh.clear();
    await expectLater(sync(), throwsA(isA<SessionExpired>()));
    expect(api.session, isNull);
    expect(expired, 1);
  });

  test(
    'signing out during a renewal does not bring the session back',
    () async {
      server.validAccess.clear();
      server.before = (request) async {
        if (request.url.path.endsWith('refresh')) await api.setSession(null);
        return null;
      };
      await expectLater(sync(), throwsA(isA<SessionExpired>()));
      final reopened = server.client();
      await reopened.restoreSession();
      expect(reopened.session, isNull);
    },
  );

  test('never resends a request as the next user', () async {
    server.validAccess.clear();
    server.before = (request) async {
      server.before = null;
      await api.setSession(server.newSession('binh'));
      return FakeApi.error(401, 'unauthorized');
    };
    await expectLater(sync(), throwsA(isA<SessionExpired>()));
    expect(server.log, ['GET /sync']);
    expect(api.session!.user.id, 'binh');
  });

  test('reports lost connections and slow servers alike', () async {
    server.offline = true;
    await expectLater(sync(), throwsA(isA<NetworkFailure>()));
    server.offline = false;
    server.before = (_) async {
      await Future<void>.delayed(const Duration(seconds: 1));
      return null;
    };
    final impatient = server.client(timeout: const Duration(milliseconds: 20));
    await impatient.setSession(api.session);
    await expectLater(
      impatient.send('GET', '/sync?since=0'),
      throwsA(isA<NetworkFailure>()),
    );
  });

  test('starts signed out when the saved session is damaged', () async {
    FlutterSecureStorage.setMockInitialValues({'session': 'hỏng'});
    final reopened = server.client();
    await reopened.restoreSession();
    expect(reopened.session, isNull);
  });
}
