import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:piutang/app/routes/app_pages.dart';
import 'package:piutang/app/routes/app_routes.dart';
import 'package:piutang/controllers/auth_controller.dart';
import 'package:piutang/controllers/customer_controller.dart';
import 'package:piutang/services/auth_service.dart';
import 'package:piutang/services/firestore_service.dart';
import 'package:piutang/views/auth/login_view.dart';
import 'package:piutang/views/customers/customer_form_view.dart';
import 'package:piutang/views/customers/customer_list_view.dart';
import 'package:piutang/views/dashboard/home_view.dart';
import 'package:piutang/views/profile/profile_view.dart';

class _FakeUser implements User {
  _FakeUser({
    required this.uid,
    this.displayName,
    this.email,
  });

  @override
  final String uid;

  @override
  final String? displayName;

  @override
  final String? email;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeAuthService implements AuthService {
  final StreamController<User?> _authController =
      StreamController<User?>.broadcast();
  User? _currentUser;
  bool failNextLogin = false;

  @override
  Stream<User?> get authStateChanges => _authController.stream;

  @override
  User? get currentUser => _currentUser;

  @override
  Future<bool> hasActiveSession() async => _currentUser != null;

  @override
  Future<void> login({required String email, required String password}) async {
    if (failNextLogin) {
      failNextLogin = false;
      throw const AuthFailure('Email atau password salah.');
    }
    _currentUser = _FakeUser(
      uid: 'owner-1',
      displayName: 'Pemilik Toko',
      email: email,
    );
    _authController.add(_currentUser);
  }

  @override
  Future<void> logout() async {
    _currentUser = null;
    _authController.add(null);
  }

  Future<void> dispose() => _authController.close();

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeCustomerDataSource implements CustomerDataSource {
  final Map<String, Map<String, dynamic>> storage =
      <String, Map<String, dynamic>>{};
  FirebaseException? nextError;

  void _maybeThrow() {
    final error = nextError;
    if (error != null) {
      nextError = null;
      throw error;
    }
  }

  @override
  Future<void> createCustomer(
    String customerId,
    Map<String, dynamic> data,
  ) async {
    _maybeThrow();
    storage[customerId] = Map<String, dynamic>.from(data);
  }

  @override
  Future<List<Map<String, dynamic>>> getActiveCustomers(String userId) async {
    _maybeThrow();
    return storage.values
        .where(
          (doc) => doc['user_id'] == userId && doc['is_archived'] == false,
        )
        .map((doc) => Map<String, dynamic>.from(doc))
        .toList();
  }

  @override
  Future<List<Map<String, dynamic>>> getArchivedCustomers(String userId) async {
    _maybeThrow();
    return storage.values
        .where(
          (doc) => doc['user_id'] == userId && doc['is_archived'] == true,
        )
        .map((doc) => Map<String, dynamic>.from(doc))
        .toList();
  }

  @override
  Future<Map<String, dynamic>?> getCustomerById(String customerId) async {
    _maybeThrow();
    final doc = storage[customerId];
    return doc == null ? null : Map<String, dynamic>.from(doc);
  }

  @override
  Future<void> updateCustomer(
    String customerId,
    Map<String, dynamic> data,
  ) async {
    _maybeThrow();
    final existing = storage[customerId];
    if (existing == null) return;
    storage[customerId] = <String, dynamic>{...existing, ...data};
  }

  @override
  Future<void> archiveCustomer(String customerId) async {
    _maybeThrow();
    final existing = storage[customerId];
    if (existing == null) return;
    storage[customerId] = <String, dynamic>{...existing, 'is_archived': true};
  }

  @override
  Future<void> restoreCustomer(String customerId) async {
    _maybeThrow();
    final existing = storage[customerId];
    if (existing == null) return;
    storage[customerId] = <String, dynamic>{...existing, 'is_archived': false};
  }

  @override
  Future<void> deleteCustomer(String customerId) async {
    _maybeThrow();
    storage.remove(customerId);
  }
}

void main() {
  late _FakeAuthService fakeAuthService;
  late _FakeCustomerDataSource fakeDataSource;
  late FirestoreService firestoreService;
  late AuthController authController;
  int idSequence = 0;

  setUp(() {
    Get.testMode = false;
    idSequence = 0;
    fakeAuthService = _FakeAuthService();
    fakeDataSource = _FakeCustomerDataSource();
    firestoreService = FirestoreService(
      dataSource: fakeDataSource,
      currentUidProvider: () => fakeAuthService.currentUser?.uid,
      idGenerator: () => 'cust-${++idSequence}',
    );
    authController = AuthController(fakeAuthService);

    Get.put<AuthService>(fakeAuthService, permanent: true);
    Get.put<FirestoreService>(firestoreService, permanent: true);
    Get.put<AuthController>(authController, permanent: true);
  });

  tearDown(() async {
    Get.reset();
    await fakeAuthService.dispose();
  });

  Widget buildApp({String initialRoute = Routes.login}) {
    return GetMaterialApp(
      initialRoute: initialRoute,
      getPages: AppPages.pages,
    );
  }

  group('Alur Integrasi Aplikasi PIUTANG', () {
    testWidgets(
      'alur penuh: login gagal -> login berhasil -> CRUD & arsip pelanggan -> profil -> logout',
      (tester) async {
        await tester.pumpWidget(buildApp());
        await tester.pumpAndSettle();

        expect(find.byType(LoginView), findsOneWidget);

        // 1. Simulasi login gagal.
        fakeAuthService.failNextLogin = true;
        final loginFields = find.byType(TextFormField);
        await tester.enterText(loginFields.at(0), 'pemilik@warung.id');
        await tester.enterText(loginFields.at(1), 'salah123');
        await tester.tap(find.text('Masuk'));
        await tester.pumpAndSettle();

        expect(find.text('Email atau password salah.'), findsOneWidget);
        expect(find.byType(LoginView), findsOneWidget);

        // 2. Login berhasil -> redirect otomatis ke HomeView.
        await tester.enterText(loginFields.at(1), 'benar123');
        await tester.tap(find.text('Masuk'));
        await tester.pumpAndSettle();

        expect(find.byType(HomeView), findsOneWidget);
        expect(find.text('Halo, Pemilik Toko'), findsOneWidget);

        // 3. Buka Daftar Pelanggan via HomeView dan CustomerBinding.
        await tester.tap(find.text('Kelola Pelanggan'));
        await tester.pumpAndSettle();

        expect(find.byType(CustomerListView), findsOneWidget);
        expect(Get.isRegistered<CustomerController>(), isTrue);
        expect(find.text('Belum ada pelanggan'), findsOneWidget);

        // 4. Tambah pelanggan baru + validasi nama kosong.
        await tester.tap(find.text('Tambah'));
        await tester.pumpAndSettle();
        expect(find.byType(CustomerFormView), findsOneWidget);

        await tester.tap(find.text('Simpan'));
        await tester.pump();
        expect(find.text('Nama pelanggan wajib diisi.'), findsOneWidget);

        final formFields = find.byType(TextFormField);
        await tester.enterText(formFields.at(0), 'Toko Maju');
        await tester.enterText(formFields.at(1), '08123456789');
        await tester.tap(find.text('Simpan'));
        await tester.pumpAndSettle();
        await tester.pump(const Duration(seconds: 4));
        await tester.pumpAndSettle();

        expect(find.byType(CustomerListView), findsOneWidget);
        expect(find.text('Toko Maju'), findsOneWidget);
        expect(find.text('08123456789'), findsOneWidget);

        final storedAfterCreate = fakeDataSource.storage['cust-1'];
        expect(storedAfterCreate?['id'], 'cust-1');
        expect(storedAfterCreate?['user_id'], 'owner-1');
        expect(storedAfterCreate?['is_archived'], isFalse);

        // 5. Ubah pelanggan dan kosongkan nomor telepon -> fallback tampil.
        await tester.tap(find.byTooltip('Ubah'));
        await tester.pumpAndSettle();
        expect(find.text('Ubah Pelanggan'), findsOneWidget);

        final editFields = find.byType(TextFormField);
        await tester.enterText(editFields.at(0), 'Toko Maju Jaya');
        await tester.enterText(editFields.at(1), '');
        await tester.tap(find.text('Simpan Perubahan'));
        await tester.pumpAndSettle();
        await tester.pump(const Duration(seconds: 4));
        await tester.pumpAndSettle();

        expect(find.text('Toko Maju Jaya'), findsOneWidget);
        expect(find.text('Tidak ada nomor telepon'), findsOneWidget);

        // 6. Arsipkan pelanggan -> hilang dari daftar aktif, tetap ada di storage.
        await tester.tap(find.byTooltip('Arsipkan'));
        await tester.pumpAndSettle();
        await tester.tap(
          find.descendant(
            of: find.byType(AlertDialog),
            matching: find.widgetWithText(FilledButton, 'Arsipkan'),
          ),
        );
        await tester.pumpAndSettle();
        await tester.pump(const Duration(seconds: 4));
        await tester.pumpAndSettle();

        expect(find.text('Toko Maju Jaya'), findsNothing);
        expect(find.text('Belum ada pelanggan'), findsOneWidget);
        expect(fakeDataSource.storage['cust-1']?['is_archived'], isTrue);

        final archivedCustomer = await firestoreService.getCustomerById('cust-1');
        expect(archivedCustomer?.name, 'Toko Maju Jaya');

        // 7. Kembali ke HomeView -> buka ProfileView -> Logout -> kembali ke LoginView.
        await tester.pageBack();
        await tester.pumpAndSettle();
        expect(find.byType(HomeView), findsOneWidget);

        await tester.tap(find.text('Buka Profil'));
        await tester.pumpAndSettle();
        expect(find.byType(ProfileView), findsOneWidget);
        expect(find.text('Pemilik Toko'), findsOneWidget);
        expect(find.text('pemilik@warung.id'), findsOneWidget);

        await tester.tap(find.text('Keluar'));
        await tester.pumpAndSettle();
        await tester.tap(
          find.descendant(
            of: find.byType(AlertDialog),
            matching: find.widgetWithText(FilledButton, 'Keluar'),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.byType(LoginView), findsOneWidget);
        expect(authController.firebaseUser.value, isNull);
      },
    );

    testWidgets(
      'menangani permission-denied dari Firestore dengan pesan ramah pengguna',
      (tester) async {
        await fakeAuthService.login(
          email: 'pemilik@warung.id',
          password: 'password',
        );
        fakeDataSource.nextError = FirebaseException(
          plugin: 'cloud_firestore',
          code: 'permission-denied',
          message: 'Simulated rules rejection',
        );

        await tester.pumpWidget(buildApp(initialRoute: Routes.customers));
        await tester.pumpAndSettle();

        expect(find.text('Akses ke data pelanggan ditolak.'), findsOneWidget);
        expect(find.text('Coba Lagi'), findsOneWidget);
      },
    );
  });
}
