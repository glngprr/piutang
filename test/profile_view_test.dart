import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:piutang/app/routes/app_routes.dart';
import 'package:piutang/controllers/auth_controller.dart';
import 'package:piutang/services/auth_service.dart';
import 'package:piutang/views/dashboard/home_view.dart';
import 'package:piutang/views/profile/profile_view.dart';

class _FakeUser implements User {
  _FakeUser({this.displayName, this.email});

  @override
  final String? displayName;

  @override
  final String? email;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeAuthService implements AuthService {
  _FakeAuthService({User? initialUser}) : _currentUser = initialUser;

  final StreamController<User?> _authController =
      StreamController<User?>.broadcast();
  User? _currentUser;
  int logoutCalls = 0;

  @override
  Stream<User?> get authStateChanges => _authController.stream;

  @override
  User? get currentUser => _currentUser;

  @override
  Future<bool> hasActiveSession() async => _currentUser != null;

  @override
  Future<void> logout() async {
    logoutCalls++;
    _currentUser = null;
    _authController.add(null);
  }

  Future<void> dispose() => _authController.close();

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  late _FakeAuthService fakeAuthService;
  late AuthController authController;

  void setupAuth({User? user}) {
    fakeAuthService = _FakeAuthService(initialUser: user);
    authController = AuthController(fakeAuthService);
    Get.put<AuthService>(fakeAuthService, permanent: true);
    Get.put<AuthController>(authController, permanent: true);
  }

  setUp(() {
    Get.testMode = false;
  });

  tearDown(() async {
    Get.reset();
    await fakeAuthService.dispose();
  });

  Widget buildTestApp({String initialRoute = Routes.profile}) {
    return GetMaterialApp(
      initialRoute: initialRoute,
      getPages: <GetPage<dynamic>>[
        GetPage(
          name: Routes.login,
          page: () => const Scaffold(body: Center(child: Text('Halaman Login'))),
        ),
        GetPage(name: Routes.home, page: () => const HomeView()),
        GetPage(name: Routes.profile, page: () => const ProfileView()),
      ],
    );
  }

  group('ProfileView', () {
    testWidgets('menampilkan nama pemilik, inisial avatar, dan email',
        (tester) async {
      setupAuth(
        user: _FakeUser(
          displayName: 'Pak Budi',
          email: 'budi@warung.id',
        ),
      );

      await tester.pumpWidget(buildTestApp());
      await tester.pumpAndSettle();

      expect(
        find.descendant(
          of: find.byType(AppBar),
          matching: find.text('Profil'),
        ),
        findsOneWidget,
      );
      expect(find.text('P'), findsOneWidget);
      expect(find.text('Pak Budi'), findsOneWidget);
      expect(find.text('budi@warung.id'), findsOneWidget);
      expect(find.text('Keluar'), findsOneWidget);
    });

    testWidgets('menampilkan fallback ketika displayName dan email kosong',
        (tester) async {
      setupAuth(
        user: _FakeUser(displayName: '   ', email: null),
      );

      await tester.pumpWidget(buildTestApp());
      await tester.pumpAndSettle();

      expect(find.text('Pemilik Warung'), findsOneWidget);
      expect(find.text('P'), findsOneWidget);
      expect(find.text('-'), findsOneWidget);
    });

    testWidgets('membatalkan dialog konfirmasi tidak memanggil logout',
        (tester) async {
      setupAuth(
        user: _FakeUser(displayName: 'Pak Budi', email: 'budi@warung.id'),
      );

      await tester.pumpWidget(buildTestApp());
      await tester.pumpAndSettle();

      await tester.tap(find.text('Keluar'));
      await tester.pumpAndSettle();

      expect(
        find.text('Anda yakin ingin keluar dari akun ini?'),
        findsOneWidget,
      );

      await tester.tap(find.text('Batal'));
      await tester.pumpAndSettle();

      expect(fakeAuthService.logoutCalls, 0);
      expect(find.byType(ProfileView), findsOneWidget);
    });

    testWidgets('konfirmasi logout memanggil logout dan mengarahkan ke Login',
        (tester) async {
      setupAuth(
        user: _FakeUser(displayName: 'Pak Budi', email: 'budi@warung.id'),
      );

      await tester.pumpWidget(buildTestApp());
      await tester.pumpAndSettle();

      await tester.tap(find.text('Keluar'));
      await tester.pumpAndSettle();

      await tester.tap(
        find.descendant(
          of: find.byType(AlertDialog),
          matching: find.widgetWithText(FilledButton, 'Keluar'),
        ),
      );
      await tester.pumpAndSettle();

      expect(fakeAuthService.logoutCalls, 1);
      expect(find.text('Halaman Login'), findsOneWidget);
    });

    testWidgets('tombol Keluar dinonaktifkan saat isLoading true',
        (tester) async {
      setupAuth(
        user: _FakeUser(displayName: 'Pak Budi', email: 'budi@warung.id'),
      );

      await tester.pumpWidget(buildTestApp());
      await tester.pumpAndSettle();

      authController.isLoading.value = true;
      await tester.pump();

      final button = tester.widget<ButtonStyleButton>(
        find.ancestor(
          of: find.text('Keluar'),
          matching: find.byWidgetPredicate((w) => w is FilledButton),
        ),
      );
      expect(button.onPressed, isNull);
    });

    testWidgets('navigasi dari HomeView Buka Profil membuka ProfileView',
        (tester) async {
      setupAuth(
        user: _FakeUser(displayName: 'Pak Budi', email: 'budi@warung.id'),
      );

      await tester.pumpWidget(buildTestApp(initialRoute: Routes.home));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Buka Profil'));
      await tester.pumpAndSettle();

      expect(find.byType(ProfileView), findsOneWidget);
      expect(find.text('budi@warung.id'), findsOneWidget);
    });
  });
}
