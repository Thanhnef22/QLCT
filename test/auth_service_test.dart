import 'dart:async';

import 'package:flutter_qlct/auth/auth_service.dart';
import 'package:flutter_qlct/data/api_client.dart';
import 'package:flutter_qlct/data/database.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/fake_api.dart';

void main() {
  late FakeApi server;
  late AuthService auth;
  late List<String> opened, deleted;

  AuthService newApp() {
    final service = AuthService(
      server.client(),
      openDatabase: (id) async {
        opened.add(id);
        return memoryDatabase();
      },
      deleteDatabase: (id) async => deleted.add(id),
    );
    addTearDown(() async {
      service.store?.sync.stop();
      await service.store?.close();
    });
    return service;
  }

  setUp(() {
    TestWidgetsFlutterBinding.ensureInitialized();
    FlutterSecureStorage.setMockInitialValues({});
    server = FakeApi();
    opened = [];
    deleted = [];
    auth = newApp();
  });

  Future<void> signIn() =>
      auth.signIn(email: 'an@example.com', password: password);
  Future<void> addOffline() async {
    await auth.store!.sync.sync();
    server.offline = true;
    await auth.store!.finance.saveTransaction(
      amount: 1000,
      categoryId: foodId,
      date: DateTime(2026, 12, 27),
    );
  }

  test('signing in downloads data and survives a restart offline', () async {
    await signIn();
    await auth.store!.sync.sync();
    expect(await auth.store!.finance.watchCategories().first, hasLength(2));
    server.offline = true;
    final reopened = newApp();
    await reopened.restore();
    expect(reopened.currentUser!.fullName, 'Nguyễn An');
    expect(opened, ['an', 'an']);
  });

  test('a wrong password leaves nobody signed in', () async {
    await expectLater(
      auth.signIn(email: 'an@example.com', password: 'sai'),
      throwsA(isA<ApiException>()),
    );
    expect(auth.isSignedIn, isFalse);
    expect(opened, isEmpty);
  });

  test('signing out works offline and wipes this phone', () async {
    await signIn();
    await addOffline();
    expect(await auth.pendingCount(), 1);
    await auth.signOut();
    expect(auth.isSignedIn, isFalse);
    expect(deleted, ['an']);
    final reopened = newApp();
    await reopened.restore();
    expect(reopened.isSignedIn, isFalse);
  });

  test('signing out during a sync leaves nothing behind', () async {
    await signIn();
    await auth.store!.sync.sync();
    final arrived = Completer<void>(), release = Completer<void>();
    server.before = (request) async {
      if (request.url.path.endsWith('sync')) {
        arrived.complete();
        await release.future;
      }
      return null;
    };
    final running = auth.store!.sync.sync();
    await arrived.future;
    await auth.signOut();
    release.complete();
    await running;
    expect(auth.isSignedIn, isFalse);
    expect(deleted, ['an']);
  });

  test('an ended session keeps unsent changes on the phone', () async {
    await signIn();
    await addOffline();
    server.offline = false;
    server.validAccess.clear();
    server.validRefresh.clear();
    final signedOut = Completer<void>();
    auth.addListener(() {
      if (!auth.isSignedIn) signedOut.complete();
    });
    await auth.store!.sync.sync();
    await signedOut.future;
    await Future<void>.delayed(const Duration(milliseconds: 50));
    expect(deleted, isEmpty);
  });

  test('deleting the account needs the right password', () async {
    await signIn();
    await expectLater(auth.deleteAccount('sai'), throwsA(isA<ApiException>()));
    expect(auth.isSignedIn, isTrue);
    expect(deleted, isEmpty);
    await auth.deleteAccount(password);
    expect(auth.isSignedIn, isFalse);
    expect(deleted, ['an']);
  });

  test('each user has a separate file name', () async {
    // Dữ liệu của hai người không bao giờ nằm chung một tệp.
    await signIn();
    await auth.signOut();
    await auth.signIn(email: 'binh@example.com', password: password);
    expect(opened, ['an', 'binh']);
    expect(auth.store!.database, isA<AppDatabase>());
  });
}
